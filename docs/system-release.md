# システムの構築とリリース

## 方針

Nerves 公式システムと同じ `artifact_sites: [{:github_releases, "..."}]`、Nerves 2 の `mix nerves.artifact.build`、`VERSION` と同じ名前のタグ、GitHub Releases を利用する。Mix package 名 `nerves_system_rpi3` は変更しない。独自の版は上流の版に `-dsi-media.N` を付ける。GitHub Releases はビルド済みシステムの配布にのみ使用し、Hex には公開しない。

| VERSION | Git タグ | 意味 |
| --- | --- | --- |
| `2.1.0-dsi-media.0` | `v2.1.0-dsi-media.0` | 上流 v2.1.0 ベースの初回版 |
| `2.1.0-dsi-media.1` | `v2.1.0-dsi-media.1` | 同じ上流版での独自改訂 |
| `2.1.1-dsi-media.0` | `v2.1.1-dsi-media.0` | 上流 v2.1.1 ベースの初回版 |
| `2.2.5-dsi-media.0` | `v2.2.5-dsi-media.0` | 上流 v2.2.5 ベースの初回版 |

Nerves の標準 resolver は `v<VERSION>` を検索する。公開済みの版、タグ、artifact を上書きしない。

v2.2.5 の更新では OTP 29.1.3、Elixir 1.20.5-otp-29、nerves_bootstrap 1.17.4 を使用する。AWS / Blacksmith には依存せず Ubuntu 24.04 の GitHub runner を使う。Nerves 2 の `mix nerves.artifact.build` は Docker container 内で Buildroot を構築する。`~/.nerves/dl` のダウンロードと `NERVES_CCACHE_DIR` の ccache（1 GiB）を再利用し、独自の完成済み portable archive と Buildroot 出力はキャッシュしない。方針と検証方法は [ADR 0001](adr/0001-keep-full-system-builds-in-ci.md) を参照する。

## ローカル構築

Linux の [Nerves 開発環境](https://nerves.hexdocs.pm/getting-started.html) 、利用可能な Docker または Podman、上記の BEAM 版、Hex、Rebar、just（CI は 1.59.0）、REUSE（CI は 6.2.0）を準備する。just は system 単体の Mix 実行時にアプリの MIX_TARGET を引き継がない。just は OS パッケージや BEAM のインストーラーではない。

```sh
just info
just setup
just check
just build
just lint
just artifact
just legal-info
```

| コマンド | 用途 |
| --- | --- |
| `just` | コマンド一覧 |
| `just info` | システム名・版、ツール、空き容量 |
| `just setup` | bootstrap と固定依存の取得 |
| `just format` | Elixir コードの整形 |
| `just check` | 整形、Hex ソースパッケージ、REUSE、Git 差分 |
| `just build` | Nerves 2 container 内でシステムを構築 |
| `just lint` | defconfig の検査 |
| `just artifact [out]` | portable archive と SHA256SUMS（既定 deploy/system） |
| `just legal-info [out]` | 対応ソースのレビュー資料（既定 deploy/legal-info） |
| `just shell` | Buildroot 開発シェル |
| `just clean` | 対象システムのビルド成果物の削除（次回は再構築） |
| `just check-release` | リリース補助の構文・動作検査（一時 Git repository を使用） |
| `just release-notes` | VERSION に対応するリリースノートの表示 |
| `just release-check` | リリース前の検査（Git、認証、タグ・Release の重複確認） |
| `just release-github` | 確認後にタグを push し draft Release 作成 CI を開始 |
| `just release-status` | 対象タグの CI、Release 状態、asset の確認 |
| `just release-download [out]` | Release asset の取得と checksum 検証 |
| `just release-verify [out]` | 取得済み asset の checksum 検証 |
| `just release-review [out]` | asset の取得・検証と legal-info レポートの作成 |

`just check` は Buildroot の構築を行わない。artifact と legal-info の出力先は空のディレクトリを指定する。Nerves 2 の archive は `~/.nerves/dl/nerves_system_rpi3-VERSION/` に生成され、`just artifact` はその archive を指定先へコピーして SHA256SUMS を作る。`external.mk` で標準の `make system` に `legal-info` を依存させ、同じ container build 内で対応ソースの確認資料を生成する。`just legal-info` は Linux の `_build` 内の artifact build workspace からその資料を収集する。CI も同じレシピを使用し、公開処理のみ workflow 側に置く。

just を使用しない場合の標準コマンド:

```sh
unset MIX_TARGET
mix archive.install hex nerves_bootstrap 1.17.4 --force
mix deps.get --check-locked
mix nerves.artifact.build
mix nerves.system.lint nerves_defconfig
```

構築した archive の名前は `nerves_system_rpi3-portable-VERSION-CHECKSUM.tar.gz`。Nerves が決める名前を変更しない。末尾の fingerprint はソースを識別するもので、archive 自体の SHA-256 とは異なる。

この fork は Hex に公開せず、タグ CI で生成した archive と同じ実行で作成した SHA256SUMS を配布する。Nerves 2 の `artifact_checksum: true` は source package 内の `checksum.exs` を必要とするため、現行のタグ CI 方式では有効にしない。独立したビルドの archive がバイト単位で一致することは前提にしない。詳細は [ADR 0004](adr/0004-keep-release-checksums-with-artifacts.md) を参照する。

Linux の build workspace は `_build`、大きなレビュー資料は `deploy/` など永続ストレージに置く。`/tmp` が tmpfs の場合は大きな archive を保存しない。

## CI と公開

1. VERSION の上流 major.minor に対応する保守ブランチ（例: `v2.2`）への PR で CI の source package、Buildroot、lint、portable artifact、legal-info の結果を確認する。
2. 保守ブランチへの push CI が成功した commit に、`VERSION` と `CHANGELOG.md` の版に対応する `v2.2.5-dsi-media.0` のようなタグを作成する。
3. タグ push の CI は REUSE、タグの保守ブランチへの到達可能性、同じ実行で生成した portable archive と SHA256SUMS、Buildroot legal-info と legal-info.SHA256SUMS を検証して GitHub の通常 release として draft を作成する。GitHub の prerelease flag は設定しない。自動公開しない。タグはマージ済みの対象 commit に付与する。
4. draft の legal-info と manifest を確認し、fork 固有の変更に関係する警告・license notice を記録する。legal-info の不足警告だけで追加 source asset を要求せず、official Nerves release と同じ標準資産・配布手順を使う。具体的に適用される配布制限や必須条件が確認された場合は該当箇所を解決する。各 asset は 2 GiB 未満であること。
5. portable archive をアプリの新規 cache から取得して firmware を構築する。利用可能な hardware で起動と対象機能を確認し、未実施の実機項目は release note または worklog に明記する。draft archive を試す場合はローカル展開して `NERVES_SYSTEM` を設定するか、Nerves artifact cache に正しい名前で配置する。
6. CI、checksum、下流検証、未確認項目を記録し、maintainer が draft を手動公開する。公開後、新規環境で自動取得を確認する。

タグ作成には GitHub CLI（`gh auth login` 済み）を準備し、マージ済みの保守ブランチ（VERSION から自動判定。例: `v2.2`）で、ブランチ push の CI 成功後に次を実行する。

```sh
git switch v2.2
git pull --ff-only
just release-notes
just release-check
just release-github
```

VERSION と CHANGELOG、対象 origin、clean な作業ツリー、リモートのブランチ先端、既存のタグ・Release、対象 commit の保守ブランチ push CI の成功を検査する。タグの push には確認が必要で、既存のリモートタグは上書きしない。タグ作成後に push が失敗した場合は、同じ commit を指す注釈付きローカルタグで再試行できる。push 済みの場合は Actions の実行を確認し、必要なら失敗した run を再実行する。途中まで作成された draft が存在する場合は asset と checksum を確認して手動で復旧する（公開済みの asset を上書きしない）。GitHub Release の公開は CI とレビュー後に手動で行う。Hex への公開は不要。

## draft Release のレビュー

標準 legal-info の確認は [配布前チェック](license-compliance.md) に従う。独自のライセンス判定・ソース収集ツールや、上流より厳しい包括的な公開ゲートは設けない（[ADR 0003](adr/0003-keep-release-tooling-simple.md)）。

タグ CI の成功後に次を実行する。GitHub CLI の認証が必要で、タグや Release の変更は行わない。

```sh
just release-status
just release-review
```

既定の保存先は Git 管理外の `deploy/release-review/v<VERSION>/`。既に取得済みの asset があれば `just release-review /path/to/downloads` のように指定できる。既存ファイルは上書きせず、GitHub の asset digest と CI が生成した checksum manifest を確認する。不一致の場合は停止するため、原因を確認してから該当ファイルを手動で削除・再取得する。

`review.txt` に Buildroot の README、manifest.csv、host-manifest.csv とメディア関連設定をまとめる。必要に応じて fork 固有の package、ライセンス表示、設定差分を確認する。このレポートは確認用であり、ライセンス適合を自動判定したり、上流 release にない追加 asset を要求したりしない。CI と配布物の整合性を確認後、maintainer が GitHub の draft Release を手動公開する。

## アプリから利用

既存の system 依存の名前は変更しない。公開後は次のように tag を指定し、アプリ側の mix.lock で固定する。

```elixir
{:nerves_system_rpi3,
 github: "piyopiyoex/nerves_system_rpi3_dsi_media",
 tag: "v2.2.5-dsi-media.0",
 runtime: false,
 targets: :rpi3}
```

`MIX_TARGET=rpi3 mix deps.get` と `MIX_TARGET=rpi3 mix firmware` で対応する system を解決する。artifact が存在しない場合の挙動は Nerves の版・設定によって異なるため、利用側の CI で自動取得と firmware 構築を確認する。

## 参考

- [上流 nerves_system_rpi3 v2.2.5](https://github.com/nerves-project/nerves_system_rpi3/tree/v2.2.5)
- [Nerves のカスタムシステム](https://nerves.hexdocs.pm/customizing-systems.html)
- [Buildroot manual: legal-info](https://buildroot.org/downloads/manual/manual.html#legal-info)
