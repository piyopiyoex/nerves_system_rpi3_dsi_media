# ADR 0003: 上流準拠の簡潔なリリース手順を維持する

- 日付: 2026-12-13
- 状態: 採用

## 背景

本 fork は公式 Nerves System に DSI・メディア機能を追加する。独自の Linux ディストリビューションや toolchain の開発は目的としない。

公式 Nerves v2.1.0 は Buildroot の source / all / legal-info、Nerves artifact、GitHub draft Release、REUSE を利用する。また [共有 CI action](https://github.com/gridpoint-com/actions-nerves-system/tree/3ce94fe3dd5a63cd99f44b8516d2afef77030171) で source package を download site に保存する。本 fork は AWS 等に依存せず legal-info を GitHub の draft に収集している。

独自の license scanner、Buildroot source collector、toolchain version auditor は調査に役立ったが、上流の内部仕様の追従と保守コストを増やす。

## 決定

- 公式 Nerves の設定・依存・構築・配布方法を可能な限り利用する。
- フルビルド、REUSE、cache、artifact checksum（[ADR 0004](0004-keep-release-checksums-with-artifacts.md)）、draft Release、標準 legal-info、上流追従を維持する。
- 公開チェックは対象の official Nerves release と同じ範囲を基本とし、上流で要求されていない包括的な法務審査や一律の追加 source asset を独自に必須化しない。
- release-review は asset の取得・整合性検証と標準資料の表示に限定する。独自の license 判定・source collector は維持しない。
- 標準 legal-info と REUSE を確認し、fork 固有の package 変更に関係する明示的な再配布制限や必須 notice がある場合に対処する。legal-info の一般的な不足警告だけでは公開を止めない。
- 上流準拠や公開済み upstream artifact は適合性を保証するものではないが、具体的な反証がなければ official Nerves の標準 release 手順に従う。
- 新規の補助ツールは標準機能では解決できない具体的な必要性と保守コストを確認して導入する。

## 結果

手順の入口を release-review に統一する。既存の調査資料と Git 履歴を保持し、公開前チェックは [license-compliance.md](../license-compliance.md) にまとめる。release-review は official Nerves release practice に沿った確認を支援し、独自の公開停止条件を増やさない。
