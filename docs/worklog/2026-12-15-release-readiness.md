<!--
SPDX-FileCopyrightText: 2026 piyopiyo.ex contributors
SPDX-License-Identifier: CC-BY-4.0
-->

# v2.2.5-dsi-media.0 公開前レビュー

- 日付: 2026-12-15（JST）
- 対象: Raspberry Pi 3 / Raspberry Pi 4
- 状態: タグ CI 成功、両 Release 公開済み。Pi 4 実機確認は未実施。

## 配布候補と動作確認

両機種の `v2.2.5-dsi-media.0` タグについて Buildroot 構築、portable artifact、legal-info、checksum 検査、タグ CI が成功し、GitHub に draft Release が作成された。対象 commit は Pi 3 が `995d7673151fce06103076d7a1315cc65b228927`、Pi 4 が `ac7f23b0a5e188143a2d3d93b4fef61a7a3ac215`。

Pi 3 では LovyanGFX Elixir `v0.2.0` の RGB565 修正を含む Quickstart を実機で確認し、利用者が DSI display 上の色、タッチ、アニメーションを正常と確認した。色修正は同ライブラリの PR #28 で merge 済みで、Nerves System 側の変更は不要だった。詳細は [下流 firmware の記録](2026-12-15-downstream-firmware.md) を参照。

Pi 4 は portable artifact を使う Nerves firmware のホスト構築と CI を確認した。利用者の希望により Pi 4 実機・display 確認は行っていない。表示、タッチ、メディア機能は未検証である。

## legal-info の確認結果

両機種の Buildroot legal-info に次の警告がある。

- Buildroot 本体のソースが保存されていない。
- `toolchain-external-custom` のライセンスファイルが定義されていない。
- target manifest で external toolchain のライセンスが `unknown`、license files が空欄。

Pi 3 の legal-info manifest は外部 toolchain archive として `nerves_toolchain_armv7_nerves_linux_gnueabihf-linux_x86_64-15.3.0-9917D70.tar.xz` を記録する。Nerves toolchains v15.3.0 の metadata は glibc 2.43 等の構成を示すが、Pi 3 の legal-info にある host `localedef` のソースは glibc 2.44 系であり、target toolchain のソースとは別である。Buildroot legal-info asset だけで target runtime libraries の対応ソース一式が列挙されているわけではない。

Buildroot の [legal-info の説明](https://buildroot.org/downloads/manual/manual.html#legal-info) は、生成物が公開に必要な正確な資料一式とは限らず、Buildroot 本体や一部 external toolchain のソースが含まれない場合があると説明している。この標準 warning は記録したが、それだけを release-specific な公開停止条件とはしない。

Buildroot 設定で `rpi-distro-firmware-nonfree` が有効である。固定 upstream commit の [`debian/copyright`](https://github.com/RPi-Distro/firmware-nonfree/blob/9794282eb9f4a2de1f23b41a738926740e975d83/debian/copyright) は Broadcom、Cypress、Synaptics の firmware file 群に製品別の binary redistribution terms を割り当てており、通知は legal-info に含まれる。確認時点では配布禁止に該当する具体的な事実は見つかっていない。

FFmpeg、GStreamer と追加 plugin の対象 asset について、個別の license audit は実施していない。変更が明示的な配布制限や mandatory notice に該当する場合は、その package の条件に従って別途対応する。

## 公開と手順の調整

利用者の指示により両 draft Release を公開した。公開直前に asset の一覧と 2 GiB 未満であることを確認し、GitHub API で両方の `draft=false` を再取得して確認した。official [Pi 3 v2.2.5 release](https://github.com/nerves-project/nerves_system_rpi3/releases/tag/v2.2.5) と [Pi 4 v2.2.5 release](https://github.com/nerves-project/nerves_system_rpi4/releases/tag/v2.2.5) は portable artifact と `checksum.exs` を配布している。official [package configuration](https://github.com/nerves-project/nerves_system_rpi3/blob/v2.2.5/mix.exs) は `source all legal-info` を実行し、CI で Buildroot source dependency を download site に保存する。

この比較を踏まえ、本 fork も official Nerves の標準 release practice に揃える。Buildroot legal-info の一般的な不足 warning や toolchain source の個別収集だけを理由に、上流より厳しい包括的な公開停止条件を追加しない。REUSE、CI、artifact checksum、標準 legal-info、下流検証と未確認事項の記録は維持する。具体的に適用される再配布禁止や必須通知が特定された場合は、その条件に対処する。Pi 4 の実機確認を省略したことは合意済みの制約として公開記録に残す。

## GitHub release の種別

2026-12-16 に、今後作成する custom release が GitHub 上で通常 release になるよう両機種のタグ CI を変更する。draft のまま手動確認する流れは維持し、`gh release create` から `--prerelease` を外す。既に公開済みの `v2.2.5-dsi-media.0` は変更しない。
