# readme: write the README

This holds the criteria and procedure for READMEs. The goal is not to fit READMEs to a uniform template but to **make each repo's README a single coherent claim of its own**. Coherent means that core message (what the repo is, in a phrase) → target (whom it is for) → outline (the H2 structure that conveys it best) connect in a straight line. Set no fixed required sections; decide only the minimum per type.

Run it before publish, when the content (architecture, technology choices, decisions) has settled. If there is an index of guarantees (`docs/guarantees.md`), link to it from the README.

The order of thinking is as follows. The minimum is viewpoints to meet and does not fix the H2 order or names.

```
Type judgment (Type A / B / C)
   └─ Minimum: viewpoints that must be met (no order)
        └─ Core message + target (decided per repo)
             └─ Outline (H2 order, naming, thickness)
```

## 1. Gather material and judge the type

A README is not creation but **aggregation of what already exists**. Read before writing.

- The repo's code and directory structure (the actual structure and data flow)
- `PLAN.md` / `JUDGE.md` (if present; integration sources, deleted later. §6)
- `context/structure.md` / `context/conventions.md` (design intent. Keep)
- `.github/workflows/` (CI/Deploy badges, deploy method)
- The existing README (if present, update by diff. Do not break good descriptions)

Judge the type.

```
Have people use it? ── yes → Type B (guaranteed-use type)
   └ no (have them read it)
      Is the evidence code or numbers? ── code → Type A (demonstration type)
                                      └ numbers → Type C (experimental type, Lab)
```

| | **Type A: demonstration type** | **Type C: experimental type (Lab)** | **Type B: guaranteed-use type** |
|---|---|---|---|
| Character | Sample/portfolio of "I tried it / practiced a migration" | Experimental repo whose body is a question and measured results | Tool/library that third parties are guaranteed to be able to install and use |
| Form of claim | "**Could build it**" | "**Found out**" | "**Can use it**" |
| Default reader | Someone who reads code and design decisions | Someone who reads results and method (replicators are secondary readers) | Someone who runs and integrates it |
| Reproducibility | Unnecessary (visible by looking) | **Lifeline** (fixed seeds and materials back the claim) | Part of the guarantee |
| Logic of structure | Problem → solution → grounds for decisions | Question → method → **results** → discussion → replication | Installation → usage → configuration → constraints |

If unsure between A and C, decide by the following. **If the repo's value remains after erasing all result numbers, it is A; if not, C.** If the conclusion was known before building, A; if unknown until measured, C.

## 2. Meet the minimum

An unordered checklist. If all are met, how to cut, order, and name H2s is free.

**Type A**
- A one-sentence core message directly under H1
- Steps to run it (works by copy-paste)
- The body of the demonstration is told as "problem → solution"
- Technology choices have a Why
- Scope is stated (what it specializes in / what it does not do)

**Type B**
- A one-sentence core message directly under H1
- Installation steps (Installation / Quick Start) and a minimal usage example (Usage)
- Reference information for using it, such as configuration and API
- Scope is stated (supported / unsupported range)

**Type C**
- A one-sentence core message (**the question**) directly under H1
- **Results are in the README body** (tables, numbers. Do not defer to links)
- There is a summary of the method (the full text may be moved to docs/)
- There are replication steps. Write the guarantee as 「同じ手順・シード・素材版で同じ数字が出ることは設計している。それ以外は保証しない」. If there is an index of guarantees (`docs/guarantees.md`), link to it
- Scope is stated (what is measured and what is not)

Type C needs neither a problem→solution narrative nor the Why of technology choices in the body (the reason for selecting measuring instruments is enough in docs/).

## 3. Decide the core message and target

The **core message** is the one sentence that forms the backbone of the whole README.

- The subject is 「このリポは」 (or an equivalent subject phrase)
- Include "**what it solves / demonstrates / asks**" + "**by what means**"
- Do not use boastful adjectives ("fast", "modern") or a plain enumeration of features
- **Make it match as is the 1–2 line overview directly under H1**

Example (Type A): 「レガシーな WinForms 業務アプリを `.NET 8 + React` へ段階的に移行し、AI 自然言語インターフェース追加までの解体・再構成プロセスを実践するサンプル」
Example (Type C): 「冒頭の定義文を消された Wikipedia 記事がどの記事名に対応するかを、係数固定の数式・再学習する GBDT・LLM 再判定の組み合わせで解き、コーパスを引き直しても当て続けられるかを実測するベンチマーク」

Choose one **target**. Do not change the minimum; decide by target what to make thick, what to put first, and how to name.

| Axis | Examples | What changes in structure |
|---|---|---|
| Skill level | Junior / middle / senior | Thoroughness of Quick Start, whether prerequisites can be omitted |
| Role or layer | Front / back / infra / specific domain | Whether to thicken Architecture or Tech Stack |
| Technology user | For people who use the technology, or who use the product | Whether to show usage examples and API, or design philosophy |

## 4. Build the outline and write

With the minimum met, choose H2s from the core message and target. **Do not fix the order, naming, or splitting of H2s.**

| Material | Content | Suited types |
|---|---|---|
| Overview | Purpose, background, demo URL | A / B / C |
| Architecture | Diagram (Mermaid), data flow. Diagram over prose | A / B |
| Before / After | Problems before migration and structure after | A |
| Results | Tables and graphs of measured results and how to read them | C |
| Method | Task definition, summary of measurement procedure | C |
| Tech Stack | Technology name + reason for choice (**Reason column required**) | A / B |
| Design Decisions | Grounds for choices integrated from JUDGE.md | A / B / C |
| Usage / API | Usage examples, endpoints, configuration | B |
| Reproduce | Replication steps (fixed seeds and material versions) | C |
| Scope | Focus and Out-of-Scope | A / B / C |
| Deploy | Only an overview of the deploy method | Public apps only |
| Comparison | Comparison with sibling repos or existing methods | A / C |
| Directory Structure | Tree form. Comments on main files | A / B |

Writing rules:

- **Language**: headings H1–H3 are in English; body text, H4 and below, and table contents are in Japanese
- **Style**: unify body text, bullets, and `docs/` in the 「である」 form (the style section of `jp-writing`). Separate the bold lead word of a bullet with a half-width `: ` after it
- **Directly under H1**: a CI badge (also a Deploy badge only for repos with auto-deploy) and a 1–2 line overview of the core message
- **Steps to run**: write the shortest working path first. Prefer the path with fewest prerequisites (no dependencies, one-liner), and split individual installation of language runtimes into Local Development. Prerequisites lists only what is actually needed. For Type C, replication steps come here. If large materials need fetching, write size and source, and provide a path that readers who only read results do not step on (attaching generated data to Releases, etc.)
- **Tech Stack**: write up to why it, in a `| Layer | Technology | Reason |` table
- **Diagrams**: embed Mermaid inline and do not bake to SVG. Whether to draw and how follow the `mermaid-diagram` Skill (always go through the "judgment not to draw" before writing the Architecture section). Put images in `src/` or `docs/`, reference them by relative path, and do not depend on external hosting
- **Deploy**: only an overview of the deploy method and the demo URL. Do not write the list of Secrets, initial setup, or server-side settings (the domain of `cicd.md` and operation documents)
- **Secrets**: do not put real domain values, Tunnel UUIDs, etc. in the README (the `<PLACEHOLDER>` policy of `secrets-agents/`)

## 5. Keep or drop by validity

Do not add required sections mechanically.

- For simple static sites or config repos, Architecture, Scope, etc. can be excessive. If unnecessary, omit them and add a phrase saying they were omitted
- Do not write the same "why" in several places. Make Design Decisions the aggregation point for cross-cutting decisions and do not duplicate the inline explanation of each feature
- Read through to confirm **it is coherent**. Do core message → overview under H1 → each H2 support the same claim? An H2 that strays is off from either the core message or the target

## 6. Integrate JUDGE.md / PLAN.md and delete them

Both are the user's work products; after integrating them into the README at publishing, **delete the original files** (integration = move + delete. History is in git). The `mvp-docs` Skill is the creating side.

- `JUDGE.md` … key points into Design Decisions and the Reason column of Tech Stack. The full text into `docs/design-decisions.md` (if little, integrate directly into the README). **Do not invent judgment criteria**
- `PLAN.md` … sort into three before deleting. Do not discard in one lump
  - **Progress** (checkboxes, completion notes) … delete without moving
  - **Scope** … to the README's Scope. For Type C, description of the method to `docs/method.md`
  - **Concept definitions** (entities and their boundaries, names of processing stages, divisions of information sources) … move to `context/domain.md` and do not put in the README. They continue to be referenced as the skeleton of implementation each time features are added after publishing, so do not discard them on the grounds that "already implemented, so unnecessary"

Procedure for deletion:

1. grep references in the repo (`grep -rn "JUDGE\|PLAN" --include="*.md"`; CLAUDE.md, context/, and issues/ may point to them)
2. Rewrite references to README / docs/ / context/
3. Confirm concept definitions have moved to `context/domain.md`, then delete

## 7. Judge separation into docs/

Separation is a refuge for keeping the README to one claim, not a goal. **After finishing writing, move out only swollen sections.**

- Separate: the section's full text is read in a setting other than the README, such as deep dives, reference, or operation / the key points suffice in the README and the full text is an amount that would be skipped
- Do not separate: even in full it is a few to a dozen or so lines / the README summary and the original become nearly the same text

Typical candidates (make only the applicable ones; do not set up empty files):

| File | Contents | Target |
|---|---|---|
| `docs/design-decisions.md` | Full text of decisions (what was discarded, what would make you revisit) | Repos with JUDGE.md |
| `docs/guarantees.md` | Index of guarantees, generated from the comments next to the tests. Link from the README's Scope section (set up by `guarantee-audit`) | Shared repos with tests |
| `docs/method.md` / `docs/reproduce.md` | Full text of method and replication | Type C |
| `docs/usage.md` | API tables, environment variables, CLI details | Type B / apps |
| `docs/release.md` | Release and publish steps | Registry-published repos |
| `docs/deploy.md` | Self-hosting steps for users (do not include your own operation steps) | Clone-reference apps |

- After separating, leave key points and a link to `docs/` on the README side
- Make English versions of documents split into `docs/` only for those in the range of the i18n stage (top README and important documents)
- **Do not separate Type C results.** What goes to docs/ is only the full method, raw data, and additional graphs

## 8. Report

Leave changes in the working tree and report a summary of added/removed sections, the docs/ separation judgment, and deleted files.

Scaffolding such as `.claude/`, LICENSE, and .gitignore is the domain of the scaffold stage (`scaffold.md`); do not touch it at this stage.

<sub>*Acknowledgement — the "core message → target → outline" framing draws on yoshiko-pg's talk at ZennFes 2026: <https://yoshiko-pg.github.io/talks/zennfes-2026/>. With thanks and respect.*</sub>
