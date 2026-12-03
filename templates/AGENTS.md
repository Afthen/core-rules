# AGENTS.md — <Project Name>

## 1. Inherited Core Rules (`super`)
This repository inherits `CORE_RULES.md` (derived snapshot synced from `core-rules`).
Sections below extend `CORE_RULES.md` with project-specific authority, domain invariants, and verification gates.

## 2. Project Authority & File Map
| Surface / Artifact | Authoritative Responsibility |
| --- | --- |
| `<e.g., Issue #145 / PROJECT_CONTEXT.md>` | `<Operating contract / reconciled project context>` |
| `<GitHub Issues>` | `<Correspondence, decisions, Master Plan Hub, task queue>` |
| `<README.md / agent-ops README.md>` | `<Compact status dashboard (projection only, never competing source)>` |
| `<src / docs / tests>` | `<Deliverables, domain specs, verification>` |

## 3. Correspondence & Execution Protocol (Specializes Core §2–3)
- **Primary correspondence channel:** `<e.g., Issue #145 | [AGENT INBOX] issues>`
- **Agent comment format & ownership:** `<e.g., Mark with <!-- authored-by:assistant --> | Prefix [AGENT REPLY]>`
- **Branching & isolation:** `<e.g., Focused feature branches off main; optional unmerged agent-ops branch for non-code dashboard/audits>`
  Keep `CORE_RULES.md` and `AGENTS.md` on `main` so all code branches inherit them; any unmerged `agent-ops` branch holds non-code dashboards/audits only and never duplicates Issue state.
- **Procedural overrides (Level 3/4 only, if any):** `<None | Explicit override + rationale>`

## 4. Domain Invariants (Level 2 — Strengthens Core §1)
- **D-01:** `<Domain invariant: physical/mathematical/pedagogical/experimental/safety>`
- **D-02:** `<...>`

## 5. Verification & Completion Gates (Level 3/4)
- **Required checks on exact final commit/PR head:** `<e.g., npm run audit, Playwright desktop/mobile check>`
- **Current pinned environment / method choices (replaceable):** `<e.g., Node 22.16.0>`
