# Runner and Workflow Trust-Boundary Matrix

This matrix describes the current workflow trust boundaries and the intended execution environment. It does not claim that any runner is available at a particular moment.

| Workflow / job | Runner | Trigger and source trust | Token / secret boundary | Classification |
|---|---|---|---|---|
| Governance Validation / validate | GitHub-hosted `ubuntu-latest` | Push, same-repository pull request, and manual dispatch; downloads and validates the exact event SHA. Fork pull requests are excluded. | `GITHUB_TOKEN` with `contents: read`; no repository secrets and no release environment. | Suitable for ephemeral hosted execution. Same-repository PR content is still untrusted and must not run on a persistent runner. |
| Self-hosted Runner Smoke Test / smoke-test | Persistent self-hosted Windows x64 | Push to canonical `main` and manual dispatch guarded to `refs/heads/main`; no pull-request trigger. | `GITHUB_TOKEN` with `contents: read`; no repository secrets. | Trusted-main-only infrastructure check. It verifies runner identity and required tools, not PR code. |
| Sync CORE_RULES.md / sync | GitHub-hosted Ubuntu preflight, then persistent self-hosted Windows x64 | Push to canonical `main` when `CORE_RULES.md` changes, or manual dispatch from canonical `main` for one/all registered targets. A read-only preflight checks the release gate; targets are processed sequentially only after the reviewer approves the protected environment. | Preflight uses `GITHUB_TOKEN` with `actions: read` to verify a required reviewer and self-review prevention; the protected job receives `CORE_SYNC_TOKEN` only after environment approval. | Privileged cross-repository release operation; trusted-main-only, serialized, PR-only, and fail-closed when reviewer protection is absent or incomplete. |
| Bootstrap Project Repo / bootstrap | Persistent self-hosted Windows x64 | Manual dispatch from canonical `main`, one explicitly named target. | `CORE_SYNC_TOKEN` through the `rules-release` environment. | Privileged repository mutation; retain on trusted self-hosted infrastructure. |
| Installed agent-ops dashboard | GitHub-hosted `ubuntu-latest` | Issue events and same-repository pull-request events; fork pull requests are skipped. Explicitly checks out the repository default branch rather than the PR merge ref. | `GITHUB_TOKEN` with `contents: write`, issues/read, and pull-requests/read; no `CORE_SYNC_TOKEN`. The contents grant is repository-wide, not branch-scoped. | Hosted write workflow for a derived dashboard projection only. It does not publish rules or execute PR-head code. |

## Threat model and controls

- The governance job downloads the exact source snapshot identified by `GITHUB_SHA` and executes it on an ephemeral hosted runner with read-only repository access.
- Fork pull requests are excluded from validation. Same-repository pull request code is untrusted and is never sent to the persistent Windows runner.
- The persistent Windows smoke test runs only on canonical-main pushes or manual dispatches from canonical main. It is an infrastructure check, not a substitute for exact-head code validation.
- Sync uses a secret-free GitHub-hosted preflight to inspect the `rules-release` environment. It requires a nonempty required-reviewer list and `prevent_self_review: true`; missing or incomplete protection stops the workflow before the privileged job starts. Only then does the trusted self-hosted job enter the environment and wait for its required reviewer before `CORE_SYNC_TOKEN` becomes available. A canonical-main rules-file push triggers sequential fan-out; manual dispatch can select one target or all. Bootstrap remains a separate manual, target-specific operation.
- The dashboard workflow is a distinct projection path. It checks out the default branch, skips fork pull requests, and writes only to the dashboard branch. Its `contents: write` permission is repository-wide; issue/PR titles, labels, and branch names remain untrusted input and must be escaped.
- A hosted-runner allocation failure blocks validation. Do not silently route PR-controlled code to the persistent Windows runner or report an unexecuted check as passed. A `runner_id: 0` record establishes that no runner was allocated; it does not identify the platform cause.

## Reusable-workflow decision

No reusable workflow is introduced in this tranche. Governance Validation has one job and no second independent consumer. Extracting a reusable workflow now would add an input/output contract without demonstrated reuse. Keep deterministic regressions in versioned scripts under `scripts/`, invoked by the workflow. Revisit only when a second real caller appears or a shared interface demonstrably removes duplication.
