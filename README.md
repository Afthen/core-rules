# core-rules

Canonical source of universal operating invariants and agent execution discipline.

## Start a Chat Session
- **[`BOOTLOADER.md`](BOOTLOADER.md)** — Copy-ready prompts for synchronized single-repository sessions and unsynced dual-repository bootstrap sessions. Select WRITE or READ_ONLY explicitly before starting.
- Use the standard variant when the target already contains the current synchronized `CORE_RULES.md`; only the target repository connection is needed.
- Use the unsynced variant only when the target lacks a current copy; connect both this canonical repository and the target repository.

## Architecture
- **`CORE_RULES.md`** — Single writable source of universal rules and execution discipline.
- **`.github/workflows/sync-rules.yml`** — Publishes derived `CORE_RULES.md` snapshots to repositories registered in `repos.txt`, using PRs and optional `auto-merge`.
- **`.github/workflows/bootstrap-repo.yml`** — One-click scaffolding for new or existing project repositories; optionally installs issue/PR dashboard automation and creates a dashboard-only `agent-ops` branch.
- **`.github/workflows/governance-validation.yml`** — Automatically validates governance contracts and workflow/template integration on pushes and pull requests.
- **`templates/`** — Starter `AGENTS.md`, static dashboard signpost, body-only Master Plan issue, and live dashboard workflow.
- **`scripts/validate_governance.ps1`** — Dependency-free structural regression checks for this repository's governance contract.

## External Target Identifier Boundary
Concrete external project owner/name identifiers belong only in `repos.txt`, because it is the operational synchronization registry. Documentation, templates, workflows, and correspondence use generic target terminology instead of repeating those identifiers. Automated governance checks enforce this boundary.

## Inheritance Contract
- `CORE_RULES.md` is the canonical source; synchronized copies are derived snapshots.
- Local `AGENTS.md` **extends (`super`)** core rules with project-specific correspondence channels, domain invariants (Level 2), and verification gates (Level 3/4). It may override Level 3/4 procedures but may **never weaken** a Level 1 invariant (`I-01`–`I-08`).
- Keep `CORE_RULES.md` and `AGENTS.md` on `main`. The optional `agent-ops` branch is a generated dashboard/audit projection only; it must not duplicate editable rules or live Issue state.
- **Two-tier Issue memory:** `[MASTER PLAN]` issues are body-only and receive zero comments. Task and `[INBOX]` issues carry correspondence; the latest canonical agent reply is updated in place.

## One-Time Setup
1. Configure `CORE_SYNC_TOKEN` with `Contents: Read & Write` and `Pull Requests: Read & Write` access to every registered private project repository.
2. Add the token under `Settings -> Secrets and variables -> Actions`.
3. Allow **Read and write permissions** under `Settings -> Actions -> General -> Workflow permissions` for workflows using `GITHUB_TOKEN`.
4. Enable squash merging where synchronized pull requests should be merged automatically.
5. Keep registered repository names in `repos.txt`; never replace real entries with template placeholders.

## Operational Boundaries
- The Windows self-hosted runner smoke test verifies runner identity, Git, and GitHub CLI only. It is not a substitute for each project's own test suite.
- Dashboard automation requires the bootstrap workflow to install `update-dashboard.yml` in the target repository's default branch and the requested `agent-ops` branch to exist.
- Secrets are not inspectable by workflow source; a missing/under-scoped `CORE_SYNC_TOKEN` will cause sync/bootstrap jobs to fail visibly.
