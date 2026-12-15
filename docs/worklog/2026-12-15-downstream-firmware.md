# LovyanGFX Quickstart firmware の構築

2026-12-15（JST）、`lovyangfx_elixir` の `examples/nerves_rpi3`（commit `4ba11e4`、`sample_app` 0.1.0）を使い、Nerves 1 系・2 系の Pi 3 firmware をローカルの v2.2.5 portable artifact から構築した。アプリの一時コピーは `/tmp` に置き、元の `lovyangfx_elixir` は変更していない。ビルド出力はこのリポジトリの無視対象 `_build/downstream-validation/` に保存した。

## Host build

最初の artifact `nerves_system_rpi3-portable-2.2.5-dsi-media.0-536B928.tar.gz` で firmware を構築して実機を調べたところ、kernel の DRM/VC4 設定は有効でも boot overlay が legacy framebuffer のままで、`/dev/dri` が存在しないことが分かった。この問題に対応して `config.txt` に `vc4-kms-v3d` と `vc4-kms-dsi-7inch` を追加し、clean Buildroot build を行った。

| 成果物 | 結果 |
| --- | --- |
| portable system artifact `...-7194E6F.tar.gz` | clean Buildroot `source all legal-info` と artifact build が成功。サイズ 326 MiB、SHA256 `0e64b9838b5abde196b93b7b939e61443eabbef43421364e11c00c21432f7f00` |
| Nerves 1.15.2 firmware `mix-build-kms/nerves/images/sample_app.fw` | 成功。54 MiB、UUID `c34bdabe-84c0-5617-fcf5-51f13d76ac0b`、SHA256 `f049c3ec607451568d5c7353cd0b3a1cbc2670c7231c2d87a182b27b110c7198` |
| Nerves 2.0.0-pre.9 firmware `mix-build-nerves2-kms/nerves/images/sample_app.fw` | 成功。54 MiB、SHA256 `e1a4d45730abacd297a0f534cf0f3e3da627f65ddd5399d11cce9086ac6b3869` |

両 firmware は `fwup -V -i <file>` で `Valid archive without a signature` と確認した。Nerves 1 系の `mix.lock` は元サンプルと一致した。Nerves 2 系の互換性確認では一時コピーのみを使い、`config :nerves, source_date_epoch: 0` を指定した。この値は検証用で、製品 build では再現可能な値を設定する必要がある。Nerves 2 では旧 `Nerves.Release.init/1` に非推奨警告が出た。

クロスコンパイルされた LovyanGFX NIF は ARM 32-bit のため、ホスト側 Mix のロード時には `wrong ELF class: ELFCLASS32` 警告が出た。両 firmware の生成は成功し、Nerves 1 系実機上では LovyanGFX API を実行できた。

Buildroot legal-info archive は生成されたが、次の警告が出た。配布前に Buildroot 本体の対応ソースと外部 toolchain のライセンス・対応ソースを別途確認する。

- `WARNING: the Buildroot source code has not been saved`
- `toolchain-external-custom: cannot save license (TOOLCHAIN_EXTERNAL_CUSTOM_LICENSE_FILES not defined)`

## Pi 3 実機確認

`nerves-mn30.local` に SSH/IEx 接続し、Nerves 1 系 firmware を OTA で partition A に書き込んだ。再起動後は `Valid (A)`、firmware UUID `c34bdabe-84c0-5617-fcf5-51f13d76ac0b`、Linux `6.18.65`、OTP `29`。motd と IEx 接続で eth0 `192.168.10.103/24`、wlan0 `192.168.10.104/24` を確認した。

2026-12-15 07:28 JST に共有された SSH/IEx の状態表示でも、RPi3 `arm` 上で `sample_app 0.1.0` が起動し、firmware `Valid (A)`、40 applications started、eth0 `192.168.10.103/24`、wlan0 `192.168.10.104/24` を報告している。IEx の表示は Elixir `1.20.0`。これにより実機の起動、SSH/IEx 接続、有線・無線ネットワークを確認した。画面の直接目視や物理タッチ event を示す記録ではない。

KMS overlay 適用後の確認結果:

- `/dev/fb0` が存在し、仮想解像度は `800x480`。
- `/dev/dri` に `card0` と `renderD128` が存在。
- `/sys/class/drm` に `card0-DSI-1`、`card0-HDMI-A-1`、`card0-Writeback-1` が存在。
- `modetest -M vc4 -c` が Broadcom VC4 device を開き、DSI-1 `connected`、`800x480`、60.03 Hz、DPMS On、link-status Good を報告。HDMI-A-1 は未接続。
- `/proc/bus/input/devices` に `10-0038 generic ft5x06 (79)` touchscreen と `event1` が現れた。
- `/sys/class/backlight/rpi_backlight/brightness` と `actual_brightness` はどちらも `255`。
- FFmpeg `fbdev` input で `/dev/fb0` の画面を capture し、800×480 の RGB565 palette、geometry、text、animated sprite の描画内容を確認した。画像は `_build/downstream-validation/kms-frame.png`。
- OTP 上で `SampleApp.basic_ops/0`、`SampleApp.moving_icons/0`、`SampleApp.api_demo/0`、`SampleApp.stop/0` は全て `:ok` を返した。
- `SampleApp.visual_check/1` で rotation 0〜7、sprite color depth 1/2/4/8/16/24 bit、transform の各ページを実行し、全て `:ok` を返した。
- `SampleApp.tap(560, 430)` で MovingIcons に切り替え、`SampleApp.tap(400, 240)` で BasicOps に戻るアプリ側 handler は `:ok` を返した。これは IEx からの擬似 tap で、touchscreen の物理 event 確認ではない。

2026-12-15 の追加報告では、公式 DSI display の実画面で表示・物理タッチによる画面切り替え・MovingIcons のアニメーションを確認した。後続の framebuffer capture でも MovingIcons のアイコン色の崩れを確認したため、撮影時の映り込みだけでは説明できない。BasicOps capture の色パレットは同じ firmware で正常に見える。

connector の接続・mode、backlight、input device の検出は、それぞれ別の低レベル状態確認として記録する。MovingIcons 色異常の旧 system との比較は次節に記録した。

## MovingIcons の色異常と system 比較

同一の LovyanGFX Elixir commit `4ba11e462e645a6eb258d8db36e1179f1cfba105`、同一の `sample_app` 0.1.0、同一の Raspberry Pi 3 で、公開済み `v2.1.0-dsi-media.0` portable artifact と今回の `v2.2.5-dsi-media.0` artifact を切り替えて比較した。アプリの元 checkout は変更せず、一時 build copy のみを使った。firmware 更新は A/B partition を経由し、比較後に v2.2.5 firmware へ戻した。

| 実機条件 | `v2.1.0-dsi-media.0` | `v2.2.5-dsi-media.0` |
| --- | --- | --- |
| Firmware UUID | `570c1bbc-6d47-5098-ef0d-72e631324497` | `c34bdabe-84c0-5617-fcf5-51f13d76ac0b` |
| Nerves framework | `1.15.2` | `1.15.2` |
| Nerves System / Buildroot | `2.1.0-dsi-media.0` / `1.34.0`, Buildroot `2026.05` | `2.2.5-dsi-media.0` / `1.35.5`, Buildroot `2026.08.2` |
| Linux kernel | 同一比較時に未記録 | `6.18.65` |
| `/dev/fb0` | 32 bpp、stride 3200 bytes、FFmpeg `bgra` | 16 bpp、stride 1600 bytes、FFmpeg `rgb565le` |
| BasicOps framebuffer capture | RGB palette、sprite、図形、文字が正常 | RGB palette、sprite、図形、文字が正常 |
| MovingIcons framebuffer capture | 黒背景と青・黄・赤のアイコンを確認 | 黒背景だが、アイコン色が崩れて白っぽく見える |
| MovingIcons 実画面 | 利用者が色を正常と確認 | 利用者が色が白っぽく戻ったと確認 |

capture は Pi 上の FFmpeg `fbdev` input で取得した 800×480 PNG。保存先は Git 管理外の `_build/downstream-validation/captures/`。

| Capture | SHA256 |
| --- | --- |
| `moving-icons-v2.1.0.png` | `b883829ebfbef2c1c2433375a65efd659e1266832a0d9a72edbee5d0bb2aebf8` |
| `basic-ops-v2.1.0.png` | `4098b00356e96fa03cfa5fe51b0af524620310fbeac3694abf427791249620cf` |
| `moving-icons-v2.2.5.png` | `ef4c0647864c35848fd094a21e13257ef4fd67b230b7bbd0987182631e6eae88` |
| `basic-ops-v2.2.5.png` | `b41c45cc3d5c885986debe4d540b5a5dd3edf7a105337c0c1d7338032e3f7257` |

比較で再現した差は framebuffer image に含まれ、同一 app code でも旧版では正常、新版では異常となる。System 更新で framebuffer が 32-bit BGRA から 16-bit RGB565 に変わり、MovingIcons は LovyanGFX の 32-bit BGRA 専用 blit 条件を満たさず `pushSprite` fallback を使う。過去の LovyanGFX 調査記録でもこの fallback は未検証だった。従って原因は新 system の framebuffer format 変更が trigger となり、MovingIcons の fallback 経路に現れる system/app の互換性問題と判断した。BasicOps が同じ framebuffer で正常なため、framebuffer 全体の channel 順序異常とは考えにくい。fallback 内の色変換段階は特定せず、後述の LovyanGFX 側修正で対応した。

比較用の old firmware は UUID `570c1bbc-6d47-5098-ef0d-72e631324497`、SHA256 `62aacc4cb708ebb88e08a36fe5ee5f7b7df69c2db164256411c1b40b8e68fe21`。比較当時、Pi は UUID `c34bdabe-84c0-5617-fcf5-51f13d76ac0b` の v2.2.5 system に戻した。色修正後の確認を次節に記録する。

## RGB565 framebuffer 修正後の確認

LovyanGFX Elixir の MovingIcons が 16-bit RGB565 direct framebuffer に対して sprite の画素を row stride に沿って明示的に書き込むよう修正した。標準 RGB565 bitfield、framebuffer geometry、stride、offset、mapping 境界を確認して対応経路を選択する。修正内容と回帰検査の詳細は同リポジトリの `docs/worklog/20261215-movingicons-rgb565-colorfix.md` に記録した。

Host の native test suite は 68 passed、4 excluded（`:framebuffer` / `:target`）。修正済み NIF を含む Nerves 1.15.2 firmware はローカル portable artifact `nerves_system_rpi3-portable-2.2.5-dsi-media.0-7194E6F.tar.gz` から構築した。firmware は 54 MiB、UUID `662236c9-550a-5b53-e049-80e5a58c20b7`、SHA256 `46a97199927f513fb0b26aefd8cb6a6f3321424c7c4e1470f7101c2a6b106f42`。LovyanGFX の firmware build source と作業 checkout の変更3ファイルが一致することを `cmp` で確認した。

OTA は inactive partition B に成功し、起動後に同じ firmware UUID、OTP 29、Elixir 1.20.3 を確認した。`/dev/fb0` は 800×480、16 bpp、stride 1600 bytes。FFmpeg fbdev は `rgb565le` として認識した。MovingIcons の framebuffer capture では黒背景と彩度のある赤・黄・青のアイコンを確認し、利用者も実機画面上で色が正常と確認した。capture は `_build/downstream-validation/captures/moving-icons-rgb565-colorfix-662236c9.png` に保存した（SHA256 `54e2be42fda83740c2eae9f78721674727b9de742cb0700e1fbcd80cb107539d`）。

最初の framebuffer capture と firmware 検証は LovyanGFX のローカル修正を含むソースで行った。その修正は LovyanGFX Elixir の PR #28（commit `dc0a626`）として merge され、issue #27 は解決済みとなった。ユーザーは `v0.2.0` を公開し、同リリースには RGB565 framebuffer の色修正が含まれる。後続の実機確認でも、ユーザーが公式 DSI display 上のアイコン色を正常と確認した。Nerves System の変更は不要だった。RTSP の実映像表示は未確認。

## メディア確認

実機で次を確認した。

- FFmpeg / ffprobe `6.1.5`。`ffmpeg -buildconf` は成功。
- GStreamer `1.24.13`。
- `gst-inspect-1.0 kmssink`、`avdec_h264`、`v4l2h264dec` はいずれも終了コード 0。
- `ffmpeg` で 800×480、2 秒の MPEG-4 MP4 を `/tmp/kms-smoke.mp4` に生成し、`ffprobe` が 2.000 秒と報告。
- `gst-launch-1.0 filesrc location=/tmp/kms-smoke.mp4 ! qtdemux ! decodebin ! videoconvert ! kmssink sync=false` は終了コード 0。

MP4 確認は実機上で生成した短い MPEG-4 test clip を用いた。RTSP stream の表示、実際の H.264 カメラ映像、および画面上の再生結果の目視確認は未実施。`videotestsrc` plugin はこの image に含まれていなかった。
