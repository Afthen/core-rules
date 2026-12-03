# core-rules

Canonical upstream source of universal operating invariants, zero-friction agent discipline, and automated multi-repo governance.

## Architecture
- **`CORE_RULES.md`** — Single writable source of universal rules (Level 1 invariants, bootloader/issue memory, $O(1)$ boot and iteration discipline, fractal planning, and rule tests).
- **`.github/workflows/sync-rules.yml`** — Fans out `CORE_RULES.md` to every repository in `repos.txt` through a PR, with optional per-repository `auto-merge`. Rules remain on each target's `main` branch.
- **`.github/workflows/bootstrap-repo.yml`** — One-click scaffolding for new project repositories (creates `CORE_RULES.md` and `AGENTS.md` on `main`, optionally creates a dashboard-only orphan `agent-ops` branch, and registers the repo in `repos.txt`).
- **`templates/`** — Starter `AGENTS.md`, $O(1)$ dashboard `README.md`, and fractal Master Plan Issue template.

## Inheritance Contract (Design by Contract)
- Project repos inherit `CORE_RULES.md` as a read-only derived snapshot on `main`.
- Repo-local `AGENTS.md` **extends (`super`)** `CORE_RULES.md` with channels, domain invariants (Level 2), and commands (Level 3/4), and may **override** Level 3/4 procedures—but may **never weaken** a Level 1 invariant (`I-01`–`I-08`).
- `CORE_RULES.md` and `AGENTS.md` stay on `main`; `agent-ops`, when used, is an orphan branch for non-code dashboards/audits only and does not duplicate rules or live Issue state.

## One-Time Setup
1. Create a Fine-Grained PAT with `Contents: Read & Write` and `Pull Requests: Read & Write` on this repository **and** all registered target repositories.
2. Add it as secret `CORE_SYNC_TOKEN` in this repository (`Settings -> Secrets and variables -> Actions`).
3. Ensure `Settings -> Actions -> General -> Workflow permissions` allows **Read and write permissions** so `bootstrap-repo.yml` can append new repos to `repos.txt`.
4. Enable squash merging on target repositories. Enable GitHub auto-merge there if you want `auto-merge` entries to wait for required checks.
