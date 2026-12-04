# Runner and Workflow Trust-Boundary Matrix

This document classifies the current workflow jobs by privilege, trust boundary, and runner suitability. It is an inventory of repository behavior, not a promise that a runner is currently available.

| Workflow / job | Runner | Trigger / source trust | Token or secret access | Classification |
|---|---|---|---|---|
| Governance Validation / validate | GitHub-hosted ubuntu-latest | push, same-repository pull requests, manual dispatch; exact event SHA downloaded through the GitHub API | GITHUB_TOKEN with contents:read only; no repository secrets or deployment environment | Suitable for ephemeral hosted execution. Fork PRs are excluded. |
| Self-hosted Runner Smoke Test / smoke-test | Persistent self-hosted Windows x64 runner | default-branch push and manual dispatch guarded to refs/heads/main; no pull_request trigger | contents:read only; no repository secret | Trusted-main-only infrastructure check. It verifies runner identity and required tools, not PR code. |
| Sync CORE_RULES.md / sync | Persistent self-hosted Windows x64 runner | manually dispatched from canonical main for one registered target | CORE_SYNC_TOKEN through rules-release environment | Privileged release operation; keep on trusted self-hosted runner. |
| Bootstrap Project Repo / bootstrap | Persistent self-hosted Windows x64 runner | manually dispatched from canonical main for one named target | CORE_SYNC_TOKEN through rules-release environment | Privileged repository mutation; keep on trusted self-hosted runner. |
| Installed agent-ops dashboard | GitHub-hosted ubuntu-latest | issue events and same-repository pull-request events; fork pull requests are skipped | GITHUB_TOKEN with contents:write, issues:read, pull-requests:read; no repository secret | Hosted write workflow that explicitly checks out the repository default branch rather than a PR merge ref; its script writes only the dashboard branch. The GITHUB_TOKEN contents:write permission is repository-wide, not branch-scoped; the workflow does not publish CORE_RULES.md or receive CORE_SYNC_TOKEN. |

## Threat model and controls

- The hosted validation job executes the exact source snapshot identified by GITHUB_SHA on an ephemeral GitHub-hosted runner. Its token is read-only; it receives no CORE_SYNC_TOKEN and no release environment.
- Fork pull requests are excluded from the validation job. Same-repository PR code is still treated as untrusted input; it is executed only in the ephemeral hosted environment with read-only permissions.
- The persistent Windows runner is not a fallback for untrusted PR execution. Its smoke test is limited to trusted default-branch pushes and owner-dispatched main-ref runs.
- Sync and bootstrap remain separate, manual, target-specific, protected-environment operations. They retain the self-hosted runner and CORE_SYNC_TOKEN boundary.
- The dashboard is a distinct projection workflow. It skips fork pull requests, explicitly checks out the repository default branch rather than the PR merge ref, and its script writes only to agent-ops. Its GITHUB_TOKEN contents:write grant is repository-wide rather than branch-scoped; issue/PR titles, labels, and branch names are untrusted data and must be escaped. It does not receive the sync token or execute PR-head code.
- If hosted-runner allocation fails, validation remains blocked. Do not silently route PR-controlled code to the persistent Windows runner or report an unexecuted check as passed.

## Reusable-workflow decision

No reusable workflow is introduced in this tranche. The validation workflow has one job and no second independent consumer of a reusable workflow interface. Extracting it now would add an input/output contract without demonstrated reuse. Deterministic regression behavior remains in versioned scripts under scripts/, invoked by the workflow. Revisit reusable workflows only when a second real caller appears or when a shared interface demonstrably removes duplication.

## Operational status

The migration to ubuntu-latest is implemented in the PR branch, but exact-head jobs returned runner_id 0 with no runner name and no executed steps. This is an allocation/environment failure before script execution. The available evidence does not identify whether Actions policy, billing/minutes, or another account setting is responsible. Owner action is required to inspect hosted-runner availability and rerun the exact-head checks.
