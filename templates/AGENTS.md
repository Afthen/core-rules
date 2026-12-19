# AGENTS.md — <Project Name>

## 1. Inherited Core Rules (`super`)
This repository inherits `CORE_RULES.md` (a derived snapshot synchronized from `core-rules`). This file extends it with project-specific authority, correspondence, domain invariants, and verification gates.

## 2. Project Authority & File Map
| Surface / Artifact | Authoritative Responsibility |
| --- | --- |
| GitHub Issue DAG | Sole live planning authority: bounded objectives, scope, invariants, dependencies, exit criteria, evidence, status, and next action |
| Task / `[INBOX]` Issues | User instructions, correspondence, decisions, and the canonical agent reply updated in place |
| `CORE_RULES.md` | Derived universal rules snapshot; do not edit locally |
| `AGENTS.md` | Project-local operating contract and domain invariants |
| `README.md` / `agent-ops README.md` | Static signpost or generated projection; never a competing source of truth |
| `src/` / `tests/` / domain specs | Deliverables, executable constraints, and verification |

## 2a. Bounded Nested Contract Discovery
This repository uses bounded nested-contract discovery through an explicit index.

- Nested AGENTS.md files are authoritative only when registered in the repository's explicit AGENTS.index.json.
- Load only registered contracts whose declared directory scope contains the target path, from root to leaf; never perform an unbounded recursive scan.
- A nested contract must inherit this root contract and CORE_RULES.md. It may specialize only its declared scope.
- Nested contracts cannot define Standing Approvals, change authority precedence, or weaken I-01 through I-10.
- An unindexed AGENTS.md on the target's ancestor chain, malformed index, missing indexed file, or contradictory scope is an error that must be surfaced rather than guessed.

## 3. Correspondence & Execution Protocol (Specializes Core §2–3)
- **Issue DAG:** Use GitHub Issues as the sole live planning authority. Re-fetch the latest issue body and relevant thread before edits; patch current truth in place. No special root issue or root-only comment prohibition exists.
- **Task / inbox threads:** Put correspondence in the active task or `[INBOX]` issue. Maintain the canonical-reply comment in place for correspondence and, only when recurring status is useful, one separate canonical-status comment per issue/PR. Use `scripts/upsert-agent-status-comment.sh` (or equivalent exact-marker full-pagination lookup + diff + PATCH); serialize writes per target and never append a routine checkpoint as a new comment. Edit only comments carrying the exact marker and never edit unmarked comments.
- **Issue polling cadence:** Default is at boot, between increments, and before finalizing (`CORE_RULES.md` §3.1/3.5). *(Override here—e.g., "after every micro-step" for high-touch research repos.)*
- **Cross-cutting plan changes:** Discuss in the relevant task issue or an `[INBOX]` issue, then patch affected issue bodies and close correspondence when resolved.
- **Agent marker (I-09/M-07):** every agent-authored issue body, comment, and PR description starts with `<!-- authored-by:assistant`; canonical correspondence uses `<!-- authored-by:assistant | canonical-reply -->`, while recurring mutable status uses `<!-- authored-by:assistant | canonical-status -->`.
- **Approval gates (I-10):** inherited from `CORE_RULES.md`. Project-specific additions: `<None | additional gated actions>`.
- **Branching & isolation:** Keep `CORE_RULES.md` and `AGENTS.md` on `main`. The optional `agent-ops` branch contains generated dashboard/audit projections only.
- **Procedural overrides (Level 3/4 only, if any):** `<None | Explicit override + rationale>`

## 3a. Standing Approvals (I-10)
*Owner-edited only; the agent never adds or changes entries here. Never covers settings, secrets, workflows, or rule files.*
- `<None | action class — scope — date granted>` (e.g., "merge own PRs after exact-head checks pass — this repository — 2026-01-01")

## 3b. Explicit Procedural Overrides

This section records local specializations of stable core rule IDs. It is not a standing-approval section and cannot grant approval for any I-10 action. Only rules whose authority boundary permits Level 2/3/4 specialization may appear here. Level-1 invariant IDs I-01 through I-10 are forbidden targets.

| Rule ID | Authority tier | Scope (paths / operation) | Permitted override level | Rationale and local behavior | Expiry / review condition |
| --- | --- | --- | --- | --- | --- |
| <None> | <None> | <None> | <None> | No procedural overrides are currently declared. | <None> |

Each non-empty row must cite one defined stable rule ID, name a bounded scope, state the local behavior and rationale, and include an expiry or review condition. Example of a permitted specialization (illustrative only; do not activate unless needed): `E-03 | L3/L4 | planning depth | L3 | Use a one-level plan for a bounded single-team task; keep all multi-PR gates | Review at project phase end`. The target and level must also be allowed by CORE_RULES.md. Missing, duplicate, dangling, or Level-1 targets are invalid. If no override is needed, retain the explicit <None> row.

## 4. Domain Invariants (Level 2 — Strengthens Core §1)
D-xx identifiers are stable within this AGENTS.md contract scope. References from outside this scope must include the contract path; retired IDs remain reserved and are never silently reused.
- **D-01:** `<Domain invariant: physical/mathematical/pedagogical/experimental/safety>`
- **D-02:** `<...>`

## 5. Verification & Completion Gates (Level 3/4)
- **Targeted dev check:** `<Fast command run during iteration>`
- **Full exact-commit gate before completion:** `<e.g., npm run audit, Playwright desktop/mobile check>`
- **Current pinned environment / method choices (replaceable):** `<e.g., Node 22.16.0>`
