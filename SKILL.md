---
name: plantuml-uml-generator
description: >-
  Generate PlantUML documentation for a codebase: a database/ER diagram from
  the schema, class diagrams from the source classes and their dependencies,
  and dynamic sequence diagrams (with activation timelines) for each REST API
  route. Use this skill whenever the user asks to "document the architecture",
  "diagram the database/schema", "generate UML", "make class diagrams", "draw
  the API flow / sequence diagrams", reverse-engineer an existing repo into
  diagrams, or mentions PlantUML — even if they only name one of the three
  diagram types. Always plans the work as a task list and dispatches subagents
  per diagram domain, then writes every artifact to docs/uml/.
---

# PlantUML UML Generator

Reverse-engineer a codebase into three families of PlantUML diagrams and save
them, with rendered SVGs and an index, under `docs/uml/`:

1. **Database (ER) diagram** — tables/entities, columns, keys, relationships.
2. **Class diagrams** — classes, interfaces, attributes, methods, and the
   inheritance / composition / dependency edges between them.
3. **Dynamic sequence diagrams** — one per REST route, showing the request
   flowing through the layers over an activation timeline (controller →
   service → repository → DB), including auth, validation, and error paths.

The work is decomposed into a task list and executed by **subagents** (one per
domain, or per module/route group for large repos) so each diagram is produced
in an isolated context and the runs happen in parallel.

---

## Why this design

A single monolithic diagram of a real codebase is unreadable. The value comes
from (a) splitting by concern, (b) splitting large concerns by module/route so
each diagram fits on a screen, and (c) keeping the `.puml` source in the repo
next to the rendered SVG so diagrams are diffable and regenerable in CI. Treat
the `.puml` files as the source of truth and the SVGs as build output.

---

## Workflow

Follow these steps in order. Do **not** skip the discovery step — emitting
diagrams without first detecting the real stack produces generic, wrong output.

### Step 1 — Discover the stack

Inspect the repo to learn what you're documenting. Look for:

- **Languages & layout**: top-level dirs, `package.json`, `pyproject.toml` /
  `requirements.txt`, `pom.xml` / `build.gradle`, `go.mod`, `Gemfile`,
  `composer.json`. Note `src/` layout and module boundaries.
- **Persistence layer** (drives the ER diagram): ORM models, migration folders,
  `schema.prisma`, `schema.rb`, `schema.sql`, raw DDL. See
  `references/database-er.md` for per-ecosystem detection.
- **Class structure** (drives class diagrams): source files defining classes,
  interfaces, abstract base classes, Protocols, dataclasses. See
  `references/class-diagram.md`.
- **HTTP surface** (drives sequence diagrams): route/controller definitions and
  the layers a request passes through. See `references/sequence-api.md`.

Summarize what you found (stack, ORM, API framework, rough counts of
entities / modules / routes) before generating anything. If the repo has none
of a given concern (e.g. no database), skip that diagram family and say so.

### Step 2 — Plan the work as a task list

Create the output skeleton and a `TodoWrite` task list. Scope tasks so each one
maps to a single subagent producing a bounded set of diagrams:

- 1 task → the **database** ER diagram (split per schema/bounded-context only if
  the schema is very large).
- N tasks → **class** diagrams, one per top-level module/package (plus one
  package-level overview showing only inter-package dependencies).
- M tasks → **sequence** diagrams, one per route *group* (e.g. per
  controller / resource), not necessarily one per individual endpoint.
- 1 final task → write the `docs/uml/README.md` index and render everything.

Create the folders up front:

```bash
mkdir -p docs/uml/database docs/uml/classes docs/uml/sequences
cp <skill-dir>/assets/_style.puml docs/uml/_style.puml
```

### Step 3 — Dispatch subagents

Spawn one subagent per task **in parallel where the platform allows it** (use
the Task tool). Each subagent should read the relevant reference file, do its
own focused scan of the assigned files, and write `.puml` source. Use this
prompt template, filling in the bracketed parts:

```
You are generating PlantUML diagrams for an existing codebase.

Read first (authoritative for syntax + detection): <skill-dir>/references/<ref>.md
Shared theme to include in every file: docs/uml/_style.puml

Scope: <which files/modules/routes this subagent owns>
Task: <produce diagram X of type Y>

Rules:
- Scan only your assigned scope; do not diagram the whole repo.
- Every .puml file must start with: !include ../_style.puml
- Base names on real identifiers from the code, never invented ones.
- Keep each diagram readable: if it would exceed ~25 nodes, split it and say so.
- Write source to docs/uml/<domain>/<name>.puml. Do not render (the
  orchestrator renders everything at the end).
- Report back: the files you wrote and any entities/routes you could not resolve.
```

Mark each todo complete as its subagent returns. Collect the "could not resolve"
notes — they go into the README's known-gaps section.

### Step 4 — Render

After all subagents finish, render every `.puml` to SVG with the helper:

```bash
bash <skill-dir>/scripts/render.sh docs/uml
```

The script auto-detects a PlantUML install (PATH binary → local jar → Docker).
If none is available it prints install instructions and exits non-zero — in that
case, leave the `.puml` sources in place, tell the user rendering was skipped,
and show them the one-line install + render command. The diagrams are still
fully usable as source.

### Step 5 — Write the index

Generate `docs/uml/README.md` from this template:

```markdown
# UML Documentation

Generated with PlantUML. Source `.puml` files are the source of truth; the
`.svg` files are rendered output. Regenerate with `bash scripts/render.sh docs/uml`.

## Database
![Schema](database/schema.svg)
- [`schema.puml`](database/schema.puml) — <entity count> entities

## Classes
- [overview](classes/overview.svg) — package dependencies
<one bullet per module diagram>

## API Sequences
<one bullet per route-group diagram, linking the .svg, with a one-line description>

## Known gaps
<anything subagents could not resolve, e.g. dynamic routes, reflection>

## How to regenerate
1. `bash scripts/render.sh docs/uml`
2. Requires PlantUML (`brew install plantuml` / `apt install plantuml`, needs Java + Graphviz).
```

---

## Output structure

```
docs/uml/
├── README.md              index + embedded previews + regen instructions
├── _style.puml            shared skinparam theme, !include-d by every diagram
├── database/
│   ├── schema.puml
│   └── schema.svg
├── classes/
│   ├── overview.puml      package-level dependency view
│   ├── <module>.puml      one per module/package
│   └── *.svg
└── sequences/
    ├── <resource>.puml    one per route group
    └── *.svg
```

---

## Conventions

- **One include**: every `.puml` starts with `!include ../_style.puml` (or
  `../../_style.puml` if nested deeper) so theming stays consistent. Edit the
  theme once, in `_style.puml`.
- **SVG, not PNG**: SVG scales, embeds cleanly in Markdown, and produces smaller
  diffs. Only fall back to PNG if the user asks.
- **Real names only**: entities, classes, methods, and routes must come from the
  code. If a relationship is inferred (e.g. a FK with no explicit constraint),
  mark it with a PlantUML note rather than asserting it silently.
- **Readability budget**: cap any single diagram at roughly 25 nodes. Beyond
  that, split by module/sub-domain and link the pieces from the README.
- **Idempotent**: re-running the skill overwrites diagrams in place; never
  create `-v2` files.

---

## Reference files

Read the relevant file before generating that diagram family — they contain the
per-language/per-framework detection heuristics and the exact, verified PlantUML
syntax with worked examples.

- `references/database-er.md` — detect schema from ORMs / migrations / SQL;
  entity + crow's-foot ER syntax; cardinality, join tables, self-references.
- `references/class-diagram.md` — detect classes & relationships across Python /
  TypeScript / Java; visibility, inheritance, composition vs aggregation vs
  dependency; packaging large codebases.
- `references/sequence-api.md` — detect routes across FastAPI / Flask / Django /
  Express / NestJS / Spring / Rails; sequence syntax with activation timelines,
  `alt`/`opt`/`loop`, auth and error paths.

## Bundled resources

- `assets/_style.puml` — the shared theme include copied into `docs/uml/`.
- `scripts/render.sh` — renders all `.puml` under a directory to SVG, detecting
  whichever PlantUML install is available.
