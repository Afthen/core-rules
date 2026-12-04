# AGENTS.md — scripts

## Scope
Applies only to files under scripts/ and inherits the root AGENTS.md and CORE_RULES.md.

## Local contract
- Keep scripts dependency-light and deterministic where practical.
- A behavior change requires a direct regression test, including the previously failing path and a negative/boundary case.
- Never embed credentials, registered target identifiers, or secrets in scripts.
- Scripts must fail visibly on missing prerequisites and propagate non-zero exit codes.
- Do not relax governance assertions to accommodate a failing implementation.

## Verification
Run the directly affected script tests and the full governance validation workflow at the exact PR head.
