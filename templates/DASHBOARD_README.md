# <Project Name>

- **Candidate plan roots:** See [GitHub Issues](../../issues). Each merge candidate has exactly one body-only, zero-comment `[MASTER PLAN]` root. Its recursive child-issue hierarchy and each node's current plan remain in their respective issue bodies. The dashboard lists roots as a flat, read-only index; it does not render a competing hierarchy. Structural parent links are single-owner and acyclic; dependency links are non-owning.
- **Task Execution:** Use linked task issues for bounded implementation work, dependencies, evidence, and blockers. Use `[INBOX]` issues for correspondence that does not belong in a Master Plan.
- **Operating Contract:** [`AGENTS.md`](./AGENTS.md) defines repository-local instructions; [`CORE_RULES.md`](./CORE_RULES.md) contains universal rules.
- **Generated Status View:** If enabled, the `agent-ops` branch README projects live issue and pull-request metadata. It is a read-only status projection, not a source of instructions or policy; issue bodies and comments remain in GitHub Issues.
