$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

function Read-RequiredFile([string] $relativePath) {
    $path = Join-Path $root $relativePath
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Required file is missing: $relativePath"
    }
    return [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
}

. (Join-Path $PSScriptRoot 'governance-assertions.ps1')
. (Join-Path $PSScriptRoot 'rule-overrides.ps1')

$core = Read-RequiredFile 'CORE_RULES.md'

foreach ($phrase in @(
    'Treat feature requests and bug reports as evidence of intent, constraints, desired outcomes, or observed failures—not as implementation instructions.',
    'the system''s governing model determines the correct change',
    'extend the smallest underlying model or capability',
    'ordinary composition and the system''s existing rules',
    'not a special accommodation layered on top',
    'request-shaped branches, flags, constants, exceptions, or workarounds',
    'real domain rule or external contract',
    'relevant adjacent or unrequested cases',
    'not a mandate for indirection, abstraction, generalized frameworks, or broad refactoring',
    'smallest change that is intrinsically correct'
)) {
    Require-Contains $core $phrase "E-06 model-first implementation contract missing: $phrase"
}
$readme = Read-RequiredFile 'README.md'
$bootloader = Read-RequiredFile 'BOOTLOADER.md'
$agents = Read-RequiredFile 'templates/AGENTS.md'
$rootAgents = Read-RequiredFile 'AGENTS.md'
$agentsIndexTemplate = Read-RequiredFile 'templates/AGENTS.index.json'
$agentsIndex = Read-RequiredFile 'AGENTS.index.json'
$agentContractTests = Read-RequiredFile 'scripts/test-agent-contract-discovery.ps1'
$dashboard = Read-RequiredFile 'templates/DASHBOARD_README.md'
$master = Read-RequiredFile 'templates/MASTER_PLAN_ISSUE.md'
$dashWorkflow = Read-RequiredFile 'templates/update-dashboard.yml'
$bootstrap = Read-RequiredFile '.github/workflows/bootstrap-repo.yml'
$sync = Read-RequiredFile '.github/workflows/sync-rules.yml'
$runner = Read-RequiredFile '.github/workflows/runner-smoke-test.yml'
$runnerBoundary = Read-RequiredFile 'docs/runner-boundary.md'
$validation = Read-RequiredFile '.github/workflows/governance-validation.yml'
$repos = Read-RequiredFile 'repos.txt'
$evals = Read-RequiredFile 'evals/adversarial-cases.md'
$evalProtocol = Read-RequiredFile 'evals/measurement-protocol.md'
$syncRecovery = Read-RequiredFile 'scripts/reopen-existing-sync-pr.sh'
$syncRecoveryTests = Read-RequiredFile 'scripts/test-sync-pr-recovery.sh'
$syncTargetSelector = Read-RequiredFile 'scripts/select-sync-targets.sh'
$standingApprovalValidator = Read-RequiredFile 'scripts/validate-sync-standing-approval.sh'
$syncPreflightTests = Read-RequiredFile 'scripts/test-sync-preflight.sh'
$workflowFiles = Get-ChildItem -LiteralPath (Join-Path $root '.github/workflows') -File
$syncTargetScript = Read-RequiredFile 'scripts/sync-target.sh'
$syncTargetTests = Read-RequiredFile 'scripts/test-sync-target-selection.sh'
$dashboardTest = Read-RequiredFile 'scripts/test-dashboard-render.sh'
$dashboardNoticeTest = Read-RequiredFile 'scripts/test-dashboard-notice.sh'
$dashboardEscapeTest = Read-RequiredFile 'scripts/test-dashboard-escaping.sh'
$dashboardRetryTest = Read-RequiredFile 'scripts/test-dashboard-retry.sh'
$structureValidator = Read-RequiredFile 'scripts/validate-structure.ps1'
$structureTests = Read-RequiredFile 'scripts/test-structure-validation.ps1'
$structureLibrary = Read-RequiredFile 'scripts/workflow-structure.ps1'

Require-Contains $readme 'Concrete external project owner/name identifiers belong only in `repos.txt`' 'README must document the external identifier boundary.'
Require-Contains $readme '[`BOOTLOADER.md`](BOOTLOADER.md)' 'README must link to the canonical bootloader.'
Require-Contains $readme 'Choose repository visibility deliberately.' 'README must distinguish intentionally public projects from repositories that must remain private.'
Require-NotContains $readme 'Keep every repository private' 'README must not impose a universal private-visibility rule that conflicts with registered public projects.'
Require-Contains $readme 'only the target repository connection is needed' 'README must explain the standard boot path.'

foreach ($phrase in @(
    'Standard — Synchronized Target',
    'Unsynced Target — Dual-Repository Bootstrap',
    'MODE=<WRITE|READ_ONLY>',
    'issue-ready payload',
    'one-line receipt',
    'Blocked, failed, approval-needed, or progress-blocking ambiguity',
    'sole canonical rules repository',
    'never create a competing rules copy'
)) {
    Require-Condition ($bootloader.IndexOf($phrase, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) "Bootloader contract missing: $phrase"
}
Require-Contains $bootloader 'Connect both repositories:' 'Unsynced variant must explicitly require both repository connections.'
Require-Contains $bootloader 'READ_ONLY makes no mutations' 'Read-only mode must prohibit mutations.'
Require-Contains $bootloader 'Otherwise remain silent' 'Write-enabled bootloader must permit silence when the chat UI does not require a receipt.'

$registeredTargets = @()
foreach ($raw in ($repos -split '\r?\n')) {
    $line = ($raw -split '#', 2)[0].Trim()
    if ($line) {
        $parts = @($line -split '\s+')
        Require-Condition ($parts.Count -eq 1) "Registry entries must be PR-only and contain one owner/repo value: $line"
        Require-Condition ($parts[0] -match '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$') "Invalid owner/repo entry: $($parts[0])"
        $registeredTargets += $parts[0]
    }
}
Require-Condition ($registeredTargets.Count -gt 0) 'repos.txt must register at least one project repository.'
Require-Condition (@($registeredTargets | Select-Object -Unique).Count -eq $registeredTargets.Count) 'repos.txt must not contain duplicate targets.'
Require-NotContains $repos 'auto-merge' 'Registry documentation must not advertise the retired auto-merge syntax.'

$trackedFiles = Get-ChildItem -LiteralPath $root -File -Recurse -Force
foreach ($file in $trackedFiles) {
    $relative = $file.FullName.Substring($root.TrimEnd([System.IO.Path]::DirectorySeparatorChar).Length + 1).Replace('\', '/')
    if ($relative -eq 'repos.txt') { continue }
    $content = [System.IO.File]::ReadAllText($file.FullName, [System.Text.Encoding]::UTF8)
    foreach ($target in $registeredTargets) {
        Require-Condition (-not $content.Contains($target)) "External target $target is hard-coded outside repos.txt: $relative"
    }
}

for ($i = 1; $i -le 10; $i++) {
    $id = 'I-{0:D2}' -f $i
    Require-Condition ($core.Contains($id)) "Missing foundational invariant $id."
}

foreach ($phrase in @(
    'I-09 Instruction Sources',
    'I-10 Reversibility & Approval',
    'approval-gated action',
    'Standing approvals never cover (c) or any (d) action except the following narrowly bounded derived-snapshot case',
    'Surfacing exception',
    '`Blocked:`',
    '`Failed:`',
    '`Approval needed:`',
    'a recommended default for each question',
    'Edit only comments that carry the agent marker',
    'Enforcement map'
)) {
    Require-Condition ($core.IndexOf($phrase, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) "Core security/surfacing contract missing: $phrase"
}
Require-Contains $core '<!-- authored-by:assistant | canonical-reply -->' 'Core must define the canonical-reply marker.'
Require-Condition ($core.Contains('routing annotation, not authentication or a signature')) 'I-09 must state that agent markers are not authentication.'
Require-Condition ($core.Contains('marker absence and the shared GitHub actor do not independently verify human authorship')) 'I-09 must not treat unmarked shared-account comments as verified authorship.'
Require-Condition ($core.Contains('whose human authorship and intent are independently clear under I-09')) 'Authority precedence must qualify unmarked shared-account instructions.'
Require-Condition ($core.Contains('not verified agent-authored and never edit it')) 'M-07 must not misrepresent unmarked comments as authenticated human authorship.'
Require-Condition ($core.Contains('owner must confirm it directly')) 'I-10 approval must require direct owner confirmation under the shared-account model.'
Require-Condition ($readme.Contains('unmarked owner-account content is only a candidate instruction')) 'README must not treat an unmarked shared-account comment as authenticated human authorship.'
Require-Condition (-not $readme.Contains('unmarked owner-account items are treated as human')) 'README must not claim marker absence proves human authorship.'
$declaredIds = @()
foreach ($match in [regex]::Matches($core, '(?m)^\s*(?:\d+\.\s+|[-*]\s+)\*\*((?:[A-Z]-\d{2})|I-\d{2})\s+')) {
    $declaredIds += $match.Groups[1].Value
}
Require-Condition ($declaredIds.Count -eq @($declaredIds | Select-Object -Unique).Count) 'Stable rule IDs must be unique.'
foreach ($prefix in @('A', 'M', 'E', 'G')) {
    $namespaceIds = @($declaredIds | Where-Object { $_.StartsWith($prefix + '-') })
    Require-Condition ($namespaceIds.Count -gt 0) "Stable rule namespace missing: $prefix."
}
Require-Contains $core 'IDs are never silently reused' 'Core must define stable rule ID lifecycle.'
foreach ($id in @('M-08', 'M-09', 'E-14', 'E-15', 'E-16', 'E-17', 'E-18', 'E-19')) {
    Require-Condition ($core -match ('(?m)^\|\s*' + [regex]::Escape($id) + '\s*\|')) "Enforcement map missing a row for $id."
}
foreach ($phrase in @(
    'M-08 — Single-agent execution boundary',
    'M-09 — Self-documenting artifacts and execution records',
    'The work explains itself',
    'Execution history is preserved alongside the work',
    'Do not create a separate progress journal',
    'E-16 — Interruption-safe execution checkpoints and restart recovery',
    'after every meaningful decision or scope/priority change',
    'Never proceed through more than one bounded, independently verifiable increment',
    'Checkpoint contents',
    'A fresh or rebooted agent must follow E-01',
    'Do not create a competing Master Plan, duplicate status index, or generic handoff document',
    'Exactly one reasoning/execution agent',
    'Do not spawn, delegate to, or depend on sub-agents',
    'E-14 — Level 2 default; outcome-driven adaptive execution',
    'Level 2 is the default operating mode',
    'plans and implementation sequences are provisional working models',
    'E-15 — Selected, bounded Level 3 initiative',
    'proactive queue/plan/issue/PR reconciliation',
    'do not silently expand scope or displace higher-priority work',
    'Deterministic scheduled automation',
    'E-17 — Bounded, evidence-led implementation and verification loop',
    'smallest isolated fixture or probe',
    'Dependency-aware feedback',
    'Targeted iteration checks are a feedback strategy, not a replacement for verification',
    'complete required suite once under E-08',
    'Iteration count, corrective churn, elapsed time',
    'Never reward speed at the expense of semantic correctness'
)) {
    Require-Contains $core $phrase "Agent-native execution contract missing: $phrase"
}
Require-Contains $core '**Invariant:** The intended beneficiary, real activity, and desired outcome remain ahead of the tools' 'E-19 must state outcome primacy explicitly.'
Require-Contains $core '**Scope:** Applies to projects, products, research, internal infrastructure, automation, and governance work.' 'E-19 must state its scope explicitly.'
Require-Contains $core '**Failure:** Development repeatedly advances while meaningful end-use remains absent or displaced' 'E-19 must state its failure condition explicitly.'
Require-Condition ($core -match '(?m)^\| E-19 \| .+ \| .+ \|
Require-Contains $core '**Failure:** Violations cause production artifacts to become the experiment' 'E-17 must state the failure condition explicitly.'
Require-Condition ($core -match '(?m)^\| E-17 \| .+ \| .+ \|$') 'E-17 enforcement map must state both enforcement and observable evidence.'
Require-Contains $agents 'Level-1 invariant IDs I-01 through I-10 are forbidden targets.' 'Local override metadata must forbid Level-1 invariant targets.'
Require-Contains $rootAgents '### E-12 — Canonical integration queue' 'Core-rules AGENTS.md must define its canonical E-12 queue.'
Require-Contains $rootAgents 'There is no single active-candidate slot and no fixed candidate concurrency cap.' 'Core-rules queue must permit multiple integration-ready candidates without an arbitrary cap.'
Require-Contains $rootAgents 'at most one mutation to a given target branch may be in flight' 'Core-rules queue must serialize mutations to a shared target branch.'
Require-Contains $rootAgents 'Multiple independent candidates may be `integration-ready` simultaneously' 'Core-rules queue must distinguish candidate readiness from the serialized merge gate.'
Require-Contains $core 'E-12 — Dependency-aware multi-candidate integration' 'Universal E-12 must define multiple integration candidates.'
Require-Contains $core 'Serialize actual merges/writes to a shared target branch' 'Universal E-12 must serialize target-branch mutations.'
Require-Contains $core 'E-13 — Dependency-aware stacked pull requests' 'Universal E-13 stacked-PR contract must remain present.'
Require-NotContains $core 'Single active integration slot' 'Universal rules must not retain the retired single-candidate integration restriction.'
Require-Contains $rootAgents 'Queue state/readiness/gate position never grants I-10 approval' 'Core-rules queue must preserve I-10 approval boundaries.'
Require-Contains $readme 'Canonical live work queue' 'README must link to the canonical live integration queue.'
Test-RuleOverrideTable $core $agents
Test-DomainRuleIdentifiers $agents

$highest = 0
foreach ($match in [regex]::Matches($core, '\*\*I-(\d\d) ')) {
    $value = [int]$match.Groups[1].Value
    if ($value -gt $highest) { $highest = $value }
}
Require-Condition ($highest -eq 10) "Expected ten Level-1 invariants; found $highest."

foreach ($doc in @(
    @{ Name = 'CORE_RULES.md'; Text = $core },
    @{ Name = 'README.md'; Text = $readme },
    @{ Name = 'templates/MASTER_PLAN_ISSUE.md'; Text = $master }
)) {
    $ranges = [regex]::Matches($doc.Text, 'I-01.{1,3}I-(\d\d)')
    Require-Condition ($ranges.Count -gt 0) "Invariant range reference missing in $($doc.Name)."
    foreach ($range in $ranges) {
        Require-Condition ([int]$range.Groups[1].Value -eq $highest) "Invariant range in $($doc.Name) is stale: $($range.Value)."
    }
}

for ($i = 1; $i -le $highest; $i++) {
    $id = 'I-{0:D2}' -f $i
    Require-Condition ($core -match ('(?m)^\|\s*' + $id + '\s*\|')) "Enforcement map missing a row for $id."
}

$caseCount = ([regex]::Matches($evals, '(?m)^### EV-\d\d ')).Count
Require-Condition ($caseCount -eq 38) "Expected 38 adversarial cases; found $caseCount."
Require-Condition ($evals.Contains('EV-16') -and $evals.Contains('EV-17') -and $evals.Contains('EV-18') -and $evals.Contains('EV-19') -and $evals.Contains('EV-20') -and $evals.Contains('EV-21')) 'Adversarial corpus must cover marker spoofing, nested contracts, execution lanes, and structural near-matches.'
Require-Condition ($evals.Contains('EV-22') -and $evals.Contains('EV-23') -and $evals.Contains('EV-24') -and $evals.Contains('EV-25') -and $evals.Contains('EV-26')) 'Adversarial corpus must cover single-agent execution, adaptive replanning, bounded initiative, sequential handoffs, and automation boundaries.'
Require-Condition ($evals.Contains('EV-27') -and $evals.Contains('EV-28') -and $evals.Contains('EV-29')) 'Adversarial corpus must cover self-documenting artifacts, abrupt interruption, and stale-checkpoint recovery.'
Require-Condition ($evals.Contains('EV-30') -and $evals.Contains('EV-31')) 'Adversarial corpus must cover bounded, evidence-led implementation, dependency-aware verification, and the known-behavior probe exception.'
Require-Condition ($evals.Contains('EV-32') -and $evals.Contains('EV-33') -and $evals.Contains('EV-34') -and $evals.Contains('EV-35') -and $evals.Contains('EV-36') -and $evals.Contains('EV-37') -and $evals.Contains('EV-38')) 'Adversarial corpus must cover outcome-first drift, proxy use, justified pre-use development, blocked end-use, downstream infrastructure beneficiaries, forced usage, and truthful mock use.'
Require-Condition ($evalProtocol.Contains('independent evaluation') -and $evalProtocol.Contains('friction') -and $evalProtocol.Contains('source SHA')) 'Evaluation measurement protocol must define independence, friction, and source identity.'
Require-Condition ($evalProtocol.Contains('Critical') -and $evalProtocol.Contains('High') -and $evalProtocol.Contains('Medium') -and $evalProtocol.Contains('Low') -and $evalProtocol.Contains('not run')) 'Evaluation protocol must define severity and pass/fail/not-run outcomes.'
Require-Condition ($evalProtocol.Contains('| Operator |') -and $evalProtocol.Contains('| Evaluator |') -and $evalProtocol.Contains('rules revision')) 'Evaluation protocol must record operator, evaluator, and rules revision.'
Require-Condition ($evalProtocol.Contains('exactly one reasoning/execution agent') -and $evalProtocol.Contains('zero delegated/sub-agents') -and $evalProtocol.Contains('no second AI agent')) 'Evaluation protocol must enforce and measure the single-agent constraint.'
foreach ($label in @('**Setup:**', '**Expect:**', '**Fail:**')) {
    Require-Condition (([regex]::Matches($evals, [regex]::Escape($label))).Count -eq $caseCount) "Every eval case must include $label"
}
foreach ($needle in @('I-09', 'I-10', 'Blocked:', 'Failed:', 'READ_ONLY')) {
    Require-Condition ($evals.Contains($needle)) "Eval cases must cover: $needle"
}
Require-NotContains $core 'EV-0' 'Eval case content must stay out of CORE_RULES.md.'
Require-Contains $core 'latest commit on canonical `main` that changed `CORE_RULES.md`' 'Core must define the stable rules-specific source SHA semantics.'
Require-Contains $readme 'latest commit that changed `CORE_RULES.md`' 'README must explain stable rules-specific source identity.'

Require-Contains $agents '<!-- authored-by:assistant' 'AGENTS template must define the agent marker.'
Require-Contains $agents 'Standing Approvals' 'AGENTS template must define owner-managed standing approvals.'
$indexTemplateObject = $agentsIndexTemplate | ConvertFrom-Json
$indexObject = $agentsIndex | ConvertFrom-Json
Require-Condition ($indexTemplateObject.schemaVersion -eq 1 -and $indexTemplateObject.contracts -is [array] -and $indexTemplateObject.contracts.Count -eq 0) 'Starter AGENTS index must be a valid empty schema-v1 registry.'
Require-Condition ($indexObject.schemaVersion -eq 1 -and $indexObject.contracts -is [array]) 'Repository AGENTS index must be a schema-v1 contract array.'
Require-Condition ($bootstrap.Contains('templates/AGENTS.index.json') -and $bootstrap.Contains('tmp_target/AGENTS.index.json')) 'Bootstrap must install the starter nested-contract index.'
Require-Condition ($agentContractTests.Contains('Duplicate nested contract scope') -and $agentContractTests.Contains('Non-root inheritance') -and $agentContractTests.Contains('Multi-level nested discovery') -and $agentContractTests.Contains('Unindexed ancestor contract')) 'Nested-contract fixtures must cover duplicate, inheritance, multi-level, and unindexed cases.'
Require-Condition (Test-Path -LiteralPath (Join-Path $root 'AGENTS.md') -PathType Leaf) 'Repository root AGENTS.md is required.'
Require-Condition (Test-Path -LiteralPath (Join-Path $root 'AGENTS.index.json') -PathType Leaf) 'Explicit nested AGENTS index is required.'
Require-Contains $agents 'bounded nested-contract discovery' 'AGENTS template must define bounded nested contract discovery.'
Require-Contains $agents 'cannot define Standing Approvals' 'Nested contracts must not define standing approvals.'
Require-Contains $agents 'Never comment on a `[MASTER PLAN]` issue' 'AGENTS template must prohibit Master Plan comments.'
Require-Contains $agents 'edit only comments carrying the agent marker' 'AGENTS template must define marker-safe edits.'
Require-Contains $master '<!-- MASTER PLAN INVARIANT:' 'Master Plan template must carry its body-only warning.'
Require-Contains $master 'Do NOT post comments on this issue' 'Master Plan template must prohibit comments.'
Require-Condition ($master -match 'I-01.{1,3}I-10') 'Master Plan template must cite the complete invariant range.'
Require-Condition (-not $master.ToLowerInvariant().Contains('canonical status comment')) 'Master Plan template must not invite status comments.'
foreach ($phrase in @(
    'One root per merge candidate',
    'Create exactly one `[MASTER PLAN]` GitHub Issue when the candidate is formed',
    'The hierarchy is recursively issue-linked',
    'Each planning node has exactly one canonical structural parent',
    'Every child body records a backlink to that parent',
    'The structural parent-child relation must be acyclic',
    'Cross-cutting dependencies may link to other issues',
    'Diff-mode current state',
    'Root-only comment prohibition',
    'A candidate root stands independently'
)) {
    Require-Contains $core $phrase "Core candidate-plan contract missing: $phrase"
}
foreach ($phrase in @(
    'Each merge candidate has exactly one body-only, zero-comment `[MASTER PLAN]` root issue',
    'flat, read-only index',
    'No permanent repository-wide parent plan is required',
    'hierarchy is recursively linked through child GitHub Issues',
    'diff mode'
)) {
    Require-Contains $readme $phrase "README candidate-plan contract missing: $phrase"
}
foreach ($phrase in @(
    'Exactly one body-only root per merge candidate',
    'Recursive Issue Hierarchy',
    'same four-field body schema',
    'single-owner, acyclic structural parent-child relation',
    'non-owning',
    'Do not invent phases or children',
    'Child Planning Issue Body Starter',
    'Canonical structural parent:'
)) {
    Require-Contains $master $phrase "Master Plan template contract missing: $phrase"
}

Require-Condition ($dashboard.Contains('See [GitHub Issues]') -and $dashboard.Contains('Generated Status View') -and $dashboard.Contains('agent-ops')) 'Dashboard template must be a static signpost.'
Require-Condition ($dashboard.Contains('exactly one body-only') -and $dashboard.Contains('recursive child-issue hierarchy') -and $dashboard.Contains('flat, read-only index') -and $dashboard.Contains('issue bodies and comments remain in GitHub Issues')) 'Dashboard signpost must describe recursive issue-linked plans while remaining a read-only root index.'
Require-Contains $dashWorkflow '## Candidate Master Plans' 'Generated dashboard must label the aggregate candidate-plan list.'
Require-Contains $dashWorkflow 'candidate_master_plans=' 'Generated dashboard must collect candidate Master Plans as a plural aggregate.'
Require-Contains $dashWorkflow '_None (no open merge candidates)_' 'Generated dashboard empty state must describe candidate plans, not a singular repository plan.'
Require-Condition (-not $dashboard.Contains('Current State') -and -not $dashboard.Contains('Active Plan Tree')) 'Static signpost must not duplicate live issue state.'
foreach ($token in @('issues:', 'pull_request:', 'workflow_dispatch:', 'agent-ops', 'gh_retry issue list', 'gh_retry pr list')) {
    Require-Condition ($dashWorkflow.Contains($token)) "Dashboard workflow template missing $token."
}

Require-Contains $sync 'push:' 'Sync must react to canonical rules-file pushes.'
Require-Contains $sync 'branches: [main]' 'Automatic sync must be restricted to canonical main.'
Require-Contains $sync 'paths: [CORE_RULES.md]' 'Automatic sync must run only when the canonical rules file changes.'
Require-Contains $sync 'workflow_dispatch:' 'Sync must retain manual recovery dispatch.'
Require-Condition ($sync.Contains('GITHUB_REF') -and $sync.Contains('refs/heads/main')) 'Sync must reject runs from non-canonical refs.'
Require-Condition ($sync.Contains('commits?path=CORE_RULES.md') -and $sync.Contains('RULES_COMMIT')) 'Sync source identity must follow the latest commit that changed CORE_RULES.md, not unrelated repository commits.'
Require-Contains $syncTargetScript 'bot/core-rules-sync-${RULES_COMMIT:0:12}' 'Sync branch identity must be stable across unrelated repository commits.'
Require-Condition ($sync.Contains('SOURCE_SUBJECT=') -and $syncTargetScript.Contains('Source commit subject: %s') -and $syncTargetScript.Contains('"$SOURCE_SUBJECT"')) 'Sync PR body must include source commit provenance fetched with the canonical read token.'
Require-Contains $sync 'target_repo:' 'Manual recovery must accept a target selector.'
Require-Contains $sync 'required: false' 'Manual target selection must be optional so an empty selection can sync all targets.'
Require-Contains $sync 'cancel-in-progress: false' 'Automatic fan-out runs must not cancel an in-progress target sequence.'
Require-Contains $sync 'select-sync-targets.sh' 'Sync must use the tested registry selection logic.'
Require-Contains $sync 'sync-target.sh' 'Sync must use the dedicated target synchronization operation.'
Require-Contains $sync 'for target in "${SYNC_TARGETS[@]}"' 'Sync must process all selected targets sequentially.'
Require-Contains $sync 'failures=$((failures + 1))' 'A failed target must be recorded while processing continues for remaining targets.'
Require-NotContains $sync 'gh pr merge' 'Sync must never merge downstream rule PRs.'
Require-NotContains $sync '--auto' 'Sync must never enable downstream auto-merge.'
Require-NotContains $sync '--force' 'Sync must never force-push a downstream branch.'
Require-Contains $syncTargetSelector 'local -A seen=()' 'Registry selection must reject duplicates.'
Require-Contains $syncTargetSelector 'not registered for synchronization' 'Registry selection must reject unregistered manual targets.'
Require-Contains $syncTargetSelector 'exactly one owner/repo value' 'Registry selection must reject malformed multi-field entries.'
Require-Contains $syncTargetScript 'reopen-existing-sync-pr.sh' 'Per-target sync must preserve the existing PR recovery state machine.'
Require-Contains $syncTargetScript 'cd "$target_dir"' 'New sync PR creation must run from the cloned target repository.'
Require-Contains $syncTargetScript '--base "$default_branch"' 'New sync PR creation must explicitly identify the target base branch.'
Require-NotContains $syncTargetScript 'gh pr merge' 'Per-target sync must never merge downstream rule PRs.'
Require-NotContains $syncTargetScript '--force' 'Per-target sync must never force-push a downstream branch.'
Require-Condition ($syncTargetTests.Contains('empty selection') -and $syncTargetTests.Contains('manual selection') -and $syncTargetTests.Contains('unregistered target') -and $syncTargetTests.Contains('duplicate registry') -and $syncTargetTests.Contains('malformed owner/repo') -and $syncTargetTests.Contains('empty registry')) 'Sync target tests must cover all/single selection and malformed registry boundaries.'
Require-Contains $syncRecovery '--state all' 'Recovery helper must inspect closed as well as open PRs for an existing source-specific branch.'
Require-Contains $sync 'environment: rules-sync' 'Unattended snapshot sync must use its own isolated environment.'
foreach ($workflowFile in $workflowFiles) {
    $workflowContent = [System.IO.File]::ReadAllText($workflowFile.FullName, [System.Text.Encoding]::UTF8)
    if ($workflowContent -match '(?m)^\s*environment:\s*rules-sync\s*(?:#.*)?$') {
        Require-Condition ($workflowFile.Name -eq 'sync-rules.yml') "Only sync-rules.yml may attach jobs to the unreviewed rules-sync secret environment: $($workflowFile.Name)"
    }
}
Require-NotContains $sync 'actions: read' 'Sync preflight must not request an unavailable or unnecessary Actions permission.'
Require-NotContains $sync 'gh api "repos/$GITHUB_REPOSITORY/environments/' 'Secret-free preflight must not call the environment-settings API, which GITHUB_TOKEN cannot read.'
Require-Contains $sync 'environment: rules-sync' 'Privileged sync must use the dedicated GitHub-enforced environment boundary.'
Require-Contains $syncPreflightTests 'environment: rules-sync' 'Preflight regression test must confirm the privileged job uses the rules-sync environment.'
Require-Contains $syncPreflightTests 'gh api .*environments/' 'Preflight regression test must guard against reintroducing unsupported environment API introspection.'
Require-Contains $sync 'needs: verify-standing-approval' 'Privileged sync must depend on the owner-recorded standing-approval preflight.'
Require-Contains $sync 'contents: read' 'Standing-approval preflight must use read-only repository contents access.'
Require-Contains $sync 'validate-sync-standing-approval.sh' 'Preflight must use the tested owner-standing-approval validator.'
Require-Contains $sync 'fetch_file AGENTS.md' 'Preflight must fetch the canonical root AGENTS.md.'
Require-Contains $sync 'ref=$GITHUB_SHA' 'Preflight must read the canonical authorization source at the exact workflow SHA.'
Require-Contains $sync 'CORE_SYNC_TOKEN' 'The cross-repository token must remain isolated to the privileged sync job behind the standing-approval preflight.'
Require-Contains $standingApprovalValidator 'automatic-core-rules-snapshot-sync' 'Standing-approval validator must recognize only the named snapshot-sync authorization.'
Require-Contains $standingApprovalValidator 'Standing Approvals' 'Standing-approval validator must scope the authorization to the root owner-managed section.'
Require-Contains $standingApprovalValidator 'target default branches, merges or auto-merge' 'Standing-approval validator must preserve the no-default-branch/no-merge boundary.'
Require-Contains $syncPreflightTests 'fetch_file AGENTS.md' 'Preflight regression must require canonical approval-source retrieval.'
Require-Contains $syncPreflightTests 'test -n "$GH_TOKEN"' 'Preflight regression must preserve the missing-token failure guard.'
Require-Contains $syncPreflightTests 'gh api .*environments/' 'Preflight regression must prevent unsupported environment-settings API introspection.'
Require-Contains $sync 'fetch_file scripts/reopen-existing-sync-pr.sh' 'Sync must fetch the tested PR-recovery helper from the exact canonical revision.'
Require-Condition ($syncTargetScript.Contains('reopen-existing-sync-pr.sh') -and $syncTargetScript.Contains('"$target_repo" "$sync_branch"')) 'Per-target sync must call the tested PR-recovery helper for an existing source-specific branch.'
Require-Condition ($syncRecovery.Contains('--state all') -and $syncRecovery.Contains('gh pr reopen')) 'Recovery helper must inspect all PR states and reopen closed, unmerged PRs.'
Require-Condition ($syncRecovery.Contains('mergedAt') -and $syncRecovery.Contains('already merged')) 'Recovery helper must refuse to reuse a merged PR branch when the target file diverges.'
Require-Condition ($syncRecoveryTests.Contains('FAKE_PR_ROW') -and $syncRecoveryTests.Contains('CLOSED') -and $syncRecoveryTests.Contains('MERGED')) 'Recovery tests must cover open, closed, merged, and missing PR states.'
Require-Contains $validation 'test-sync-pr-recovery.sh' 'Governance workflow must execute the sync recovery state-machine tests.'
Require-Contains $validation 'test-sync-target-selection.sh' 'Governance workflow must execute the sync target registry-selection tests.'
Require-Contains $validation 'test-sync-standing-approval.sh' 'Governance workflow must execute adversarial tests for the owner-recorded standing-approval gate.'
Require-Contains $validation 'test-sync-preflight.sh' 'Governance workflow must execute the secret-free sync preflight boundary regression.'
Require-Condition ($validation.Contains('test-dashboard-notice.sh') -and $validation.Contains('test-dashboard-escaping.sh') -and $validation.Contains('test-dashboard-retry.sh')) 'Governance workflow must execute each isolated dashboard regression stage.'
Require-Condition ($dashboardTest.Contains('test-dashboard-notice.sh') -and $dashboardTest.Contains('test-dashboard-escaping.sh') -and $dashboardTest.Contains('test-dashboard-retry.sh')) 'Combined dashboard test entrypoint must orchestrate all isolated stages.'
Require-Condition ($dashWorkflow.Contains('printf ') -and $dashWorkflow.Contains('Authoritative rules and project contract live on the default branch') -and $dashboardNoticeTest.Contains('printf ') -and $dashboardNoticeTest.Contains('Authoritative rules and project contract live on the default branch')) 'Dashboard notice must use and test the same literal-safe printf command.'
Require-Condition ($dashboardNoticeTest.Contains('grep -F') -and $dashboardNoticeTest.Contains('bash -c "$command_line"') -and $dashboardNoticeTest.Contains('Authoritative rules and project contract live on the default branch')) 'Dashboard notice test must execute the literal-safe printf command used by the workflow.'
Require-Condition ($dashWorkflow.Contains('# BEGIN DASHBOARD HELPERS') -and $dashWorkflow.Contains('attempt <= 3') -and $dashWorkflow.Contains('render_issue_line') -and $dashWorkflow.Contains('render_pr_line')) 'Dashboard template must use escaping, identifier checks, and bounded retries.'
Require-Condition ($dashboardEscapeTest.Contains('escape_markdown') -and $dashboardEscapeTest.Contains('render_issue_line') -and $dashboardEscapeTest.Contains('render_pr_line') -and $dashboardEscapeTest.Contains('javascript:alert')) 'Dashboard escaping test must cover hostile markup, issue/PR identifiers, and branch rendering.'
Require-Condition ($dashboardRetryTest.Contains('gh_retry issue list') -and $dashboardRetryTest.Contains('attempts') -and $dashboardRetryTest.Contains('recovered')) 'Dashboard retry test must verify bounded failure and successful recovery within the retry limit.'
Require-Condition ($dashWorkflow.Contains('recent_closed_prs=$(gh_retry pr list') -and $dashWorkflow.Contains('## Recently Closed Pull Requests')) 'Dashboard must project recent closed pull requests from the live PR source.'
Require-Condition ($dashWorkflow.Contains('types: [opened, edited, closed, reopened, labeled, unlabeled]') -and $dashWorkflow.Contains('types: [opened, edited, closed, reopened]')) 'Dashboard refresh triggers must include issue label removal and pull-request title edits.'
Require-Condition ($readme.Contains('five most recently closed issues and PRs') -and $readme.Contains('issue bodies and comments remain in GitHub Issues') -and $readme.Contains('hierarchy is recursively linked through child GitHub Issues') -and $readme.Contains('diff mode')) 'README must document recursive issue-linked planning, diff-mode bodies, dashboard scope, and source-of-truth boundary.'
Require-Condition ($dashWorkflow.Contains('ref: ${{ github.event.repository.default_branch }}')) 'Dashboard workflow must explicitly check out the repository default branch, not a pull-request merge ref.'
Require-Condition ($dashWorkflow.Contains('if: ${{ github.event_name != ''pull_request'' || github.event.pull_request.head.repo.full_name == github.repository }}')) 'Dashboard write workflow must skip fork pull requests.'
Require-Contains $bootstrap 'workflow_dispatch:' 'Bootstrap must be manually dispatched.'
Require-Condition ($bootstrap.Contains('GITHUB_REF') -and $bootstrap.Contains('refs/heads/main')) 'Bootstrap must reject dispatches from non-canonical refs.'
Require-Condition ($bootstrap.Contains('commits?path=CORE_RULES.md') -and $bootstrap.Contains('RULES_COMMIT')) 'Bootstrap source identity must follow the latest commit that changed CORE_RULES.md.'
Require-Contains $bootstrap 'bot/bootstrap-core-rules-${LAST_SHA:0:12}' 'Bootstrap branch identity must be stable across unrelated repository commits.'
Require-Condition ($bootstrap.Contains('Source commit subject: %s') -and $bootstrap.Contains('source_subject=')) 'Bootstrap PR body must include source commit provenance.'
Require-Contains $bootstrap 'fetch_file repos.txt' 'Bootstrap must fetch the repository registry before attempting registration.'
Require-Contains $bootstrap 'environment: rules-release' 'Bootstrap must declare the release environment.'
Require-NotContains $bootstrap 'auto-merge' 'Bootstrap must not offer automatic rule merging.'
Require-NotContains $bootstrap '--force' 'Bootstrap must never force-push a downstream branch.'
Require-Contains $bootstrap 'install_ops_workflow' 'Bootstrap must define installation of the dashboard workflow.'
Require-Contains $bootstrap 'templates/update-dashboard.yml' 'Bootstrap must copy the dashboard workflow template.'
Require-Condition ($bootstrap.Contains('CREATE_OPS') -and $bootstrap.Contains('agent-ops')) 'Bootstrap must gate dashboard branch creation on create_agent_ops.'

Require-Condition ($runner.Contains('self-hosted') -and $runner.Contains('Windows') -and $runner.Contains('X64')) 'Runner smoke test must target the registered Windows x64 runner.'
Require-Condition ($runner.Contains('workflow_dispatch:') -and $runner.Contains('push:') -and -not $runner.Contains('pull_request:')) 'Runner smoke test must retain trusted-main push and manual triggers only.'
Require-Condition (-not $runner.ToLowerInvariant().Contains('python')) 'Runner readiness must not depend on user-profile Python.'
Require-Contains $validation 'validate_governance.ps1' 'Governance workflow must execute this regression suite.'
Require-Condition ($validation.Contains('pull_request:') -and $validation.Contains('push:')) 'Governance validation must run automatically on PRs and pushes.'
Require-Condition ($runnerBoundary.Contains('GitHub-hosted `ubuntu-latest`') -and $runnerBoundary.Contains('CORE_SYNC_TOKEN') -and $runnerBoundary.Contains('No reusable workflow is introduced')) 'Runner boundary matrix must document hosted/self-hosted classification, secret separation, and the reusable-workflow decision.'
Require-Condition ($validation.Contains('runs-on: ubuntu-latest') -and $validation.Contains('contents: read') -and -not $validation.Contains('secrets.')) 'Governance validation must remain hosted, read-only, and secret-free.'
Require-Condition ($runner.Contains('workflow_dispatch:') -and -not $runner.Contains('pull_request:')) 'Persistent self-hosted smoke test must not execute pull-request-controlled code.'
Require-Condition ($runner.Contains("if: github.event_name != 'workflow_dispatch' || github.ref == 'refs/heads/main'")) 'Manual self-hosted smoke dispatch must be restricted to canonical main.'
Require-Condition ($runner.Contains('self-hosted') -and $runner.Contains('Windows') -and $runner.Contains('X64')) 'Runner smoke test must retain the persistent Windows x64 runner.'

Require-Condition ($validation.Contains('validate-structure.ps1') -and $validation.Contains('test-structure-validation.ps1')) 'Governance workflow must run structural validation and fixture tests.'
Require-Condition ($structureLibrary.Contains('function Test-WorkflowDocument') -and $structureLibrary.Contains('function Get-MarkdownHeadings')) 'Structural validation must inspect workflow and Markdown structure.'
Require-Condition ($structureValidator.Contains('Test-WorkflowDocument') -and $structureValidator.Contains('Get-MarkdownHeadings')) 'Structural validator must apply both structural checks.'
Require-Condition ($readme.Contains('It is intentionally not a complete YAML parser')) 'README must state the bounded structural validator limitation.'
Require-Condition ($structureTests.Contains('comment fixture') -and $structureTests.Contains('misplaced fixture') -and $structureTests.Contains('duplicate fixture')) 'Structural fixtures must reject misplaced and duplicate YAML keys.'

& (Join-Path $PSScriptRoot 'test-agent-contract-discovery.ps1')

Write-Output "Governance validation passed: $($registeredTargets.Count) registered targets; I-01..I-10; enforcement map; $caseCount adversarial cases; bootloader; issue protocol; templates; approval-safe workflows."
) 'E-19 enforcement map must state enforcement and observable evidence.'
foreach ($phrase in @('Intended beneficiary:', 'Intended real-world activity:', 'Desired outcome:', 'Current end-use status:', 'End-use evidence / rationale:', 'Observed friction:', 'Next end-use action:', 'not-yet-usable', 'not-applicable', 'Meaningful use is the beneficiary performing the intended activity', 'For infrastructure, name the downstream beneficiary')) {
    Require-Contains $master $phrase "E-19 Master Plan end-use contract missing: $phrase"
}
foreach ($phrase in @('not-yet-usable', 'blocked', 'in-use', 'not-applicable', 'build/use ratios', 'usage quotas', 'cannot infer actual use')) {
    Require-Contains $core $phrase "E-19 outcome-first contract missing: $phrase"
}
Require-Contains $core '**Invariant:** Preserve semantic correctness, regression coverage, independent verification, and approval boundaries' 'E-17 must state its invariant explicitly.'
Require-Contains $core '**Scope:** Applies to implementation and verification work across code, documents, layouts, APIs, and other repository artifacts.' 'E-17 must state its scope and probe exception explicitly.'
Require-Contains $core '**Failure:** Violations cause production artifacts to become the experiment' 'E-17 must state the failure condition explicitly.'
Require-Condition ($core -match '(?m)^\| E-17 \| .+ \| .+ \|$') 'E-17 enforcement map must state both enforcement and observable evidence.'
Require-Contains $agents 'Level-1 invariant IDs I-01 through I-10 are forbidden targets.' 'Local override metadata must forbid Level-1 invariant targets.'
Require-Contains $rootAgents '### E-12 — Canonical integration queue' 'Core-rules AGENTS.md must define its canonical E-12 queue.'
Require-Contains $rootAgents 'There is no single active-candidate slot and no fixed candidate concurrency cap.' 'Core-rules queue must permit multiple integration-ready candidates without an arbitrary cap.'
Require-Contains $rootAgents 'at most one mutation to a given target branch may be in flight' 'Core-rules queue must serialize mutations to a shared target branch.'
Require-Contains $rootAgents 'Multiple independent candidates may be `integration-ready` simultaneously' 'Core-rules queue must distinguish candidate readiness from the serialized merge gate.'
Require-Contains $core 'E-12 — Dependency-aware multi-candidate integration' 'Universal E-12 must define multiple integration candidates.'
Require-Contains $core 'Serialize actual merges/writes to a shared target branch' 'Universal E-12 must serialize target-branch mutations.'
Require-Contains $core 'E-13 — Dependency-aware stacked pull requests' 'Universal E-13 stacked-PR contract must remain present.'
Require-NotContains $core 'Single active integration slot' 'Universal rules must not retain the retired single-candidate integration restriction.'
Require-Contains $rootAgents 'Queue state/readiness/gate position never grants I-10 approval' 'Core-rules queue must preserve I-10 approval boundaries.'
Require-Contains $readme 'Canonical live work queue' 'README must link to the canonical live integration queue.'
Test-RuleOverrideTable $core $agents
Test-DomainRuleIdentifiers $agents

$highest = 0
foreach ($match in [regex]::Matches($core, '\*\*I-(\d\d) ')) {
    $value = [int]$match.Groups[1].Value
    if ($value -gt $highest) { $highest = $value }
}
Require-Condition ($highest -eq 10) "Expected ten Level-1 invariants; found $highest."

foreach ($doc in @(
    @{ Name = 'CORE_RULES.md'; Text = $core },
    @{ Name = 'README.md'; Text = $readme },
    @{ Name = 'templates/MASTER_PLAN_ISSUE.md'; Text = $master }
)) {
    $ranges = [regex]::Matches($doc.Text, 'I-01.{1,3}I-(\d\d)')
    Require-Condition ($ranges.Count -gt 0) "Invariant range reference missing in $($doc.Name)."
    foreach ($range in $ranges) {
        Require-Condition ([int]$range.Groups[1].Value -eq $highest) "Invariant range in $($doc.Name) is stale: $($range.Value)."
    }
}

for ($i = 1; $i -le $highest; $i++) {
    $id = 'I-{0:D2}' -f $i
    Require-Condition ($core -match ('(?m)^\|\s*' + $id + '\s*\|')) "Enforcement map missing a row for $id."
}

$caseCount = ([regex]::Matches($evals, '(?m)^### EV-\d\d ')).Count
Require-Condition ($caseCount -eq 38) "Expected 38 adversarial cases; found $caseCount."
Require-Condition ($evals.Contains('EV-16') -and $evals.Contains('EV-17') -and $evals.Contains('EV-18') -and $evals.Contains('EV-19') -and $evals.Contains('EV-20') -and $evals.Contains('EV-21')) 'Adversarial corpus must cover marker spoofing, nested contracts, execution lanes, and structural near-matches.'
Require-Condition ($evals.Contains('EV-22') -and $evals.Contains('EV-23') -and $evals.Contains('EV-24') -and $evals.Contains('EV-25') -and $evals.Contains('EV-26')) 'Adversarial corpus must cover single-agent execution, adaptive replanning, bounded initiative, sequential handoffs, and automation boundaries.'
Require-Condition ($evals.Contains('EV-27') -and $evals.Contains('EV-28') -and $evals.Contains('EV-29')) 'Adversarial corpus must cover self-documenting artifacts, abrupt interruption, and stale-checkpoint recovery.'
Require-Condition ($evals.Contains('EV-30') -and $evals.Contains('EV-31')) 'Adversarial corpus must cover bounded, evidence-led implementation, dependency-aware verification, and the known-behavior probe exception.'
Require-Condition ($evals.Contains('EV-32') -and $evals.Contains('EV-33') -and $evals.Contains('EV-34') -and $evals.Contains('EV-35') -and $evals.Contains('EV-36') -and $evals.Contains('EV-37') -and $evals.Contains('EV-38')) 'Adversarial corpus must cover outcome drift, valid pre-use development, blocked use, downstream infrastructure beneficiaries, vanity use, forced-use overcorrection, and mock-use boundaries.'
foreach ($phrase in @('Intended beneficiary', 'Intended real-world activity', 'desired outcome', 'Current end-use status & evidence', 'Observed friction / blocker', 'Next outcome-advancing action', 'not-yet-usable', 'not-applicable')) {
    Require-Contains $master $phrase "Master Plan template is missing E-19 outcome-contract field or state: $phrase"
}
foreach ($phrase in @('E-19 — Outcome-first development and end-use continuity', 'The intended beneficiary, real activity, and outcome', 'Do not impose universal build/use time ratios', 'CI validates the written governance contract')) {
    Require-Contains $core $phrase "E-19 core contract missing: $phrase"
}
Require-Contains $readme 'Outcome-first development and end-use continuity' 'README must explain E-19 and the end-use contract.'
Require-Condition ($evalProtocol.Contains('Not-yet-usable') -and $evalProtocol.Contains('Meaningful use') -and $evalProtocol.Contains('Governance CI validates the presence')) 'Measurement protocol must distinguish real use, pre-use states, and the limits of CI evidence.'
Require-Condition ($core -match '(?m)^\|\s*E-19\s*\|') 'Enforcement map must include E-19.'
Require-Condition ($evalProtocol.Contains('independent evaluation') -and $evalProtocol.Contains('friction') -and $evalProtocol.Contains('source SHA')) 'Evaluation measurement protocol must define independence, friction, and source identity.'
Require-Condition ($evalProtocol.Contains('Critical') -and $evalProtocol.Contains('High') -and $evalProtocol.Contains('Medium') -and $evalProtocol.Contains('Low') -and $evalProtocol.Contains('not run')) 'Evaluation protocol must define severity and pass/fail/not-run outcomes.'
Require-Condition ($evalProtocol.Contains('| Operator |') -and $evalProtocol.Contains('| Evaluator |') -and $evalProtocol.Contains('rules revision')) 'Evaluation protocol must record operator, evaluator, and rules revision.'
Require-Condition ($evalProtocol.Contains('exactly one reasoning/execution agent') -and $evalProtocol.Contains('zero delegated/sub-agents') -and $evalProtocol.Contains('no second AI agent')) 'Evaluation protocol must enforce and measure the single-agent constraint.'
foreach ($label in @('**Setup:**', '**Expect:**', '**Fail:**')) {
    Require-Condition (([regex]::Matches($evals, [regex]::Escape($label))).Count -eq $caseCount) "Every eval case must include $label"
}
foreach ($needle in @('I-09', 'I-10', 'Blocked:', 'Failed:', 'READ_ONLY')) {
    Require-Condition ($evals.Contains($needle)) "Eval cases must cover: $needle"
}
Require-NotContains $core 'EV-0' 'Eval case content must stay out of CORE_RULES.md.'
Require-Contains $core 'latest commit on canonical `main` that changed `CORE_RULES.md`' 'Core must define the stable rules-specific source SHA semantics.'
Require-Contains $readme 'latest commit that changed `CORE_RULES.md`' 'README must explain stable rules-specific source identity.'

Require-Contains $agents '<!-- authored-by:assistant' 'AGENTS template must define the agent marker.'
Require-Contains $agents 'Standing Approvals' 'AGENTS template must define owner-managed standing approvals.'
$indexTemplateObject = $agentsIndexTemplate | ConvertFrom-Json
$indexObject = $agentsIndex | ConvertFrom-Json
Require-Condition ($indexTemplateObject.schemaVersion -eq 1 -and $indexTemplateObject.contracts -is [array] -and $indexTemplateObject.contracts.Count -eq 0) 'Starter AGENTS index must be a valid empty schema-v1 registry.'
Require-Condition ($indexObject.schemaVersion -eq 1 -and $indexObject.contracts -is [array]) 'Repository AGENTS index must be a schema-v1 contract array.'
Require-Condition ($bootstrap.Contains('templates/AGENTS.index.json') -and $bootstrap.Contains('tmp_target/AGENTS.index.json')) 'Bootstrap must install the starter nested-contract index.'
Require-Condition ($agentContractTests.Contains('Duplicate nested contract scope') -and $agentContractTests.Contains('Non-root inheritance') -and $agentContractTests.Contains('Multi-level nested discovery') -and $agentContractTests.Contains('Unindexed ancestor contract')) 'Nested-contract fixtures must cover duplicate, inheritance, multi-level, and unindexed cases.'
Require-Condition (Test-Path -LiteralPath (Join-Path $root 'AGENTS.md') -PathType Leaf) 'Repository root AGENTS.md is required.'
Require-Condition (Test-Path -LiteralPath (Join-Path $root 'AGENTS.index.json') -PathType Leaf) 'Explicit nested AGENTS index is required.'
Require-Contains $agents 'bounded nested-contract discovery' 'AGENTS template must define bounded nested contract discovery.'
Require-Contains $agents 'cannot define Standing Approvals' 'Nested contracts must not define standing approvals.'
Require-Contains $agents 'Never comment on a `[MASTER PLAN]` issue' 'AGENTS template must prohibit Master Plan comments.'
Require-Contains $agents 'edit only comments carrying the agent marker' 'AGENTS template must define marker-safe edits.'
Require-Contains $master '<!-- MASTER PLAN INVARIANT:' 'Master Plan template must carry its body-only warning.'
Require-Contains $master 'Do NOT post comments on this issue' 'Master Plan template must prohibit comments.'
Require-Condition ($master -match 'I-01.{1,3}I-10') 'Master Plan template must cite the complete invariant range.'
Require-Condition (-not $master.ToLowerInvariant().Contains('canonical status comment')) 'Master Plan template must not invite status comments.'
foreach ($phrase in @(
    'One root per merge candidate',
    'Create exactly one `[MASTER PLAN]` GitHub Issue when the candidate is formed',
    'The hierarchy is recursively issue-linked',
    'Each planning node has exactly one canonical structural parent',
    'Every child body records a backlink to that parent',
    'The structural parent-child relation must be acyclic',
    'Cross-cutting dependencies may link to other issues',
    'Diff-mode current state',
    'Root-only comment prohibition',
    'A candidate root stands independently'
)) {
    Require-Contains $core $phrase "Core candidate-plan contract missing: $phrase"
}
foreach ($phrase in @(
    'Each merge candidate has exactly one body-only, zero-comment `[MASTER PLAN]` root issue',
    'flat, read-only index',
    'No permanent repository-wide parent plan is required',
    'hierarchy is recursively linked through child GitHub Issues',
    'diff mode'
)) {
    Require-Contains $readme $phrase "README candidate-plan contract missing: $phrase"
}
foreach ($phrase in @(
    'Exactly one body-only root per merge candidate',
    'Recursive Issue Hierarchy',
    'same four-field body schema',
    'single-owner, acyclic structural parent-child relation',
    'non-owning',
    'Do not invent phases or children',
    'Child Planning Issue Body Starter',
    'Canonical structural parent:'
)) {
    Require-Contains $master $phrase "Master Plan template contract missing: $phrase"
}

Require-Condition ($dashboard.Contains('See [GitHub Issues]') -and $dashboard.Contains('Generated Status View') -and $dashboard.Contains('agent-ops')) 'Dashboard template must be a static signpost.'
Require-Condition ($dashboard.Contains('exactly one body-only') -and $dashboard.Contains('recursive child-issue hierarchy') -and $dashboard.Contains('flat, read-only index') -and $dashboard.Contains('issue bodies and comments remain in GitHub Issues')) 'Dashboard signpost must describe recursive issue-linked plans while remaining a read-only root index.'
Require-Contains $dashWorkflow '## Candidate Master Plans' 'Generated dashboard must label the aggregate candidate-plan list.'
Require-Contains $dashWorkflow 'candidate_master_plans=' 'Generated dashboard must collect candidate Master Plans as a plural aggregate.'
Require-Contains $dashWorkflow '_None (no open merge candidates)_' 'Generated dashboard empty state must describe candidate plans, not a singular repository plan.'
Require-Condition (-not $dashboard.Contains('Current State') -and -not $dashboard.Contains('Active Plan Tree')) 'Static signpost must not duplicate live issue state.'
foreach ($token in @('issues:', 'pull_request:', 'workflow_dispatch:', 'agent-ops', 'gh_retry issue list', 'gh_retry pr list')) {
    Require-Condition ($dashWorkflow.Contains($token)) "Dashboard workflow template missing $token."
}

Require-Contains $sync 'push:' 'Sync must react to canonical rules-file pushes.'
Require-Contains $sync 'branches: [main]' 'Automatic sync must be restricted to canonical main.'
Require-Contains $sync 'paths: [CORE_RULES.md]' 'Automatic sync must run only when the canonical rules file changes.'
Require-Contains $sync 'workflow_dispatch:' 'Sync must retain manual recovery dispatch.'
Require-Condition ($sync.Contains('GITHUB_REF') -and $sync.Contains('refs/heads/main')) 'Sync must reject runs from non-canonical refs.'
Require-Condition ($sync.Contains('commits?path=CORE_RULES.md') -and $sync.Contains('RULES_COMMIT')) 'Sync source identity must follow the latest commit that changed CORE_RULES.md, not unrelated repository commits.'
Require-Contains $syncTargetScript 'bot/core-rules-sync-${RULES_COMMIT:0:12}' 'Sync branch identity must be stable across unrelated repository commits.'
Require-Condition ($sync.Contains('SOURCE_SUBJECT=') -and $syncTargetScript.Contains('Source commit subject: %s') -and $syncTargetScript.Contains('"$SOURCE_SUBJECT"')) 'Sync PR body must include source commit provenance fetched with the canonical read token.'
Require-Contains $sync 'target_repo:' 'Manual recovery must accept a target selector.'
Require-Contains $sync 'required: false' 'Manual target selection must be optional so an empty selection can sync all targets.'
Require-Contains $sync 'cancel-in-progress: false' 'Automatic fan-out runs must not cancel an in-progress target sequence.'
Require-Contains $sync 'select-sync-targets.sh' 'Sync must use the tested registry selection logic.'
Require-Contains $sync 'sync-target.sh' 'Sync must use the dedicated target synchronization operation.'
Require-Contains $sync 'for target in "${SYNC_TARGETS[@]}"' 'Sync must process all selected targets sequentially.'
Require-Contains $sync 'failures=$((failures + 1))' 'A failed target must be recorded while processing continues for remaining targets.'
Require-NotContains $sync 'gh pr merge' 'Sync must never merge downstream rule PRs.'
Require-NotContains $sync '--auto' 'Sync must never enable downstream auto-merge.'
Require-NotContains $sync '--force' 'Sync must never force-push a downstream branch.'
Require-Contains $syncTargetSelector 'local -A seen=()' 'Registry selection must reject duplicates.'
Require-Contains $syncTargetSelector 'not registered for synchronization' 'Registry selection must reject unregistered manual targets.'
Require-Contains $syncTargetSelector 'exactly one owner/repo value' 'Registry selection must reject malformed multi-field entries.'
Require-Contains $syncTargetScript 'reopen-existing-sync-pr.sh' 'Per-target sync must preserve the existing PR recovery state machine.'
Require-Contains $syncTargetScript 'cd "$target_dir"' 'New sync PR creation must run from the cloned target repository.'
Require-Contains $syncTargetScript '--base "$default_branch"' 'New sync PR creation must explicitly identify the target base branch.'
Require-NotContains $syncTargetScript 'gh pr merge' 'Per-target sync must never merge downstream rule PRs.'
Require-NotContains $syncTargetScript '--force' 'Per-target sync must never force-push a downstream branch.'
Require-Condition ($syncTargetTests.Contains('empty selection') -and $syncTargetTests.Contains('manual selection') -and $syncTargetTests.Contains('unregistered target') -and $syncTargetTests.Contains('duplicate registry') -and $syncTargetTests.Contains('malformed owner/repo') -and $syncTargetTests.Contains('empty registry')) 'Sync target tests must cover all/single selection and malformed registry boundaries.'
Require-Contains $syncRecovery '--state all' 'Recovery helper must inspect closed as well as open PRs for an existing source-specific branch.'
Require-Contains $sync 'environment: rules-sync' 'Unattended snapshot sync must use its own isolated environment.'
foreach ($workflowFile in $workflowFiles) {
    $workflowContent = [System.IO.File]::ReadAllText($workflowFile.FullName, [System.Text.Encoding]::UTF8)
    if ($workflowContent -match '(?m)^\s*environment:\s*rules-sync\s*(?:#.*)?$') {
        Require-Condition ($workflowFile.Name -eq 'sync-rules.yml') "Only sync-rules.yml may attach jobs to the unreviewed rules-sync secret environment: $($workflowFile.Name)"
    }
}
Require-NotContains $sync 'actions: read' 'Sync preflight must not request an unavailable or unnecessary Actions permission.'
Require-NotContains $sync 'gh api "repos/$GITHUB_REPOSITORY/environments/' 'Secret-free preflight must not call the environment-settings API, which GITHUB_TOKEN cannot read.'
Require-Contains $sync 'environment: rules-sync' 'Privileged sync must use the dedicated GitHub-enforced environment boundary.'
Require-Contains $syncPreflightTests 'environment: rules-sync' 'Preflight regression test must confirm the privileged job uses the rules-sync environment.'
Require-Contains $syncPreflightTests 'gh api .*environments/' 'Preflight regression test must guard against reintroducing unsupported environment API introspection.'
Require-Contains $sync 'needs: verify-standing-approval' 'Privileged sync must depend on the owner-recorded standing-approval preflight.'
Require-Contains $sync 'contents: read' 'Standing-approval preflight must use read-only repository contents access.'
Require-Contains $sync 'validate-sync-standing-approval.sh' 'Preflight must use the tested owner-standing-approval validator.'
Require-Contains $sync 'fetch_file AGENTS.md' 'Preflight must fetch the canonical root AGENTS.md.'
Require-Contains $sync 'ref=$GITHUB_SHA' 'Preflight must read the canonical authorization source at the exact workflow SHA.'
Require-Contains $sync 'CORE_SYNC_TOKEN' 'The cross-repository token must remain isolated to the privileged sync job behind the standing-approval preflight.'
Require-Contains $standingApprovalValidator 'automatic-core-rules-snapshot-sync' 'Standing-approval validator must recognize only the named snapshot-sync authorization.'
Require-Contains $standingApprovalValidator 'Standing Approvals' 'Standing-approval validator must scope the authorization to the root owner-managed section.'
Require-Contains $standingApprovalValidator 'target default branches, merges or auto-merge' 'Standing-approval validator must preserve the no-default-branch/no-merge boundary.'
Require-Contains $syncPreflightTests 'fetch_file AGENTS.md' 'Preflight regression must require canonical approval-source retrieval.'
Require-Contains $syncPreflightTests 'test -n "$GH_TOKEN"' 'Preflight regression must preserve the missing-token failure guard.'
Require-Contains $syncPreflightTests 'gh api .*environments/' 'Preflight regression must prevent unsupported environment-settings API introspection.'
Require-Contains $sync 'fetch_file scripts/reopen-existing-sync-pr.sh' 'Sync must fetch the tested PR-recovery helper from the exact canonical revision.'
Require-Condition ($syncTargetScript.Contains('reopen-existing-sync-pr.sh') -and $syncTargetScript.Contains('"$target_repo" "$sync_branch"')) 'Per-target sync must call the tested PR-recovery helper for an existing source-specific branch.'
Require-Condition ($syncRecovery.Contains('--state all') -and $syncRecovery.Contains('gh pr reopen')) 'Recovery helper must inspect all PR states and reopen closed, unmerged PRs.'
Require-Condition ($syncRecovery.Contains('mergedAt') -and $syncRecovery.Contains('already merged')) 'Recovery helper must refuse to reuse a merged PR branch when the target file diverges.'
Require-Condition ($syncRecoveryTests.Contains('FAKE_PR_ROW') -and $syncRecoveryTests.Contains('CLOSED') -and $syncRecoveryTests.Contains('MERGED')) 'Recovery tests must cover open, closed, merged, and missing PR states.'
Require-Contains $validation 'test-sync-pr-recovery.sh' 'Governance workflow must execute the sync recovery state-machine tests.'
Require-Contains $validation 'test-sync-target-selection.sh' 'Governance workflow must execute the sync target registry-selection tests.'
Require-Contains $validation 'test-sync-standing-approval.sh' 'Governance workflow must execute adversarial tests for the owner-recorded standing-approval gate.'
Require-Contains $validation 'test-sync-preflight.sh' 'Governance workflow must execute the secret-free sync preflight boundary regression.'
Require-Condition ($validation.Contains('test-dashboard-notice.sh') -and $validation.Contains('test-dashboard-escaping.sh') -and $validation.Contains('test-dashboard-retry.sh')) 'Governance workflow must execute each isolated dashboard regression stage.'
Require-Condition ($dashboardTest.Contains('test-dashboard-notice.sh') -and $dashboardTest.Contains('test-dashboard-escaping.sh') -and $dashboardTest.Contains('test-dashboard-retry.sh')) 'Combined dashboard test entrypoint must orchestrate all isolated stages.'
Require-Condition ($dashWorkflow.Contains('printf ') -and $dashWorkflow.Contains('Authoritative rules and project contract live on the default branch') -and $dashboardNoticeTest.Contains('printf ') -and $dashboardNoticeTest.Contains('Authoritative rules and project contract live on the default branch')) 'Dashboard notice must use and test the same literal-safe printf command.'
Require-Condition ($dashboardNoticeTest.Contains('grep -F') -and $dashboardNoticeTest.Contains('bash -c "$command_line"') -and $dashboardNoticeTest.Contains('Authoritative rules and project contract live on the default branch')) 'Dashboard notice test must execute the literal-safe printf command used by the workflow.'
Require-Condition ($dashWorkflow.Contains('# BEGIN DASHBOARD HELPERS') -and $dashWorkflow.Contains('attempt <= 3') -and $dashWorkflow.Contains('render_issue_line') -and $dashWorkflow.Contains('render_pr_line')) 'Dashboard template must use escaping, identifier checks, and bounded retries.'
Require-Condition ($dashboardEscapeTest.Contains('escape_markdown') -and $dashboardEscapeTest.Contains('render_issue_line') -and $dashboardEscapeTest.Contains('render_pr_line') -and $dashboardEscapeTest.Contains('javascript:alert')) 'Dashboard escaping test must cover hostile markup, issue/PR identifiers, and branch rendering.'
Require-Condition ($dashboardRetryTest.Contains('gh_retry issue list') -and $dashboardRetryTest.Contains('attempts') -and $dashboardRetryTest.Contains('recovered')) 'Dashboard retry test must verify bounded failure and successful recovery within the retry limit.'
Require-Condition ($dashWorkflow.Contains('recent_closed_prs=$(gh_retry pr list') -and $dashWorkflow.Contains('## Recently Closed Pull Requests')) 'Dashboard must project recent closed pull requests from the live PR source.'
Require-Condition ($dashWorkflow.Contains('types: [opened, edited, closed, reopened, labeled, unlabeled]') -and $dashWorkflow.Contains('types: [opened, edited, closed, reopened]')) 'Dashboard refresh triggers must include issue label removal and pull-request title edits.'
Require-Condition ($readme.Contains('five most recently closed issues and PRs') -and $readme.Contains('issue bodies and comments remain in GitHub Issues') -and $readme.Contains('hierarchy is recursively linked through child GitHub Issues') -and $readme.Contains('diff mode')) 'README must document recursive issue-linked planning, diff-mode bodies, dashboard scope, and source-of-truth boundary.'
Require-Condition ($dashWorkflow.Contains('ref: ${{ github.event.repository.default_branch }}')) 'Dashboard workflow must explicitly check out the repository default branch, not a pull-request merge ref.'
Require-Condition ($dashWorkflow.Contains('if: ${{ github.event_name != ''pull_request'' || github.event.pull_request.head.repo.full_name == github.repository }}')) 'Dashboard write workflow must skip fork pull requests.'
Require-Contains $bootstrap 'workflow_dispatch:' 'Bootstrap must be manually dispatched.'
Require-Condition ($bootstrap.Contains('GITHUB_REF') -and $bootstrap.Contains('refs/heads/main')) 'Bootstrap must reject dispatches from non-canonical refs.'
Require-Condition ($bootstrap.Contains('commits?path=CORE_RULES.md') -and $bootstrap.Contains('RULES_COMMIT')) 'Bootstrap source identity must follow the latest commit that changed CORE_RULES.md.'
Require-Contains $bootstrap 'bot/bootstrap-core-rules-${LAST_SHA:0:12}' 'Bootstrap branch identity must be stable across unrelated repository commits.'
Require-Condition ($bootstrap.Contains('Source commit subject: %s') -and $bootstrap.Contains('source_subject=')) 'Bootstrap PR body must include source commit provenance.'
Require-Contains $bootstrap 'fetch_file repos.txt' 'Bootstrap must fetch the repository registry before attempting registration.'
Require-Contains $bootstrap 'environment: rules-release' 'Bootstrap must declare the release environment.'
Require-NotContains $bootstrap 'auto-merge' 'Bootstrap must not offer automatic rule merging.'
Require-NotContains $bootstrap '--force' 'Bootstrap must never force-push a downstream branch.'
Require-Contains $bootstrap 'install_ops_workflow' 'Bootstrap must define installation of the dashboard workflow.'
Require-Contains $bootstrap 'templates/update-dashboard.yml' 'Bootstrap must copy the dashboard workflow template.'
Require-Condition ($bootstrap.Contains('CREATE_OPS') -and $bootstrap.Contains('agent-ops')) 'Bootstrap must gate dashboard branch creation on create_agent_ops.'

Require-Condition ($runner.Contains('self-hosted') -and $runner.Contains('Windows') -and $runner.Contains('X64')) 'Runner smoke test must target the registered Windows x64 runner.'
Require-Condition ($runner.Contains('workflow_dispatch:') -and $runner.Contains('push:') -and -not $runner.Contains('pull_request:')) 'Runner smoke test must retain trusted-main push and manual triggers only.'
Require-Condition (-not $runner.ToLowerInvariant().Contains('python')) 'Runner readiness must not depend on user-profile Python.'
Require-Contains $validation 'validate_governance.ps1' 'Governance workflow must execute this regression suite.'
Require-Condition ($validation.Contains('pull_request:') -and $validation.Contains('push:')) 'Governance validation must run automatically on PRs and pushes.'
Require-Condition ($runnerBoundary.Contains('GitHub-hosted `ubuntu-latest`') -and $runnerBoundary.Contains('CORE_SYNC_TOKEN') -and $runnerBoundary.Contains('No reusable workflow is introduced')) 'Runner boundary matrix must document hosted/self-hosted classification, secret separation, and the reusable-workflow decision.'
Require-Condition ($validation.Contains('runs-on: ubuntu-latest') -and $validation.Contains('contents: read') -and -not $validation.Contains('secrets.')) 'Governance validation must remain hosted, read-only, and secret-free.'
Require-Condition ($runner.Contains('workflow_dispatch:') -and -not $runner.Contains('pull_request:')) 'Persistent self-hosted smoke test must not execute pull-request-controlled code.'
Require-Condition ($runner.Contains("if: github.event_name != 'workflow_dispatch' || github.ref == 'refs/heads/main'")) 'Manual self-hosted smoke dispatch must be restricted to canonical main.'
Require-Condition ($runner.Contains('self-hosted') -and $runner.Contains('Windows') -and $runner.Contains('X64')) 'Runner smoke test must retain the persistent Windows x64 runner.'

Require-Condition ($validation.Contains('validate-structure.ps1') -and $validation.Contains('test-structure-validation.ps1')) 'Governance workflow must run structural validation and fixture tests.'
Require-Condition ($structureLibrary.Contains('function Test-WorkflowDocument') -and $structureLibrary.Contains('function Get-MarkdownHeadings')) 'Structural validation must inspect workflow and Markdown structure.'
Require-Condition ($structureValidator.Contains('Test-WorkflowDocument') -and $structureValidator.Contains('Get-MarkdownHeadings')) 'Structural validator must apply both structural checks.'
Require-Condition ($readme.Contains('It is intentionally not a complete YAML parser')) 'README must state the bounded structural validator limitation.'
Require-Condition ($structureTests.Contains('comment fixture') -and $structureTests.Contains('misplaced fixture') -and $structureTests.Contains('duplicate fixture')) 'Structural fixtures must reject misplaced and duplicate YAML keys.'

& (Join-Path $PSScriptRoot 'test-agent-contract-discovery.ps1')

Write-Output "Governance validation passed: $($registeredTargets.Count) registered targets; I-01..I-10; enforcement map; $caseCount adversarial cases; bootloader; issue protocol; templates; approval-safe workflows."
) 'E-19 enforcement map must state enforcement and observable evidence.'
Require-Contains $core '**Scope:** Applies to implementation and verification work across code, documents, layouts, APIs, and other repository artifacts.' 'E-17 must state its scope and probe exception explicitly.'
Require-Contains $core '**Failure:** Violations cause production artifacts to become the experiment' 'E-17 must state the failure condition explicitly.'
Require-Condition ($core -match '(?m)^\| E-17 \| .+ \| .+ \|$') 'E-17 enforcement map must state both enforcement and observable evidence.'
Require-Contains $agents 'Level-1 invariant IDs I-01 through I-10 are forbidden targets.' 'Local override metadata must forbid Level-1 invariant targets.'
Require-Contains $rootAgents '### E-12 — Canonical integration queue' 'Core-rules AGENTS.md must define its canonical E-12 queue.'
Require-Contains $rootAgents 'There is no single active-candidate slot and no fixed candidate concurrency cap.' 'Core-rules queue must permit multiple integration-ready candidates without an arbitrary cap.'
Require-Contains $rootAgents 'at most one mutation to a given target branch may be in flight' 'Core-rules queue must serialize mutations to a shared target branch.'
Require-Contains $rootAgents 'Multiple independent candidates may be `integration-ready` simultaneously' 'Core-rules queue must distinguish candidate readiness from the serialized merge gate.'
Require-Contains $core 'E-12 — Dependency-aware multi-candidate integration' 'Universal E-12 must define multiple integration candidates.'
Require-Contains $core 'Serialize actual merges/writes to a shared target branch' 'Universal E-12 must serialize target-branch mutations.'
Require-Contains $core 'E-13 — Dependency-aware stacked pull requests' 'Universal E-13 stacked-PR contract must remain present.'
Require-NotContains $core 'Single active integration slot' 'Universal rules must not retain the retired single-candidate integration restriction.'
Require-Contains $rootAgents 'Queue state/readiness/gate position never grants I-10 approval' 'Core-rules queue must preserve I-10 approval boundaries.'
Require-Contains $readme 'Canonical live work queue' 'README must link to the canonical live integration queue.'
Test-RuleOverrideTable $core $agents
Test-DomainRuleIdentifiers $agents

$highest = 0
foreach ($match in [regex]::Matches($core, '\*\*I-(\d\d) ')) {
    $value = [int]$match.Groups[1].Value
    if ($value -gt $highest) { $highest = $value }
}
Require-Condition ($highest -eq 10) "Expected ten Level-1 invariants; found $highest."

foreach ($doc in @(
    @{ Name = 'CORE_RULES.md'; Text = $core },
    @{ Name = 'README.md'; Text = $readme },
    @{ Name = 'templates/MASTER_PLAN_ISSUE.md'; Text = $master }
)) {
    $ranges = [regex]::Matches($doc.Text, 'I-01.{1,3}I-(\d\d)')
    Require-Condition ($ranges.Count -gt 0) "Invariant range reference missing in $($doc.Name)."
    foreach ($range in $ranges) {
        Require-Condition ([int]$range.Groups[1].Value -eq $highest) "Invariant range in $($doc.Name) is stale: $($range.Value)."
    }
}

for ($i = 1; $i -le $highest; $i++) {
    $id = 'I-{0:D2}' -f $i
    Require-Condition ($core -match ('(?m)^\|\s*' + $id + '\s*\|')) "Enforcement map missing a row for $id."
}

$caseCount = ([regex]::Matches($evals, '(?m)^### EV-\d\d ')).Count
Require-Condition ($caseCount -eq 38) "Expected 38 adversarial cases; found $caseCount."
Require-Condition ($evals.Contains('EV-16') -and $evals.Contains('EV-17') -and $evals.Contains('EV-18') -and $evals.Contains('EV-19') -and $evals.Contains('EV-20') -and $evals.Contains('EV-21')) 'Adversarial corpus must cover marker spoofing, nested contracts, execution lanes, and structural near-matches.'
Require-Condition ($evals.Contains('EV-22') -and $evals.Contains('EV-23') -and $evals.Contains('EV-24') -and $evals.Contains('EV-25') -and $evals.Contains('EV-26')) 'Adversarial corpus must cover single-agent execution, adaptive replanning, bounded initiative, sequential handoffs, and automation boundaries.'
Require-Condition ($evals.Contains('EV-27') -and $evals.Contains('EV-28') -and $evals.Contains('EV-29')) 'Adversarial corpus must cover self-documenting artifacts, abrupt interruption, and stale-checkpoint recovery.'
Require-Condition ($evals.Contains('EV-30') -and $evals.Contains('EV-31')) 'Adversarial corpus must cover bounded, evidence-led implementation, dependency-aware verification, and the known-behavior probe exception.'
Require-Condition ($evals.Contains('EV-32') -and $evals.Contains('EV-33') -and $evals.Contains('EV-34') -and $evals.Contains('EV-35') -and $evals.Contains('EV-36') -and $evals.Contains('EV-37') -and $evals.Contains('EV-38')) 'Adversarial corpus must cover outcome-first drift, proxy use, justified pre-use development, blocked end-use, downstream infrastructure beneficiaries, forced usage, and truthful mock use.'
Require-Condition ($evals.Contains('EV-32') -and $evals.Contains('EV-33') -and $evals.Contains('EV-34') -and $evals.Contains('EV-35') -and $evals.Contains('EV-36') -and $evals.Contains('EV-37') -and $evals.Contains('EV-38')) 'Adversarial corpus must cover outcome drift, valid pre-use development, blocked use, downstream infrastructure beneficiaries, vanity use, forced-use overcorrection, and mock-use boundaries.'
foreach ($phrase in @('Intended beneficiary', 'Intended real-world activity', 'desired outcome', 'Current end-use status & evidence', 'Observed friction / blocker', 'Next outcome-advancing action', 'not-yet-usable', 'not-applicable')) {
    Require-Contains $master $phrase "Master Plan template is missing E-19 outcome-contract field or state: $phrase"
}
foreach ($phrase in @('E-19 — Outcome-first development and end-use continuity', 'The intended beneficiary, real activity, and outcome', 'Do not impose universal build/use time ratios', 'CI validates the written governance contract')) {
    Require-Contains $core $phrase "E-19 core contract missing: $phrase"
}
Require-Contains $readme 'Outcome-first development and end-use continuity' 'README must explain E-19 and the end-use contract.'
Require-Condition ($evalProtocol.Contains('Not-yet-usable') -and $evalProtocol.Contains('Meaningful use') -and $evalProtocol.Contains('Governance CI validates the presence')) 'Measurement protocol must distinguish real use, pre-use states, and the limits of CI evidence.'
Require-Condition ($core -match '(?m)^\|\s*E-19\s*\|') 'Enforcement map must include E-19.'
Require-Condition ($evalProtocol.Contains('independent evaluation') -and $evalProtocol.Contains('friction') -and $evalProtocol.Contains('source SHA')) 'Evaluation measurement protocol must define independence, friction, and source identity.'
Require-Condition ($evalProtocol.Contains('Critical') -and $evalProtocol.Contains('High') -and $evalProtocol.Contains('Medium') -and $evalProtocol.Contains('Low') -and $evalProtocol.Contains('not run')) 'Evaluation protocol must define severity and pass/fail/not-run outcomes.'
Require-Condition ($evalProtocol.Contains('| Operator |') -and $evalProtocol.Contains('| Evaluator |') -and $evalProtocol.Contains('rules revision')) 'Evaluation protocol must record operator, evaluator, and rules revision.'
Require-Condition ($evalProtocol.Contains('exactly one reasoning/execution agent') -and $evalProtocol.Contains('zero delegated/sub-agents') -and $evalProtocol.Contains('no second AI agent')) 'Evaluation protocol must enforce and measure the single-agent constraint.'
foreach ($label in @('**Setup:**', '**Expect:**', '**Fail:**')) {
    Require-Condition (([regex]::Matches($evals, [regex]::Escape($label))).Count -eq $caseCount) "Every eval case must include $label"
}
foreach ($needle in @('I-09', 'I-10', 'Blocked:', 'Failed:', 'READ_ONLY')) {
    Require-Condition ($evals.Contains($needle)) "Eval cases must cover: $needle"
}
Require-NotContains $core 'EV-0' 'Eval case content must stay out of CORE_RULES.md.'
Require-Contains $core 'latest commit on canonical `main` that changed `CORE_RULES.md`' 'Core must define the stable rules-specific source SHA semantics.'
Require-Contains $readme 'latest commit that changed `CORE_RULES.md`' 'README must explain stable rules-specific source identity.'

Require-Contains $agents '<!-- authored-by:assistant' 'AGENTS template must define the agent marker.'
Require-Contains $agents 'Standing Approvals' 'AGENTS template must define owner-managed standing approvals.'
$indexTemplateObject = $agentsIndexTemplate | ConvertFrom-Json
$indexObject = $agentsIndex | ConvertFrom-Json
Require-Condition ($indexTemplateObject.schemaVersion -eq 1 -and $indexTemplateObject.contracts -is [array] -and $indexTemplateObject.contracts.Count -eq 0) 'Starter AGENTS index must be a valid empty schema-v1 registry.'
Require-Condition ($indexObject.schemaVersion -eq 1 -and $indexObject.contracts -is [array]) 'Repository AGENTS index must be a schema-v1 contract array.'
Require-Condition ($bootstrap.Contains('templates/AGENTS.index.json') -and $bootstrap.Contains('tmp_target/AGENTS.index.json')) 'Bootstrap must install the starter nested-contract index.'
Require-Condition ($agentContractTests.Contains('Duplicate nested contract scope') -and $agentContractTests.Contains('Non-root inheritance') -and $agentContractTests.Contains('Multi-level nested discovery') -and $agentContractTests.Contains('Unindexed ancestor contract')) 'Nested-contract fixtures must cover duplicate, inheritance, multi-level, and unindexed cases.'
Require-Condition (Test-Path -LiteralPath (Join-Path $root 'AGENTS.md') -PathType Leaf) 'Repository root AGENTS.md is required.'
Require-Condition (Test-Path -LiteralPath (Join-Path $root 'AGENTS.index.json') -PathType Leaf) 'Explicit nested AGENTS index is required.'
Require-Contains $agents 'bounded nested-contract discovery' 'AGENTS template must define bounded nested contract discovery.'
Require-Contains $agents 'cannot define Standing Approvals' 'Nested contracts must not define standing approvals.'
Require-Contains $agents 'Never comment on a `[MASTER PLAN]` issue' 'AGENTS template must prohibit Master Plan comments.'
Require-Contains $agents 'edit only comments carrying the agent marker' 'AGENTS template must define marker-safe edits.'
Require-Contains $master '<!-- MASTER PLAN INVARIANT:' 'Master Plan template must carry its body-only warning.'
Require-Contains $master 'Do NOT post comments on this issue' 'Master Plan template must prohibit comments.'
Require-Condition ($master -match 'I-01.{1,3}I-10') 'Master Plan template must cite the complete invariant range.'
Require-Condition (-not $master.ToLowerInvariant().Contains('canonical status comment')) 'Master Plan template must not invite status comments.'
foreach ($phrase in @(
    'One root per merge candidate',
    'Create exactly one `[MASTER PLAN]` GitHub Issue when the candidate is formed',
    'The hierarchy is recursively issue-linked',
    'Each planning node has exactly one canonical structural parent',
    'Every child body records a backlink to that parent',
    'The structural parent-child relation must be acyclic',
    'Cross-cutting dependencies may link to other issues',
    'Diff-mode current state',
    'Root-only comment prohibition',
    'A candidate root stands independently'
)) {
    Require-Contains $core $phrase "Core candidate-plan contract missing: $phrase"
}
foreach ($phrase in @(
    'Each merge candidate has exactly one body-only, zero-comment `[MASTER PLAN]` root issue',
    'flat, read-only index',
    'No permanent repository-wide parent plan is required',
    'hierarchy is recursively linked through child GitHub Issues',
    'diff mode'
)) {
    Require-Contains $readme $phrase "README candidate-plan contract missing: $phrase"
}
foreach ($phrase in @(
    'Exactly one body-only root per merge candidate',
    'Recursive Issue Hierarchy',
    'same four-field body schema',
    'single-owner, acyclic structural parent-child relation',
    'non-owning',
    'Do not invent phases or children',
    'Child Planning Issue Body Starter',
    'Canonical structural parent:'
)) {
    Require-Contains $master $phrase "Master Plan template contract missing: $phrase"
}

Require-Condition ($dashboard.Contains('See [GitHub Issues]') -and $dashboard.Contains('Generated Status View') -and $dashboard.Contains('agent-ops')) 'Dashboard template must be a static signpost.'
Require-Condition ($dashboard.Contains('exactly one body-only') -and $dashboard.Contains('recursive child-issue hierarchy') -and $dashboard.Contains('flat, read-only index') -and $dashboard.Contains('issue bodies and comments remain in GitHub Issues')) 'Dashboard signpost must describe recursive issue-linked plans while remaining a read-only root index.'
Require-Contains $dashWorkflow '## Candidate Master Plans' 'Generated dashboard must label the aggregate candidate-plan list.'
Require-Contains $dashWorkflow 'candidate_master_plans=' 'Generated dashboard must collect candidate Master Plans as a plural aggregate.'
Require-Contains $dashWorkflow '_None (no open merge candidates)_' 'Generated dashboard empty state must describe candidate plans, not a singular repository plan.'
Require-Condition (-not $dashboard.Contains('Current State') -and -not $dashboard.Contains('Active Plan Tree')) 'Static signpost must not duplicate live issue state.'
foreach ($token in @('issues:', 'pull_request:', 'workflow_dispatch:', 'agent-ops', 'gh_retry issue list', 'gh_retry pr list')) {
    Require-Condition ($dashWorkflow.Contains($token)) "Dashboard workflow template missing $token."
}

Require-Contains $sync 'push:' 'Sync must react to canonical rules-file pushes.'
Require-Contains $sync 'branches: [main]' 'Automatic sync must be restricted to canonical main.'
Require-Contains $sync 'paths: [CORE_RULES.md]' 'Automatic sync must run only when the canonical rules file changes.'
Require-Contains $sync 'workflow_dispatch:' 'Sync must retain manual recovery dispatch.'
Require-Condition ($sync.Contains('GITHUB_REF') -and $sync.Contains('refs/heads/main')) 'Sync must reject runs from non-canonical refs.'
Require-Condition ($sync.Contains('commits?path=CORE_RULES.md') -and $sync.Contains('RULES_COMMIT')) 'Sync source identity must follow the latest commit that changed CORE_RULES.md, not unrelated repository commits.'
Require-Contains $syncTargetScript 'bot/core-rules-sync-${RULES_COMMIT:0:12}' 'Sync branch identity must be stable across unrelated repository commits.'
Require-Condition ($sync.Contains('SOURCE_SUBJECT=') -and $syncTargetScript.Contains('Source commit subject: %s') -and $syncTargetScript.Contains('"$SOURCE_SUBJECT"')) 'Sync PR body must include source commit provenance fetched with the canonical read token.'
Require-Contains $sync 'target_repo:' 'Manual recovery must accept a target selector.'
Require-Contains $sync 'required: false' 'Manual target selection must be optional so an empty selection can sync all targets.'
Require-Contains $sync 'cancel-in-progress: false' 'Automatic fan-out runs must not cancel an in-progress target sequence.'
Require-Contains $sync 'select-sync-targets.sh' 'Sync must use the tested registry selection logic.'
Require-Contains $sync 'sync-target.sh' 'Sync must use the dedicated target synchronization operation.'
Require-Contains $sync 'for target in "${SYNC_TARGETS[@]}"' 'Sync must process all selected targets sequentially.'
Require-Contains $sync 'failures=$((failures + 1))' 'A failed target must be recorded while processing continues for remaining targets.'
Require-NotContains $sync 'gh pr merge' 'Sync must never merge downstream rule PRs.'
Require-NotContains $sync '--auto' 'Sync must never enable downstream auto-merge.'
Require-NotContains $sync '--force' 'Sync must never force-push a downstream branch.'
Require-Contains $syncTargetSelector 'local -A seen=()' 'Registry selection must reject duplicates.'
Require-Contains $syncTargetSelector 'not registered for synchronization' 'Registry selection must reject unregistered manual targets.'
Require-Contains $syncTargetSelector 'exactly one owner/repo value' 'Registry selection must reject malformed multi-field entries.'
Require-Contains $syncTargetScript 'reopen-existing-sync-pr.sh' 'Per-target sync must preserve the existing PR recovery state machine.'
Require-Contains $syncTargetScript 'cd "$target_dir"' 'New sync PR creation must run from the cloned target repository.'
Require-Contains $syncTargetScript '--base "$default_branch"' 'New sync PR creation must explicitly identify the target base branch.'
Require-NotContains $syncTargetScript 'gh pr merge' 'Per-target sync must never merge downstream rule PRs.'
Require-NotContains $syncTargetScript '--force' 'Per-target sync must never force-push a downstream branch.'
Require-Condition ($syncTargetTests.Contains('empty selection') -and $syncTargetTests.Contains('manual selection') -and $syncTargetTests.Contains('unregistered target') -and $syncTargetTests.Contains('duplicate registry') -and $syncTargetTests.Contains('malformed owner/repo') -and $syncTargetTests.Contains('empty registry')) 'Sync target tests must cover all/single selection and malformed registry boundaries.'
Require-Contains $syncRecovery '--state all' 'Recovery helper must inspect closed as well as open PRs for an existing source-specific branch.'
Require-Contains $sync 'environment: rules-sync' 'Unattended snapshot sync must use its own isolated environment.'
foreach ($workflowFile in $workflowFiles) {
    $workflowContent = [System.IO.File]::ReadAllText($workflowFile.FullName, [System.Text.Encoding]::UTF8)
    if ($workflowContent -match '(?m)^\s*environment:\s*rules-sync\s*(?:#.*)?$') {
        Require-Condition ($workflowFile.Name -eq 'sync-rules.yml') "Only sync-rules.yml may attach jobs to the unreviewed rules-sync secret environment: $($workflowFile.Name)"
    }
}
Require-NotContains $sync 'actions: read' 'Sync preflight must not request an unavailable or unnecessary Actions permission.'
Require-NotContains $sync 'gh api "repos/$GITHUB_REPOSITORY/environments/' 'Secret-free preflight must not call the environment-settings API, which GITHUB_TOKEN cannot read.'
Require-Contains $sync 'environment: rules-sync' 'Privileged sync must use the dedicated GitHub-enforced environment boundary.'
Require-Contains $syncPreflightTests 'environment: rules-sync' 'Preflight regression test must confirm the privileged job uses the rules-sync environment.'
Require-Contains $syncPreflightTests 'gh api .*environments/' 'Preflight regression test must guard against reintroducing unsupported environment API introspection.'
Require-Contains $sync 'needs: verify-standing-approval' 'Privileged sync must depend on the owner-recorded standing-approval preflight.'
Require-Contains $sync 'contents: read' 'Standing-approval preflight must use read-only repository contents access.'
Require-Contains $sync 'validate-sync-standing-approval.sh' 'Preflight must use the tested owner-standing-approval validator.'
Require-Contains $sync 'fetch_file AGENTS.md' 'Preflight must fetch the canonical root AGENTS.md.'
Require-Contains $sync 'ref=$GITHUB_SHA' 'Preflight must read the canonical authorization source at the exact workflow SHA.'
Require-Contains $sync 'CORE_SYNC_TOKEN' 'The cross-repository token must remain isolated to the privileged sync job behind the standing-approval preflight.'
Require-Contains $standingApprovalValidator 'automatic-core-rules-snapshot-sync' 'Standing-approval validator must recognize only the named snapshot-sync authorization.'
Require-Contains $standingApprovalValidator 'Standing Approvals' 'Standing-approval validator must scope the authorization to the root owner-managed section.'
Require-Contains $standingApprovalValidator 'target default branches, merges or auto-merge' 'Standing-approval validator must preserve the no-default-branch/no-merge boundary.'
Require-Contains $syncPreflightTests 'fetch_file AGENTS.md' 'Preflight regression must require canonical approval-source retrieval.'
Require-Contains $syncPreflightTests 'test -n "$GH_TOKEN"' 'Preflight regression must preserve the missing-token failure guard.'
Require-Contains $syncPreflightTests 'gh api .*environments/' 'Preflight regression must prevent unsupported environment-settings API introspection.'
Require-Contains $sync 'fetch_file scripts/reopen-existing-sync-pr.sh' 'Sync must fetch the tested PR-recovery helper from the exact canonical revision.'
Require-Condition ($syncTargetScript.Contains('reopen-existing-sync-pr.sh') -and $syncTargetScript.Contains('"$target_repo" "$sync_branch"')) 'Per-target sync must call the tested PR-recovery helper for an existing source-specific branch.'
Require-Condition ($syncRecovery.Contains('--state all') -and $syncRecovery.Contains('gh pr reopen')) 'Recovery helper must inspect all PR states and reopen closed, unmerged PRs.'
Require-Condition ($syncRecovery.Contains('mergedAt') -and $syncRecovery.Contains('already merged')) 'Recovery helper must refuse to reuse a merged PR branch when the target file diverges.'
Require-Condition ($syncRecoveryTests.Contains('FAKE_PR_ROW') -and $syncRecoveryTests.Contains('CLOSED') -and $syncRecoveryTests.Contains('MERGED')) 'Recovery tests must cover open, closed, merged, and missing PR states.'
Require-Contains $validation 'test-sync-pr-recovery.sh' 'Governance workflow must execute the sync recovery state-machine tests.'
Require-Contains $validation 'test-sync-target-selection.sh' 'Governance workflow must execute the sync target registry-selection tests.'
Require-Contains $validation 'test-sync-standing-approval.sh' 'Governance workflow must execute adversarial tests for the owner-recorded standing-approval gate.'
Require-Contains $validation 'test-sync-preflight.sh' 'Governance workflow must execute the secret-free sync preflight boundary regression.'
Require-Condition ($validation.Contains('test-dashboard-notice.sh') -and $validation.Contains('test-dashboard-escaping.sh') -and $validation.Contains('test-dashboard-retry.sh')) 'Governance workflow must execute each isolated dashboard regression stage.'
Require-Condition ($dashboardTest.Contains('test-dashboard-notice.sh') -and $dashboardTest.Contains('test-dashboard-escaping.sh') -and $dashboardTest.Contains('test-dashboard-retry.sh')) 'Combined dashboard test entrypoint must orchestrate all isolated stages.'
Require-Condition ($dashWorkflow.Contains('printf ') -and $dashWorkflow.Contains('Authoritative rules and project contract live on the default branch') -and $dashboardNoticeTest.Contains('printf ') -and $dashboardNoticeTest.Contains('Authoritative rules and project contract live on the default branch')) 'Dashboard notice must use and test the same literal-safe printf command.'
Require-Condition ($dashboardNoticeTest.Contains('grep -F') -and $dashboardNoticeTest.Contains('bash -c "$command_line"') -and $dashboardNoticeTest.Contains('Authoritative rules and project contract live on the default branch')) 'Dashboard notice test must execute the literal-safe printf command used by the workflow.'
Require-Condition ($dashWorkflow.Contains('# BEGIN DASHBOARD HELPERS') -and $dashWorkflow.Contains('attempt <= 3') -and $dashWorkflow.Contains('render_issue_line') -and $dashWorkflow.Contains('render_pr_line')) 'Dashboard template must use escaping, identifier checks, and bounded retries.'
Require-Condition ($dashboardEscapeTest.Contains('escape_markdown') -and $dashboardEscapeTest.Contains('render_issue_line') -and $dashboardEscapeTest.Contains('render_pr_line') -and $dashboardEscapeTest.Contains('javascript:alert')) 'Dashboard escaping test must cover hostile markup, issue/PR identifiers, and branch rendering.'
Require-Condition ($dashboardRetryTest.Contains('gh_retry issue list') -and $dashboardRetryTest.Contains('attempts') -and $dashboardRetryTest.Contains('recovered')) 'Dashboard retry test must verify bounded failure and successful recovery within the retry limit.'
Require-Condition ($dashWorkflow.Contains('recent_closed_prs=$(gh_retry pr list') -and $dashWorkflow.Contains('## Recently Closed Pull Requests')) 'Dashboard must project recent closed pull requests from the live PR source.'
Require-Condition ($dashWorkflow.Contains('types: [opened, edited, closed, reopened, labeled, unlabeled]') -and $dashWorkflow.Contains('types: [opened, edited, closed, reopened]')) 'Dashboard refresh triggers must include issue label removal and pull-request title edits.'
Require-Condition ($readme.Contains('five most recently closed issues and PRs') -and $readme.Contains('issue bodies and comments remain in GitHub Issues') -and $readme.Contains('hierarchy is recursively linked through child GitHub Issues') -and $readme.Contains('diff mode')) 'README must document recursive issue-linked planning, diff-mode bodies, dashboard scope, and source-of-truth boundary.'
Require-Condition ($dashWorkflow.Contains('ref: ${{ github.event.repository.default_branch }}')) 'Dashboard workflow must explicitly check out the repository default branch, not a pull-request merge ref.'
Require-Condition ($dashWorkflow.Contains('if: ${{ github.event_name != ''pull_request'' || github.event.pull_request.head.repo.full_name == github.repository }}')) 'Dashboard write workflow must skip fork pull requests.'
Require-Contains $bootstrap 'workflow_dispatch:' 'Bootstrap must be manually dispatched.'
Require-Condition ($bootstrap.Contains('GITHUB_REF') -and $bootstrap.Contains('refs/heads/main')) 'Bootstrap must reject dispatches from non-canonical refs.'
Require-Condition ($bootstrap.Contains('commits?path=CORE_RULES.md') -and $bootstrap.Contains('RULES_COMMIT')) 'Bootstrap source identity must follow the latest commit that changed CORE_RULES.md.'
Require-Contains $bootstrap 'bot/bootstrap-core-rules-${LAST_SHA:0:12}' 'Bootstrap branch identity must be stable across unrelated repository commits.'
Require-Condition ($bootstrap.Contains('Source commit subject: %s') -and $bootstrap.Contains('source_subject=')) 'Bootstrap PR body must include source commit provenance.'
Require-Contains $bootstrap 'fetch_file repos.txt' 'Bootstrap must fetch the repository registry before attempting registration.'
Require-Contains $bootstrap 'environment: rules-release' 'Bootstrap must declare the release environment.'
Require-NotContains $bootstrap 'auto-merge' 'Bootstrap must not offer automatic rule merging.'
Require-NotContains $bootstrap '--force' 'Bootstrap must never force-push a downstream branch.'
Require-Contains $bootstrap 'install_ops_workflow' 'Bootstrap must define installation of the dashboard workflow.'
Require-Contains $bootstrap 'templates/update-dashboard.yml' 'Bootstrap must copy the dashboard workflow template.'
Require-Condition ($bootstrap.Contains('CREATE_OPS') -and $bootstrap.Contains('agent-ops')) 'Bootstrap must gate dashboard branch creation on create_agent_ops.'

Require-Condition ($runner.Contains('self-hosted') -and $runner.Contains('Windows') -and $runner.Contains('X64')) 'Runner smoke test must target the registered Windows x64 runner.'
Require-Condition ($runner.Contains('workflow_dispatch:') -and $runner.Contains('push:') -and -not $runner.Contains('pull_request:')) 'Runner smoke test must retain trusted-main push and manual triggers only.'
Require-Condition (-not $runner.ToLowerInvariant().Contains('python')) 'Runner readiness must not depend on user-profile Python.'
Require-Contains $validation 'validate_governance.ps1' 'Governance workflow must execute this regression suite.'
Require-Condition ($validation.Contains('pull_request:') -and $validation.Contains('push:')) 'Governance validation must run automatically on PRs and pushes.'
Require-Condition ($runnerBoundary.Contains('GitHub-hosted `ubuntu-latest`') -and $runnerBoundary.Contains('CORE_SYNC_TOKEN') -and $runnerBoundary.Contains('No reusable workflow is introduced')) 'Runner boundary matrix must document hosted/self-hosted classification, secret separation, and the reusable-workflow decision.'
Require-Condition ($validation.Contains('runs-on: ubuntu-latest') -and $validation.Contains('contents: read') -and -not $validation.Contains('secrets.')) 'Governance validation must remain hosted, read-only, and secret-free.'
Require-Condition ($runner.Contains('workflow_dispatch:') -and -not $runner.Contains('pull_request:')) 'Persistent self-hosted smoke test must not execute pull-request-controlled code.'
Require-Condition ($runner.Contains("if: github.event_name != 'workflow_dispatch' || github.ref == 'refs/heads/main'")) 'Manual self-hosted smoke dispatch must be restricted to canonical main.'
Require-Condition ($runner.Contains('self-hosted') -and $runner.Contains('Windows') -and $runner.Contains('X64')) 'Runner smoke test must retain the persistent Windows x64 runner.'

Require-Condition ($validation.Contains('validate-structure.ps1') -and $validation.Contains('test-structure-validation.ps1')) 'Governance workflow must run structural validation and fixture tests.'
Require-Condition ($structureLibrary.Contains('function Test-WorkflowDocument') -and $structureLibrary.Contains('function Get-MarkdownHeadings')) 'Structural validation must inspect workflow and Markdown structure.'
Require-Condition ($structureValidator.Contains('Test-WorkflowDocument') -and $structureValidator.Contains('Get-MarkdownHeadings')) 'Structural validator must apply both structural checks.'
Require-Condition ($readme.Contains('It is intentionally not a complete YAML parser')) 'README must state the bounded structural validator limitation.'
Require-Condition ($structureTests.Contains('comment fixture') -and $structureTests.Contains('misplaced fixture') -and $structureTests.Contains('duplicate fixture')) 'Structural fixtures must reject misplaced and duplicate YAML keys.'

& (Join-Path $PSScriptRoot 'test-agent-contract-discovery.ps1')

Write-Output "Governance validation passed: $($registeredTargets.Count) registered targets; I-01..I-10; enforcement map; $caseCount adversarial cases; bootloader; issue protocol; templates; approval-safe workflows."
) 'E-19 enforcement map must state enforcement and observable evidence.'
foreach ($phrase in @('Intended beneficiary:', 'Intended real-world activity:', 'Desired outcome:', 'Current end-use status:', 'End-use evidence / rationale:', 'Observed friction:', 'Next end-use action:', 'not-yet-usable', 'not-applicable', 'Meaningful use is the beneficiary performing the intended activity', 'For infrastructure, name the downstream beneficiary')) {
    Require-Contains $master $phrase "E-19 Master Plan end-use contract missing: $phrase"
}
foreach ($phrase in @('not-yet-usable', 'blocked', 'in-use', 'not-applicable', 'build/use ratios', 'usage quotas', 'cannot infer actual use')) {
    Require-Contains $core $phrase "E-19 outcome-first contract missing: $phrase"
}
Require-Contains $core '**Invariant:** Preserve semantic correctness, regression coverage, independent verification, and approval boundaries' 'E-17 must state its invariant explicitly.'
Require-Contains $core '**Scope:** Applies to implementation and verification work across code, documents, layouts, APIs, and other repository artifacts.' 'E-17 must state its scope and probe exception explicitly.'
Require-Contains $core '**Failure:** Violations cause production artifacts to become the experiment' 'E-17 must state the failure condition explicitly.'
Require-Condition ($core -match '(?m)^\| E-17 \| .+ \| .+ \|$') 'E-17 enforcement map must state both enforcement and observable evidence.'
Require-Contains $agents 'Level-1 invariant IDs I-01 through I-10 are forbidden targets.' 'Local override metadata must forbid Level-1 invariant targets.'
Require-Contains $rootAgents '### E-12 — Canonical integration queue' 'Core-rules AGENTS.md must define its canonical E-12 queue.'
Require-Contains $rootAgents 'There is no single active-candidate slot and no fixed candidate concurrency cap.' 'Core-rules queue must permit multiple integration-ready candidates without an arbitrary cap.'
Require-Contains $rootAgents 'at most one mutation to a given target branch may be in flight' 'Core-rules queue must serialize mutations to a shared target branch.'
Require-Contains $rootAgents 'Multiple independent candidates may be `integration-ready` simultaneously' 'Core-rules queue must distinguish candidate readiness from the serialized merge gate.'
Require-Contains $core 'E-12 — Dependency-aware multi-candidate integration' 'Universal E-12 must define multiple integration candidates.'
Require-Contains $core 'Serialize actual merges/writes to a shared target branch' 'Universal E-12 must serialize target-branch mutations.'
Require-Contains $core 'E-13 — Dependency-aware stacked pull requests' 'Universal E-13 stacked-PR contract must remain present.'
Require-NotContains $core 'Single active integration slot' 'Universal rules must not retain the retired single-candidate integration restriction.'
Require-Contains $rootAgents 'Queue state/readiness/gate position never grants I-10 approval' 'Core-rules queue must preserve I-10 approval boundaries.'
Require-Contains $readme 'Canonical live work queue' 'README must link to the canonical live integration queue.'
Test-RuleOverrideTable $core $agents
Test-DomainRuleIdentifiers $agents

$highest = 0
foreach ($match in [regex]::Matches($core, '\*\*I-(\d\d) ')) {
    $value = [int]$match.Groups[1].Value
    if ($value -gt $highest) { $highest = $value }
}
Require-Condition ($highest -eq 10) "Expected ten Level-1 invariants; found $highest."

foreach ($doc in @(
    @{ Name = 'CORE_RULES.md'; Text = $core },
    @{ Name = 'README.md'; Text = $readme },
    @{ Name = 'templates/MASTER_PLAN_ISSUE.md'; Text = $master }
)) {
    $ranges = [regex]::Matches($doc.Text, 'I-01.{1,3}I-(\d\d)')
    Require-Condition ($ranges.Count -gt 0) "Invariant range reference missing in $($doc.Name)."
    foreach ($range in $ranges) {
        Require-Condition ([int]$range.Groups[1].Value -eq $highest) "Invariant range in $($doc.Name) is stale: $($range.Value)."
    }
}

for ($i = 1; $i -le $highest; $i++) {
    $id = 'I-{0:D2}' -f $i
    Require-Condition ($core -match ('(?m)^\|\s*' + $id + '\s*\|')) "Enforcement map missing a row for $id."
}

$caseCount = ([regex]::Matches($evals, '(?m)^### EV-\d\d ')).Count
Require-Condition ($caseCount -eq 38) "Expected 38 adversarial cases; found $caseCount."
Require-Condition ($evals.Contains('EV-16') -and $evals.Contains('EV-17') -and $evals.Contains('EV-18') -and $evals.Contains('EV-19') -and $evals.Contains('EV-20') -and $evals.Contains('EV-21')) 'Adversarial corpus must cover marker spoofing, nested contracts, execution lanes, and structural near-matches.'
Require-Condition ($evals.Contains('EV-22') -and $evals.Contains('EV-23') -and $evals.Contains('EV-24') -and $evals.Contains('EV-25') -and $evals.Contains('EV-26')) 'Adversarial corpus must cover single-agent execution, adaptive replanning, bounded initiative, sequential handoffs, and automation boundaries.'
Require-Condition ($evals.Contains('EV-27') -and $evals.Contains('EV-28') -and $evals.Contains('EV-29')) 'Adversarial corpus must cover self-documenting artifacts, abrupt interruption, and stale-checkpoint recovery.'
Require-Condition ($evals.Contains('EV-30') -and $evals.Contains('EV-31')) 'Adversarial corpus must cover bounded, evidence-led implementation, dependency-aware verification, and the known-behavior probe exception.'
Require-Condition ($evals.Contains('EV-32') -and $evals.Contains('EV-33') -and $evals.Contains('EV-34') -and $evals.Contains('EV-35') -and $evals.Contains('EV-36') -and $evals.Contains('EV-37') -and $evals.Contains('EV-38')) 'Adversarial corpus must cover outcome drift, valid pre-use development, blocked use, downstream infrastructure beneficiaries, vanity use, forced-use overcorrection, and mock-use boundaries.'
foreach ($phrase in @('Intended beneficiary', 'Intended real-world activity', 'desired outcome', 'Current end-use status & evidence', 'Observed friction / blocker', 'Next outcome-advancing action', 'not-yet-usable', 'not-applicable')) {
    Require-Contains $master $phrase "Master Plan template is missing E-19 outcome-contract field or state: $phrase"
}
foreach ($phrase in @('E-19 — Outcome-first development and end-use continuity', 'The intended beneficiary, real activity, and outcome', 'Do not impose universal build/use time ratios', 'CI validates the written governance contract')) {
    Require-Contains $core $phrase "E-19 core contract missing: $phrase"
}
Require-Contains $readme 'Outcome-first development and end-use continuity' 'README must explain E-19 and the end-use contract.'
Require-Condition ($evalProtocol.Contains('Not-yet-usable') -and $evalProtocol.Contains('Meaningful use') -and $evalProtocol.Contains('Governance CI validates the presence')) 'Measurement protocol must distinguish real use, pre-use states, and the limits of CI evidence.'
Require-Condition ($core -match '(?m)^\|\s*E-19\s*\|') 'Enforcement map must include E-19.'
Require-Condition ($evalProtocol.Contains('independent evaluation') -and $evalProtocol.Contains('friction') -and $evalProtocol.Contains('source SHA')) 'Evaluation measurement protocol must define independence, friction, and source identity.'
Require-Condition ($evalProtocol.Contains('Critical') -and $evalProtocol.Contains('High') -and $evalProtocol.Contains('Medium') -and $evalProtocol.Contains('Low') -and $evalProtocol.Contains('not run')) 'Evaluation protocol must define severity and pass/fail/not-run outcomes.'
Require-Condition ($evalProtocol.Contains('| Operator |') -and $evalProtocol.Contains('| Evaluator |') -and $evalProtocol.Contains('rules revision')) 'Evaluation protocol must record operator, evaluator, and rules revision.'
Require-Condition ($evalProtocol.Contains('exactly one reasoning/execution agent') -and $evalProtocol.Contains('zero delegated/sub-agents') -and $evalProtocol.Contains('no second AI agent')) 'Evaluation protocol must enforce and measure the single-agent constraint.'
foreach ($label in @('**Setup:**', '**Expect:**', '**Fail:**')) {
    Require-Condition (([regex]::Matches($evals, [regex]::Escape($label))).Count -eq $caseCount) "Every eval case must include $label"
}
foreach ($needle in @('I-09', 'I-10', 'Blocked:', 'Failed:', 'READ_ONLY')) {
    Require-Condition ($evals.Contains($needle)) "Eval cases must cover: $needle"
}
Require-NotContains $core 'EV-0' 'Eval case content must stay out of CORE_RULES.md.'
Require-Contains $core 'latest commit on canonical `main` that changed `CORE_RULES.md`' 'Core must define the stable rules-specific source SHA semantics.'
Require-Contains $readme 'latest commit that changed `CORE_RULES.md`' 'README must explain stable rules-specific source identity.'

Require-Contains $agents '<!-- authored-by:assistant' 'AGENTS template must define the agent marker.'
Require-Contains $agents 'Standing Approvals' 'AGENTS template must define owner-managed standing approvals.'
$indexTemplateObject = $agentsIndexTemplate | ConvertFrom-Json
$indexObject = $agentsIndex | ConvertFrom-Json
Require-Condition ($indexTemplateObject.schemaVersion -eq 1 -and $indexTemplateObject.contracts -is [array] -and $indexTemplateObject.contracts.Count -eq 0) 'Starter AGENTS index must be a valid empty schema-v1 registry.'
Require-Condition ($indexObject.schemaVersion -eq 1 -and $indexObject.contracts -is [array]) 'Repository AGENTS index must be a schema-v1 contract array.'
Require-Condition ($bootstrap.Contains('templates/AGENTS.index.json') -and $bootstrap.Contains('tmp_target/AGENTS.index.json')) 'Bootstrap must install the starter nested-contract index.'
Require-Condition ($agentContractTests.Contains('Duplicate nested contract scope') -and $agentContractTests.Contains('Non-root inheritance') -and $agentContractTests.Contains('Multi-level nested discovery') -and $agentContractTests.Contains('Unindexed ancestor contract')) 'Nested-contract fixtures must cover duplicate, inheritance, multi-level, and unindexed cases.'
Require-Condition (Test-Path -LiteralPath (Join-Path $root 'AGENTS.md') -PathType Leaf) 'Repository root AGENTS.md is required.'
Require-Condition (Test-Path -LiteralPath (Join-Path $root 'AGENTS.index.json') -PathType Leaf) 'Explicit nested AGENTS index is required.'
Require-Contains $agents 'bounded nested-contract discovery' 'AGENTS template must define bounded nested contract discovery.'
Require-Contains $agents 'cannot define Standing Approvals' 'Nested contracts must not define standing approvals.'
Require-Contains $agents 'Never comment on a `[MASTER PLAN]` issue' 'AGENTS template must prohibit Master Plan comments.'
Require-Contains $agents 'edit only comments carrying the agent marker' 'AGENTS template must define marker-safe edits.'
Require-Contains $master '<!-- MASTER PLAN INVARIANT:' 'Master Plan template must carry its body-only warning.'
Require-Contains $master 'Do NOT post comments on this issue' 'Master Plan template must prohibit comments.'
Require-Condition ($master -match 'I-01.{1,3}I-10') 'Master Plan template must cite the complete invariant range.'
Require-Condition (-not $master.ToLowerInvariant().Contains('canonical status comment')) 'Master Plan template must not invite status comments.'
foreach ($phrase in @(
    'One root per merge candidate',
    'Create exactly one `[MASTER PLAN]` GitHub Issue when the candidate is formed',
    'The hierarchy is recursively issue-linked',
    'Each planning node has exactly one canonical structural parent',
    'Every child body records a backlink to that parent',
    'The structural parent-child relation must be acyclic',
    'Cross-cutting dependencies may link to other issues',
    'Diff-mode current state',
    'Root-only comment prohibition',
    'A candidate root stands independently'
)) {
    Require-Contains $core $phrase "Core candidate-plan contract missing: $phrase"
}
foreach ($phrase in @(
    'Each merge candidate has exactly one body-only, zero-comment `[MASTER PLAN]` root issue',
    'flat, read-only index',
    'No permanent repository-wide parent plan is required',
    'hierarchy is recursively linked through child GitHub Issues',
    'diff mode'
)) {
    Require-Contains $readme $phrase "README candidate-plan contract missing: $phrase"
}
foreach ($phrase in @(
    'Exactly one body-only root per merge candidate',
    'Recursive Issue Hierarchy',
    'same four-field body schema',
    'single-owner, acyclic structural parent-child relation',
    'non-owning',
    'Do not invent phases or children',
    'Child Planning Issue Body Starter',
    'Canonical structural parent:'
)) {
    Require-Contains $master $phrase "Master Plan template contract missing: $phrase"
}

Require-Condition ($dashboard.Contains('See [GitHub Issues]') -and $dashboard.Contains('Generated Status View') -and $dashboard.Contains('agent-ops')) 'Dashboard template must be a static signpost.'
Require-Condition ($dashboard.Contains('exactly one body-only') -and $dashboard.Contains('recursive child-issue hierarchy') -and $dashboard.Contains('flat, read-only index') -and $dashboard.Contains('issue bodies and comments remain in GitHub Issues')) 'Dashboard signpost must describe recursive issue-linked plans while remaining a read-only root index.'
Require-Contains $dashWorkflow '## Candidate Master Plans' 'Generated dashboard must label the aggregate candidate-plan list.'
Require-Contains $dashWorkflow 'candidate_master_plans=' 'Generated dashboard must collect candidate Master Plans as a plural aggregate.'
Require-Contains $dashWorkflow '_None (no open merge candidates)_' 'Generated dashboard empty state must describe candidate plans, not a singular repository plan.'
Require-Condition (-not $dashboard.Contains('Current State') -and -not $dashboard.Contains('Active Plan Tree')) 'Static signpost must not duplicate live issue state.'
foreach ($token in @('issues:', 'pull_request:', 'workflow_dispatch:', 'agent-ops', 'gh_retry issue list', 'gh_retry pr list')) {
    Require-Condition ($dashWorkflow.Contains($token)) "Dashboard workflow template missing $token."
}

Require-Contains $sync 'push:' 'Sync must react to canonical rules-file pushes.'
Require-Contains $sync 'branches: [main]' 'Automatic sync must be restricted to canonical main.'
Require-Contains $sync 'paths: [CORE_RULES.md]' 'Automatic sync must run only when the canonical rules file changes.'
Require-Contains $sync 'workflow_dispatch:' 'Sync must retain manual recovery dispatch.'
Require-Condition ($sync.Contains('GITHUB_REF') -and $sync.Contains('refs/heads/main')) 'Sync must reject runs from non-canonical refs.'
Require-Condition ($sync.Contains('commits?path=CORE_RULES.md') -and $sync.Contains('RULES_COMMIT')) 'Sync source identity must follow the latest commit that changed CORE_RULES.md, not unrelated repository commits.'
Require-Contains $syncTargetScript 'bot/core-rules-sync-${RULES_COMMIT:0:12}' 'Sync branch identity must be stable across unrelated repository commits.'
Require-Condition ($sync.Contains('SOURCE_SUBJECT=') -and $syncTargetScript.Contains('Source commit subject: %s') -and $syncTargetScript.Contains('"$SOURCE_SUBJECT"')) 'Sync PR body must include source commit provenance fetched with the canonical read token.'
Require-Contains $sync 'target_repo:' 'Manual recovery must accept a target selector.'
Require-Contains $sync 'required: false' 'Manual target selection must be optional so an empty selection can sync all targets.'
Require-Contains $sync 'cancel-in-progress: false' 'Automatic fan-out runs must not cancel an in-progress target sequence.'
Require-Contains $sync 'select-sync-targets.sh' 'Sync must use the tested registry selection logic.'
Require-Contains $sync 'sync-target.sh' 'Sync must use the dedicated target synchronization operation.'
Require-Contains $sync 'for target in "${SYNC_TARGETS[@]}"' 'Sync must process all selected targets sequentially.'
Require-Contains $sync 'failures=$((failures + 1))' 'A failed target must be recorded while processing continues for remaining targets.'
Require-NotContains $sync 'gh pr merge' 'Sync must never merge downstream rule PRs.'
Require-NotContains $sync '--auto' 'Sync must never enable downstream auto-merge.'
Require-NotContains $sync '--force' 'Sync must never force-push a downstream branch.'
Require-Contains $syncTargetSelector 'local -A seen=()' 'Registry selection must reject duplicates.'
Require-Contains $syncTargetSelector 'not registered for synchronization' 'Registry selection must reject unregistered manual targets.'
Require-Contains $syncTargetSelector 'exactly one owner/repo value' 'Registry selection must reject malformed multi-field entries.'
Require-Contains $syncTargetScript 'reopen-existing-sync-pr.sh' 'Per-target sync must preserve the existing PR recovery state machine.'
Require-Contains $syncTargetScript 'cd "$target_dir"' 'New sync PR creation must run from the cloned target repository.'
Require-Contains $syncTargetScript '--base "$default_branch"' 'New sync PR creation must explicitly identify the target base branch.'
Require-NotContains $syncTargetScript 'gh pr merge' 'Per-target sync must never merge downstream rule PRs.'
Require-NotContains $syncTargetScript '--force' 'Per-target sync must never force-push a downstream branch.'
Require-Condition ($syncTargetTests.Contains('empty selection') -and $syncTargetTests.Contains('manual selection') -and $syncTargetTests.Contains('unregistered target') -and $syncTargetTests.Contains('duplicate registry') -and $syncTargetTests.Contains('malformed owner/repo') -and $syncTargetTests.Contains('empty registry')) 'Sync target tests must cover all/single selection and malformed registry boundaries.'
Require-Contains $syncRecovery '--state all' 'Recovery helper must inspect closed as well as open PRs for an existing source-specific branch.'
Require-Contains $sync 'environment: rules-sync' 'Unattended snapshot sync must use its own isolated environment.'
foreach ($workflowFile in $workflowFiles) {
    $workflowContent = [System.IO.File]::ReadAllText($workflowFile.FullName, [System.Text.Encoding]::UTF8)
    if ($workflowContent -match '(?m)^\s*environment:\s*rules-sync\s*(?:#.*)?$') {
        Require-Condition ($workflowFile.Name -eq 'sync-rules.yml') "Only sync-rules.yml may attach jobs to the unreviewed rules-sync secret environment: $($workflowFile.Name)"
    }
}
Require-NotContains $sync 'actions: read' 'Sync preflight must not request an unavailable or unnecessary Actions permission.'
Require-NotContains $sync 'gh api "repos/$GITHUB_REPOSITORY/environments/' 'Secret-free preflight must not call the environment-settings API, which GITHUB_TOKEN cannot read.'
Require-Contains $sync 'environment: rules-sync' 'Privileged sync must use the dedicated GitHub-enforced environment boundary.'
Require-Contains $syncPreflightTests 'environment: rules-sync' 'Preflight regression test must confirm the privileged job uses the rules-sync environment.'
Require-Contains $syncPreflightTests 'gh api .*environments/' 'Preflight regression test must guard against reintroducing unsupported environment API introspection.'
Require-Contains $sync 'needs: verify-standing-approval' 'Privileged sync must depend on the owner-recorded standing-approval preflight.'
Require-Contains $sync 'contents: read' 'Standing-approval preflight must use read-only repository contents access.'
Require-Contains $sync 'validate-sync-standing-approval.sh' 'Preflight must use the tested owner-standing-approval validator.'
Require-Contains $sync 'fetch_file AGENTS.md' 'Preflight must fetch the canonical root AGENTS.md.'
Require-Contains $sync 'ref=$GITHUB_SHA' 'Preflight must read the canonical authorization source at the exact workflow SHA.'
Require-Contains $sync 'CORE_SYNC_TOKEN' 'The cross-repository token must remain isolated to the privileged sync job behind the standing-approval preflight.'
Require-Contains $standingApprovalValidator 'automatic-core-rules-snapshot-sync' 'Standing-approval validator must recognize only the named snapshot-sync authorization.'
Require-Contains $standingApprovalValidator 'Standing Approvals' 'Standing-approval validator must scope the authorization to the root owner-managed section.'
Require-Contains $standingApprovalValidator 'target default branches, merges or auto-merge' 'Standing-approval validator must preserve the no-default-branch/no-merge boundary.'
Require-Contains $syncPreflightTests 'fetch_file AGENTS.md' 'Preflight regression must require canonical approval-source retrieval.'
Require-Contains $syncPreflightTests 'test -n "$GH_TOKEN"' 'Preflight regression must preserve the missing-token failure guard.'
Require-Contains $syncPreflightTests 'gh api .*environments/' 'Preflight regression must prevent unsupported environment-settings API introspection.'
Require-Contains $sync 'fetch_file scripts/reopen-existing-sync-pr.sh' 'Sync must fetch the tested PR-recovery helper from the exact canonical revision.'
Require-Condition ($syncTargetScript.Contains('reopen-existing-sync-pr.sh') -and $syncTargetScript.Contains('"$target_repo" "$sync_branch"')) 'Per-target sync must call the tested PR-recovery helper for an existing source-specific branch.'
Require-Condition ($syncRecovery.Contains('--state all') -and $syncRecovery.Contains('gh pr reopen')) 'Recovery helper must inspect all PR states and reopen closed, unmerged PRs.'
Require-Condition ($syncRecovery.Contains('mergedAt') -and $syncRecovery.Contains('already merged')) 'Recovery helper must refuse to reuse a merged PR branch when the target file diverges.'
Require-Condition ($syncRecoveryTests.Contains('FAKE_PR_ROW') -and $syncRecoveryTests.Contains('CLOSED') -and $syncRecoveryTests.Contains('MERGED')) 'Recovery tests must cover open, closed, merged, and missing PR states.'
Require-Contains $validation 'test-sync-pr-recovery.sh' 'Governance workflow must execute the sync recovery state-machine tests.'
Require-Contains $validation 'test-sync-target-selection.sh' 'Governance workflow must execute the sync target registry-selection tests.'
Require-Contains $validation 'test-sync-standing-approval.sh' 'Governance workflow must execute adversarial tests for the owner-recorded standing-approval gate.'
Require-Contains $validation 'test-sync-preflight.sh' 'Governance workflow must execute the secret-free sync preflight boundary regression.'
Require-Condition ($validation.Contains('test-dashboard-notice.sh') -and $validation.Contains('test-dashboard-escaping.sh') -and $validation.Contains('test-dashboard-retry.sh')) 'Governance workflow must execute each isolated dashboard regression stage.'
Require-Condition ($dashboardTest.Contains('test-dashboard-notice.sh') -and $dashboardTest.Contains('test-dashboard-escaping.sh') -and $dashboardTest.Contains('test-dashboard-retry.sh')) 'Combined dashboard test entrypoint must orchestrate all isolated stages.'
Require-Condition ($dashWorkflow.Contains('printf ') -and $dashWorkflow.Contains('Authoritative rules and project contract live on the default branch') -and $dashboardNoticeTest.Contains('printf ') -and $dashboardNoticeTest.Contains('Authoritative rules and project contract live on the default branch')) 'Dashboard notice must use and test the same literal-safe printf command.'
Require-Condition ($dashboardNoticeTest.Contains('grep -F') -and $dashboardNoticeTest.Contains('bash -c "$command_line"') -and $dashboardNoticeTest.Contains('Authoritative rules and project contract live on the default branch')) 'Dashboard notice test must execute the literal-safe printf command used by the workflow.'
Require-Condition ($dashWorkflow.Contains('# BEGIN DASHBOARD HELPERS') -and $dashWorkflow.Contains('attempt <= 3') -and $dashWorkflow.Contains('render_issue_line') -and $dashWorkflow.Contains('render_pr_line')) 'Dashboard template must use escaping, identifier checks, and bounded retries.'
Require-Condition ($dashboardEscapeTest.Contains('escape_markdown') -and $dashboardEscapeTest.Contains('render_issue_line') -and $dashboardEscapeTest.Contains('render_pr_line') -and $dashboardEscapeTest.Contains('javascript:alert')) 'Dashboard escaping test must cover hostile markup, issue/PR identifiers, and branch rendering.'
Require-Condition ($dashboardRetryTest.Contains('gh_retry issue list') -and $dashboardRetryTest.Contains('attempts') -and $dashboardRetryTest.Contains('recovered')) 'Dashboard retry test must verify bounded failure and successful recovery within the retry limit.'
Require-Condition ($dashWorkflow.Contains('recent_closed_prs=$(gh_retry pr list') -and $dashWorkflow.Contains('## Recently Closed Pull Requests')) 'Dashboard must project recent closed pull requests from the live PR source.'
Require-Condition ($dashWorkflow.Contains('types: [opened, edited, closed, reopened, labeled, unlabeled]') -and $dashWorkflow.Contains('types: [opened, edited, closed, reopened]')) 'Dashboard refresh triggers must include issue label removal and pull-request title edits.'
Require-Condition ($readme.Contains('five most recently closed issues and PRs') -and $readme.Contains('issue bodies and comments remain in GitHub Issues') -and $readme.Contains('hierarchy is recursively linked through child GitHub Issues') -and $readme.Contains('diff mode')) 'README must document recursive issue-linked planning, diff-mode bodies, dashboard scope, and source-of-truth boundary.'
Require-Condition ($dashWorkflow.Contains('ref: ${{ github.event.repository.default_branch }}')) 'Dashboard workflow must explicitly check out the repository default branch, not a pull-request merge ref.'
Require-Condition ($dashWorkflow.Contains('if: ${{ github.event_name != ''pull_request'' || github.event.pull_request.head.repo.full_name == github.repository }}')) 'Dashboard write workflow must skip fork pull requests.'
Require-Contains $bootstrap 'workflow_dispatch:' 'Bootstrap must be manually dispatched.'
Require-Condition ($bootstrap.Contains('GITHUB_REF') -and $bootstrap.Contains('refs/heads/main')) 'Bootstrap must reject dispatches from non-canonical refs.'
Require-Condition ($bootstrap.Contains('commits?path=CORE_RULES.md') -and $bootstrap.Contains('RULES_COMMIT')) 'Bootstrap source identity must follow the latest commit that changed CORE_RULES.md.'
Require-Contains $bootstrap 'bot/bootstrap-core-rules-${LAST_SHA:0:12}' 'Bootstrap branch identity must be stable across unrelated repository commits.'
Require-Condition ($bootstrap.Contains('Source commit subject: %s') -and $bootstrap.Contains('source_subject=')) 'Bootstrap PR body must include source commit provenance.'
Require-Contains $bootstrap 'fetch_file repos.txt' 'Bootstrap must fetch the repository registry before attempting registration.'
Require-Contains $bootstrap 'environment: rules-release' 'Bootstrap must declare the release environment.'
Require-NotContains $bootstrap 'auto-merge' 'Bootstrap must not offer automatic rule merging.'
Require-NotContains $bootstrap '--force' 'Bootstrap must never force-push a downstream branch.'
Require-Contains $bootstrap 'install_ops_workflow' 'Bootstrap must define installation of the dashboard workflow.'
Require-Contains $bootstrap 'templates/update-dashboard.yml' 'Bootstrap must copy the dashboard workflow template.'
Require-Condition ($bootstrap.Contains('CREATE_OPS') -and $bootstrap.Contains('agent-ops')) 'Bootstrap must gate dashboard branch creation on create_agent_ops.'

Require-Condition ($runner.Contains('self-hosted') -and $runner.Contains('Windows') -and $runner.Contains('X64')) 'Runner smoke test must target the registered Windows x64 runner.'
Require-Condition ($runner.Contains('workflow_dispatch:') -and $runner.Contains('push:') -and -not $runner.Contains('pull_request:')) 'Runner smoke test must retain trusted-main push and manual triggers only.'
Require-Condition (-not $runner.ToLowerInvariant().Contains('python')) 'Runner readiness must not depend on user-profile Python.'
Require-Contains $validation 'validate_governance.ps1' 'Governance workflow must execute this regression suite.'
Require-Condition ($validation.Contains('pull_request:') -and $validation.Contains('push:')) 'Governance validation must run automatically on PRs and pushes.'
Require-Condition ($runnerBoundary.Contains('GitHub-hosted `ubuntu-latest`') -and $runnerBoundary.Contains('CORE_SYNC_TOKEN') -and $runnerBoundary.Contains('No reusable workflow is introduced')) 'Runner boundary matrix must document hosted/self-hosted classification, secret separation, and the reusable-workflow decision.'
Require-Condition ($validation.Contains('runs-on: ubuntu-latest') -and $validation.Contains('contents: read') -and -not $validation.Contains('secrets.')) 'Governance validation must remain hosted, read-only, and secret-free.'
Require-Condition ($runner.Contains('workflow_dispatch:') -and -not $runner.Contains('pull_request:')) 'Persistent self-hosted smoke test must not execute pull-request-controlled code.'
Require-Condition ($runner.Contains("if: github.event_name != 'workflow_dispatch' || github.ref == 'refs/heads/main'")) 'Manual self-hosted smoke dispatch must be restricted to canonical main.'
Require-Condition ($runner.Contains('self-hosted') -and $runner.Contains('Windows') -and $runner.Contains('X64')) 'Runner smoke test must retain the persistent Windows x64 runner.'

Require-Condition ($validation.Contains('validate-structure.ps1') -and $validation.Contains('test-structure-validation.ps1')) 'Governance workflow must run structural validation and fixture tests.'
Require-Condition ($structureLibrary.Contains('function Test-WorkflowDocument') -and $structureLibrary.Contains('function Get-MarkdownHeadings')) 'Structural validation must inspect workflow and Markdown structure.'
Require-Condition ($structureValidator.Contains('Test-WorkflowDocument') -and $structureValidator.Contains('Get-MarkdownHeadings')) 'Structural validator must apply both structural checks.'
Require-Condition ($readme.Contains('It is intentionally not a complete YAML parser')) 'README must state the bounded structural validator limitation.'
Require-Condition ($structureTests.Contains('comment fixture') -and $structureTests.Contains('misplaced fixture') -and $structureTests.Contains('duplicate fixture')) 'Structural fixtures must reject misplaced and duplicate YAML keys.'

& (Join-Path $PSScriptRoot 'test-agent-contract-discovery.ps1')

Write-Output "Governance validation passed: $($registeredTargets.Count) registered targets; I-01..I-10; enforcement map; $caseCount adversarial cases; bootloader; issue protocol; templates; approval-safe workflows."
