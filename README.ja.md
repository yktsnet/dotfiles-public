[🇬🇧 English](README.md) | [🇯🇵 日本語](README.ja.md)

# AI-Agent Development Environment as Code

[![CI](https://github.com/yktsnet/dotfiles-public/actions/workflows/ci.yml/badge.svg)](https://github.com/yktsnet/dotfiles-public/actions/workflows/ci.yml)

この repository は、AI エージェントに守らせたい規則を、文章で頼む代わりにフックと設定に置き、どの repository・どの端末でも同じように適用する個人の開発環境である。

---

## Why

CLAUDE.md や skill に規則を書いても、守られるとは限らない。長い指示は読み落とされ、skill は読む場面だと判断されなければ開かれない。repository に置いた規則は隣の repository では適用されず、端末に置いた設定は別の端末には無い。

そこでこの環境では、規則の強制と適用範囲を次のように定めている。

- **強制**: 違反を機械で判定できる規則は、実行の直前にフックが止める
- **適用範囲**: 規則の正本を1か所に置き、rebuild で全端末に配る。どの repository で作業を始めても同じ規則が適用される

---

## See it work

エージェントが、仮想環境の中の `pip` をパスで直接呼んだとする。

```bash
/tmp/venv/bin/pip install requests
```

[block-non-nix-install.sh](.claude/hooks/block-non-nix-install.sh) が実行の前に止め、次の文を返す。

```text
Every device in this fleet is managed by Nix. Direct installs with pip / brew / npm -g / cargo / gem
are not allowed, not even inside a venv. Read the nix-tool-install skill and use nix run / nix shell /
home.nix / the repo's shell.nix as appropriate. For a temporary Python dependency, use for example:
nix-shell -p "python3.withPackages (ps: [ ps.pyyaml ps.fastapi ])" --run '...'
```

**拒否文には、理由と正しいやり方を書く。** エージェントは拒否されると別の手段を試し、何を試すかは拒否文で決まる。

止めるのは文字列ではなく行為である。`git commit -m "document pip install"` のように、引用符の中に書いただけのコマンドは通る。前方一致の deny では、パス付きの実行を見逃す。

---

## How rules travel

```mermaid
flowchart TD
    Src[/"📜 規則の正本<br/>.claude/ と common.md"/] ==>|rebuild| A["💻 端末A の ~/.claude"]
    Src ==>|rebuild| B["🖥️ 端末B の ~/.claude"]
    A --> S(["🤖 どの repository の<br/>セッションにも適用"])
    B --> S
    S -.->|別の repository へ書く| R{{"🔁 中継フック"}}
    R -.->|宛先の規則も適用| T[/"📁 宛先の .claude/"/]
```

正本は [.claude/](.claude/) と [common.md](home-manager/config/claude/common.md) で、[claude.nix](home-manager/modules/claude.nix) が rebuild のたびに `~/.claude` へコピーする。配った先を直しても次の rebuild で消えるので、直接の編集はフックが止め、正本のパスを返す。

Claude Code が repository の設定を読むのは、起動した repository からだけである。`cd` や `git -C` で別の repository へ書くと、宛先が自分で持つ規則は適用されない。[relay-target-repo-hooks.sh](.claude/hooks/relay-target-repo-hooks.sh) がコマンドから宛先を読み取り、そこのフックと deny も適用する。

---

## What is enforced

| 規則 | 仕組み | 停止時の返答 |
|---|---|---|
| 道具は Nix で入れる | [block-non-nix-install.sh](.claude/hooks/block-non-nix-install.sh) | 用途ごとの入れ方 |
| 配った先の `~/.claude` を直接直さない | [block-live-claude-config-edit.sh](.claude/hooks/block-live-claude-config-edit.sh) | 直すべき正本のパス |
| 元の checkout で branch を切り替えない | [no-branch-in-checkout.sh](.claude/hooks/no-branch-in-checkout.sh) | worktree の作り方 |
| 別の repository では、そこの規則にも従う | [relay-target-repo-hooks.sh](.claude/hooks/relay-target-repo-hooks.sh) | 止めた repository と規則 |
| 人に見せる画面は、コメントできる形で開く | [route-browser-to-crit.sh](.claude/hooks/route-browser-to-crit.sh) | 使うコマンド |
| skill は決めた場所と形で作る | [block-new-skill-md.sh](.claude/hooks/block-new-skill-md.sh) | 置き場か、足りない項目 |
| 編集した直後に構文と規約を確かめる | [static-check.sh](.claude/hooks/static-check.sh) | 検査のエラー |
| rebuild・`flake.lock` の編集・機密の読み書きをしない | [settings.json](.claude/settings.json) の deny | （止めるだけ） |

止めるべきものが通らず、読むだけのコマンドは止まらないことを、[tests/](.claude/hooks/tests/) が CI で確かめる。

---

## Where a rule goes

規則を足すときは、上から順に当てはまるところへ置く。

| 規則の性質 | 置き場 |
|---|---|
| コマンドや編集を見れば、違反だと判定できる | deny かフック |
| 答えが1つに決まる手順 | スクリプト |
| ある作業のときだけ要る手順と基準 | skill |
| どの作業でも要る短い規則 | [common.md](home-manager/config/claude/common.md) |

フックが正しいやり方まで返すなら、同じ規則を文章に残さない。いつも読ませる文章を短く保つと、残した規則が読み落とされにくくなる。詳しい基準は [skill-dev](.claude/skills/skill-dev/SKILL.md)、古くなった規則の見直し方は [consolidate-rules](.claude/skills/consolidate-rules/SKILL.md) にある。

---

## Foundation

| 方針 | 仕組み |
|---|---|
| 全端末で同じ道具が使える | macOS と Linux を1つの Nix Flake で管理する。OS の差を扱う場所は `pkgs.stdenv.isDarwin` と [os.sh](home-manager/modules/zsh/functions/os.sh) に限る |
| 機密を平文で配らない | sops（age）の暗号文を git で配り、各端末が自分の鍵で復号する |
| Issue・PR・commit に接続情報を書かない | 実値と `<PLACEHOLDER>` の対応表を `secrets-agents/` に復号する。エージェントには読ませない |

---

## Related

| リンク先 | 内容 |
|---|---|
| [sdlc-kit](https://github.com/yktsnet/sdlc-kit) | この環境で使ってきた進め方のうち、チームの repository へ持ち込める分。起票から merge までの手順、確認者、保証駆動開発のフェーズ |
| [mgmt-kit](https://github.com/yktsnet/mgmt-kit) | その進め方で揃った成果物と記録を、採用・育成・評価に使う部分 |
| [Zenn: フックで繰り返し指示を消す](https://zenn.dev/yktsnet/articles/202608-claude-code-hooks) | フックを作った経緯と、判定の書き方 |
| [Zenn: 保証駆動開発](https://zenn.dev/yktsnet/articles/202608-guarantee-driven-development) | 壊れてはいけないことを人が先に承認する考え方。既存のテストに保証を付ける手順は [guarantee-audit](.claude/skills/guarantee-audit/SKILL.md)、各 repository の規模は [保証の一覧](docs/guarantees-showcase.md) にある |

---

## Scope

稼働中の dotfiles から、エージェントに規則を守らせる層だけを抜き出した実例である。サーバー・エディタ・デスクトップの設定は含めていない。

端末の構成は実機のハードウェアと鍵を前提にしていて、`secrets/` の暗号文も含めていないので、clone して各自の端末へ適用することは想定しておらず、動かす手順も載せていない。CI の `nix flake check` は、公開している構成が評価できることを確かめている。
