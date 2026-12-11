<!-- MASTER PLAN INVARIANT: Recursive root; body-only and zero comments. Exactly one body-only root per merge candidate. Do NOT post comments on this issue.
     The hierarchy is recursively linked through child GitHub Issues; every planning node owns its current body.
     Structural parent links are single-owner and acyclic; dependency/reference links are non-owning.
     All correspondence belongs in child/task/[INBOX] issue threads. Re-fetch before every in-place update. -->

# [MASTER PLAN] <Merge Candidate Name>

## 0. Scope & Authoritative Contract
- **Merge Candidate:** `<One independently scoped PR/merge unit; identify branch/PR when known>`
- **Objective:** `<Bounded candidate goal>`
- **Parent Objective / Plan:** `<Optional link to an existing higher-level objective; do not create a repository-wide parent plan solely for grouping>`
- **Governing invariants:** `CORE_RULES.md` (`I-01`–`I-10`) + `AGENTS.md` (`D-01`..)
- **Dependencies / Interfaces:** `<External systems, candidate PR/branch, prerequisites, and non-owning dependency links>`
- **Exit Criteria & Evidence:** `<Evidence required for this candidate to be complete>`

### End-use contract (required; governed by E-19)
- **Intended beneficiary:** `<Owner, user, team, or downstream project that benefits>`
- **Intended real-world activity:** `<What the beneficiary should actually do; name the activity, not the tool>`
- **Desired outcome:** `<Observable result the activity is intended to produce>`
- **Current end-use status:** `<not-yet-usable | blocked | in-use | not-applicable>`
- **End-use evidence / rationale:** `<For in-use: specific activity performed and outcome signal; not-yet-usable: missing prerequisite and readiness criterion; blocked: blocker and required event/person; not-applicable: why end-use is outside scope. Do not use generic attestations.>`
- **Observed friction:** `<What prevents, slows, or degrades the intended activity; or none observed with basis>`
- **Next end-use action:** `<Smallest next action to perform/observe the activity, remove its blocker, or satisfy a justified prerequisite>`

Meaningful use is the beneficiary performing the intended activity—not merely opening the product, demonstrating it, running tests, or generating deliverables. A mock/simulated exercise counts as use when rehearsal/training is itself the intended activity, but its evidence must remain explicitly labeled as simulated and cannot establish field validation. For infrastructure, name the downstream beneficiary and downstream activity/outcome. Do not force use before the product is usable or when access, safety, or external dependencies genuinely block it; state the reason and next trigger/action. Do not invent build/use ratios, deadlines, usage quotas, telemetry, or daily logs.
- **Intended beneficiary:** `<Who or what ultimately benefits; identify downstream beneficiaries for enabling infrastructure>`
- **Intended real-world activity:** `<The actual work, behavior, or decision this project exists to enable>`
- **Desired outcome:** `<Observable result of that activity; do not substitute artifact completion>`
- **Current end-use status & evidence:** `<Meaningful use with concrete evidence | not-yet-usable with reason | blocked with dependency | not-applicable with rationale; distinguish tests, demos, and simulations>`
- **Observed friction / blocker:** `<What actual use reveals, or the concrete reason use has not occurred>`
- **Next outcome-advancing action:** `<Perform the activity, remove its blocker, or make the smallest justified enabling improvement>`

## 1. Outcome-first / End-use Contract (E-19)
Keep the beneficiary, real activity, and desired outcome ahead of the system built to enable them. Update the end-use evidence and friction as the project progresses; actual use informs subsequent development. Tests establish only tested technical properties; opening or demoing a product establishes operability, not meaningful use. Label rehearsals and simulations accurately.

Valid states are `not-yet-usable`, `blocked`, and `not-applicable`, each with a concrete rationale and next transition. Do not force premature/unsafe use, impose build/use ratios or quotas, or treat infrastructure completion as the downstream outcome. If repeated development advances while meaningful use remains absent or displaced, reassess optional infrastructure work and prioritize the intended activity, its actual blocker, or the smallest change that materially enables it.

## 2. Recursive Issue Hierarchy
The hierarchy is a graph of issue references with a single-owner, acyclic structural parent-child relation. Every planning node (root or child) uses the same four-field body schema: **Scope; Governing invariants; Dependencies / Interfaces; Exit Criteria & Evidence**. A node may be a leaf or recursively own child issues. Create child issues only when decomposition materially improves bounded ownership, verification, or coordination.
- [ ] **Child issue:** [#<issue-number> — <title>](<issue-url>)
  - **Structural role:** Canonical child of this root (not an independent Master Plan).
  - **Child body schema:** The child issue body repeats all four fields and may recursively link its own children.
  - **Dependencies / References:** Any cross-cutting issue links are non-owning; they do not establish a second structural parent.
  - **Parent reconciliation:** This root must verify the child's evidence against this root's exit criteria and interfaces before marking the root complete.

For a bounded single-PR candidate, this root issue may be a single leaf with no child issues. Do not invent phases or children merely to fill the template. When decomposition is warranted, create one child issue per independently bounded scope and link it here; deeper decomposition belongs in that child's body, not copied into this root.

## 3. Child Planning Issue Body Starter
Use this starter for each child planning issue. The child body must link back to its one canonical structural parent; the parent must also list the child. Keep dependency/reference links separate from structural ownership.

- **Canonical structural parent:** [#<parent-issue-number> — <parent-title>](<parent-issue-url>)
- **Scope:** `<This node's bounded responsibility and outcome>`
- **Governing invariants:** `<Inherited rules plus local invariants>`
- **Dependencies / Interfaces:** `<Prerequisites, affected interfaces, and explicitly non-owning dependency/reference links>`
- **Exit Criteria & Evidence:** `<Observable evidence that this node is complete>`

### Recursive children
- [ ] [#<child-issue-number> — <child-title>](<child-issue-url>) — `<bounded child scope>`

If this node is a leaf, omit the recursive children list. If it has children, reconcile each child's evidence against this node's own exit criteria before marking this node complete.

## 4. Dead Ends / Do Not Repeat (O(1) Ledger)
- `<Attempt -> Failed because X (ref #issue / commit)>`

## 5. Open Uncertainties
- `<Unresolved question / assumption>`
