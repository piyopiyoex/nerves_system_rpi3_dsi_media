# ローカルシステムビルド PoC — 初回 build と下流検証

- 日付: 2026-12-16
- 状態: 初回 / warm build、overlay 変更の増分反映、LovyanGFX 下流 firmware の実機起動を確認。package / kernel 変更は未検証
- 対象: `nerves_system_rpi3_dsi_media`、`nerves-project/nerves_systems`

## 確認した内容

- 本システムの `mix.exs` は `nerves_system_br` 1.35.5、armv7 Nerves toolchain `~> 15.3.0` を要求する。`mix.lock` は toolchain 15.3.1 を固定している。
- upstream `nerves_systems` の `ns.build` は system URL の basename を `src/<basename>` として読み、設定の short name を `o/<short_name>` に使う。したがって custom system URL の basename と `rpi3_dsi_media` の short name は別の役割を持つ。
- `ns.clone` は対象 source が既に存在すると `git fetch --prune`、指定 branch への `git checkout`、`git merge --ff-only` を実行する。既存作業ツリーへの symlink を `src/` に置いた後で `ns.clone` を実行する手順は、作業ブランチや変更を意図せず操作し得るため採用しない。
- `ns.build` は登録済み URL の basename を `src/` のディレクトリ名として使い、`src/nerves_system_br/create-build.sh <defconfig> o/<short_name>` を実行してから、その出力先で `make` を実行する。ビルド task 自体は system source の Git checkout を更新しないため、symlink を使う場合は clone task を避ける構成が候補になる。
- `nerves_system_br` 1.35.5 の `create-build.sh` は Buildroot のバージョンを内部で選び、Buildroot tree を `nerves_system_br` checkout 配下に配置する。Buildroot の共有 download cache は既定で `$HOME/.nerves/dl`。従って `nerves_system_br` を Hex dependency のディレクトリへ symlink して使う方式は避け、workspace 内に独立した checkout を置く方が安全。

## PoC workspace の状態

ユーザーが `$HOME/nerves_systems` に upstream builder を clone した。現在の builder revision は `a589f32a61bb7dfbf8891f4836524f34f0842308`。同 workspace に以下を用意した。

- `src/nerves_system_br`: tag `v1.35.5` の detached checkout
- `config/config.exs`: short name `rpi3_dsi_media` と custom system URL を登録
- `src/nerves_system_rpi3_dsi_media`: プロジェクトのソース項目を参照する symlink view

通常の `mix ns.build` 起動では Mix compiler が builder `src/` 以下を Erlang source として走査し、システム側の生成済み Erlang/OTP build output にある `.yrl` までコンパイル対象にして失敗した。builder の source manifest だけを `/tmp/nerves-systems-poc-build` にコンパイルし、その `MIX_BUILD_PATH` を指定して `mix run --no-compile -e 'Mix.Task.run("ns.build")'` から upstream task を実行すると、この問題を避けられた。builder 本体への変更は不要だった。

この方法で `ns.build` は `o/rpi3_dsi_media` を構成し、Buildroot の初回フルビルドに成功した。Buildroot は 2026.08.2、出力ディレクトリは完了後 13 GiB。主な生成物は `images/zImage`（4.1 MiB）、`images/rootfs.squashfs`（36 MiB）、`images/rootfs.tar`（83 MiB）。所要時間は記録していない。

生成された `o/rpi3_dsi_media/nerves-env.sh` を Bash で source すると、`NERVES_SYSTEM` が `o/rpi3_dsi_media` を指し、cross-compiler 15.3.0、target Erlang/OTP 29.1.3 が設定された。LovyanGFX Elixir の RPi3 example から `mix nerves.info` を実行し、Nerves 1.15.2 / system package 2.2.5-dsi-media.0 / `BuildRunner.Local` と、ローカルの `NERVES_SYSTEM`・toolchain が選択されたことを確認した。

同じ環境で `MIX_TARGET=rpi3 MIX_ENV=dev mix firmware` が成功し、firmware UUID `e705093b-70ea-503b-45d6-e25b2097b036` を生成した。`nerves-mn30.local` に OTA し、slot B で起動した後、利用者が display の表示を正常と確認した。`Nerves.Runtime.validate_firmware()` は `:ok`、validation status は `:validated`、active / next slot はともに B。したがって初回 build の下流 firmware 連携と Pi 3 実機起動まで確認済み。

PoC 中に builder の `src/` 直下へ生成された `.erl` ファイルは試行の副生成物であり、削除した。system checkout の Git status は変更前と同じ（docs 2 件の未追跡のみ）。

初回 build 後、変更を加えず `ns.build` を再実行した。終了コードは 0、所要時間は 1 分 04.63 秒。Buildroot は package のコンパイルを再実行せず、設定同期、rootfs の最終処理、`post-createfs.sh` を実行した。Buildroot output は約 13 GiB のまま。これは warm no-change build の実測値であり、変更を含む package/kernel build や Mix 標準 build との性能比較を示すものではない。

## この環境での制約

`mix` と `elixir` は PATH 上にはないが、mise 経由で実行できる。Mix 1.20.3 / Erlang OTP 29 を使っている。通常 sandbox 内では Mix が loopback TCP の filesystem lock を取得できないため、Mix 実行には昇格されたコマンド環境が必要だった。

## ローカル操作 task の追加

同じ `nerves_systems` workspace に複数 system を置いたとき、upstream `mix ns.build` は登録済み system をすべて build し、`mix ns.clean` も全 system の output を clean する。そのため、本プロジェクトの Just task は upstream task を呼ばず、選択中の `nerves_system_br/create-build.sh` と Buildroot `make` を直接呼び出す方式にした。これにより共有 `config/config.exs` の編集や他 system の build / clean を避ける。

`justfile` から `tools/local_build.sh` を呼ぶ `local-setup`、`local-info`、`local-build`、`local-shell`、`local-env`、`local-clean` を追加した。setup は不足する checkout / source-view symlink のみを準備し、既存 checkout の更新や既存 view 項目の上書きをしない。Buildroot output の build、shell、clean 操作は per-system lock を共有し、同時操作を拒否する。`local-clean` は対象 output の `build`、`images`、`host`、`target` だけを削除する。

この task 実装後に `bash -n tools/local_build.sh`、`just --list`、`just --summary`、`git diff --check` を実行し、script 構文、task の認識、whitespace を確認した。`just local-setup`、`just local-info`、`just local-env` を実行した。setup は既存 workspace と v1.35.5 checkout を検出して完了した。

`just local-setup` をもう一度実行したところ、同じ workspace / v1.35.5 checkout を検出して正常終了した。既存 checkout の更新は行っていない。

初回の `just local-build` は Buildroot の `post-createfs.sh` が Mix を PATH 上で見つけられず失敗した。ホストでは mise 経由で Mix を利用するため、helper が `mise exec -- make` を使うよう変更した。再実行では defconfig の同期、rootfs finalization、`post-createfs.sh` と `fwup.conf` 生成まで成功した。Buildroot package のコンパイルは発生せず、出力済み system の最終処理が行われた。生成された project root の `fwup.conf` は `.gitignore` 対象である。

この一回の build は既存 output に対する動作確認であり、source change を伴う増分 build の性能計測ではない。`local-shell`、`local-clean`、clean 後の再 build、下流 firmware の再生成は未確認である。

その後、一時 marker を `rootfs_overlay/etc/local-build-poc/marker.txt` に置いて `just local-build` を実行した。marker は Buildroot `target/etc/`、`images/rootfs.tar`、`images/rootfs.squashfs` の全てに現れ、overlay 追加の反映を確認した。source marker と `target/` の marker を削除し、rootfs archive を再生成した後、tar / squashfs の両方から marker が消えたことも確認した。Buildroot package の再コンパイルは発生せず、rootfs finalization と image generation が実行された。source tree に marker は残していない。

`local-clean` は disposable workspace で実行し、本 system output の `build`、`images`、`host`、`target` のみが削除され、`.config`、他 system output、共有 `dl/` が残ることを確認した。実際の 13 GiB output では実行していない。

## 未検証と次の段階

1. package / kernel 変更、実 output に対する `local-clean` と clean 後の build を確認する。
2. downstream app からローカル環境を選び firmware を生成する。
3. 同一条件で標準 Mix build と時間・disk 使用量を比較する。

## 参照

- [`nerves_systems` の build task](https://github.com/nerves-project/nerves_systems/blob/main/lib/mix/tasks/build.ex)
- [`nerves_systems` の clone task](https://github.com/nerves-project/nerves_systems/blob/main/lib/mix/tasks/clone.ex)
- [`nerves_systems` README](https://github.com/nerves-project/nerves_systems)
