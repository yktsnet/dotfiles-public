# 保証の一覧

保証駆動開発（GDD）では、何が壊れてはいけないか（保証）を人が先に承認し、それを固定するテストと実装はエージェントが書く。承認した保証は、それを守るテストの直前にコメントとして書き、各リポの一覧 `docs/guarantees.md` はコメントから書き出す。手で書いた台帳 `docs/guarantees/` のままのリポも、同じ表に数える。考え方は [Zenn: 保証駆動開発](https://zenn.dev/yktsnet/articles/202608-guarantee-driven-development) と [guarantee-audit](../.claude/skills/guarantee-audit/SKILL.md) にある。この一覧は `.github/scripts/guarantees-showcase.sh` が週1回書き出すもので、手で直さない。

最終更新: 2026-12-28

| リポ | 保証 | ファイル |
|---|---:|---:|
| [drip-sim-public](https://github.com/yktsnet/drip-sim-public/blob/main/docs/guarantees.md) | 310 | 20 |
| [folio-agent](https://github.com/yktsnet/folio-agent/blob/main/docs/guarantees.md) | 168 | 18 |
| [mgmt-kit](https://github.com/yktsnet/mgmt-kit/blob/main/docs/guarantees.md) | 164 | 13 |
| [ccreel](https://github.com/yktsnet/ccreel/blob/main/docs/guarantees.md) | 162 | 10 |
| [codeview](https://github.com/yktsnet/codeview/blob/main/docs/guarantees.md) | 160 | 5 |
| [nfc-attendance-kit](https://github.com/yktsnet/nfc-attendance-kit/blob/main/docs/guarantees.md) | 75 | 3 |
| [excel-kanri](https://github.com/yktsnet/excel-kanri/blob/main/docs/guarantees.md) | 73 | 7 |
| [etax-prep](https://github.com/yktsnet/etax-prep/blob/main/docs/guarantees.md) | 69 | 4 |
| [training-scheduler](https://github.com/yktsnet/training-scheduler/blob/main/docs/guarantees.md) | 59 | 6 |
| [order-system-migration](https://github.com/yktsnet/order-system-migration/blob/main/docs/guarantees.md) | 49 | 5 |
| [tg-dev-digest](https://github.com/yktsnet/tg-dev-digest/blob/main/docs/guarantees.md) | 37 | 2 |
| [cat-feed-tracker](https://github.com/yktsnet/cat-feed-tracker/blob/main/docs/guarantees.md) | 26 | 1 |
| [order-system-rag](https://github.com/yktsnet/order-system-rag/blob/main/docs/guarantees.md) | 19 | 2 |
| [portfolio-astro](https://github.com/yktsnet/portfolio-astro/blob/main/docs/guarantees.md) | 18 | 2 |
| [wiki-guessur](https://github.com/yktsnet/wiki-guessur/blob/main/docs/guarantees.md) | 12 | 4 |
| **合計（15 リポ）** | **1401** | **102** |
