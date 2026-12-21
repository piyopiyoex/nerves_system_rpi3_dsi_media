#!/usr/bin/env bash
# SPDX-FileCopyrightText: None
# SPDX-License-Identifier: CC0-1.0

set -euo pipefail

fail() {
    printf 'エラー: %s\n' "$*" >&2
    exit 1
}

project=$(realpath "$(dirname "${BASH_SOURCE[0]}")/..")
workspace=$(realpath -m "${NERVES_SYSTEMS_DIR:-$HOME/nerves_systems}")
br_dir="$workspace/src/nerves_system_br"
output="$workspace/o/rpi3_dsi_media"
defconfig="$project/nerves_defconfig"

lock_output() {
    [[ "$(realpath -m "$output")" == "$output" ]] || fail "シンボリックリンクの出力先は使えません: $output"
    mkdir -p "$output"
    exec 9>>"$output/.local-build.lock"
    flock -n 9 || fail "ローカルビルドまたは Mix が実行中です: $output"

    if [[ -f "$output/.config" ]] &&
        ! grep -Fxq "BR2_DEFCONFIG=\"$defconfig\"" "$output/.config"; then
        fail "別の作業ツリーの出力です: $output。NERVES_SYSTEMS_DIR で別のディレクトリを指定してください"
    fi
}

run_with_mix() {
    if command -v mix >/dev/null; then
        "$@"
    elif command -v mise >/dev/null; then
        mise exec -- "$@"
    else
        fail 'Elixir/Mix が見つかりません。PATH に追加してください'
    fi
}

build() {
    [[ "$(uname -s)" == Linux ]] || fail 'Buildroot のビルドには Linux が必要です'
    local version jobs
    version=$(sed -n 's/.*{:nerves_system_br, "\([^"]*\)".*/\1/p' "$project/mix.exs")
    [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail 'mix.exs から nerves_system_br の固定版を読み取れません'
    jobs=${NERVES_SYSTEMS_JOBS:-$(nproc)}
    [[ "$jobs" =~ ^[1-9][0-9]*$ ]] || fail 'NERVES_SYSTEMS_JOBS は正の整数を指定してください'
    cd "$project"
    run_with_mix mix --version >/dev/null

    lock_output
    if [[ ! -e "$br_dir" ]]; then
        git clone --depth 1 --branch "v$version" https://github.com/nerves-project/nerves_system_br.git "$br_dir"
    fi
    if [[ ! -x "$br_dir/create-build.sh" ]] ||
        ! git -C "$br_dir" tag --points-at HEAD --list "v$version" | grep -Fxq "v$version" ||
        ! git -C "$br_dir" diff --quiet HEAD; then
        fail "$br_dir に変更のない nerves_system_br v$version が必要です。NERVES_SYSTEMS_DIR で別のディレクトリを指定できます"
    fi

    printf 'Buildroot 出力先: %s\n' "$output"
    touch "$output/.local-build-incomplete"
    "$br_dir/create-build.sh" "$defconfig" "$output"
    run_with_mix env -u MIX_TARGET -u NERVES_SYSTEM -u NERVES_ROOT MIX_ENV=dev \
        make -C "$output" -j"$jobs" BR2_JLEVEL="$jobs"
    rm -f "$output/.local-build-incomplete"
    printf '次の手順: just local-mix /path/to/app firmware\n'
}

app_mix() {
    local app=${1:-}
    [[ -n "$app" && -f "$app/mix.exs" ]] || fail '使い方: just local-mix /path/to/app [Mix の引数...]'
    shift
    [[ -d "$output" ]] || fail '先に just local-build を実行してください'
    lock_output
    [[ -s "$output/images/rootfs.squashfs" && -s "$output/nerves-env.sh" &&
       ! -e "$output/.local-build-incomplete" ]] || fail '先に just local-build を完了してください'

    cd -- "$app"
    if [[ $# -eq 0 ]]; then
        set -- firmware
    fi
    # nerves-env.sh はホストの erl を使うため、Mix と同じ環境で読み込む。
    # shellcheck disable=SC2016
    run_with_mix bash -ec '
        env_file=$1
        shift
        # shellcheck disable=SC1090
        source "$env_file"
        export MIX_TARGET=rpi3
        export MIX_BUILD_ROOT=${MIX_BUILD_ROOT:-_build/local-system}
        exec mix "$@"
    ' local-mix "$output/nerves-env.sh" "$@"
}

command -v flock >/dev/null || fail 'flock が見つかりません。util-linux をインストールしてください'
case "${1:-}" in
    build) build ;;
    mix) shift; app_mix "$@" ;;
    *) fail '使い方: just local-build または just local-mix /path/to/app [Mix の引数...]' ;;
esac
