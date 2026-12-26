---
name: module-dev
description: Design standard for OSS module-style repos (モジュール型リポ; portfolio and practical use). Use when starting a new module repo, adding a module to an existing repo, or deciding the distribution form (registry / clone) or demo method.
disable-model-invocation: true
---

# module-dev

Design norms for OSS module-style repos (portfolio and practical use). Apply them to choosing a new repo's type, adding modules, and judging distribution form and demo method.

---

## 1. Decide the repo's type

Separate what it really is into "generic part + specific part" and define it in one sentence. Do not put the real assets of the specific part (real clients' templates, real data, production parameters) in the repo.

Determine the type by the following steps.

```
Is the generic part pulled into the user's build or runtime environment? ── yes → embedded type
   └ no (the user reads it and transfers it into their own context)
      Is what you present a reusable machine, or a method for questions and verification? ── machine → toolkit type
                                                                                        └ method → research type
```

The first question is decided by the objective fact of whether it is imported / required, so it normally does not split. What tends to split is the second, the boundary between toolkit and research types.

**Litmus test for toolkit / research types** (if unsure, decide with this): even if all parameters and data are pushed out to external injection and settings, does the value of "a working machine" remain in the repo alone? If it remains, it is a toolkit type where the machine is the star. If it does not, meaning that what is injected from outside is the answer itself and the machine is only a means to produce it, it is a research type where the method is the star.

There are three types.

| Type | Generic part / specific part | Distribution |
|---|---|---|
| **Embedded type** | A package pulled into the user's build or runtime environment / your own real project as the proving field | Published to a registry (JS → npm, Python → PyPI). This is mandatory since it is embedded |
| **Toolkit type** | A machine with no domain vocabulary (`packages/`) / domain application examples (`examples/<domain>/`, fictional data only) | Clone reference |
| **Research type** | The framework and method of verification (questions and techniques) / the answers (parameters, mapping tables, results) are injected externally via Env / settings, outside the repo | Clone reference |

- **Clone reference is the default.** Publishing to a registry carries the continuing cost of versioning, backward compatibility, and English docs, so pay it only for the embedded type or when users appear.
- Language follows the domain's ecosystem. Do not decide by "npm is standard" or "pip is standard".

#### Relation to README Type A/B/C

The Type A/B/C of `repo-ship/reference/readme.md` §1 (a classification deciding how to write the README) and the embedded, toolkit, and research types of this section (a classification deciding design and distribution form) are not judged separately; once one is decided the other is mostly decided (not a mechanical one-to-one correspondence). Being pulled into the user's build is the very definition of the embedded type, so it is almost necessarily Type B (guaranteed-use type). For the research type, "the question and verification results" themselves are the claim, which overlaps exactly with the "measuring showed this" claim of Type C (experimental type, Lab). Where there is range is the toolkit type: if having people actually use the machine is central to the claim, Type B; if it is a portfolio that assumes no real users and whose claim is "I could build this machine", Type A. The embedded, toolkit, and research types are decided by `module-dev` at the design stage before writing code and govern structure and distribution form. Type A/B/C is judged by the scaffold stage of `repo-ship` using §1 and §3 of `reference/readme.md` after working code exists (it cannot be judged with no code). If the two disagree, give priority to this section's type, which was decided first and is already reflected in the structure, and correct Type A/B/C to match.

## 2. Structure

```
repo/
├── packages/ (or src/)   # Generic part. No domain vocabulary
│   └── <module>/
│       ├── cli.*         # CLI entry per module (serves as both demo and verification)
│       └── demo.tape     # VHS script (bundled to keep the demo reproducible)
├── tests/                # Mirrors the layout of src
└── examples/<domain>/    # Application examples (fictional, neutral data only)
```

- External dependencies (DB, external APIs, conversion services, time) are not imported directly but injected by argument or factory. Tests run with fakes.
- The generic part does not import the assembling side (app). Keeping the dependency one-way means a later registry extraction is about as much as moving directories.
- Derive the MVP's definition of done (DoD) backward from "a real user can use it for a day" × "a third party understands its value in 30 seconds", and enumerate it in PLAN.md.

### How to cut boundaries

Distinguish "domain vocabulary" by whether industry-specific terms appear as is in variable names, type names, and config keys. `patientId` and `claim_status` are domain vocabulary; `itemId` and `state` are general vocabulary. What is hard to judge are names that look like general vocabulary but presume industry practice (`approvalWindow` referring to the number of days of a particular industry's approval flow, etc.); judge these by reading as far as the caller's context.

If unsure whether to put something on the generic or specific side, put it on the specific side. Peeling something placed on the generic side back to the specific side later is costly (a redesign including callers, tests, and documents), while lifting something from the specific side to the generic side is cheap (just extract a function while keeping one implementation running). Because of this asymmetry, keep it on the specific side until the judgment is settled.

Split into a module only once two or more implementations of the same abstraction exist. If you cut out an abstraction with only one implementation first, the extracted interface will not fit the actual second way of use, and you end up remaking it.

## 3. Demo

- **Do not make a permanent URL.** Module = VHS GIF (`.tape` bundled, regenerated with `vhs <tape>`); app = one-shot startup (prefer a one-liner needing no dependencies. If impossible, `docker compose up`, etc.) + screen recording GIF.
- Do not show secrets, edge, or real data. Also watch the redistribution terms of data sources (showing a few rows is de minimis).
- Do not present scores or measured values in a demo as achievements (demo results with neutral parameters have nothing to do with production).
- Treat each language's standard tools (venv+pip / npm) as canonical for setup steps, and only mention Nix as an optional shortcut (most users are outside Nix).

## 4. Deciding on adding a module to an existing repo

Whether to add a new module to an existing repo or start a new repo is judged by the distribution unit of the generic part. If publishing it in the same distribution unit as the existing repo (same registry package, same clone reference) causes no trouble, add it to the existing repo. If the distribution unit changes (e.g. the existing one is an npm package and the new module is a toolkit in another language), start a new repo.

If you want to add a module that does not fit the existing repo's type, do not add it. Adding a toolkit-type module to a research-type repo breaks the repo's claim (the question and verification results are the main body). A module whose type does not fit is made independent as a new repo on its own.
