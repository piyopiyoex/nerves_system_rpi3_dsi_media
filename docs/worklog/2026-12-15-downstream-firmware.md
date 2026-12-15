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

2026-12-15 の追加報告では、公式 DSI display の実画面で表示・物理タッチによる画面切り替え・MovingIcons のアニメーションを確認した。MovingIcons のアイコンは「白っぽく見える」との観察があり、色が正しいかは未確定。既存の framebuffer capture は BasicOps の画面で、色パレットは鮮明に写っているが、MovingIcons の画面やパネルの色味を確認する資料ではない。MovingIcons の実画面 capture を得るまで色の見え方は調査中として扱う。

framebuffer capture では描画内容を確認し、追加の実機報告では LCD panel の表示と物理タッチ操作を確認した。connector の接続・mode、backlight、input device の検出は、それぞれ別の低レベル状態確認として記録する。MovingIcons アイコンの白っぽい見え方と色の正否は未解決。

## メディア確認

実機で次を確認した。

- FFmpeg / ffprobe `6.1.5`。`ffmpeg -buildconf` は成功。
- GStreamer `1.24.13`。
- `gst-inspect-1.0 kmssink`、`avdec_h264`、`v4l2h264dec` はいずれも終了コード 0。
- `ffmpeg` で 800×480、2 秒の MPEG-4 MP4 を `/tmp/kms-smoke.mp4` に生成し、`ffprobe` が 2.000 秒と報告。
- `gst-launch-1.0 filesrc location=/tmp/kms-smoke.mp4 ! qtdemux ! decodebin ! videoconvert ! kmssink sync=false` は終了コード 0。

MP4 確認は実機上で生成した短い MPEG-4 test clip を用いた。RTSP stream の表示、実際の H.264 カメラ映像、および画面上の再生結果の目視確認は未実施。`videotestsrc` plugin はこの image に含まれていなかった。
