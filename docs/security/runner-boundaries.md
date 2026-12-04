# CI Runner Trust Boundaries

## Job classification

| Job | Runner | Trigger | Trust rationale |
|---|---|---|---|
| Governance Validation | GitHub-hosted `ubuntu-latest` | Push, same-repository PR, manual | Executes repository-controlled validator and regression scripts on an ephemeral runner. The only credential is the workflow token with `contents: read`; no repository secrets are passed. Fork PRs remain excluded by the job condition. |
| Self-hosted Runner Smoke Test | Persistent Windows x64 self-hosted runner | Push to `main`, manual dispatch from `main` | Operationally verifies the registered runner and its Git/GitHub CLI tools. It does not execute for pull requests, because PR-controlled workflow changes are untrusted code and must not run on a persistent machine. |
| Sync / Bootstrap | Existing release workflow boundary | Manual dispatch from canonical `main` | These workflows have cross-repository side effects and remain separately gated by the release environment and their existing token/target checks. This change does not move or broaden them. |

## Security constraints

- Do not add repository secrets to the hosted validation job.
- Keep the hosted validation token read-only and scoped to the current repository.
- Keep fork pull requests excluded while a token is supplied to scripts that execute PR-controlled content.
- Never run pull-request-controlled workflow code on the persistent self-hosted runner.
- The self-hosted smoke test is not a required code-validation substitute; it is a runner-health check on trusted main.
- Do not infer that hosted validation proves the self-hosted runner or downstream repositories are healthy.

## Verification boundary

The governance workflow downloads the exact event commit archive before running the validator and shell regression scripts. Its checks therefore apply to the PR head being evaluated. The self-hosted smoke workflow only executes on trusted default-branch pushes or an explicit dispatch from that branch.
