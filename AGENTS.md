# AGENTS.md — core-rules repository

## 1. Inherited Core Rules
This repository inherits the canonical CORE_RULES.md on the default branch. This file extends the universal rules with repository-local scope and verification. It may never weaken I-01 through I-10.

## 2. Authority and repository map
- CORE_RULES.md is the sole authority for universal invariants and execution discipline.
- This root AGENTS.md is the repository-local contract and authority for this repository's operating details.
- AGENTS.index.json is the explicit registry of nested contracts; it is an index, not a policy source.
- Nested AGENTS.md files may specialize only their declared directory scope and inherit this file plus CORE_RULES.md.
- README.md is descriptive; workflows are authoritative for their own executable configuration; templates are starter material; issues own live plans and correspondence.

## 3. Bounded nested-contract discovery
- Always read this root contract first.
- Read only nested contracts registered in AGENTS.index.json whose declared scope contains the target path, ordered from shallowest to deepest.
- Never recursively scan the repository for AGENTS.md files. The resolver checks only the target's ancestor chain and the explicit index.
- An AGENTS.md on the target's ancestor chain that is absent from the index is an error, not an implicit authority.
- Index paths must be repository-relative, normalized, non-traversing paths; each indexed file must exist and declare the root contract as its parent.
- Nested contracts cannot define Standing Approvals, change authority precedence, expand approvals, or weaken I-01 through I-10.
- If the index is malformed, a contract is missing, or scopes conflict, stop and report the specific error rather than guessing.

## 4. Correspondence and execution
- Use GitHub Issues as the sole planning DAG and correspondence channel; there is no special root issue or root-only comment restriction.
- Update the latest canonical agent-authored reply in place; never edit unmarked content.
- This repository has no proven trusted direct-write controller: use isolated branches and PRs, and do not write directly to `main`. Ordinary PR merges are pre-authorized once exact-head automated checks, independent verification, dependency/base validation, and the serialized merge gate pass; no mandatory human review is required. Protected changes and repository settings remain subject to I-10 owner approval.
- Keep CORE_RULES.md and this root AGENTS.md on main; nested contracts and index changes are reviewable through PRs.

### E-12 — Canonical integration queue

The sole live candidate-status and merge-gate authority for this repository is [issue #71 — Core-rules integration queue](https://github.com/Afthen/core-rules/issues/71). Linked planning issues own their bounded scope, invariants, dependencies, and exit criteria; by default each leaf issue maps to one PR delivering one coherent outcome under E-21. The queue records each candidate's owning issue, PR/branch/target/base, status, exact head, dependencies, readiness evidence, blocker/next transition, and merge-gate state. Same-outcome discoveries are absorbed into the issue; incidental findings stay in discussion; new issues require independently valuable outcomes. Exceptions must explain genuine inseparability or a real dependency stack. There is no single active-candidate slot and no fixed candidate concurrency cap. Multiple independent candidates may be `integration-ready` simultaneously; one reasoning agent works through task execution sequentially while deterministic CI, tests, and read-only checks may run concurrently when safe. Do not require peer-agent orchestration, write-set leases, or cross-agent coordination. Use `focused`, `draft`, `queued`, `blocked`, `integration-ready`, `merge-gate-held`, `merged`, or `withdrawn` according to actual state. The merge gate is target-specific and serialized: at most one mutation to a given target branch may be in flight. Immediately before a merge, re-fetch target and candidate refs, verify dependency order, complete diff, exact head, relevant changed-path/shared-interface conflicts, required automated checks, independent verification, and unresolved blocking discussions. Human review is optional, not a readiness condition. Protected changes still require I-10 approval. After the mutation, record its result and revalidate affected candidates against the new target head; invalidate stale evidence. Independent candidates must not wait on unrelated blockers; genuine dependencies/conflicts must be recorded. Re-fetch and update the queue body in place after material transitions; verify actual PR/base/head afterward. Queue state/readiness/gate position never grants I-10 approval or authorizes protected workflow/settings changes. This repository's lack of a trusted direct-write controller keeps direct main writes disabled locally.

## 5. Standing Approvals
Owner-edited only. The agent must never add or change entries. The owner explicitly authorized this specific entry through a direct prompt on 2026-12-05.

<!-- standing-approval: automatic-core-rules-snapshot-sync -->
- **Automatic CORE_RULES snapshot PR fan-out:** Standing approval for the canonical `.github/workflows/sync-rules.yml` workflow to publish the exact canonical `CORE_RULES.md` snapshot, identified by its source commit SHA and prefixed only with the generated source-provenance header, to source-specific non-default branches in the repositories listed in `repos.txt`; it may create, update, or reopen reviewable pull requests for those branches. This covers the narrowly scoped derived-file branch writes under I-10(d) and registered cross-repository fan-out under I-10(f). It does not authorize writes to target default branches, merges or auto-merge, edits to canonical `CORE_RULES.md`, `AGENTS.md`, or any `.github/workflows/` file, or changes to secrets, tokens, permissions, branch protection, or repository settings. Every target change remains a reviewable pull request.

## 6. Verification
- Governance contract: scripts/validate_governance.ps1
- Nested contract discovery: scripts/test-agent-contract-discovery.ps1
- Shell regressions: scripts/test-sync-pr-recovery.sh and scripts/test-dashboard-render.sh
- Run the complete governance workflow against the exact PR head.
