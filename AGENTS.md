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
- Use GitHub task/inbox issues for correspondence; never comment on a [MASTER PLAN] issue.
- Update the latest canonical agent-authored reply in place; never edit unmarked human-authored content.
- Work on isolated branches and PRs. Never write to main, merge, enable auto-merge, or alter settings without the required I-10 approval.
- Keep CORE_RULES.md and this root AGENTS.md on main; nested contracts and index changes are reviewable through PRs.

## 5. Standing Approvals
Owner-edited only. The agent must never add or change entries. No standing approvals are currently recorded.

## 6. Verification
- Governance contract: scripts/validate_governance.ps1
- Nested contract discovery: scripts/test-agent-contract-discovery.ps1
- Shell regressions: scripts/test-sync-pr-recovery.sh and scripts/test-dashboard-render.sh
- Run the complete governance workflow against the exact PR head.
