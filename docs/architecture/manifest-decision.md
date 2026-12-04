# Governance Manifest Decision

**Disposition: no additional manifest is justified by the current repository state.**

This is a decision record, not a second policy or configuration source. Revisit only when a concrete drift defect demonstrates that an additional canonical data file would reduce total authority duplication.

## Inventory

| Fact / data | Current authoritative home | Other appearances | Decision |
|---|---|---|---|
| Universal rules, precedence, approval gates, invariants | `CORE_RULES.md` | README, bootloader, templates, validator assertions | Keep policy in CORE_RULES; other files explain, specialize within bounds, or verify it. Do not mirror policy into a manifest. |
| Registered downstream repository identifiers | `repos.txt` | Workflows read the registry; validator checks its syntax and uniqueness | Keep `repos.txt` as the sole operational registry. It already is the manifest for this one data class. |
| Workflow triggers, runner labels, permissions, dispatch inputs, environments | Each workflow YAML file | Validator checks safety-critical behavior | The workflow itself is authoritative. A second workflow manifest would duplicate executable configuration. |
| Starter project contract | `templates/AGENTS.md` | README describes its role; validator checks required safeguards | Template remains the authoritative starter artifact; README is descriptive. |
| Master Plan issue structure | Live Master Plan issue body when present; template is only a starter | Bootloader and validator describe/enforce the protocol | Do not put mutable issue state in a repository manifest. |
| Dashboard rendering behavior | `templates/update-dashboard.yml` | Static signpost and regression tests | Workflow owns behavior; tests independently exercise important behavior. |
| Level-1 invariant count and enforcement map | `CORE_RULES.md` | Validator derives the maximum ID and checks enforcement rows; template references the range | These are checks over the source, not independent copies. Keep the derivation. |
| Adversarial evaluation cases | `evals/adversarial-cases.md` | Validator checks count/shape; run records live under `evals/runs` | Evaluation corpus and run records have distinct responsibilities; no additional manifest is needed. |

## Rationale

A manifest is useful when multiple consumers need the same machine-readable fact and there is no suitable authoritative source. The current repository already has clear homes for its actual structured data:

- `CORE_RULES.md` owns universal policy.
- `repos.txt` owns the explicit downstream target registry.
- Individual workflow files own their executable configuration.
- Templates own starter content.
- Live issues own mutable plans and correspondence.
- Evaluation files own cases and evidence.

A general-purpose manifest would either duplicate these facts (creating another authority) or merely point at their existing homes (adding indirection without reducing drift). The validator's repeated assertions are enforcement projections, not configuration that should be moved into a manifest.

## Accepted follow-up

The validator and structural-validation work may consume the authoritative files directly through shared parsing/assertion helpers. Any future extraction must identify a specific repeated operational datum, show at least two independent consumers, and demonstrate that the new source removes rather than relocates duplication.

## Reconsideration trigger

Reopen this decision only when:
1. A demonstrated drift bug cannot be prevented by deriving from an existing authority.
2. At least two independent consumers need the same structured datum.
3. A proposed schema has one owner, explicit consumers, and negative drift tests.
4. The change does not copy universal policy out of `CORE_RULES.md` or target identifiers out of `repos.txt`.
