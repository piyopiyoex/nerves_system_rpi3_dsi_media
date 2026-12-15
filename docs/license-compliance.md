# 配布前のライセンス・対応ソース確認

公式 Nerves の固定版を土台にし、同じ Nerves / Buildroot の構築・配布方法と標準 legal-info を利用する。独自の監査・ダウンロードツールや、上流より厳しい一律の公開条件は設けない。方針は [ADR 0003](adr/0003-keep-release-tooling-simple.md) を参照する。

## 確認手順

保守ブランチで対象 VERSION を確認して実行する。

```sh
just release-status
just release-review
```

既存 asset の保存先があれば `just release-review /path/to/downloads` を使用する。GitHub の SHA-256 と CI の checksum を検証し、既存 archive を上書きせず、review.txt に Buildroot の README、manifest.csv、host-manifest.csv とメディア関連設定をまとめる。実設定の全体は次のように確認できる。

```sh
tar -xOzf buildroot-legal-info.tar.gz ./buildroot.config
tar -tzf buildroot-legal-info.tar.gz
```

上記 tar コマンドは取得済み asset の保存先で実行する。legal-info は Buildroot の標準的な記録・確認資料であり、全ソースを同梱したり、ライセンス適合を自動判定したりするものではない。警告があることだけを公開停止の理由にしない。

## 公開前チェック

- [ ] タグ、CI、portable archive と checksum が一致する。
- [ ] official Nerves と同じ CI、REUSE、artifact checksum、標準 Buildroot `legal-info` の結果を確認する。タグ、生成物、checksum が一致することを検証する。
- [ ] legal-info の manifest と警告を確認し、上流の固定版・package 定義と比べる。警告は記録し、変更内容に関係するものを調べる。Buildroot や external toolchain のソースを一律に追加 asset として要求しない。
- [ ] fork 固有の package・設定変更について、明示された再配布制限や必須 notice / source 条件がないかを重点確認する。疑義がある場合は上流と同じ配布形態を確認し、具体的な制限が見つかった場合に対象を修正するか配布を止める。
- [ ] 媒体 package を変更した場合は、FFmpeg/GStreamer と依存 package の legal-info、実効設定、notice を確認する。新たな制限や追加義務がなければ上流と同じ release 資産構成を維持する。
- [ ] 実機・下流確認の実施範囲と未確認項目を記録する。利用できない hardware の確認は、未実施と明記したうえで release 判断を行う。
- [ ] 公開後、[構築とリリース](system-release.md) に従い tag と asset の取得を確認する。

この手順は上流 Nerves の公開方法に追加の包括的な法律審査を課さない。具体的に適用される再配布禁止や必須条件が確認された場合は、その条件を満たすまで対象物を公開しない。legal-info の警告だけから違反や適合を推定しない。

## 初回 release の既存資料

以前の補助ツールで取得した source-preparation、buildroot-source-preparation、license-review.txt は調査資料として保持する。再収集・削除は不要。これらの資料は上流の標準 release を超える必須条件ではない。toolchain の独自収集は行わない。過去の調査経緯は [作業記録](worklog/2026-12-13-release-review.md) を参照する。

## 参考

- [Buildroot manual: legal-info](https://buildroot.org/downloads/manual/manual.html#legal-info)
- [Nerves System BR](https://github.com/nerves-project/nerves_system_br)
- [Nerves toolchains](https://github.com/nerves-project/toolchains)
- [Nerves の CI と source mirror](https://github.com/gridpoint-com/actions-nerves-system)
- [official nerves_system_rpi3 v2.2.5 release](https://github.com/nerves-project/nerves_system_rpi3/releases/tag/v2.2.5)
- [official nerves_system_rpi3 v2.2.5 package/build configuration](https://github.com/nerves-project/nerves_system_rpi3/blob/v2.2.5/mix.exs)
- [FFmpeg legal](https://ffmpeg.org/legal.html)
