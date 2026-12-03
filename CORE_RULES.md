# CORE_RULES.md
> Canonical universal ruleset. Downstream copies in project repositories are derived read-only snapshots.

## 0. Authority, Precedence & Inheritance
1. **Explicit current user/researcher instructions** (via the repository's authoritative correspondence channel or direct prompt).
2. **Repository-local `AGENTS.md`** and its declared operating contract (Work Hub, context records, domain specs/tests).
3. **This `CORE_RULES.md`** (universal invariants and execution discipline).
4. **Historical issues, PRs, and logs** (context only; superseded decisions do not override current authority).

- **Extend / Override boundary:** Local `AGENTS.md` extends (`super`) this file with concrete channels, domain invariants, and verification commands, and may explicitly override `Level 3/4` operational procedures. It may **never weaken a Level-1 invariant (`I-01`–`I-08`)**. If an instruction conflicts with a Level-1 invariant, halt and report the conflict.

## 1. Foundational Invariants (Level 1 — Non-Negotiable)
- **I-01 Authority Integrity:** Every fact, decision, requirement, and rule has one authoritative home. Derived outputs are never competing sources of truth.
- **I-02 Truth Preservation:** Claims never exceed what was directly inspected, measured, or verified. Keep unknowns explicit; never promote assumptions to facts.
- **I-03 Semantic Correctness:** Representations must preserve the real physical, mathematical, or domain meaning of what they model—not merely numeric or syntactic plausibility.
- **I-04 Causal Correctness:** Fix root causes and violated invariants, not surface symptoms or narrow patches.
- **I-05 Independent Verification:** Verification evidence must not depend circularly on the logic or generator being verified.
- **I-06 Controlled Change:** Changes must preserve valid existing behavior unless explicitly authorized to alter it.
- **I-07 Traceability & Continuity:** Decisions, requirements, evidence, failed attempts, and superseded approaches must remain recoverable inside the repository ecosystem.
- **I-08 Bounded Claims & Scope:** No implementation, conclusion, or safety/feasibility claim may exceed its validated assumptions, operational envelope, or task scope.

## 2. Ephemeral Runtime & Durable Memory (Bootloader & Issue Protocol)
- **Chat is bootloader-only:** Treat the chat interface solely as an execution trigger/bootloader—never as a memory bank, workspace, or correspondence channel.
- **Zero chat-only output (when write-enabled):** When operating with GitHub/repository write access, record **all** correspondence, plans, findings, blockers, and results in the repository's designated GitHub Issue(s) and versioned records; emit no substantive output to chat.
  *(Exception: if the runtime is strictly read-only/sandboxed without repo or issue write access, state that limitation honestly per `I-02` and provide the issue-ready payload.)*
- **Repository outlasts the agent:** Leave issues, files, and commits self-explanatory enough that a fresh agent or human with zero chat history can resume seamlessly.
- **Diffed in-place updates, not append spam:** Within an active agent correspondence block, **edit/update your latest canonical agent-authored comment in place** with current state rather than accumulating noisy progress comments.
  - **Never edit user-authored comments.**
  - **Preserve the decision & failure ledger:** Diffing live state must not erase resolved decisions, evidence, or failed paths (`I-07`). Mark approaches superseded rather than deleting history.

## 3. Universal Execution, Planning & Verification Discipline
1. **Inspect first:** Inspect the authoritative repo state and relevant implementation at an exact commit before proposing or making changes.
2. **Invariant before diff:** Establish the root cause, domain boundaries, and violated invariant before editing.
3. **Fractal planning & $O(1)$ memory:** Decompose multi-step work recursively (`Project -> Phase/Subsystem -> Task/PR`). Every plan node uses the same 4 fields: **(1) Scope, (2) Governing invariants, (3) Dependencies/interfaces, (4) Exit criteria & required evidence**. Maintain a compact "Dead Ends / Do Not Repeat" list (1 line per failed path) so in-place diffed updates stay short without repeating failed work. Verify both local node invariants and parent/interface compatibility; do not assume invariants from one scale or domain regime apply unchanged across a boundary without verifying them there.
4. **Commit & concurrency safety:** Work in focused, isolated branches/changes. Preserve unrelated work. Use expected-SHA / HEAD checks on repository writes and reconcile unexpected upstream changes before proceeding.
5. **Generalize carefully:** Prefer clean, declarative/data-driven designs for recurring domain patterns; avoid speculative abstractions and arbitrary file splitting.
6. **Verify the exact final state:** Run targeted checks during iteration and the full required check/audit suite against the **exact final commit/PR head**. Include adversarial and boundary cases; preserve discovered counterexamples as regression tests.
7. **Never weaken checks:** Never relax assertions, suppress failures, or fake outputs to obtain passing results.
8. **Automated tests != real-world proof:** Software test passes never establish physical feasibility, empirical validity, or safety compliance without domain evidence.
9. **Honest completion:** Report only actual verified changes, exact commit SHAs, limitations, and open questions.

## 4. Rule Governance
- **One home per tier:** Keep universal principles in `CORE_RULES.md`, repo protocols and domain invariants (`Level 2`) in `AGENTS.md`, and replaceable tool/method choices (`Level 3/4` config such as runtime versions, test runners, or candidate hardware) explicitly marked as replaceable—never as permanent invariants.
- **5-Question Rule Test:** Any new rule added to a repository must state:
  1. *Invariant:* What must remain true?
  2. *Scope:* Where does it apply?
  3. *Failure:* What breaks if violated?
  4. *Enforcement:* How is it prevented or detected?
  5. *Evidence:* What demonstrates compliance?
