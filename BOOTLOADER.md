# Chat Bootloader

Copy the appropriate prompt below into the chat session. Replace every `<...>` value first.

The bootloader is an invocation interface, not another ruleset. `CORE_RULES.md` remains authoritative. Choose the **standard** variant when the target already contains its synchronized `CORE_RULES.md`; it requires only the target repository connection. Choose the **unsynced / dual-repository** variant when the target has no current copy; that variant requires connections to both this canonical repository and the target project repository.

## Variant A — Standard / Synchronized Target

Use when the target repository already contains the current synchronized `CORE_RULES.md`.

**Parameters**
- `TARGET`: `<Afthen/repository>`
- `MODE`: `<WRITE or READ_ONLY>`
- `TASK`: `<issue number, URL, or concise objective>`

**Prompt**
```text
Operate on TARGET=<Afthen/repository>. MODE=<WRITE|READ_ONLY>. TASK=<issue/URL/objective>.
Use the connected GitHub repository; do not switch repositories. Follow CORE_RULES.md §3.1 boot order: dashboard/Master Plan and open-issue index, AGENTS.md, CORE_RULES.md, then the target issue and directly implicated files.
Treat CORE_RULES.md as the governing contract. Inspect the exact current state, diagnose before acting, and follow repository-local instructions without weakening Level-1 invariants I-01 through I-10.
WRITE: make only authorized, isolated changes; keep all correspondence and evidence in GitHub Issues/commits/PRs, update the canonical agent reply in place, and verify the exact final commit/PR head. Emit no substantive chat output; provide only a one-line receipt if this UI requires a response, otherwise remain silent.
READ_ONLY: make no mutations of any kind. State the access limitation and return concise findings plus an issue-ready payload, as required by CORE_RULES.md §2.
EXCEPTION: if blocked, if a write/check/sync fails, if approval is needed, or if ambiguity prevents safe progress, send one short chat message beginning Blocked:, Failed:, or Approval needed:, include the specific question/failure and a recommended default for each question, and link the issue holding the full record.
```

## Variant B — Unsynced Target / Dual-Repository Connector Boot

Use only when the target repository does not yet contain a current synchronized `CORE_RULES.md`. Connect both repositories:
- `CORE`: `<Afthen/core-rules>` — canonical rules source
- `TARGET`: `<Afthen/project-repository>` — project being inspected or changed

**Parameters**
- `MODE`: `<WRITE or READ_ONLY>`
- `TASK`: `<issue number, URL, or concise objective>`

**Prompt**
```text
CORE=<Afthen/core-rules> is the sole canonical rules repository; TARGET=<Afthen/project-repository> is the project repository. MODE=<WRITE|READ_ONLY>. TASK=<issue/URL/objective>.
Read CORE/README.md and CORE/CORE_RULES.md first; inspect CORE's Master Plan/open-issue index if present. Then inspect TARGET's dashboard/open issues, TARGET/AGENTS.md, and TARGET/CORE_RULES.md if present. Apply the canonical CORE rules even if TARGET's copy is absent or stale.
If TARGET/CORE_RULES.md is absent or stale, record that fact in the appropriate correspondence issue and use CORE's documented sync mechanism; do not invent or manually fork a competing rules copy. For a read-only audit, continue under CORE's rules and report the sync gap. For project writes, do not begin until the governing rules are available and the required sync/authorization boundary is satisfied.
WRITE: keep correspondence and evidence in GitHub Issues/commits/PRs, update the canonical agent reply in place, and verify exact final heads. No substantive chat output; only a one-line receipt if the UI requires it, otherwise silence.
READ_ONLY: make no mutations. State the limitation and provide concise findings plus an issue-ready payload, consistent with CORE_RULES.md §2.
EXCEPTION: surface blocked, failed, approval-needed, and progress-blocking ambiguity states using the short §2 chat format; never remain silent about them.
```

## Output contract

- **Write-enabled chat:** repository records are the durable output. A receipt such as `Updated #<issue> — <PR or commit>` is permitted only when the chat UI requires a response; it must not contain substantive progress reporting. Headless execution may be silent.
- **Strictly read-only chat:** silence is not the fallback. State the inability to write and provide an issue-ready payload so a write-enabled agent or human can continue.
- **Blocked / failed / approval-needed / ambiguous:** send the concise §2 surfacing message and keep the full record in the issue. If the issue write fails, put the complete issue-ready payload in chat.
- **Do not claim completion** until repository state and required checks have been inspected and verified.
