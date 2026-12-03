# AGENTS.md — <Project Name>

## 1. Inherited Core Rules (`super`)
This repository inherits `CORE_RULES.md` (a derived snapshot synchronized from `core-rules`). This file extends it with project-specific authority, correspondence, domain invariants, and verification gates.

## 2. Project Authority & File Map
| Surface / Artifact | Authoritative Responsibility |
| --- | --- |
| `[MASTER PLAN]` Issue (when present) | Structural phase/task tree, linked child issues, one-line Dead Ends, Open Uncertainties (**body-only, zero comments**) |
| Task / `[INBOX]` Issues | User instructions, correspondence, decisions, and the canonical agent reply updated in place |
| `CORE_RULES.md` | Derived universal rules snapshot; do not edit locally |
| `AGENTS.md` | Project-local operating contract and domain invariants |
| `README.md` / `agent-ops README.md` | Static signpost or generated projection; never a competing source of truth |
| `src/` / `tests/` / domain specs | Deliverables, executable constraints, and verification |

## 3. Correspondence & Execution Protocol (Specializes Core §2–3)
- **Master Plan:** Never comment on a `[MASTER PLAN]` issue. Re-fetch its latest body immediately before a minimal structural edit.
- **Task / inbox threads:** Put all correspondence in the active task or `[INBOX]` issue. Update the latest canonical agent-authored comment in place; never edit user-authored comments.
- **Issue polling cadence:** Default is at boot, between increments, and before finalizing (`CORE_RULES.md` §3.1/3.5). *(Override here—e.g., "after every micro-step" for high-touch research repos.)*
- **Cross-cutting plan changes:** Discuss in a separate `[INBOX]` or `[PLAN]` issue, then patch the Master Plan body and close the correspondence issue when resolved.
- **Canonical agent comment marker:** `<!-- authored-by:assistant | canonical-reply -->`
- **Branching & isolation:** Keep `CORE_RULES.md` and `AGENTS.md` on `main`. The optional `agent-ops` branch contains generated dashboard/audit projections only.
- **Procedural overrides (Level 3/4 only, if any):** `<None | Explicit override + rationale>`

## 4. Domain Invariants (Level 2 — Strengthens Core §1)
- **D-01:** `<Domain invariant: physical/mathematical/pedagogical/experimental/safety>`
- **D-02:** `<...>`

## 5. Verification & Completion Gates (Level 3/4)
- **Targeted dev check:** `<Fast command run during iteration>`
- **Full exact-commit gate before completion:** `<e.g., npm run audit, Playwright desktop/mobile check>`
- **Current pinned environment / method choices (replaceable):** `<e.g., Node 22.16.0>`
