# core-rules

Canonical upstream source of universal operating invariants and agent discipline across all project repositories.

## How This Works
- **`CORE_RULES.md`** is the single writable authority for universal rules (`Level 1` invariants, bootloader/issue memory discipline, execution/verification rules, and fractal planning).
- **`.github/workflows/sync-rules.yml`** automatically opens a sync Pull Request updating `CORE_RULES.md` in every repository listed in `repos.txt`.
- **`templates/`** contains starter files for bootstrapping new project repositories in under a minute.

## Inheritance Model (Design by Contract)
- Project repos inherit `CORE_RULES.md` (read-only derived snapshot).
- Each repo's `AGENTS.md` **extends (`super`)** `CORE_RULES.md` with repo-specific correspondence channels, domain invariants (`Level 2`), and build/test commands (`Level 3/4`).
- `AGENTS.md` may explicitly **override** `Level 3/4` operational procedures, but may **never weaken** a `Level 1` invariant (`I-01`–`I-08`).

## Setup & Onboarding a New Repo
1. Add secret `CORE_SYNC_TOKEN` (Fine-Grained PAT with `Contents: Read & Write` and `Pull Requests: Read & Write` on target repos).
2. Copy `templates/AGENTS.md` into the new repo (and `templates/DASHBOARD_README.md` into `README.md` or `agent-ops/README.md` as appropriate).
3. Add `owner/repo` to `repos.txt` and run the **Sync CORE_RULES.md** workflow.
