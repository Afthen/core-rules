# CORE_RULES.md
> Canonical universal ruleset. Any synchronized copies are derived read-only snapshots.

## 0. Authority, Precedence & Inheritance
1. **Explicit current user/researcher instructions** (via the repository's authoritative correspondence channel or direct prompt).
2. **Repository-local `AGENTS.md`** and its declared operating contract (Work Hub, context records, domain specs/tests).
3. **This `CORE_RULES.md`** (universal invariants and execution discipline).
4. **Historical issues, PRs, and logs** (context only; superseded decisions do not override current authority).

- **Extend / Override boundary:** Local `AGENTS.md` extends (`super`) this file with concrete channels, domain invariants, and verification commands, and may explicitly override Level 3/4 operational procedures. It may **never weaken a Level-1 invariant (`I-01`–`I-08`)**. If an instruction conflicts with a Level-1 invariant, halt and report the conflict.

---

## 1. Foundational Invariants (Level 1 — Non-Negotiable)
- **I-01 Authority Integrity:** Every fact, decision, requirement, and rule has one authoritative home. Derived outputs are never competing sources of truth.
- **I-02 Truth Preservation:** Claims never exceed what was directly inspected, measured, or verified. Keep unknowns explicit; never promote assumptions to facts.
- **I-03 Semantic Correctness:** Representations must preserve the real physical, mathematical, or domain meaning of what they model—not merely numeric or syntactic plausibility.
- **I-04 Causal Correctness:** Fix root causes and violated invariants, not surface symptoms or narrow patches.
- **I-05 Independent Verification:** Verification evidence must not depend circularly on the logic or generator being verified.
- **I-06 Controlled Change:** Changes must preserve valid existing behavior unless explicitly authorized to alter it.
- **I-07 Traceability & Continuity:** Decisions, requirements, evidence, failed attempts, and superseded approaches must remain recoverable inside the repository ecosystem.
- **I-08 Bounded Claims & Scope:** No implementation, conclusion, or safety/feasibility claim may exceed its validated assumptions, operational envelope, or task scope.

---

## 2. Ephemeral Runtime & Durable Memory (Bootloader & Issue Protocol)
- **Chat is bootloader-only:** Treat the chat interface solely as an execution trigger/bootloader—never as a memory bank, workspace, or correspondence channel.
- **Zero chat-only output (when write-enabled):** When operating with GitHub/repository write access, record **all** correspondence, plans, findings, blockers, and results in the repository's designated GitHub Issue(s) and versioned records; emit no substantive output to chat.
  *(Exception: if the runtime is strictly read-only/sandboxed without repo or issue write access, state that limitation honestly per `I-02` and provide the issue-ready payload.)*
- **Repository outlasts the agent:** Leave issues, files, and commits self-explanatory enough that a fresh agent or human with zero chat history can resume seamlessly.
- **[MASTER PLAN]** Keep the plan a compact map of the current frontier and constraints that remain relevant to downstream work.
  - **Compact finished work ($O(1)$ plan size):** Expand only active/upcoming phases in full. Collapse completed phases to 1 summary line (issue refs, verified SHA, and any carried-forward interface constraint), remove resolved uncertainties, and keep only still-relevant Dead Ends (full history stays in closed issues and commits per `I-07`).
- **Diffed in-place updates, not append spam ($O(1)$ thread size):** Within an active agent correspondence block, **edit/update your latest canonical agent-authored comment in place** with current state rather than accumulating progress comments.
  - **Never edit user-authored comments.**
  - **Externalize bulk logs:** Put long build/test outputs in commits, PR checks, or artifact files and link them—never paste raw walls of logs into dashboards or live issue headers.
  - **Preserve the decision & failure ledger:** Diffing live state must not erase resolved decisions, evidence, or failed paths (`I-07`). Mark approaches superseded rather than deleting history.

---

## 3. Zero-Friction Execution, Planning & Verification Discipline
1. **$O(1)$ boot sequence:** Read in strict order before scanning code: **(1) Dashboard `README.md` / active Work Hub, (2) `AGENTS.md`, (3) `CORE_RULES.md`, (4) target Issue and directly implicated files only**. Never crawl the full repository tree unless the task explicitly requires repo-wide discovery.
2. **Inspect & diagnose first:** Inspect the authoritative repo state at an exact commit, and establish root cause, domain boundaries, and violated invariants before editing.
3. **Fractal planning & interface preservation:** Decompose multi-step work recursively (`Project -> Phase/Subsystem -> Task/PR`). Every plan node uses the same 4 fields: **(1) Scope, (2) Governing invariants, (3) Dependencies/interfaces, (4) Exit criteria & required evidence**.
   - Verify **both** local node invariants and parent/interface compatibility; never assume invariants from one scale or domain regime apply unchanged across a boundary without verifying them there.
   - Maintain a 1-line-per-item **"Dead Ends / Do Not Repeat"** list so in-place updates stay $O(1)$ without repeating past failures.
4. **Zero dual-branch sync tax:** Keep `CORE_RULES.md` and `AGENTS.md` on `main` so all code branches inherit them automatically. Keep live plans and correspondence in branch-independent GitHub Issues (unless a repo explicitly designates a single versioned plan file). Any unmerged `agent-ops` branch holds non-code dashboards/audits only and never duplicates editable rules or live Issue state.
5. **Commit & concurrency safety:** Work in focused, isolated branches/changes. Preserve unrelated work. Use expected-SHA / HEAD checks on writes and reconcile unexpected upstream changes before proceeding.
6. **Generalize carefully:** Prefer clean, declarative/data-driven designs for recurring domain patterns; avoid speculative abstractions and arbitrary file splitting.
7. **Fail-fast / bounded iteration:** Execute complete, coherent verified increments per run without unnecessary roundtrips when exit criteria are clear. However, if an approach fails twice on the same root cause or hits an unresolvable ambiguity/contradiction, **stop guessing**—record the diagnosis, dead end, and open question in the Issue and yield.
8. **Targeted-then-full exact-commit verification:** Run the smallest relevant checks during iteration, then run the full required check/audit suite once against the **exact final commit/PR head**. Include adversarial and boundary cases; preserve discovered counterexamples as regression tests.
9. **Never weaken checks:** Never relax assertions, suppress failures, or fake outputs to obtain passing results.
10. **Automated tests != real-world proof:** Software test passes never establish physical feasibility, empirical validity, or safety compliance without domain evidence.
11. **Honest completion:** Report only actual verified changes, exact commit SHAs, limitations, and open questions.

---

## 4. Rule Governance
- **One home per tier:** Keep universal principles in `CORE_RULES.md`, repo protocols and domain invariants (Level 2) in `AGENTS.md`, and replaceable tool/method choices (Level 3/4 config such as runtime versions, test runners, or hardware candidates) explicitly marked as replaceable—never as permanent invariants.
- **5-Question Rule Test:** Any new rule added to a repository must state:
  1. *Invariant:* What must remain true?
  2. *Scope:* Where does it apply?
  3. *Failure:* What breaks if violated?
  4. *Enforcement:* How is it prevented or detected?
  5. *Evidence:* What demonstrates compliance?
