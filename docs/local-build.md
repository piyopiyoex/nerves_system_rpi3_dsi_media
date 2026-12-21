# ローカルシステムでアプリを試す

このリポジトリの変更を入れたシステムで、Nerves アプリの firmware を作れます。

## まず試す

Linux の開発環境に Nerves、Buildroot の必要なツール、Git、just を用意します。アプリの依存関係も取得しておきます。システムとアプリが使う Erlang/OTP のメジャー版は同じにしてください。

システムのリポジトリから、アプリの場所を指定して実行します。

```sh
just local /path/to/app
```

初回はシステム全体を構築します。次からは前回の結果を使って更新します。最後に `nerves.info` でローカルシステムを選んだことを表示し、firmware を作ります。

アプリの依存関係がまだない場合は、先に取得します。

```sh
just local-mix /path/to/app deps.get
```

## 作業を続ける

システムだけを再ビルドするときは `just local-build`、アプリだけを再ビルドするときは `just local-mix /path/to/app firmware` を使います。アプリで任意の Mix コマンドを実行するときも `local-mix` を使えます。

rootfs overlay の追加や編集は `just local-build` に反映されます。ファイルを削除または改名したときは Buildroot の `target/` に古いコピーが残ることがあるため、そこからも削除するか、ビルド出力を作り直してください。

カーネルや Buildroot package を編集した場合、対象を一度消してから再ビルドすると変更を反映できます。

```sh
output="${NERVES_SYSTEMS_DIR:-$HOME/nerves_systems}/o/rpi3_dsi_media"
make -C "$output" linux-dirclean
just local-build
```

## ビルド出力

出力先は `$HOME/nerves_systems/o/rpi3_dsi_media` です。別の場所を使う場合は、両方のコマンドに同じ `NERVES_SYSTEMS_DIR` を設定します。

```sh
NERVES_SYSTEMS_DIR="$HOME/nerves_systems-rpi3-test" just local-build
NERVES_SYSTEMS_DIR="$HOME/nerves_systems-rpi3-test" just local-mix /path/to/app firmware
```
