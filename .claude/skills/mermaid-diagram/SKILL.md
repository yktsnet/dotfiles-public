---
name: mermaid-diagram
description: Create, audit, and fix Mermaid diagrams (Mermaid 図) rendered on GitHub. Use when you want to draw a README architecture diagram, a diagram for a technical article, or a diagram in an explanatory document, when an existing diagram is too wide to read, or when you cannot decide what should be a diagram. Keeps diagrams as ```mermaid fences without baking them to SVG.
disable-model-invocation: true
---

# mermaid-diagram

This holds the criteria and procedure for Mermaid diagrams. The goal is not to draw pretty diagrams but to **draw only what cannot be conveyed without the diagram, at a readable size**.

The premise is that **GitHub renders ```` ```mermaid ```` fences shrunk to the body column width (about 768px)**. Commit diagrams as fences without baking them to SVG (baking loses theme following and diff viewing). Therefore the diagram's width directly determines the font size.

The readme stage of the `repo-ship` Skill calls this Skill for the README's Architecture section. It can also be used on its own.

## 1. Criteria

### Whether to draw

**If there is no branching, failure path, grouping across boundaries, or contrast, do not make a diagram.** Processing that just happens in order reads faster as a numbered list.

| Subject | Why it can only be shown in a diagram |
|---|---|
| **Branching** | Processing splits by condition and rejoins. In prose the whole cannot be seen until you finish reading down each branch |
| **Failure paths** | Retry loops and multiple end states. Control flow cannot be mapped onto linear prose |
| **Boundaries** | Placement across devices, networks, and trust boundaries. Can only be shown with subgraphs |
| **Contrast** | before / after, how it should be and how it is. The juxtaposition itself is the claim |

**"The big picture" is not a subject.** Drawing it yields either a straight line with no branches or a diagram mixing levels of abstraction. If a big picture is needed, give it as a directory structure table or component table.

When you drop a diagram, replace it with a form that fits its content (giving up a diagram is different from discarding information).

| Content of the diagram | Replacement |
|---|---|
| Enumeration of processing that happens in order | Numbered list |
| Correspondence of names with roles or stages | Table |
| A one-step transformation | One sentence |

Once you decide to draw, see **whether the most interesting decision in the repo is squashed into one node**. If it is, the subject is wrong. Draw that node expanded, and push the surrounding pipeline into the body text.

### Width — vertical is free, horizontal costs

| Rule | Reason |
|---|---|
| Default to `TD`. Use `LR` only when the chain is 4 nodes or fewer | `LR` width ∝ chain length; `TD` width ∝ number of branches |
| Keep edge labels minimal. No API enumerations, arguments, or condition expressions | They add width without adding nodes |
| Node labels up to about 12 full-width characters including the emoji. Details go in the body below the diagram | Long labels push out the width of the whole rank |
| At most 2 side-by-side subgraphs. With 3 or more, stack them vertically with `TD` | Subgraphs eat width by their frame and padding |

Thresholds may be adjusted in operation. What does not move is the premise that "width is font size".

Estimate width without rendering. A guide is **number of nodes in the longest rank × label length of that row + total edge label length** (for `LR` the longest rank = the whole chain; for `TD` the widest branching level). The order for trimming is **edge labels → node labels → change of direction → splitting the diagram**.

### Put information in shapes and line styles

Shapes and line styles add one dimension of information without adding width. A diagram of identical boxes and identical arrows throws away this room.

| Notation | Type |
|---|---|
| `([ ])` | Actor (person, external caller) |
| `{{ }}` | Service or transformer |
| `[( )]` | Data store |
| `{ }` | Decision or branch point |
| `[/ /]` | Input from outside, file |
| `[ ]` | Other processing |

| Notation | Meaning |
|---|---|
| `-->` solid | Local, within the same process |
| `-.->` dotted | Across a network, asynchronous |
| `==>` thick | Human physical operation, main path |

The assignments are not fixed, but shapes, line styles, and emoji must **always be consistent within one diagram**.

Notation: use `<br/>`, not `\n`, for line breaks. When a label contains symbols, quote it with `["..."]`.

### Node emoji

**By default, put one emoji at the start of each node label.** While the shape shows the node's type, the emoji shows its content. You can guess the content before reading the label, and it serves as a landmark when following arrows by eye.

```mermaid
flowchart TD
    Cat(["🐱 Feeding Shelf"]) ==> Switch["🔌 Reed Switch"]
    subgraph Server["VPS"]
        API["🌐 FastAPI"] --> DB[("🗄️ PostgreSQL")]
    end
    Switch -.-> API
```

| Rule | Reason |
|---|---|
| One per node, at the start of the label | Two or more side by side do not work as a landmark |
| Do not put them on subgraph headings or edge labels | Headings are distinguished by the frame, edges by line style |

A node with no fitting emoji need not be forced; a label alone is fine.

### Do not mix levels of abstraction

**Do not put concepts (routes, phases, layers) and concrete things (processes, files, services) on the same plane.** If you end up lining up concrete middleware outside a concept-named subgraph, discard the subgraph and let the structure (merges, branches) speak.

### Split or combine

**One diagram = one subject.** Whether to split is decided by the number of subjects, not by the diagram's size. The axes along which you may split are limited to three.

| Axis | Example |
|---|---|
| **Time** | Build time / run time, setup / steady operation |
| **Normal / abnormal** | Main path / stop, retry, and forced-termination paths |
| **before / after** | Before migration / after migration |

Before combining, see whether each side holds a subject on its own. A diagram that does not is not a target for combining but one **to delete**. After splitting, give each diagram a heading or one sentence showing its subject, make labels of the same node across diagrams match, and state the axis of the split in the body ("below is the normal path. The stop path is in the next diagram").

## 2. Procedure

| Input | Mode |
|---|---|
| No diagram yet | **Create** |
| There is an existing diagram (hard to read, want to fix, inventory) | **Audit** |

### Create

1. **Write it as bullet points.** If that is enough, make no diagram and settle it in the replacement form. Most fail here. Do not skip this step
2. **Decide on one subject.** If there are two or more, check whether they fall on the three split axes, and give each diagram a sentence showing its subject
3. **Read the target.** Do not write branch conditions, end states, or deploy destinations by guessing (a diagram is a mapping of what already exists)
4. **Decide direction, shapes, line styles, and emoji**
5. **Count the width**
6. **Put body text under the diagram.** Drop the details cut from labels there. Do not write the same thing twice in the diagram and the body

### Audit

If there are two or more diagrams in a file, look at the whole file first.

```
[ ] Each diagram holds a subject on its own (ones that do not are deletion targets; drop them first)
[ ] The axis of separation is one of the three (time / normal-abnormal / before-after)
[ ] Each diagram has a heading or one sentence showing its subject
[ ] No single diagram is packed with two or more subjects (not "split because it is big" but "split because there are two subjects")
```

Then look block by block.

```
[ ] There is a subject (if it is a straight pipeline with none, propose deleting it and replacing it with bullet points)
[ ] The most interesting decision is not squashed into one node
[ ] If LR, the chain is 4 nodes or fewer
[ ] Edge labels contain no API enumerations, arguments, or condition expressions
[ ] Node labels fit within about 12 full-width characters including the emoji
[ ] Nodes with a fitting emoji have it at the start of the label
[ ] At most 2 side-by-side subgraphs
[ ] Shapes, line styles, and emoji are consistent within the diagram
[ ] Levels of abstraction are not mixed
[ ] Line breaks are <br/>
```

Do not end with pointing out problems; **write the fixed Mermaid on the spot**. A proposal to replace the whole subject changes what is drawn, not adjusts width, so add one or two sentences on why the current subject does not hold.

## 3. Verification

Mermaid rendering cannot be confirmed locally. Do not try to confirm it by baking to SVG.

- Syntax: visually check for duplicate node IDs, unclosed quotes, and missing subgraph `end`
- Width: estimate by the counting above. Leave actual measurement to the user
- If appearance needs checking, write the display check on GitHub under `## 検証手順` and hand it to the user

## 4. Cautions

- When fixing the README of a repo in the Issue-driven phase, the advisor (相談者) does not implement. Go only as far as filing an Issue with the `local-issue` Skill (except when the conditions for the lightweight path are met)
- Do not write specific connection information (real domain values, Tunnel UUIDs, VPN IPs, etc.) in diagrams. Follow the `<PLACEHOLDER>` policy of `secrets-agents/`
- Even if the diagram needs to be made into an image, do not depend on external hosting
