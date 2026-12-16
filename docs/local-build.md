# ローカルシステムビルド環境

## 目的

`nerves_systems` を任意のローカル開発用ビルド経路として利用し、Buildroot の出力を再利用してシステム開発のフィードバックを速める。標準 Mix ビルド、GitHub Actions、GitHub Releases、システム成果物の利用方法は維持する。

## 使い分け

| 用途 | 方法 |
|---|---|
| ローカルでのシステム開発 | `nerves_systems` と Buildroot |
| Nerves アプリケーション開発 | 標準の Mix コマンド |
| リリース前の検証・成果物生成 | 既存の CI/CD |
| 下流アプリケーションでの通常利用 | GitHub Releases のシステム成果物 |

ローカルビルドは未コミット変更を含む開発用であり、リリース成果物は Git 管理されたソースから既存 CI/CD で生成する。増分ビルドの成功だけでリリース可否を判断しない。

## 配置と識別子

`nerves_systems` は開発マシン上で共用し、各システムリポジトリには利用手順と操作の入口を置く。共用ビルド環境や中間生成物は Git submodule、Mix dependency、Git 管理対象にしない。既存の Mix build、CI/CD、GitHub Releases、下流アプリケーションの利用方法は維持する。

```text
$HOME/nerves_systems/
├── config/
├── src/
└── o/
    └── rpi3_dsi_media/
```

本プロジェクトの `local-*` task は、`NERVES_SYSTEMS_DIR` が設定されていればそのパスを使い、未設定なら `$HOME/nerves_systems` を既定値とする。この環境変数は本プロジェクト側の操作規約であり、upstream `nerves_systems` の機能として扱わない。複数のシステムが異なる Buildroot 依存を必要とする場合、同一 builder checkout の共用可否を確認し、必要なら workspace を分ける。

| 項目 | 値 |
|---|---|
| プロジェクト | `nerves_system_rpi3_dsi_media` |
| `nerves_systems` の short name | `rpi3_dsi_media` |
| Nerves target | `rpi3` |
| Buildroot 出力 | `$NERVES_SYSTEMS_DIR/o/rpi3_dsi_media` |

リポジトリ内の Justfile は小文字の `justfile` である。

`justfile` は短いコマンド入口を提供し、workspace の準備・版確認・出力先保護など複数 task で共通する処理は `tools/local_build.sh` にまとめる。追加の言語 runtime や package は使わない。

## ソースとバージョン

ビルド対象には既存プロジェクトの作業ツリーを使い、コミット前の変更を含める。PoC では `$HOME/nerves_systems/src/nerves_system_rpi3_dsi_media` にプロジェクトのソース項目を参照する symlink view を置き、`.git`、`_build`、`deps`、`deploy` は含めない。view 内の設定ファイルが作業ツリーを参照することを確認した。

`just local-setup` は `nerves_systems` checkout と `nerves_system_br` が存在しない場合のみ clone する。既存 checkout の fetch、branch checkout、merge はしない。システム source view は作業ツリーの項目への symlink で構成し、`.git`、`_build`、`deps`、`deploy` を含めない。項目が既に存在して別の参照先である場合は上書きせずエラーにする。

`nerves_systems` の builder revision、`nerves_system_br`、Buildroot、Nerves、OTP、Elixir、toolchain の組み合わせを記録する。現行システムは `mix.exs` で `nerves_system_br` 1.35.5 と armv7 toolchain `~> 15.3.0` を指定し、`mix.lock` は toolchain 15.3.1 を固定している。PoC は builder `a589f32a61bb7dfbf8891f4836524f34f0842308`、`nerves_system_br` v1.35.5、Buildroot 2026.08.2、toolchain 15.3.0 で完了した。

PoC 時点で確認した builder と Buildroot の版は互換性確認の記録であり、すべてのシステムに共通の固定版ではない。workspace を更新する前に登録済み各システムとの互換性を確認する。異なる `nerves_system_br` / Buildroot 構成が共存できない場合は workspace を分ける。

この workflow は shared `config/config.exs` を変更せず、upstream `mix ns.build` の代わりに対象システムの `nerves_system_br/create-build.sh` と Buildroot `make` を直接実行する。`ns.build` は登録された全システムをビルドするため、個別プロジェクトの反復開発で他システムを巻き込まないようにする。共用環境のセットアップで既存 checkout を暗黙に更新しない。

## 開発者向けインターフェース

以下はこのリポジトリ独自の便利コマンドであり、`nerves_systems` の標準タスクではない。

| タスク | 役割 |
|---|---|
| `just local-setup` | 共用 workspace、source view、Buildroot dependency の準備 |
| `just local-info` | 環境、依存版、source / output path の表示 |
| `just local-build` | 対象の Buildroot 設定同期と初回・増分 build |
| `just local-shell` | Buildroot output 内の対話シェル |
| `just local-env` | 下流アプリでローカル system を使う手順の表示 |
| `just local-clean` | 本システム専用の build output の削除 |

`local-build` は毎回 `create-build.sh` で defconfig を同期してから `make -j` を実行する。既定の並列数は `nproc`、`NERVES_SYSTEMS_JOBS` で変更できる。ホストの Mix が PATH 上にない場合は `mise exec -- make` で Mix を Buildroot の post-image 処理に引き継ぐ。パッケージ再構築や `menuconfig` の全操作を Just task に包まず、`local-shell` から Buildroot 標準の `make` コマンドを使う。`local-build`、`local-shell`、`local-clean` は同一 output に対する同時操作を `flock` で拒否する。`local-clean` は対象を `o/rpi3_dsi_media/{build,images,host,target}` に限定し、Buildroot 設定、ソース、共有 download cache は保持する。

## アプリケーションとの連携

下流アプリは通常の Nerves system dependency を維持する。ローカルビルドを使うには Bash で Buildroot が生成した環境を source し、対象を明示して Mix コマンドを実行する。

```sh
source "$HOME/nerves_systems/o/rpi3_dsi_media/nerves-env.sh"
MIX_TARGET=rpi3 MIX_ENV=dev mise exec -- mix nerves.info
MIX_TARGET=rpi3 MIX_ENV=dev mise exec -- mix firmware
```

`nerves-env.sh` は `NERVES_SYSTEM` を本システムの Buildroot output に設定し、対応する cross-compiler も有効にする。`mix nerves.info` で system の `BuildRunner.Local`、`NERVES_SYSTEM`、toolchain を確認してから build する。Fish を使う場合は Bash を起動してその中で source する。通常の shell ではこの環境を設定しないため、公開済み artifact の選択方法に影響しない。

LovyanGFX Elixir の RPi3 example で、通常の tagged system dependency を保ったままローカルシステムが選択され、firmware build と Pi 3 起動・validation が成功した。詳細は [PoC worklog](worklog/2026-12-16-local-build-poc.md) を参照する。

## 導入段階と検証状況

1. **upstream 調査・手動 PoC — 完了:** Linux 上で既存作業ツリーを使い、必要な Buildroot を構成して初回 build した。
2. **source / version 管理 — 初回方式を確認:** symlink view で既存作業ツリーの source を使い、`nerves_system_br` v1.35.5 を選択した。同一 workspace の再セットアップも確認した。異なる依存版を要求する複数システムの共存は未確認。
3. **増分 build — overlay 追加を確認:** 一時 marker が `target/`、`rootfs.tar`、`rootfs.squashfs` に反映され、削除後の再 build で成果物から除去された。package / kernel patch の変更反映と所要時間は未確認。
4. **下流アプリ・実機 — RPi3 で初回確認:** ローカル system を選択した LovyanGFX firmware を build し、RPi3 に OTA して起動、validation、display を確認した。検証項目全体の完了を意味しない。
5. **手順の文書化 — 作業中:** 本ガイドと PoC worklog に確認済みの手順・制約を記録する。
6. **Just task 整備 — setup、build、clean を一部確認:** setup の再実行、info、env、既存 output からの build を確認した。一時 overlay marker の追加と除去を Buildroot output / rootfs images で確認した。`local-clean` は disposable workspace で対象範囲を確認した。local-shell と実 output の clean は未確認。
7. **他システムへの展開:** RPi3 で手順を検証後、RPi4 などへ個別の依存関係を確認して適用する。

Mix ベースとの比較では、同一ホスト、システム revision、cache 条件、出力状態をそろえ、初回、変更なし、overlay、kernel/package 変更、firmware、disk 使用量を記録する。初回と warm cache の結果を分ける。package / kernel patch の増分 build、Mix workflow との性能比較、local-shell、実 output に対する local-clean は未検証。詳細は [worklog](worklog/2026-12-16-local-build-poc.md) を参照する。

## 参考資料

- [nerves-project/nerves_systems](https://github.com/nerves-project/nerves_systems)
- [Building Nerves Systems](https://nerves.hexdocs.pm/building-systems.html)
- [Buildroot User Manual](https://buildroot.org/downloads/manual/manual.html)
