# skills

この repository は稼働中の dotfiles から公開する分だけを抜き出したものである。写像ではないので、稼働側にあって公開側に無いことは欠陥ではない。公開の基準は [CLAUDE.md](../../CLAUDE.md#publishing-criteria) にある。

## 一覧

基準と手順は、それを使う skill が持つ。独立したガイドの MD は置かず、skill に寄せきれないもの（フックの書き方の `../hooks/README.md`）だけを MD として残す。

| 領域 | skill | 内容 |
|---|---|---|
| 規則の置き場 | [skill-dev](skill-dev/SKILL.md) | 置き場の基準・自動発火の絞り方・探索の分け方・subagent を足す段階 |
| | [consolidate-rules](consolidate-rules/SKILL.md) | 規則同士の矛盾・陳腐化の棚卸し |
| 端末の前提 | [nix-tool-install](nix-tool-install/SKILL.md) | Nix 経由での道具の導入 |
| | [sops-secrets](sops-secrets/SKILL.md) | 機密の暗号化と端末の鍵の登録 |

作業の流れ（起票・実装・確認・PR）、文書の規範、PLAN.md / JUDGE.md、保証駆動開発（`phase-guarantee`）の skill と subagent は [sdlc-kit](https://github.com/yktsnet/sdlc-kit) が持つ。外部記事からのリンクを切らさないため、[guarantee-audit](guarantee-audit/SKILL.md) のみ案内ページとして残している。
