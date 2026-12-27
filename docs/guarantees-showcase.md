# 保証の一覧

保証駆動開発（GDD）では、何が壊れてはいけないか（保証）を人が先に承認し、それを固定するテストと実装はエージェントが書く。承認した保証は、それを守るテストの直前にコメントとして書き、各リポの一覧 `docs/guarantees.md` はコメントから書き出す。手で書いた台帳 `docs/guarantees/` のままのリポも、同じ表に数える。考え方は [Zenn: 保証駆動開発](https://zenn.dev/yktsnet/articles/202608-guarantee-driven-development) と [guarantee-audit](../.claude/skills/guarantee-audit/SKILL.md) にある。この一覧は `.github/scripts/guarantees-showcase.sh` が週1回書き出すもので、手で直さない。

最終更新: 2026-12-21

| リポ | 保証 | ファイル |
|---|---:|---:|
| [drip-sim-public](https://github.com/yktsnet/drip-sim-public/tree/main/docs/guarantees) | 310 | 20 |
| [folio-agent](https://github.com/yktsnet/folio-agent/tree/main/docs/guarantees) | 167 | 18 |
| [mgmt-kit](https://github.com/yktsnet/mgmt-kit/tree/main/docs/guarantees) | 163 | 10 |
| [codeview](https://github.com/yktsnet/codeview/tree/main/docs/guarantees) | 160 | 8 |
| [ccreel](https://github.com/yktsnet/ccreel/tree/main/docs/guarantees) | 155 | 6 |
| [nfc-attendance-kit](https://github.com/yktsnet/nfc-attendance-kit/tree/main/docs/guarantees) | 75 | 3 |
| [excel-kanri](https://github.com/yktsnet/excel-kanri/tree/main/docs/guarantees) | 73 | 6 |
| [etax-prep](https://github.com/yktsnet/etax-prep/tree/main/docs/guarantees) | 69 | 4 |
| [training-scheduler](https://github.com/yktsnet/training-scheduler/tree/main/docs/guarantees) | 59 | 7 |
| [tg-dev-digest](https://github.com/yktsnet/tg-dev-digest/tree/main/docs/guarantees) | 37 | 5 |
| [cat-feed-tracker](https://github.com/yktsnet/cat-feed-tracker/tree/main/docs/guarantees) | 26 | 5 |
| [portfolio-astro](https://github.com/yktsnet/portfolio-astro/tree/main/docs/guarantees) | 18 | 2 |
| **合計（12 リポ）** | **1312** | **94** |
