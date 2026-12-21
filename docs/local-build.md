# ローカルの増分ビルド

カーネル、Buildroot パッケージ、rootfs を編集しながら Raspberry Pi 3 向けの firmware を試す手順です。システムの構築結果を再利用して、同じ作業ツリーで次の変更を試せます。配布用のビルドは[システムの構築とリリース](system-release.md)を参照してください。

## システムを構築して firmware を作る

x86_64 または AArch64 の Linux で、通常の Nerves 開発環境、Buildroot のホストツール、Git、just、util-linux の `flock` を用意します。システムとアプリが使う Erlang/OTP のメジャー版をそろえてください。Mix が PATH にない場合は mise を使います。

アプリの依存関係を取得済みなら、このリポジトリから実行します。

```sh
just local /path/to/app
```

この shortcut はローカルシステムを構築し、アプリが選択した system を表示してから firmware を生成します。個別に繰り返す場合は `just local-build` でシステムを構築し、`just local-mix /path/to/app firmware` でアプリをビルドします。

初回は `mix.exs` が指定する `nerves_system_br` を取得し、システム全体を構築します。以降は同じコマンドで現在の作業ツリーをビルドします。コミット前の変更も反映されます。並列数の既定値は `nproc` です。メモリ使用量を抑えるには `NERVES_SYSTEMS_JOBS=4 just local-build` のように指定します。

アプリでは通常のシステム依存を使います。上の `nerves.info` で `NERVES_SYSTEM` がローカルの出力先を指していることを確認します。依存が未取得の場合は `just local-mix /path/to/app deps.get` を先に実行してください。Mix の引数を省略すると `firmware` を実行します。ローカルの環境と `MIX_TARGET=rpi3` はコマンド内で設定され、アプリ側の Mix 出力は既定で `_build/local-system` に入ります。

## 変更に応じて再構築する

- rootfs overlay のファイルを追加・編集した場合は `just local-build` を再実行します。削除や改名では以前のファイルが `target/` に残るため、対象ファイルを `target/` からも削除するか、フルビルドします。
- カーネルの設定やパッチを変更した場合は、以下のように `linux-dirclean` を実行してから `just local-build` を実行します。他のパッケージには対応する `<package>-dirclean` を使えます。
- ツールチェーン、パッケージの依存関係、イメージに含めるパッケージを変更した場合は、`make clean` の後に `just local-build` でフルビルドします。アプリのネイティブ依存も作り直す必要がある場合は、`just local-mix /path/to/app deps.clean --all --build` の後に firmware を再生成します。

```sh
output="${NERVES_SYSTEMS_DIR:-$HOME/nerves_systems}/o/rpi3_dsi_media"
make -C "$output" linux-dirclean
just local-build
```

`make` を直接操作するときは同じ出力を使う `just local-build` や `just local-mix` の完了を待ちます。

## 出力先

既定の出力先は `$HOME/nerves_systems/o/rpi3_dsi_media` です。既存の `nerves_systems` checkout があれば、その中のビルド環境を再利用できます。別の作業ツリーや異なる `nerves_system_br` の版で試す場合は、同じ `NERVES_SYSTEMS_DIR` を両方のコマンドに指定します。

```sh
export NERVES_SYSTEMS_DIR="$HOME/nerves_systems-rpi3-test"
just local-build
just local-mix /path/to/app firmware
```

初回ビルドのディスク使用量や実機での確認結果は[作業記録](worklog/2026-12-16-local-build-poc.md)を参照してください。
