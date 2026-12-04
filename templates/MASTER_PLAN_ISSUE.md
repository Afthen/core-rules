<!-- MASTER PLAN INVARIANT: Exactly one body-only structural map per merge candidate. Do NOT post comments on this issue.
     This issue is the root of this candidate's proportional phase/task hierarchy, not a repository-wide parent plan.
     All correspondence belongs in task/[INBOX] issues. Re-fetch this latest body immediately
     before applying minimal in-place updates. -->

# [MASTER PLAN] <Merge Candidate Name>

## 0. Scope & Authoritative Contract
- **Merge Candidate:** `<One independently scoped PR/merge unit; identify branch/PR when known>`
- **Objective:** `<Bounded candidate goal>`
- **Parent Objective / Plan:** `<Optional link to an existing higher-level objective; do not create a repository-wide parent plan solely for grouping>`
- **Governing Invariants:** `CORE_RULES.md` (`I-01`–`I-10`) + `AGENTS.md` (`D-01`..)
- **Exit Criteria:** `<Evidence required for this candidate to be complete>`

## 1. Hierarchical Breakdown (4-Field Fractal Nodes)
Use the depth required by the candidate's risk and coupling. For a bounded single-PR candidate, this root scope and its exit criteria may be sufficient; do not invent phases or child issues.
- [ ] **Phase 1 — `<Name, only when decomposition is warranted>`**
  - **Scope:** `<...>`
  - **Invariants:** `<Local + inherited + interface check>`
  - **Dependencies / Interfaces:** `<...>`
  - **Exit Criteria & Evidence:** `<...>`
  - Child issues:
    - [ ] `#<issue-number>` — `<1-line task scope>`

## 2. Dead Ends / Do Not Repeat (O(1) Ledger)
- `<Attempt -> Failed because X (ref #issue / commit)>`

## 3. Open Uncertainties
- `<Unresolved question / assumption>`
