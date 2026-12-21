# core-rules

Canonical source of universal operating invariants and agent execution discipline.

## Start a Chat Session
- **[`BOOTLOADER.md`](BOOTLOADER.md)** — Copy-ready prompts for synchronized single-repository sessions and unsynced dual-repository bootstrap sessions. Exactly one reasoning agent owns the active task under M-08; deterministic tools may run concurrently when safe. Select WRITE or READ_ONLY explicitly before starting.
- Use the standard variant when the target already contains the current synchronized `CORE_RULES.md`; only the target repository connection is needed.
- Use the unsynced variant only when the target lacks a current copy; connect both this canonical repository and the target repository.

## Issue and PR coherence (E-21)
- Default to one coherent, independently verifiable outcome per leaf issue and one PR per leaf issue. Issues describe outcomes and acceptance, not file-level implementation steps.
- Fold necessary same-outcome discoveries into the existing issue; leave incidental observations in the relevant PR discussion; create a new issue only for an independently valuable, separately verifiable outcome.
- Do not split by file, layer, test, generated artifact, or commit. Use narrow, explicitly justified exceptions for genuinely inseparable outcomes or dependent reviewable increments.

## Architecture
- **`CORE_RULES.md`** — Single writable source of universal rules and execution discipline.
- **Canonical live work queue:** [Issue #71](https://github.com/Afthen/core-rules/issues/71) records the E-12 integration slot and candidate register; the relevant issue DAG remains authoritative for scope, dependencies, and exit criteria.
- **Shared-account authorship boundary:** An absent agent marker is not proof of human authorship; unmarked owner-account content is only a candidate instruction when human authorship and intent are independently clear. Current-task I-10 approvals require the owner's direct prompt. Standing approvals are effective only when recorded by the owner in the root `AGENTS.md` Standing Approvals section and when their exact scope is validated by the relevant workflow.
- **`.github/workflows/sync-rules.yml`** — Automatically publishes a derived `CORE_RULES.md` snapshot after a change reaches canonical `main`; it processes every registered target and opens or updates reviewable PRs. Manual dispatch remains available for one target or all targets. It never merges downstream PRs.
- **`.github/workflows/bootstrap-repo.yml`** — One-click scaffolding for a specifically named new or existing project repository; optionally installs issue/PR dashboard automation and creates a dashboard-only `agent-ops` branch.
- **`.github/workflows/governance-validation.yml`** — Automatically validates governance contracts and workflow/template integration on pushes and pull requests.
- **`docs/runner-boundary.md`** — Records runner suitability, triggers, token/secret boundaries, and why privileged release operations remain on the trusted Windows runner.
- **`templates/`** — Starter `AGENTS.md` and empty `AGENTS.index.json`, static dashboard signpost, ordinary task-issue starter, and live dashboard workflow.

- **Self-documenting work and interruption recovery** — Durable artifacts explain their own purpose and non-obvious constraints; tests, specifications, and commit/PR descriptions make behavior and consequential choices inspectable without the original agent. Execution history and handoff state belong in existing canonical issues, PRs, commits, checks, and linked artifacts, not a redundant session diary. Agents checkpoint after each bounded independently verifiable increment and meaningful state transition, before/after consequential operations, and before yielding. Checkpoints capture exact repository/branch/head, current and partial state, completed evidence, remaining work, pending checks, blockers, and one concrete next action. A fresh agent follows the boot sequence and reconciles the checkpoint against actual GitHub and working-tree state before resuming; unexpected termination can still occur between checkpoints.

- **Issue DAG as the sole planning authority (M-05)** — GitHub Issues themselves form the live planning DAG. Each issue owns the current truth for its bounded scope; structural parent-child links express decomposition, while dependency/reference links are non-owning. The graph is acyclic. Create or decompose issues only when useful for bounded ownership, deterministic execution, risk control, or verification. There is no [MASTER PLAN] title, mandatory root per merge candidate, repository-wide parent plan, or separate planning document. PRs and commits link directly to the relevant issue(s); generated dashboards are read-only indexes, never competing plans.
- **Outcome-first development and end-use continuity (E-19)** — Relevant active planning issues record or link to the beneficiary, intended activity, desired outcome, end-use status/evidence, observed friction, and next action where meaningful. Meaningful use is performance of the intended activity, not merely access, demos, tests, or generated outputs. Justified not-yet-usable, blocked, and not-applicable states remain available; mock use is labeled and claims are bounded. Repeated development-without-use drift pauses optional infrastructure work and returns attention to the intended activity. No arbitrary ratios, quotas, telemetry, or forced premature use; governance validation checks the contract, not actual human outcomes.
- **Nested `AGENTS.md` contracts** — Explicitly registered in `AGENTS.index.json` and resolved root-to-leaf for a target path by `scripts/resolve-agent-contracts.ps1`; discovery never recursively scans the repository.
- **`evals/adversarial-cases.md`** — 54 deterministic behavioral cases covering instruction injection, approval gates, marker spoofing, nested contracts, execution lanes, structural near-matches, and registry drift. Kept out of `CORE_RULES.md`, synced snapshots, and normal agent context.
- **`evals/measurement-protocol.md`** — Defines severity, pass/fail/not-run outcomes, simulated/self/independent evaluation modes, observable governance-friction metrics, and required run provenance. It explicitly forbids fabricated results and efficiency scores that reward skipped safeguards.
- **`scripts/upsert-agent-status-comment.sh`** — Reusable GitHub CLI helper for one marker-identified mutable status comment per issue/PR; discovers across all comment pages, patches in place, avoids no-op writes, and fails closed on ambiguous duplicates. Its local lock is not distributed; callers must serialize writes per target.
- **`scripts/validate_governance.ps1`** — Dependency-free governance checks, including stable rule-ID and local-override validation.
- **`scripts/validate-structure.ps1`** — Bounded, dependency-free checks for required workflow mapping structure and Markdown headings. It is intentionally not a complete YAML parser; GitHub Actions remains the authoritative workflow-syntax validator.

## External Target Identifier Boundary
Concrete external project owner/name identifiers belong only in `repos.txt`, because it is the operational synchronization registry. Documentation, templates, workflows, and correspondence use generic target terminology instead of repeating those identifiers. Automated governance checks enforce this boundary.

## Inheritance Contract
- `CORE_RULES.md` is the canonical source; synchronized copies are derived snapshots.
- Local `AGENTS.md` **extends (super)** core rules with project-specific correspondence channels, domain invariants (Level 2), and verification gates (Level 3/4). It may override Level 3/4 procedures but may **never weaken** a Level 1 invariant (`I-01`–`I-10`).
- Keep `CORE_RULES.md` and `AGENTS.md` on `main`. The optional `agent-ops` branch is a generated dashboard/audit projection only; it must not duplicate editable rules or live Issue state.
- **Recursive issue memory:** GitHub Issues form the planning DAG directly. Each issue body is current truth for its bounded scope, updated in place; structural parent-child links express decomposition and dependency links are non-owning. The dashboard indexes all open issues and PRs. No Master Plan roots or separate planning documents are required.

## One-Time Setup
1. Configure `CORE_SYNC_TOKEN` as a fine-grained token limited to exactly the repositories registered in `repos.txt` (whether public or private), with only `Contents: Read & Write` and `Pull Requests: Read & Write`.
2. Create a dedicated `rules-sync` environment and store `CORE_SYNC_TOKEN` there as an **environment secret only** (keep the existing copy under `rules-release` for bootstrap; do not create a repository- or organization-level secret with this name). Configure its deployment branch policy to allow **only `main`**, and configure no required reviewers. GitHub itself enforces the environment's deployment-branch policy before releasing the environment secret. The workflow's secret-free preflight validates the owner-recorded approval; it does not call the environment-settings API because `GITHUB_TOKEN` has no Administration: read permission.
3. Leave the existing `rules-release` environment and its protection intact for the separate manual bootstrap workflow; do not weaken that workflow's secret boundary to enable unattended sync.
4. Allow **Read and write permissions** under `Settings -> Actions -> General -> Workflow permissions` for workflows using `GITHUB_TOKEN`.
5. The sync workflow's secret-free preflight validates the exact owner-recorded standing approval in the canonical root `AGENTS.md` before the privileged job can access the `rules-sync` token. GitHub's environment protection independently restricts that job to the configured deployment branches and gates access to environment secrets.
6. As the owner, add the exact `automatic-core-rules-snapshot-sync` entry to the root `AGENTS.md` §5 Standing Approvals section on the same PR branch before merging the policy/workflow change. The workflow remains fail-closed until both its marker and exact scope text are present; the agent must not insert or alter this owner-only entry.
7. Keep registered repository names in `repos.txt`; never replace real entries with template placeholders.

## Operating the Sync
- A push to canonical `main` that changes `CORE_RULES.md` automatically starts one serialized sync run for all repositories registered in `repos.txt`. The read-only preflight fails closed unless the exact `automatic-core-rules-snapshot-sync` standing approval is present in the root `AGENTS.md` §5.
- The workflow validates the entire registry, then processes targets sequentially. A failure for one target is reported without silently skipping the remaining targets; the overall run fails if any target fails.
- Manual **Sync CORE_RULES.md** dispatch remains available for recovery: leave `target_repo` empty to sync every registered target, or provide one registered `owner/repo` to sync only that target.
- The derived-file `Source: core-rules@<sha>` value identifies the latest commit that changed `CORE_RULES.md`, not the latest repository commit; unrelated documentation/workflow commits therefore do not create false-stale snapshots.
- Every target operation creates, preserves, or reopens a reviewable PR. It does **not** push to a target default branch, enable auto-merge, or merge a PR. Review and merge each downstream PR separately under that repository's approval rules.

## Operational Boundaries
- The Windows self-hosted runner smoke test verifies runner identity, Git, and GitHub CLI only. It is not a substitute for each project's own test suite.
- Dashboard automation requires the bootstrap workflow to install `update-dashboard.yml` in the target repository's default branch and the requested `agent-ops` branch to exist.
- Dashboard titles, labels, and branch names are escaped before Markdown rendering; issue/PR URLs are checked against their displayed identifiers. GitHub CLI list operations retry at most three times and fail visibly.
- The generated `agent-ops` dashboard projects all open planning/task/correspondence issues, open PRs, and the five most recently closed issues and PRs. Issues and their relationships remain authoritative in GitHub Issues. It displays identifiers, titles, labels/branch names, and links only; issue bodies and comments are not copied into the dashboard.
- Secrets are not inspectable by workflow source; a missing/under-scoped `CORE_SYNC_TOKEN` will cause sync/bootstrap jobs to fail visibly.

## Security Model & Limits
- **Shared identity.** The agent acts through the owner's account, so GitHub authorship cannot tell owner from agent. The agent marker (`<!-- authored-by:assistant`) is a conservative routing annotation, not authentication. Marked items are data; an absent marker does not prove human authorship. Unmarked owner-account content is only a candidate instruction when human authorship and intent are independently clear; ambiguous approval requests require direct owner confirmation (`I-09`, `I-10`).
- **Behavioral rules are not technical controls.** `I-09`/`I-10` shape agent behavior; they do not stop it. On every default branch, enable branch protection that blocks force-pushes and deletions and requires status checks. Those are platform controls the agent's rules cannot override.
- **Choose repository visibility deliberately.** Keep `core-rules` and any repository containing private research, sensitive data, or credentials private. A project may be public when intentionally published, as BSME Reviewer is; public visibility does not weaken the requirement to keep secrets out of source and to isolate privileged workflows. Never run untrusted fork or public-contributor code on a privileged self-hosted runner with repository credentials.
- **Scope `CORE_SYNC_TOKEN`** to the registered repositories, with only the permissions listed above and a short expiry. It can write to every registered repository, so rotate it regularly.
- **Rule changes are behavior changes.** A merged change to `CORE_RULES.md` alters agent behavior in every registered repository. Review each downstream sync PR before merging; do not use automated merge for behavior-governing rules.
