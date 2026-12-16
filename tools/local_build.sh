#!/usr/bin/env bash
# SPDX-FileCopyrightText: None
# SPDX-License-Identifier: CC0-1.0

set -euo pipefail

fail() { printf 'エラー: %s\n' "$*" >&2; exit 1; }
mode=${1:-}
[[ $# -eq 1 ]] || fail '使い方: bash tools/local_build.sh {setup|info|build|shell|env|clean}'

project=$(git rev-parse --show-toplevel 2>/dev/null) || fail 'システム repository 内で実行してください'
systems_dir=${NERVES_SYSTEMS_DIR:-"$HOME/nerves_systems"}
systems_dir=$(realpath -m "$systems_dir")
system_name=rpi3_dsi_media
system_target=rpi3
source_view="$systems_dir/src/nerves_system_rpi3_dsi_media"
br_dir="$systems_dir/src/nerves_system_br"
output="$systems_dir/o/$system_name"

expected_br_version() {
    sed -n 's/.*{:nerves_system_br, "\([^"]*\)".*/\1/p' "$project/mix.exs"
}

check_br_checkout() {
    local version tag
    version=$(expected_br_version)
    [[ -n "$version" ]] || fail 'mix.exs から nerves_system_br の版を読み取れません'
    [[ -x "$br_dir/create-build.sh" ]] || fail "$br_dir/create-build.sh がありません。just local-setup を実行してください"
    git -C "$br_dir" rev-parse --is-inside-work-tree >/dev/null 2>&1 || fail "Git checkout ではありません: $br_dir"
    tag=$(git -C "$br_dir" describe --tags --exact-match HEAD 2>/dev/null || true)
    [[ "$tag" == "v$version" ]] || fail "nerves_system_br v$version が必要です。$br_dir の現在の版: ${tag:-tag なし}。checkout を確認してください"
    git -C "$br_dir" diff --quiet && git -C "$br_dir" diff --cached --quiet || fail "nerves_system_br に追跡対象のローカル変更があります: $br_dir"
}

check_output_path() {
    local expected
    expected="$systems_dir/o/$system_name"
    [[ ! -L "$output" && "$(realpath -m "$output")" == "$expected" ]] || fail "想定外または symlink の build 出力先です: $output"
}

with_output_lock() {
    [[ -d "$output" ]] || fail "Buildroot output がありません: $output"
    check_output_path
    exec 9>"$output/.local-build.lock"
    flock -n 9 || fail "別の build、clean、shell が使用中です: $output"
}

setup() {
    [[ "$(uname -s)" == Linux ]] || fail 'ローカル Buildroot system の build には Linux が必要です'
    command -v flock >/dev/null || fail 'flock がありません（util-linux を install してください）'
    local project_real
    project_real=$(realpath -m "$project")
    [[ "$systems_dir" != "$project_real" && "$systems_dir" != "$project_real/"* ]] || fail 'NERVES_SYSTEMS_DIR は system repository の外に指定してください'
    if [[ ! -e "$systems_dir" ]]; then
        mkdir -p "$(dirname "$systems_dir")"
        git clone https://github.com/nerves-project/nerves_systems.git "$systems_dir"
    fi
    git -C "$systems_dir" rev-parse --is-inside-work-tree >/dev/null 2>&1 || fail "nerves_systems の Git checkout ではありません: $systems_dir"
    local origin version
    origin=$(git -C "$systems_dir" remote get-url origin)
    case "$origin" in
        *github.com:nerves-project/nerves_systems*|*github.com/nerves-project/nerves_systems*) ;;
        *) fail "nerves_systems の origin が想定外です: $origin" ;;
    esac
    version=$(expected_br_version)
    [[ -n "$version" ]] || fail 'mix.exs から nerves_system_br の版を読み取れません'
    if [[ ! -e "$br_dir" ]]; then
        mkdir -p "$systems_dir/src"
        git clone --branch "v$version" --depth 1 https://github.com/nerves-project/nerves_system_br.git "$br_dir"
    fi
    check_br_checkout

    [[ ! -L "$source_view" ]] || fail "source view は directory が必要ですが symlink です: $source_view"
    mkdir -p "$source_view"
    while IFS= read -r -d '' source; do
        local link
        link="$source_view/$(basename "$source")"
        if [[ -L "$link" && "$(readlink -f "$link")" == "$(readlink -f "$source")" ]]; then
            continue
        fi
        [[ ! -e "$link" && ! -L "$link" ]] || fail "既存の source-view 項目を上書きしません: $link"
        ln -s "$source" "$link"
    done < <(find "$project" -mindepth 1 -maxdepth 1 \
        ! -name .git ! -name .agents ! -name .codex ! -name _build ! -name deps \
        ! -name deploy ! -name node_modules ! -name cover -print0)

    printf 'Workspace: %s\nSystem source view: %s\nBuild output: %s\nnerves_system_br: v%s\n' \
        "$systems_dir" "$source_view" "$output" "$version"
}

info() {
    printf 'Project: %s\nNerves target: %s\nLocal system: %s\nWorkspace: %s\nSource view: %s\nBuild output: %s\n' \
        "$project" "$system_target" "$system_name" "$systems_dir" "$source_view" "$output"
    if git -C "$systems_dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        printf 'nerves_systems revision: %s\n' "$(git -C "$systems_dir" rev-parse --short HEAD)"
    else
        echo 'nerves_systems checkout: なし'
    fi
    if git -C "$br_dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        printf 'nerves_system_br: %s (%s)\n' "$(git -C "$br_dir" describe --tags --exact-match HEAD 2>/dev/null || echo untagged)" "$(git -C "$br_dir" rev-parse --short HEAD)"
    else
        echo 'nerves_system_br checkout: なし'
    fi
    if [[ -f "$output/.config" ]]; then
        printf 'Buildroot output: 初期化済み (%s)\n' "$(du -sh "$output" | cut -f1)"
        [[ -s "$output/nerves-env.sh" ]] && echo 'Downstream environment: 生成済み' || echo 'Downstream environment: 未生成'
    else
        echo 'Buildroot output: 未初期化'
    fi
    printf 'System revision: %s\n' "$(git -C "$project" rev-parse --short HEAD)"
    [[ -z "$(git -C "$project" status --porcelain)" ]] && echo 'System worktree: clean' || echo 'System worktree: local changes'
    command -v nproc >/dev/null && printf 'Build jobs (default): %s\n' "${NERVES_SYSTEMS_JOBS:-$(nproc)}"
    [[ -d "$systems_dir" ]] && df -h "$systems_dir"
}

build() {
    [[ "$(uname -s)" == Linux ]] || fail 'ローカル Buildroot system の build には Linux が必要です'
    command -v flock >/dev/null || fail 'flock がありません（util-linux を install してください）'
    [[ -f "$source_view/nerves_defconfig" && "$source_view/mix.exs" -ef "$project/mix.exs" ]] || fail "just local-setup を実行し、source view を確認してください"
    [[ ! -L "$source_view" ]] || fail "source view が symlink です: $source_view"
    check_br_checkout
    mkdir -p "$output"
    check_output_path
    with_output_lock
    local jobs
    jobs=${NERVES_SYSTEMS_JOBS:-$(nproc)}
    [[ "$jobs" =~ ^[1-9][0-9]*$ ]] || fail "NERVES_SYSTEMS_JOBS は正の整数にしてください: $jobs"
    "$br_dir/create-build.sh" "$source_view/nerves_defconfig" "$output"
    if command -v mise >/dev/null; then
        mise exec -- make -C "$output" -j"$jobs"
    elif command -v mix >/dev/null; then
        make -C "$output" -j"$jobs"
    else
        fail 'Buildroot の post-createfs.sh が使う Mix が見つかりません。Elixir/Mix を PATH に追加してください'
    fi
}

shell() {
    [[ -f "$output/.config" ]] || fail "Buildroot output がありません。先に just local-build を実行してください"
    command -v flock >/dev/null || fail 'flock がありません（util-linux を install してください）'
    with_output_lock
    cd "$output"
    echo "Buildroot shell: $output（終了するには exit）"
    exec "${SHELL:-bash}" -i
}

environment() {
    printf 'Nerves application の Bash shell で実行してください:\n\n'
    printf 'source "%s/nerves-env.sh"\n' "$output"
    printf 'MIX_TARGET=%s MIX_ENV=dev mise exec -- mix nerves.info\n' "$system_target"
    printf 'MIX_TARGET=%s MIX_ENV=dev mise exec -- mix firmware\n' "$system_target"
}

clean() {
    check_output_path
    [[ -d "$output" ]] || { echo "No local build output to clean: $output"; return; }
    command -v flock >/dev/null || fail 'flock がありません（util-linux を install してください）'
    with_output_lock
    printf 'Cleaning Buildroot output directories in %s\n' "$output"
    rm -rf -- "$output/build" "$output/images" "$output/host" "$output/target"
}

case "$mode" in
    setup) setup ;;
    info) info ;;
    build) build ;;
    shell) shell ;;
    env) environment ;;
    clean) clean ;;
    *) fail '使い方: bash tools/local_build.sh {setup|info|build|shell|env|clean}' ;;
esac
