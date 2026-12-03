# core-rules

Canonical source of universal operating invariants and agent execution discipline.

## Architecture
- **`CORE_RULES.md`** — Authoritative universal rules: foundational invariants, durable-memory protocol, $O(1)$ boot discipline, fractal planning, verification, and rule governance.
- **`.github/workflows/sync-rules.yml`** — Publishes the canonical ruleset according to `repos.txt`, using pull requests and optional `auto-merge`.
- **`.github/workflows/bootstrap-repo.yml`** — Scaffolds a project from the templates, optionally creates a dashboard-only `agent-ops` orphan branch, and registers the destination for future synchronization.
- **`templates/`** — Starter operating contract, $O(1)$ dashboard, and fractal Master Plan Issue template.

## Inheritance Contract
- `CORE_RULES.md` is the canonical source; synchronized copies are derived snapshots.
- Local `AGENTS.md` **extends (`super`)** the core rules with project-specific channels, domain invariants (Level 2), and commands (Level 3/4). It may override Level 3/4 procedures but may **never weaken** a Level 1 invariant (`I-01`–`I-08`).
- Keep `CORE_RULES.md` and `AGENTS.md` on `main`. The optional `agent-ops` branch is for non-code dashboards/audits only; it must not duplicate editable rules or live Issue state.

## One-Time Setup
1. Configure `CORE_SYNC_TOKEN` with `Contents: Read & Write` and `Pull Requests: Read & Write` access wherever synchronization or bootstrapping must operate.
2. Add the token under `Settings -> Secrets and variables -> Actions`.
3. Allow **Read and write permissions** under `Settings -> Actions -> General -> Workflow permissions` so the bootstrap workflow can update `repos.txt`.
4. Enable squash merging where synchronized pull requests should be merged automatically.
