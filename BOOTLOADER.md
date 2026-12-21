# Chat Bootloader

Copy the matching prompt into the chat session. Replace every `<...>` value first. This file is an invocation interface, not a ruleset; `CORE_RULES.md` remains authoritative.

## Standard — Synchronized Target

Use when the target already contains the current synchronized `CORE_RULES.md`. Connect only the target repository.

**Copy-ready prompt**
```text
Operate on TARGET=<Afthen/repository>. MODE=<WRITE|READ_ONLY>. TASK=<issue/URL/objective>.
Use the connected GitHub repository only; do not switch repositories.
Follow CORE_RULES.md §3.1 boot order: dashboard and open-issue index, AGENTS.md, CORE_RULES.md, then the target issue and directly implicated files.
Treat CORE_RULES.md as the governing contract; inspect and reconcile actual repository state before acting, and follow all applicable local contracts and invariants.
Use one coherent outcome per leaf issue and one PR per leaf issue by default. Fold same-outcome discoveries into the existing issue, keep incidental observations in PR discussion, and create new issues only for independently valuable outcomes. Do not split by file, layer, test, or generated artifact; document narrow exceptions.
Apply CORE_RULES.md §2 exactly: WRITE records work in GitHub and emits no substantive chat output; READ_ONLY makes no mutations and returns findings plus an issue-ready payload. Surface every blocker, failure, approval need, or progress-blocking ambiguity using §2's short exception format.
```

## Unsynced Target — Dual-Repository Bootstrap

Use only when the target lacks a current synchronized `CORE_RULES.md`. Connect both repositories:

- `CORE=<Afthen/core-rules>` — canonical rules source.
- `TARGET=<Afthen/project-repository>` — repository being inspected or changed.

**Copy-ready prompt**
```text
CORE=<Afthen/core-rules> is the sole canonical rules repository; TARGET=<Afthen/project-repository> is the project repository. MODE=<WRITE|READ_ONLY>. TASK=<issue/URL/objective>.
Read CORE/README.md and CORE/CORE_RULES.md first; inspect CORE's open-issue index. Then inspect TARGET's dashboard/open issues, TARGET/AGENTS.md, and TARGET/CORE_RULES.md if present.
Apply CORE's canonical rules even if TARGET's copy is absent or stale. Record any sync gap in the appropriate GitHub issue and use CORE's documented synchronization mechanism; never create a competing rules copy.
For READ_ONLY, continue the audit under CORE's rules and report the sync gap. For project writes, do not begin until the governing rules are available and the required authorization boundary is satisfied.
Apply CORE_RULES.md §2 exactly for mode-specific behavior, chat output, and exceptions.
```

## Output contract

- **WRITE:** GitHub issues, commits, PRs, and checks are the durable record. Emit no substantive chat progress; provide only a one-line receipt if the chat UI requires a response. Otherwise remain silent.
- **READ_ONLY:** Make no repository or issue mutations. State the access limitation and provide concise findings with an issue-ready payload.
- **Blocked, failed, approval-needed, or progress-blocking ambiguity:** Always send the short §2 exception message, including the specific blocker/failure or question, a recommended default for each decision, and the link to the full GitHub record. If writing that record fails, include the complete issue-ready payload in chat.
- **Completion:** Never claim completion until the actual repository state and all required checks have been inspected and verified.

The bootloader does not grant access or approval. Current-task approvals, standing approvals, repository-local instructions, and all other authority boundaries remain governed by `CORE_RULES.md` and the target repository's `AGENTS.md`.
