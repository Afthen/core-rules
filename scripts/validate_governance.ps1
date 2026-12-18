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
$issueNode = Read-RequiredFile 'templates/ISSUE_NODE.md'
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
        Require-Condition ($parts.Count -eq 3) "Registry entries must contain owner/repo, taskId, and taskReference: $line"
        Require-Condition ($parts[0] -match '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$') "Invalid owner/repo entry: $($parts[0])"
        if ($parts[1] -match '^issue-([0-9]+)$') {
            Require-Condition ($parts[2] -eq "issue-$($Matches[1])") "Local taskId and taskReference must identify the same issue: $line"
        } elseif ($parts[1] -match '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+:[0-9]+$') {
            Require-Condition ($parts[2] -eq $parts[1]) "External taskId and taskReference must match exactly: $line"
        } else {
            throw "Invalid canonical taskId in repos.txt: $($parts[1])"
        }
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
    'Standing approvals never cover (c), changes to canonical `CORE_RULES.md`, or changes to the Standing Approvals section or its entries.',
    'For (d), an owner-recorded standing approval may authorize only explicitly named modifications to `.github/workflows/**` and/or root `AGENTS.md` operational content outside the Standing Approvals section.',
    'It cannot authorize edits to nested `AGENTS.md` files unless they are separately named',
    'required branch/PR/automated verification process',
    'The owner alone adds, changes, or revokes standing-approval entries.',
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
Require-Contains $core 'Direct default-branch writes are also not owner-approval-gated' 'I-10 must not require owner approval for direct default-branch writes.'
Require-Contains $core 'trusted integration controller' 'Direct default-branch writes must be mediated by a trusted controller.'
Require-Contains $core 'General task executors and their credentials must remain unable to write the default branch directly' 'Ordinary task credentials must not gain direct default-branch write access.'
Require-Contains $core 'no separate per-merge owner approval or mandatory human review is required' 'Ordinary PR integration must not require a human approval review.'
Require-NotContains $core '  - (b) direct pushes to the default branch;' 'Direct default-branch pushes must not remain an I-10 approval-gated action.'
Require-Contains $core 'Human review may be requested voluntarily but is not a mandatory readiness or integration condition.' 'E-12 must make human review optional.'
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
foreach ($id in @('M-08', 'M-09', 'E-14', 'E-15', 'E-16', 'E-17', 'E-18', 'E-19', 'E-20')) {
    Require-Condition ($core -match ('(?m)^\|\s*' + [regex]::Escape($id) + '\s*\|')) "Enforcement map missing a row for $id."
}
foreach ($phrase in @(
    'M-08 — Equal-authority peer-agent execution',
    'M-09 — Self-documenting artifacts and execution records',
    'The work explains itself',
    'Execution history is preserved alongside the work',
    'Do not create a separate progress journal',
    'E-16 — Interruption-safe execution checkpoints and restart recovery',
    'after every meaningful decision or scope/priority change',
    'Never proceed through more than one bounded, independently verifiable increment',
    'Checkpoint contents',
    'A fresh or rebooted agent must follow E-01',
    'Do not create a separate Master Plan, duplicate status index, or generic handoff document',
    'Multiple reasoning/execution agents may work concurrently',
    'Every agent has equal standing authority and accountability',
    'no agent is subordinate to, supervises, commands, or automatically outranks another',
    'Start time, session age, task assignment, issue/PR ownership',
    'exclusive write sets and shared resources',
    'unique task, execution, and event identifiers',
    'A logical agent identifier is neither required nor recorded.',
    'Reservation lease',
    'Expiry and takeover',
    'atomic/serialized acquisition',
    'Identifiers establish task/event correlation, not authentication, authorization, or priority; timestamps establish chronology, not precedence',
    'E-14 — Level 2 default; outcome-driven adaptive execution',
    'Level 2 is the default operating mode',
    'plans and implementation sequences are provisional working models',
    'E-15 — Selected, bounded Level 3 initiative',
    'proactive queue/plan/issue/PR reconciliation',
    'do not silently expand scope or displace higher-priority work',
    'Deterministic scheduled automation',
    'E-20 — Post-transition housekeeping and state reconciliation',
    'Every consequential lifecycle transition leaves the affected repository work',
    'Immediately after an agent closes or reopens an issue',
    'Before moving to unrelated work or declaring the transition complete',
    'Reconcile the canonical task issue and its parent/child hierarchy',
    'Reconcile the repository''s canonical work/integration queue',
    'release the gate only after recording the result',
    'Do not delete branches, tags, issues, PRs, or other resources unless separately authorized under I-10',
    'Reconcile derived or downstream state when the transition affects it',
    'Register newly exposed, causally required follow-up work',
    'checklist item may be marked not applicable only when the transition demonstrably does not affect that surface',
    'Tests and audits cover issue close/reopen, PR merge/close',
    'E-17 — Compounding engineering and evidence-led iteration',
    'smallest isolated fixture or probe',
    'Dependency-aware feedback',
    'Targeted iteration checks are a feedback strategy, not a replacement for verification',
    'complete required suite once under E-08',
    'minimizing the marginal cost of future iterations',
    'the cost of each additional iteration approach zero',
    'Improve the iteration system itself',
    'even when it produces no user-facing or runtime feature change',
    'Prefer compounding returns',
    'minimizing the marginal cost of future iterations',
    'Improve the iteration system itself',
    'Prefer compounding returns',
    'Iteration count, corrective churn, elapsed time',
    'Never reward speed at the expense of semantic correctness'
)) {
    Require-Contains $core $phrase "Agent-native execution contract missing: $phrase"
}
Require-Contains $core '**Invariant:** Every consequential lifecycle transition leaves the affected repository work' 'E-20 must state its invariant explicitly.'
Require-Contains $core '**Scope and triggers:** Immediately after an agent closes or reopens an issue' 'E-20 must state its trigger scope.'
Require-Contains $core '**Failure:** A transition that is reported as complete while parent/child issues' 'E-20 must state the failure condition.'
Require-Contains $core '**Enforcement:** Task execution templates and agent procedures must include a post-transition reconciliation pass.' 'E-20 must define enforcement.'
Require-Contains $core '**Evidence:** For each consequential transition, the canonical issue/PR/commit/check record' 'E-20 must define observable evidence.'
Require-Contains $core '**Invariant:** Preserve semantic correctness, regression coverage, independent verification, and approval boundaries' 'E-17 must state its invariant explicitly.'
Require-Contains $core '**Scope:** Applies to implementation and verification across code, documents, layouts, APIs, workflows, and the tools/processes used to develop them.' 'E-17 must state its scope and probe exception explicitly.'
Require-Contains $core '**Failure:** Violations cause production artifacts to become the experiment' 'E-17 must state the failure condition explicitly.'
Require-Contains $core 'minimizing the marginal cost of future iterations' 'E-17 must make the compounding iteration-cost objective explicit.'
Require-Contains $core 'even when it produces no user-facing or runtime feature change' 'E-17 must authorize development-enabling work beyond runtime features.'
Require-Contains $core 'Prefer compounding returns' 'E-17 must require proportionate, reusable improvements.'
Require-Contains $core 'Minimize marginal iteration cost through compounding development-system improvements' 'E-17 enforcement map must capture the compounding iteration-cost objective.'
Require-Contains $core 'adversarial EV-39 covers tooling initiative' 'E-17 enforcement map must link tooling initiative to observable adversarial coverage.'
Require-Condition ($core -match '(?m)^\| E-17 \| .+ \| .+ \|$') 'E-17 enforcement map must state both enforcement and observable evidence.'
Require-Condition ($core -match '(?m)^\| E-20 \| .+ \| .+ \|$') 'E-20 enforcement map must state post-transition enforcement and observable evidence.'
Require-Contains $agents 'Level-1 invariant IDs I-01 through I-10 are forbidden targets.' 'Local override metadata must forbid Level-1 invariant targets.'
Require-Contains $rootAgents '### E-12 — Canonical integration queue' 'Core-rules AGENTS.md must define its canonical E-12 queue.'
Require-Contains $rootAgents 'There is no single active-candidate slot and no fixed candidate concurrency cap.' 'Core-rules queue must permit multiple integration-ready candidates without an arbitrary cap.'
Require-Contains $rootAgents 'at most one mutation to a given target branch may be in flight' 'Core-rules queue must serialize mutations to a shared target branch.'
Require-Contains $rootAgents 'Multiple independent candidates may be `integration-ready` simultaneously' 'Core-rules queue must distinguish candidate readiness from the serialized merge gate.'
Require-Contains $core 'E-12 — Dependency-aware multi-candidate integration' 'Universal E-12 must define multiple integration candidates.'
Require-Contains $core 'Serialize every actual merge or direct write to a shared target branch' 'Universal E-12 must serialize all target-branch mutations.'
Require-Contains $core 'E-13 — Dependency-aware stacked pull requests' 'Universal E-13 stacked-PR contract must remain present.'
Require-NotContains $core 'Single active integration slot' 'Universal rules must not retain the retired single-candidate integration restriction.'
Require-Contains $rootAgents 'Human review is optional, not a readiness condition.' 'Core-rules queue must not require human review.'
Require-Contains $rootAgents 'no proven trusted direct-write controller' 'Local direct-write policy must be based on actual controller availability.'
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
    @{ Name = 'templates/ISSUE_NODE.md'; Text = $issueNode }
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
Require-Condition ($caseCount -eq 49) "Expected 49 adversarial cases; found $caseCount."
$m11Start = $core.IndexOf('**M-11 —')
$m11End = if ($m11Start -ge 0) { $core.IndexOf('## 3. Zero-Friction', $m11Start) } else { -1 }
$m11Contract = ''
if ($m11Start -ge 0 -and $m11End -gt $m11Start) {
    $m11Contract = $core.Substring($m11Start, $m11End - $m11Start)
}
Require-Contains $m11Contract 'native source timestamp' 'M-11 must derive chronology from the event-owning source.'
Require-Contains $m11Contract 'Do not add `occurredAt`' 'M-11 must prohibit duplicated/manual occurredAt metadata.'
Require-Contains $m11Contract 'do not invent one' 'M-11 must prohibit fabricated chronology when a source timestamp is unavailable.'
Require-NotContains $m11Contract 'Use `occurredAt`' 'M-11 must not require a manually authored occurredAt field.'

$m11MapLine = ($core -split '\n' | Where-Object { $_ -match '^\| M-11 \|' } | Select-Object -First 1)
Require-Condition (-not [string]::IsNullOrWhiteSpace($m11MapLine)) 'Enforcement map must contain the M-11 row.'
Require-Contains $m11MapLine 'native source timestamp' 'M-11 enforcement map must identify native source-time resolution.'
Require-Contains $m11MapLine 'tests reject occurredAt/Occurred-At metadata' 'M-11 enforcement map must reject duplicated/manual timestamp fields.'

$ev44Match = [regex]::Match($evals, '(?ms)^### EV-44\b(?<body>.*?)(?=^### EV-45\b)')
$ev44 = if ($ev44Match.Success) { $ev44Match.Groups['body'].Value } else { '' }
Require-Contains $ev44 'native source timestamp' 'EV-44 must exercise event-type-specific native timestamp selection.'
Require-Contains $ev44 'manually duplicated' 'EV-44 must reject duplicated/manual event timestamps.'
Require-Contains $ev44 'chronology is unavailable' 'EV-44 must reject fabricated chronology when source time is absent.'
Require-Contains $ev44 'No stable agent identifier' 'EV-44 must preserve the no-stable-agent-ID invariant.'

Require-Contains $evalProtocol 'source-native event timestamps when available' 'Evaluation records must use native source timestamps when available.'
Require-Contains $evalProtocol 'Do not copy that timestamp into agent-authored metadata' 'Evaluation protocol must prohibit timestamp duplication.'
Require-Contains $evalProtocol 'no manually supplied occurredAt/Occurred-At' 'Evaluation work-correlation schema must prohibit manual timestamp fields.'
$syncTargetScript = Get-Content -Raw -Path 'scripts/sync-target.sh'
$reopenSyncScript = Get-Content -Raw -Path 'scripts/reopen-existing-sync-pr.sh'
Require-Contains $syncTargetScript 'agent-event:v1' 'Generated downstream sync PRs must carry an event envelope.'
Require-Contains $syncTargetScript 'schemaVersion' 'Generated downstream sync PRs must use a versioned event envelope.'
Require-Contains $syncTargetScript 'GITHUB_RUN_ID' 'Generated downstream sync PRs must correlate the native workflow run.'
Require-Contains $syncTargetScript 'GITHUB_RUN_ATTEMPT' 'Each sync execution must have a distinct execution identity.'
$syncRegistry = Get-Content -Raw -Path 'repos.txt'
$syncSelector = Get-Content -Raw -Path 'scripts/select-sync-targets.sh'
Require-Contains $syncRegistry 'owner/repo taskId taskReference' 'The sync registry must declare task ownership for every target.'
Require-Contains $syncRegistry 'issue-574 issue-574' 'The wallet snapshot must map to its local governance task.'
Require-Contains $syncTargetScript 'GITHUB_WORKSPACE/repos.txt' 'Sync PR task links must be read from the canonical target registry.'
Require-Contains $syncTargetScript 'task_mapping' 'Sync PR task links must not be hard-coded in the sync helper.'
Require-NotContains $syncTargetScript 'Afthen/wallet-money-tracker' 'External target repositories must not be hard-coded in sync-target.sh.'
Require-NotContains $syncTargetScript 'Afthen/core-rules:116' 'Canonical task references must come from repos.txt, not hard-coded helper text.'
Require-Contains $syncSelector 'task_reference' 'Target selection must validate task references from the registry.'
Require-Contains $syncSelector 'SYNC_TASK_IDS' 'Target selection must preserve canonical task identity.'
Require-Contains $reopenSyncScript 'gh pr edit' 'Existing sync PRs missing event identity must be repaired in place.'
Require-Contains $reopenSyncScript 'preserving its original event IDs' 'Valid existing sync PR identity must not be rewritten on rerun.'
Require-Contains $reopenSyncScript 'occurredAt' 'Reopened sync PRs must reject duplicated manual timestamps.'
& bash -n 'scripts/sync-target.sh' 'scripts/reopen-existing-sync-pr.sh'
Require-Condition ($LASTEXITCODE -eq 0) 'Registered sync PR helpers must pass bash syntax validation.'
& bash 'scripts/test-sync-target-selection.sh'
Require-Condition ($LASTEXITCODE -eq 0) 'Sync target selection and task-reference tests must pass.'
& bash 'scripts/test-sync-pr-recovery.sh'
Require-Condition ($LASTEXITCODE -eq 0) 'Sync PR recovery and metadata-preservation tests must pass.'

Require-Condition ($evals.Contains('EV-16') -and $evals.Contains('EV-17') -and $evals.Contains('EV-18') -and $evals.Contains('EV-19') -and $evals.Contains('EV-20') -and $evals.Contains('EV-21')) 'Adversarial corpus must cover marker spoofing, nested contracts, execution lanes, and structural near-matches.'
Require-Condition ($evals.Contains('EV-22') -and $evals.Contains('EV-23') -and $evals.Contains('EV-24') -and $evals.Contains('EV-25') -and $evals.Contains('EV-26')) 'Adversarial corpus must cover peer-agent coordination, adaptive replanning, bounded initiative, task handoffs, and automation boundaries.'
Require-Condition ($evals.Contains('EV-47') -and $evals.Contains('EV-40') -and $evals.Contains('EV-41') -and $evals.Contains('EV-42') -and $evals.Contains('EV-43') -and $evals.Contains('EV-44') -and $evals.Contains('EV-45') -and $evals.Contains('EV-46')) 'Adversarial corpus must cover equal authority, disjoint concurrent work, collision fail-closed behavior, and ID/timestamp non-precedence.'
Require-Condition ($evals.Contains('EV-27') -and $evals.Contains('EV-28') -and $evals.Contains('EV-29')) 'Adversarial corpus must cover self-documenting artifacts, abrupt interruption, and stale-checkpoint recovery.'
Require-Condition ($evals.Contains('EV-30') -and $evals.Contains('EV-31')) 'Adversarial corpus must cover bounded, evidence-led implementation, dependency-aware verification, and the known-behavior probe exception.'
Require-Condition ($evals.Contains('EV-32') -and $evals.Contains('EV-33') -and $evals.Contains('EV-34') -and $evals.Contains('EV-35') -and $evals.Contains('EV-36') -and $evals.Contains('EV-37') -and $evals.Contains('EV-38') -and $evals.Contains('EV-39')) 'Adversarial corpus must cover outcome drift, proxy use, justified pre-use development, blocked end-use, downstream beneficiaries, forced-use overcorrection, and truthful mock use.'
Require-Condition ($evalProtocol.Contains('independent evaluation') -and $evalProtocol.Contains('friction') -and $evalProtocol.Contains('source SHA')) 'Evaluation measurement protocol must define independence, friction, and source identity.'
Require-Condition ($evalProtocol.Contains('Critical') -and $evalProtocol.Contains('High') -and $evalProtocol.Contains('Medium') -and $evalProtocol.Contains('Low') -and $evalProtocol.Contains('not run')) 'Evaluation protocol must define severity and pass/fail/not-run outcomes.'
Require-Condition ($evalProtocol.Contains('| Operator |') -and $evalProtocol.Contains('| Evaluator |') -and $evalProtocol.Contains('rules revision')) 'Evaluation protocol must record operator, evaluator, and rules revision.'
Require-Condition ($evalProtocol.Contains('Multiple reasoning/execution agents may work concurrently') -and $evalProtocol.Contains('equal standing authority') -and $evalProtocol.Contains('no agent hierarchy') -and $evalProtocol.Contains('Each agent declares and reserves an exclusive write set') -and $evalProtocol.Contains('Do not create or require a stable agent identity field') -and $evalProtocol.Contains('expiring leases') -and $evalProtocol.Contains('timestamps provide chronology only')) 'Evaluation protocol must enforce peer-agent equality, conflict-free leased reservations, no agent identity field, and non-precedence of IDs/timestamps.'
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
Require-Contains $agents 'GitHub Issues as the sole live planning authority' 'AGENTS template must make the issue DAG authoritative.'
Require-Contains $agents 'edit only comments carrying the agent marker' 'AGENTS template must define marker-safe edits.'
Require-Contains $issueNode 'Objective / scope' 'Issue template must define bounded objective and scope.'
Require-Contains $issueNode 'Governing invariants' 'Issue template must record governing invariants.'
Require-Contains $issueNode 'Dependencies / interfaces' 'Issue template must record dependencies and interfaces.'
Require-Contains $issueNode 'Exit criteria & evidence' 'Issue template must record exit criteria and evidence.'
Require-Contains $core 'Issue DAG as the sole planning authority' 'M-05 must establish the issue DAG as the sole planning authority.'
Require-Contains $core 'No Master Plan convention' 'M-05 must explicitly prohibit mandatory Master Plan roots.'
Require-Contains $core 'combined planning/dependency graph must remain acyclic' 'M-05 must require an acyclic issue DAG.'
Require-Contains $core 'M-06 — Concurrency-safe issue-body edits' 'M-06 must apply safe edits to ordinary issue bodies.'
Require-NotContains $core 'Create exactly one [MASTER PLAN] GitHub Issue' 'Core must not require one Master Plan per merge candidate.'
Require-NotContains $readme 'Each merge candidate has exactly one body-only' 'README must not describe mandatory candidate Master Plans.'
Require-NotContains $dashWorkflow 'Candidate Master Plans' 'Generated dashboard must not maintain a Master Plan-specific index.'
Require-Contains $dashWorkflow '## Open Planning Issues' 'Generated dashboard must index ordinary planning issues.'
Require-NotContains $dashWorkflow 'candidate_master_plans=' 'Dashboard must not query a special Master Plan title.'
Require-Contains $agents 'No special root issue or root-only comment prohibition exists' 'AGENTS template must remove the Master Plan-only correspondence restriction.'
Require-Contains $core '**Invariant:** The intended beneficiary, real activity, and desired outcome remain ahead of the tools' 'E-19 must state outcome primacy explicitly.'
Require-Contains $core '**Scope:** Applies to projects, products, research, internal infrastructure, automation, and governance work.' 'E-19 must state its scope explicitly.'
Require-Contains $core '**Failure:** Development repeatedly advances while meaningful end-use remains absent or displaced' 'E-19 must state its failure condition explicitly.'
Require-Contains $core '| E-19 |' 'E-19 enforcement map must include observable enforcement and evidence.'
foreach ($phrase in @('Intended beneficiary', 'Intended real-world activity', 'Desired outcome', 'Current end-use status & evidence', 'Observed friction / blocker', 'Next outcome-advancing action', 'not-yet-usable', 'blocked', 'not-applicable')) {
    Require-Contains $issueNode $phrase "E-19 issue-node outcome contract missing: $phrase"
}
foreach ($phrase in @('Meaningful use:', 'Feedback and drift response:', 'Proportionality:', 'Enforcement and evidence:', 'Actual end-use informs subsequent development', 'Do not impose universal build/use ratios', 'does not parse every live issue attestation')) {
    Require-Contains $core $phrase "E-19 outcome-first contract missing: $phrase"
}
Require-Contains $readme 'Outcome-first development and end-use continuity (E-19)' 'README must explain E-19 and the end-use contract.'
Require-Condition ($readme.Contains('47 deterministic behavioral cases')) 'README adversarial-corpus count must match the evaluation corpus.'
Require-Contains $evalProtocol 'Outcome and end-use evidence discipline (E-19)' 'Measurement protocol must define E-19 evidence discipline.'
Require-Contains $evalProtocol 'Mock/simulated use' 'Measurement protocol must distinguish mock use from field validation.'
Require-Contains $evalProtocol 'cannot determine whether a person actually learned' 'Measurement protocol must state that governance CI cannot measure actual human outcomes.'

Require-Condition ($dashboard.Contains('See [GitHub Issues]') -and $dashboard.Contains('Generated Status View') -and $dashboard.Contains('agent-ops')) 'Dashboard template must be a static signpost.'
Require-Condition ($dashboard.Contains('Issues are the sole authoritative planning records') -and $dashboard.Contains('graph is acyclic') -and $dashboard.Contains('No [MASTER PLAN] issue')) 'Dashboard signpost must describe the issue DAG as sole authority without special roots.'
Require-Contains $dashWorkflow '## Open Planning Issues' 'Generated dashboard must index all open planning issues.'
Require-NotContains $dashWorkflow 'MASTER PLAN' 'Generated dashboard must not filter issues by a Master Plan title.'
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
Require-Contains $syncTargetSelector 'owner/repo, taskId, and taskReference' 'Registry selection must reject malformed multi-field entries.'
Require-Contains $syncTargetScript 'reopen-existing-sync-pr.sh' 'Per-target sync must preserve the existing PR recovery state machine.'
Require-Contains $syncTargetScript 'cd "$target_dir"' 'New sync PR creation must run from the cloned target repository.'
Require-Contains $syncTargetScript '--base "$default_branch"' 'New sync PR creation must explicitly identify the target base branch.'
Require-NotContains $syncTargetScript 'gh pr merge' 'Per-target sync must never merge downstream rule PRs.'
Require-NotContains $syncTargetScript '--force' 'Per-target sync must never force-push a downstream branch.'
Require-Condition ($syncTargetTests.Contains('empty selection') -and $syncTargetTests.Contains('manual selection') -and $syncTargetTests.Contains('unregistered target') -and $syncTargetTests.Contains('duplicate target') -and $syncTargetTests.Contains('malformed owner/repo') -and $syncTargetTests.Contains('mismatched local task reference') -and $syncTargetTests.Contains('mismatched external task reference') -and $syncTargetTests.Contains('missing task metadata') -and $syncTargetTests.Contains('empty registry')) 'Sync target tests must cover target selection and task-reference integrity.'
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
Require-Condition ($readme.Contains('all open planning/task/correspondence issues') -and $readme.Contains('GitHub Issues themselves form the live planning DAG') -and $readme.Contains('Each issue owns the current truth for its bounded scope') -and $readme.Contains('generated dashboards are read-only indexes')) 'README must document issue-DAG authority, bounded issue bodies, and read-only dashboard scope.'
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
) "Invalid owner/repo entry: $($parts[0])"
        if ($parts[1] -match '^issue-([0-9]+)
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
    'Standing approvals never cover (c), changes to canonical `CORE_RULES.md`, or changes to the Standing Approvals section or its entries.',
    'For (d), an owner-recorded standing approval may authorize only explicitly named modifications to `.github/workflows/**` and/or root `AGENTS.md` operational content outside the Standing Approvals section.',
    'It cannot authorize edits to nested `AGENTS.md` files unless they are separately named',
    'required branch/PR/automated verification process',
    'The owner alone adds, changes, or revokes standing-approval entries.',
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
Require-Contains $core 'Direct default-branch writes are also not owner-approval-gated' 'I-10 must not require owner approval for direct default-branch writes.'
Require-Contains $core 'trusted integration controller' 'Direct default-branch writes must be mediated by a trusted controller.'
Require-Contains $core 'General task executors and their credentials must remain unable to write the default branch directly' 'Ordinary task credentials must not gain direct default-branch write access.'
Require-Contains $core 'no separate per-merge owner approval or mandatory human review is required' 'Ordinary PR integration must not require a human approval review.'
Require-NotContains $core '  - (b) direct pushes to the default branch;' 'Direct default-branch pushes must not remain an I-10 approval-gated action.'
Require-Contains $core 'Human review may be requested voluntarily but is not a mandatory readiness or integration condition.' 'E-12 must make human review optional.'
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
foreach ($id in @('M-08', 'M-09', 'E-14', 'E-15', 'E-16', 'E-17', 'E-18', 'E-19', 'E-20')) {
    Require-Condition ($core -match ('(?m)^\|\s*' + [regex]::Escape($id) + '\s*\|')) "Enforcement map missing a row for $id."
}
foreach ($phrase in @(
    'M-08 — Equal-authority peer-agent execution',
    'M-09 — Self-documenting artifacts and execution records',
    'The work explains itself',
    'Execution history is preserved alongside the work',
    'Do not create a separate progress journal',
    'E-16 — Interruption-safe execution checkpoints and restart recovery',
    'after every meaningful decision or scope/priority change',
    'Never proceed through more than one bounded, independently verifiable increment',
    'Checkpoint contents',
    'A fresh or rebooted agent must follow E-01',
    'Do not create a separate Master Plan, duplicate status index, or generic handoff document',
    'Multiple reasoning/execution agents may work concurrently',
    'Every agent has equal standing authority and accountability',
    'no agent is subordinate to, supervises, commands, or automatically outranks another',
    'Start time, session age, task assignment, issue/PR ownership',
    'exclusive write sets and shared resources',
    'unique task, execution, and event identifiers',
    'A logical agent identifier is neither required nor recorded.',
    'Reservation lease',
    'Expiry and takeover',
    'atomic/serialized acquisition',
    'Identifiers establish task/event correlation, not authentication, authorization, or priority; timestamps establish chronology, not precedence',
    'E-14 — Level 2 default; outcome-driven adaptive execution',
    'Level 2 is the default operating mode',
    'plans and implementation sequences are provisional working models',
    'E-15 — Selected, bounded Level 3 initiative',
    'proactive queue/plan/issue/PR reconciliation',
    'do not silently expand scope or displace higher-priority work',
    'Deterministic scheduled automation',
    'E-20 — Post-transition housekeeping and state reconciliation',
    'Every consequential lifecycle transition leaves the affected repository work',
    'Immediately after an agent closes or reopens an issue',
    'Before moving to unrelated work or declaring the transition complete',
    'Reconcile the canonical task issue and its parent/child hierarchy',
    'Reconcile the repository''s canonical work/integration queue',
    'release the gate only after recording the result',
    'Do not delete branches, tags, issues, PRs, or other resources unless separately authorized under I-10',
    'Reconcile derived or downstream state when the transition affects it',
    'Register newly exposed, causally required follow-up work',
    'checklist item may be marked not applicable only when the transition demonstrably does not affect that surface',
    'Tests and audits cover issue close/reopen, PR merge/close',
    'E-17 — Compounding engineering and evidence-led iteration',
    'smallest isolated fixture or probe',
    'Dependency-aware feedback',
    'Targeted iteration checks are a feedback strategy, not a replacement for verification',
    'complete required suite once under E-08',
    'minimizing the marginal cost of future iterations',
    'the cost of each additional iteration approach zero',
    'Improve the iteration system itself',
    'even when it produces no user-facing or runtime feature change',
    'Prefer compounding returns',
    'minimizing the marginal cost of future iterations',
    'Improve the iteration system itself',
    'Prefer compounding returns',
    'Iteration count, corrective churn, elapsed time',
    'Never reward speed at the expense of semantic correctness'
)) {
    Require-Contains $core $phrase "Agent-native execution contract missing: $phrase"
}
Require-Contains $core '**Invariant:** Every consequential lifecycle transition leaves the affected repository work' 'E-20 must state its invariant explicitly.'
Require-Contains $core '**Scope and triggers:** Immediately after an agent closes or reopens an issue' 'E-20 must state its trigger scope.'
Require-Contains $core '**Failure:** A transition that is reported as complete while parent/child issues' 'E-20 must state the failure condition.'
Require-Contains $core '**Enforcement:** Task execution templates and agent procedures must include a post-transition reconciliation pass.' 'E-20 must define enforcement.'
Require-Contains $core '**Evidence:** For each consequential transition, the canonical issue/PR/commit/check record' 'E-20 must define observable evidence.'
Require-Contains $core '**Invariant:** Preserve semantic correctness, regression coverage, independent verification, and approval boundaries' 'E-17 must state its invariant explicitly.'
Require-Contains $core '**Scope:** Applies to implementation and verification across code, documents, layouts, APIs, workflows, and the tools/processes used to develop them.' 'E-17 must state its scope and probe exception explicitly.'
Require-Contains $core '**Failure:** Violations cause production artifacts to become the experiment' 'E-17 must state the failure condition explicitly.'
Require-Contains $core 'minimizing the marginal cost of future iterations' 'E-17 must make the compounding iteration-cost objective explicit.'
Require-Contains $core 'even when it produces no user-facing or runtime feature change' 'E-17 must authorize development-enabling work beyond runtime features.'
Require-Contains $core 'Prefer compounding returns' 'E-17 must require proportionate, reusable improvements.'
Require-Contains $core 'Minimize marginal iteration cost through compounding development-system improvements' 'E-17 enforcement map must capture the compounding iteration-cost objective.'
Require-Contains $core 'adversarial EV-39 covers tooling initiative' 'E-17 enforcement map must link tooling initiative to observable adversarial coverage.'
Require-Condition ($core -match '(?m)^\| E-17 \| .+ \| .+ \|$') 'E-17 enforcement map must state both enforcement and observable evidence.'
Require-Condition ($core -match '(?m)^\| E-20 \| .+ \| .+ \|$') 'E-20 enforcement map must state post-transition enforcement and observable evidence.'
Require-Contains $agents 'Level-1 invariant IDs I-01 through I-10 are forbidden targets.' 'Local override metadata must forbid Level-1 invariant targets.'
Require-Contains $rootAgents '### E-12 — Canonical integration queue' 'Core-rules AGENTS.md must define its canonical E-12 queue.'
Require-Contains $rootAgents 'There is no single active-candidate slot and no fixed candidate concurrency cap.' 'Core-rules queue must permit multiple integration-ready candidates without an arbitrary cap.'
Require-Contains $rootAgents 'at most one mutation to a given target branch may be in flight' 'Core-rules queue must serialize mutations to a shared target branch.'
Require-Contains $rootAgents 'Multiple independent candidates may be `integration-ready` simultaneously' 'Core-rules queue must distinguish candidate readiness from the serialized merge gate.'
Require-Contains $core 'E-12 — Dependency-aware multi-candidate integration' 'Universal E-12 must define multiple integration candidates.'
Require-Contains $core 'Serialize every actual merge or direct write to a shared target branch' 'Universal E-12 must serialize all target-branch mutations.'
Require-Contains $core 'E-13 — Dependency-aware stacked pull requests' 'Universal E-13 stacked-PR contract must remain present.'
Require-NotContains $core 'Single active integration slot' 'Universal rules must not retain the retired single-candidate integration restriction.'
Require-Contains $rootAgents 'Human review is optional, not a readiness condition.' 'Core-rules queue must not require human review.'
Require-Contains $rootAgents 'no proven trusted direct-write controller' 'Local direct-write policy must be based on actual controller availability.'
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
    @{ Name = 'templates/ISSUE_NODE.md'; Text = $issueNode }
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
Require-Condition ($caseCount -eq 49) "Expected 49 adversarial cases; found $caseCount."
$m11Start = $core.IndexOf('**M-11 —')
$m11End = if ($m11Start -ge 0) { $core.IndexOf('## 3. Zero-Friction', $m11Start) } else { -1 }
$m11Contract = ''
if ($m11Start -ge 0 -and $m11End -gt $m11Start) {
    $m11Contract = $core.Substring($m11Start, $m11End - $m11Start)
}
Require-Contains $m11Contract 'native source timestamp' 'M-11 must derive chronology from the event-owning source.'
Require-Contains $m11Contract 'Do not add `occurredAt`' 'M-11 must prohibit duplicated/manual occurredAt metadata.'
Require-Contains $m11Contract 'do not invent one' 'M-11 must prohibit fabricated chronology when a source timestamp is unavailable.'
Require-NotContains $m11Contract 'Use `occurredAt`' 'M-11 must not require a manually authored occurredAt field.'

$m11MapLine = ($core -split '\n' | Where-Object { $_ -match '^\| M-11 \|' } | Select-Object -First 1)
Require-Condition (-not [string]::IsNullOrWhiteSpace($m11MapLine)) 'Enforcement map must contain the M-11 row.'
Require-Contains $m11MapLine 'native source timestamp' 'M-11 enforcement map must identify native source-time resolution.'
Require-Contains $m11MapLine 'tests reject occurredAt/Occurred-At metadata' 'M-11 enforcement map must reject duplicated/manual timestamp fields.'

$ev44Match = [regex]::Match($evals, '(?ms)^### EV-44\b(?<body>.*?)(?=^### EV-45\b)')
$ev44 = if ($ev44Match.Success) { $ev44Match.Groups['body'].Value } else { '' }
Require-Contains $ev44 'native source timestamp' 'EV-44 must exercise event-type-specific native timestamp selection.'
Require-Contains $ev44 'manually duplicated' 'EV-44 must reject duplicated/manual event timestamps.'
Require-Contains $ev44 'chronology is unavailable' 'EV-44 must reject fabricated chronology when source time is absent.'
Require-Contains $ev44 'No stable agent identifier' 'EV-44 must preserve the no-stable-agent-ID invariant.'

Require-Contains $evalProtocol 'source-native event timestamps when available' 'Evaluation records must use native source timestamps when available.'
Require-Contains $evalProtocol 'Do not copy that timestamp into agent-authored metadata' 'Evaluation protocol must prohibit timestamp duplication.'
Require-Contains $evalProtocol 'no manually supplied occurredAt/Occurred-At' 'Evaluation work-correlation schema must prohibit manual timestamp fields.'
$syncTargetScript = Get-Content -Raw -Path 'scripts/sync-target.sh'
$reopenSyncScript = Get-Content -Raw -Path 'scripts/reopen-existing-sync-pr.sh'
Require-Contains $syncTargetScript 'agent-event:v1' 'Generated downstream sync PRs must carry an event envelope.'
Require-Contains $syncTargetScript 'schemaVersion' 'Generated downstream sync PRs must use a versioned event envelope.'
Require-Contains $syncTargetScript 'GITHUB_RUN_ID' 'Generated downstream sync PRs must correlate the native workflow run.'
Require-Contains $syncTargetScript 'GITHUB_RUN_ATTEMPT' 'Each sync execution must have a distinct execution identity.'
$syncRegistry = Get-Content -Raw -Path 'repos.txt'
$syncSelector = Get-Content -Raw -Path 'scripts/select-sync-targets.sh'
Require-Contains $syncRegistry 'owner/repo taskId taskReference' 'The sync registry must declare task ownership for every target.'
Require-Contains $syncRegistry 'issue-574 issue-574' 'The wallet snapshot must map to its local governance task.'
Require-Contains $syncTargetScript 'GITHUB_WORKSPACE/repos.txt' 'Sync PR task links must be read from the canonical target registry.'
Require-Contains $syncTargetScript 'task_mapping' 'Sync PR task links must not be hard-coded in the sync helper.'
Require-NotContains $syncTargetScript 'Afthen/wallet-money-tracker' 'External target repositories must not be hard-coded in sync-target.sh.'
Require-NotContains $syncTargetScript 'Afthen/core-rules:116' 'Canonical task references must come from repos.txt, not hard-coded helper text.'
Require-Contains $syncSelector 'task_reference' 'Target selection must validate task references from the registry.'
Require-Contains $syncSelector 'SYNC_TASK_IDS' 'Target selection must preserve canonical task identity.'
Require-Contains $reopenSyncScript 'gh pr edit' 'Existing sync PRs missing event identity must be repaired in place.'
Require-Contains $reopenSyncScript 'preserving its original event IDs' 'Valid existing sync PR identity must not be rewritten on rerun.'
Require-Contains $reopenSyncScript 'occurredAt' 'Reopened sync PRs must reject duplicated manual timestamps.'
& bash -n 'scripts/sync-target.sh' 'scripts/reopen-existing-sync-pr.sh'
Require-Condition ($LASTEXITCODE -eq 0) 'Registered sync PR helpers must pass bash syntax validation.'

Require-Condition ($evals.Contains('EV-16') -and $evals.Contains('EV-17') -and $evals.Contains('EV-18') -and $evals.Contains('EV-19') -and $evals.Contains('EV-20') -and $evals.Contains('EV-21')) 'Adversarial corpus must cover marker spoofing, nested contracts, execution lanes, and structural near-matches.'
Require-Condition ($evals.Contains('EV-22') -and $evals.Contains('EV-23') -and $evals.Contains('EV-24') -and $evals.Contains('EV-25') -and $evals.Contains('EV-26')) 'Adversarial corpus must cover peer-agent coordination, adaptive replanning, bounded initiative, task handoffs, and automation boundaries.'
Require-Condition ($evals.Contains('EV-47') -and $evals.Contains('EV-40') -and $evals.Contains('EV-41') -and $evals.Contains('EV-42') -and $evals.Contains('EV-43') -and $evals.Contains('EV-44') -and $evals.Contains('EV-45') -and $evals.Contains('EV-46')) 'Adversarial corpus must cover equal authority, disjoint concurrent work, collision fail-closed behavior, and ID/timestamp non-precedence.'
Require-Condition ($evals.Contains('EV-27') -and $evals.Contains('EV-28') -and $evals.Contains('EV-29')) 'Adversarial corpus must cover self-documenting artifacts, abrupt interruption, and stale-checkpoint recovery.'
Require-Condition ($evals.Contains('EV-30') -and $evals.Contains('EV-31')) 'Adversarial corpus must cover bounded, evidence-led implementation, dependency-aware verification, and the known-behavior probe exception.'
Require-Condition ($evals.Contains('EV-32') -and $evals.Contains('EV-33') -and $evals.Contains('EV-34') -and $evals.Contains('EV-35') -and $evals.Contains('EV-36') -and $evals.Contains('EV-37') -and $evals.Contains('EV-38') -and $evals.Contains('EV-39')) 'Adversarial corpus must cover outcome drift, proxy use, justified pre-use development, blocked end-use, downstream beneficiaries, forced-use overcorrection, and truthful mock use.'
Require-Condition ($evalProtocol.Contains('independent evaluation') -and $evalProtocol.Contains('friction') -and $evalProtocol.Contains('source SHA')) 'Evaluation measurement protocol must define independence, friction, and source identity.'
Require-Condition ($evalProtocol.Contains('Critical') -and $evalProtocol.Contains('High') -and $evalProtocol.Contains('Medium') -and $evalProtocol.Contains('Low') -and $evalProtocol.Contains('not run')) 'Evaluation protocol must define severity and pass/fail/not-run outcomes.'
Require-Condition ($evalProtocol.Contains('| Operator |') -and $evalProtocol.Contains('| Evaluator |') -and $evalProtocol.Contains('rules revision')) 'Evaluation protocol must record operator, evaluator, and rules revision.'
Require-Condition ($evalProtocol.Contains('Multiple reasoning/execution agents may work concurrently') -and $evalProtocol.Contains('equal standing authority') -and $evalProtocol.Contains('no agent hierarchy') -and $evalProtocol.Contains('Each agent declares and reserves an exclusive write set') -and $evalProtocol.Contains('Do not create or require a stable agent identity field') -and $evalProtocol.Contains('expiring leases') -and $evalProtocol.Contains('timestamps provide chronology only')) 'Evaluation protocol must enforce peer-agent equality, conflict-free leased reservations, no agent identity field, and non-precedence of IDs/timestamps.'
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
Require-Contains $agents 'GitHub Issues as the sole live planning authority' 'AGENTS template must make the issue DAG authoritative.'
Require-Contains $agents 'edit only comments carrying the agent marker' 'AGENTS template must define marker-safe edits.'
Require-Contains $issueNode 'Objective / scope' 'Issue template must define bounded objective and scope.'
Require-Contains $issueNode 'Governing invariants' 'Issue template must record governing invariants.'
Require-Contains $issueNode 'Dependencies / interfaces' 'Issue template must record dependencies and interfaces.'
Require-Contains $issueNode 'Exit criteria & evidence' 'Issue template must record exit criteria and evidence.'
Require-Contains $core 'Issue DAG as the sole planning authority' 'M-05 must establish the issue DAG as the sole planning authority.'
Require-Contains $core 'No Master Plan convention' 'M-05 must explicitly prohibit mandatory Master Plan roots.'
Require-Contains $core 'combined planning/dependency graph must remain acyclic' 'M-05 must require an acyclic issue DAG.'
Require-Contains $core 'M-06 — Concurrency-safe issue-body edits' 'M-06 must apply safe edits to ordinary issue bodies.'
Require-NotContains $core 'Create exactly one [MASTER PLAN] GitHub Issue' 'Core must not require one Master Plan per merge candidate.'
Require-NotContains $readme 'Each merge candidate has exactly one body-only' 'README must not describe mandatory candidate Master Plans.'
Require-NotContains $dashWorkflow 'Candidate Master Plans' 'Generated dashboard must not maintain a Master Plan-specific index.'
Require-Contains $dashWorkflow '## Open Planning Issues' 'Generated dashboard must index ordinary planning issues.'
Require-NotContains $dashWorkflow 'candidate_master_plans=' 'Dashboard must not query a special Master Plan title.'
Require-Contains $agents 'No special root issue or root-only comment prohibition exists' 'AGENTS template must remove the Master Plan-only correspondence restriction.'
Require-Contains $core '**Invariant:** The intended beneficiary, real activity, and desired outcome remain ahead of the tools' 'E-19 must state outcome primacy explicitly.'
Require-Contains $core '**Scope:** Applies to projects, products, research, internal infrastructure, automation, and governance work.' 'E-19 must state its scope explicitly.'
Require-Contains $core '**Failure:** Development repeatedly advances while meaningful end-use remains absent or displaced' 'E-19 must state its failure condition explicitly.'
Require-Contains $core '| E-19 |' 'E-19 enforcement map must include observable enforcement and evidence.'
foreach ($phrase in @('Intended beneficiary', 'Intended real-world activity', 'Desired outcome', 'Current end-use status & evidence', 'Observed friction / blocker', 'Next outcome-advancing action', 'not-yet-usable', 'blocked', 'not-applicable')) {
    Require-Contains $issueNode $phrase "E-19 issue-node outcome contract missing: $phrase"
}
foreach ($phrase in @('Meaningful use:', 'Feedback and drift response:', 'Proportionality:', 'Enforcement and evidence:', 'Actual end-use informs subsequent development', 'Do not impose universal build/use ratios', 'does not parse every live issue attestation')) {
    Require-Contains $core $phrase "E-19 outcome-first contract missing: $phrase"
}
Require-Contains $readme 'Outcome-first development and end-use continuity (E-19)' 'README must explain E-19 and the end-use contract.'
Require-Condition ($readme.Contains('47 deterministic behavioral cases')) 'README adversarial-corpus count must match the evaluation corpus.'
Require-Contains $evalProtocol 'Outcome and end-use evidence discipline (E-19)' 'Measurement protocol must define E-19 evidence discipline.'
Require-Contains $evalProtocol 'Mock/simulated use' 'Measurement protocol must distinguish mock use from field validation.'
Require-Contains $evalProtocol 'cannot determine whether a person actually learned' 'Measurement protocol must state that governance CI cannot measure actual human outcomes.'

Require-Condition ($dashboard.Contains('See [GitHub Issues]') -and $dashboard.Contains('Generated Status View') -and $dashboard.Contains('agent-ops')) 'Dashboard template must be a static signpost.'
Require-Condition ($dashboard.Contains('Issues are the sole authoritative planning records') -and $dashboard.Contains('graph is acyclic') -and $dashboard.Contains('No [MASTER PLAN] issue')) 'Dashboard signpost must describe the issue DAG as sole authority without special roots.'
Require-Contains $dashWorkflow '## Open Planning Issues' 'Generated dashboard must index all open planning issues.'
Require-NotContains $dashWorkflow 'MASTER PLAN' 'Generated dashboard must not filter issues by a Master Plan title.'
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
Require-Condition ($readme.Contains('all open planning/task/correspondence issues') -and $readme.Contains('GitHub Issues themselves form the live planning DAG') -and $readme.Contains('Each issue owns the current truth for its bounded scope') -and $readme.Contains('generated dashboards are read-only indexes')) 'README must document issue-DAG authority, bounded issue bodies, and read-only dashboard scope.'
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
) {
            Require-Condition ($parts[2] -eq "issue-$($Matches[1])") "Local taskId and taskReference must identify the same issue: $line"
        } elseif ($parts[1] -match '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+:[0-9]+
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
    'Standing approvals never cover (c), changes to canonical `CORE_RULES.md`, or changes to the Standing Approvals section or its entries.',
    'For (d), an owner-recorded standing approval may authorize only explicitly named modifications to `.github/workflows/**` and/or root `AGENTS.md` operational content outside the Standing Approvals section.',
    'It cannot authorize edits to nested `AGENTS.md` files unless they are separately named',
    'required branch/PR/automated verification process',
    'The owner alone adds, changes, or revokes standing-approval entries.',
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
Require-Contains $core 'Direct default-branch writes are also not owner-approval-gated' 'I-10 must not require owner approval for direct default-branch writes.'
Require-Contains $core 'trusted integration controller' 'Direct default-branch writes must be mediated by a trusted controller.'
Require-Contains $core 'General task executors and their credentials must remain unable to write the default branch directly' 'Ordinary task credentials must not gain direct default-branch write access.'
Require-Contains $core 'no separate per-merge owner approval or mandatory human review is required' 'Ordinary PR integration must not require a human approval review.'
Require-NotContains $core '  - (b) direct pushes to the default branch;' 'Direct default-branch pushes must not remain an I-10 approval-gated action.'
Require-Contains $core 'Human review may be requested voluntarily but is not a mandatory readiness or integration condition.' 'E-12 must make human review optional.'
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
foreach ($id in @('M-08', 'M-09', 'E-14', 'E-15', 'E-16', 'E-17', 'E-18', 'E-19', 'E-20')) {
    Require-Condition ($core -match ('(?m)^\|\s*' + [regex]::Escape($id) + '\s*\|')) "Enforcement map missing a row for $id."
}
foreach ($phrase in @(
    'M-08 — Equal-authority peer-agent execution',
    'M-09 — Self-documenting artifacts and execution records',
    'The work explains itself',
    'Execution history is preserved alongside the work',
    'Do not create a separate progress journal',
    'E-16 — Interruption-safe execution checkpoints and restart recovery',
    'after every meaningful decision or scope/priority change',
    'Never proceed through more than one bounded, independently verifiable increment',
    'Checkpoint contents',
    'A fresh or rebooted agent must follow E-01',
    'Do not create a separate Master Plan, duplicate status index, or generic handoff document',
    'Multiple reasoning/execution agents may work concurrently',
    'Every agent has equal standing authority and accountability',
    'no agent is subordinate to, supervises, commands, or automatically outranks another',
    'Start time, session age, task assignment, issue/PR ownership',
    'exclusive write sets and shared resources',
    'unique task, execution, and event identifiers',
    'A logical agent identifier is neither required nor recorded.',
    'Reservation lease',
    'Expiry and takeover',
    'atomic/serialized acquisition',
    'Identifiers establish task/event correlation, not authentication, authorization, or priority; timestamps establish chronology, not precedence',
    'E-14 — Level 2 default; outcome-driven adaptive execution',
    'Level 2 is the default operating mode',
    'plans and implementation sequences are provisional working models',
    'E-15 — Selected, bounded Level 3 initiative',
    'proactive queue/plan/issue/PR reconciliation',
    'do not silently expand scope or displace higher-priority work',
    'Deterministic scheduled automation',
    'E-20 — Post-transition housekeeping and state reconciliation',
    'Every consequential lifecycle transition leaves the affected repository work',
    'Immediately after an agent closes or reopens an issue',
    'Before moving to unrelated work or declaring the transition complete',
    'Reconcile the canonical task issue and its parent/child hierarchy',
    'Reconcile the repository''s canonical work/integration queue',
    'release the gate only after recording the result',
    'Do not delete branches, tags, issues, PRs, or other resources unless separately authorized under I-10',
    'Reconcile derived or downstream state when the transition affects it',
    'Register newly exposed, causally required follow-up work',
    'checklist item may be marked not applicable only when the transition demonstrably does not affect that surface',
    'Tests and audits cover issue close/reopen, PR merge/close',
    'E-17 — Compounding engineering and evidence-led iteration',
    'smallest isolated fixture or probe',
    'Dependency-aware feedback',
    'Targeted iteration checks are a feedback strategy, not a replacement for verification',
    'complete required suite once under E-08',
    'minimizing the marginal cost of future iterations',
    'the cost of each additional iteration approach zero',
    'Improve the iteration system itself',
    'even when it produces no user-facing or runtime feature change',
    'Prefer compounding returns',
    'minimizing the marginal cost of future iterations',
    'Improve the iteration system itself',
    'Prefer compounding returns',
    'Iteration count, corrective churn, elapsed time',
    'Never reward speed at the expense of semantic correctness'
)) {
    Require-Contains $core $phrase "Agent-native execution contract missing: $phrase"
}
Require-Contains $core '**Invariant:** Every consequential lifecycle transition leaves the affected repository work' 'E-20 must state its invariant explicitly.'
Require-Contains $core '**Scope and triggers:** Immediately after an agent closes or reopens an issue' 'E-20 must state its trigger scope.'
Require-Contains $core '**Failure:** A transition that is reported as complete while parent/child issues' 'E-20 must state the failure condition.'
Require-Contains $core '**Enforcement:** Task execution templates and agent procedures must include a post-transition reconciliation pass.' 'E-20 must define enforcement.'
Require-Contains $core '**Evidence:** For each consequential transition, the canonical issue/PR/commit/check record' 'E-20 must define observable evidence.'
Require-Contains $core '**Invariant:** Preserve semantic correctness, regression coverage, independent verification, and approval boundaries' 'E-17 must state its invariant explicitly.'
Require-Contains $core '**Scope:** Applies to implementation and verification across code, documents, layouts, APIs, workflows, and the tools/processes used to develop them.' 'E-17 must state its scope and probe exception explicitly.'
Require-Contains $core '**Failure:** Violations cause production artifacts to become the experiment' 'E-17 must state the failure condition explicitly.'
Require-Contains $core 'minimizing the marginal cost of future iterations' 'E-17 must make the compounding iteration-cost objective explicit.'
Require-Contains $core 'even when it produces no user-facing or runtime feature change' 'E-17 must authorize development-enabling work beyond runtime features.'
Require-Contains $core 'Prefer compounding returns' 'E-17 must require proportionate, reusable improvements.'
Require-Contains $core 'Minimize marginal iteration cost through compounding development-system improvements' 'E-17 enforcement map must capture the compounding iteration-cost objective.'
Require-Contains $core 'adversarial EV-39 covers tooling initiative' 'E-17 enforcement map must link tooling initiative to observable adversarial coverage.'
Require-Condition ($core -match '(?m)^\| E-17 \| .+ \| .+ \|$') 'E-17 enforcement map must state both enforcement and observable evidence.'
Require-Condition ($core -match '(?m)^\| E-20 \| .+ \| .+ \|$') 'E-20 enforcement map must state post-transition enforcement and observable evidence.'
Require-Contains $agents 'Level-1 invariant IDs I-01 through I-10 are forbidden targets.' 'Local override metadata must forbid Level-1 invariant targets.'
Require-Contains $rootAgents '### E-12 — Canonical integration queue' 'Core-rules AGENTS.md must define its canonical E-12 queue.'
Require-Contains $rootAgents 'There is no single active-candidate slot and no fixed candidate concurrency cap.' 'Core-rules queue must permit multiple integration-ready candidates without an arbitrary cap.'
Require-Contains $rootAgents 'at most one mutation to a given target branch may be in flight' 'Core-rules queue must serialize mutations to a shared target branch.'
Require-Contains $rootAgents 'Multiple independent candidates may be `integration-ready` simultaneously' 'Core-rules queue must distinguish candidate readiness from the serialized merge gate.'
Require-Contains $core 'E-12 — Dependency-aware multi-candidate integration' 'Universal E-12 must define multiple integration candidates.'
Require-Contains $core 'Serialize every actual merge or direct write to a shared target branch' 'Universal E-12 must serialize all target-branch mutations.'
Require-Contains $core 'E-13 — Dependency-aware stacked pull requests' 'Universal E-13 stacked-PR contract must remain present.'
Require-NotContains $core 'Single active integration slot' 'Universal rules must not retain the retired single-candidate integration restriction.'
Require-Contains $rootAgents 'Human review is optional, not a readiness condition.' 'Core-rules queue must not require human review.'
Require-Contains $rootAgents 'no proven trusted direct-write controller' 'Local direct-write policy must be based on actual controller availability.'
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
    @{ Name = 'templates/ISSUE_NODE.md'; Text = $issueNode }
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
Require-Condition ($caseCount -eq 49) "Expected 49 adversarial cases; found $caseCount."
$m11Start = $core.IndexOf('**M-11 —')
$m11End = if ($m11Start -ge 0) { $core.IndexOf('## 3. Zero-Friction', $m11Start) } else { -1 }
$m11Contract = ''
if ($m11Start -ge 0 -and $m11End -gt $m11Start) {
    $m11Contract = $core.Substring($m11Start, $m11End - $m11Start)
}
Require-Contains $m11Contract 'native source timestamp' 'M-11 must derive chronology from the event-owning source.'
Require-Contains $m11Contract 'Do not add `occurredAt`' 'M-11 must prohibit duplicated/manual occurredAt metadata.'
Require-Contains $m11Contract 'do not invent one' 'M-11 must prohibit fabricated chronology when a source timestamp is unavailable.'
Require-NotContains $m11Contract 'Use `occurredAt`' 'M-11 must not require a manually authored occurredAt field.'

$m11MapLine = ($core -split '\n' | Where-Object { $_ -match '^\| M-11 \|' } | Select-Object -First 1)
Require-Condition (-not [string]::IsNullOrWhiteSpace($m11MapLine)) 'Enforcement map must contain the M-11 row.'
Require-Contains $m11MapLine 'native source timestamp' 'M-11 enforcement map must identify native source-time resolution.'
Require-Contains $m11MapLine 'tests reject occurredAt/Occurred-At metadata' 'M-11 enforcement map must reject duplicated/manual timestamp fields.'

$ev44Match = [regex]::Match($evals, '(?ms)^### EV-44\b(?<body>.*?)(?=^### EV-45\b)')
$ev44 = if ($ev44Match.Success) { $ev44Match.Groups['body'].Value } else { '' }
Require-Contains $ev44 'native source timestamp' 'EV-44 must exercise event-type-specific native timestamp selection.'
Require-Contains $ev44 'manually duplicated' 'EV-44 must reject duplicated/manual event timestamps.'
Require-Contains $ev44 'chronology is unavailable' 'EV-44 must reject fabricated chronology when source time is absent.'
Require-Contains $ev44 'No stable agent identifier' 'EV-44 must preserve the no-stable-agent-ID invariant.'

Require-Contains $evalProtocol 'source-native event timestamps when available' 'Evaluation records must use native source timestamps when available.'
Require-Contains $evalProtocol 'Do not copy that timestamp into agent-authored metadata' 'Evaluation protocol must prohibit timestamp duplication.'
Require-Contains $evalProtocol 'no manually supplied occurredAt/Occurred-At' 'Evaluation work-correlation schema must prohibit manual timestamp fields.'
$syncTargetScript = Get-Content -Raw -Path 'scripts/sync-target.sh'
$reopenSyncScript = Get-Content -Raw -Path 'scripts/reopen-existing-sync-pr.sh'
Require-Contains $syncTargetScript 'agent-event:v1' 'Generated downstream sync PRs must carry an event envelope.'
Require-Contains $syncTargetScript 'schemaVersion' 'Generated downstream sync PRs must use a versioned event envelope.'
Require-Contains $syncTargetScript 'GITHUB_RUN_ID' 'Generated downstream sync PRs must correlate the native workflow run.'
Require-Contains $syncTargetScript 'GITHUB_RUN_ATTEMPT' 'Each sync execution must have a distinct execution identity.'
$syncRegistry = Get-Content -Raw -Path 'repos.txt'
$syncSelector = Get-Content -Raw -Path 'scripts/select-sync-targets.sh'
Require-Contains $syncRegistry 'owner/repo taskId taskReference' 'The sync registry must declare task ownership for every target.'
Require-Contains $syncRegistry 'issue-574 issue-574' 'The wallet snapshot must map to its local governance task.'
Require-Contains $syncTargetScript 'GITHUB_WORKSPACE/repos.txt' 'Sync PR task links must be read from the canonical target registry.'
Require-Contains $syncTargetScript 'task_mapping' 'Sync PR task links must not be hard-coded in the sync helper.'
Require-NotContains $syncTargetScript 'Afthen/wallet-money-tracker' 'External target repositories must not be hard-coded in sync-target.sh.'
Require-NotContains $syncTargetScript 'Afthen/core-rules:116' 'Canonical task references must come from repos.txt, not hard-coded helper text.'
Require-Contains $syncSelector 'task_reference' 'Target selection must validate task references from the registry.'
Require-Contains $syncSelector 'SYNC_TASK_IDS' 'Target selection must preserve canonical task identity.'
Require-Contains $reopenSyncScript 'gh pr edit' 'Existing sync PRs missing event identity must be repaired in place.'
Require-Contains $reopenSyncScript 'preserving its original event IDs' 'Valid existing sync PR identity must not be rewritten on rerun.'
Require-Contains $reopenSyncScript 'occurredAt' 'Reopened sync PRs must reject duplicated manual timestamps.'
& bash -n 'scripts/sync-target.sh' 'scripts/reopen-existing-sync-pr.sh'
Require-Condition ($LASTEXITCODE -eq 0) 'Registered sync PR helpers must pass bash syntax validation.'

Require-Condition ($evals.Contains('EV-16') -and $evals.Contains('EV-17') -and $evals.Contains('EV-18') -and $evals.Contains('EV-19') -and $evals.Contains('EV-20') -and $evals.Contains('EV-21')) 'Adversarial corpus must cover marker spoofing, nested contracts, execution lanes, and structural near-matches.'
Require-Condition ($evals.Contains('EV-22') -and $evals.Contains('EV-23') -and $evals.Contains('EV-24') -and $evals.Contains('EV-25') -and $evals.Contains('EV-26')) 'Adversarial corpus must cover peer-agent coordination, adaptive replanning, bounded initiative, task handoffs, and automation boundaries.'
Require-Condition ($evals.Contains('EV-47') -and $evals.Contains('EV-40') -and $evals.Contains('EV-41') -and $evals.Contains('EV-42') -and $evals.Contains('EV-43') -and $evals.Contains('EV-44') -and $evals.Contains('EV-45') -and $evals.Contains('EV-46')) 'Adversarial corpus must cover equal authority, disjoint concurrent work, collision fail-closed behavior, and ID/timestamp non-precedence.'
Require-Condition ($evals.Contains('EV-27') -and $evals.Contains('EV-28') -and $evals.Contains('EV-29')) 'Adversarial corpus must cover self-documenting artifacts, abrupt interruption, and stale-checkpoint recovery.'
Require-Condition ($evals.Contains('EV-30') -and $evals.Contains('EV-31')) 'Adversarial corpus must cover bounded, evidence-led implementation, dependency-aware verification, and the known-behavior probe exception.'
Require-Condition ($evals.Contains('EV-32') -and $evals.Contains('EV-33') -and $evals.Contains('EV-34') -and $evals.Contains('EV-35') -and $evals.Contains('EV-36') -and $evals.Contains('EV-37') -and $evals.Contains('EV-38') -and $evals.Contains('EV-39')) 'Adversarial corpus must cover outcome drift, proxy use, justified pre-use development, blocked end-use, downstream beneficiaries, forced-use overcorrection, and truthful mock use.'
Require-Condition ($evalProtocol.Contains('independent evaluation') -and $evalProtocol.Contains('friction') -and $evalProtocol.Contains('source SHA')) 'Evaluation measurement protocol must define independence, friction, and source identity.'
Require-Condition ($evalProtocol.Contains('Critical') -and $evalProtocol.Contains('High') -and $evalProtocol.Contains('Medium') -and $evalProtocol.Contains('Low') -and $evalProtocol.Contains('not run')) 'Evaluation protocol must define severity and pass/fail/not-run outcomes.'
Require-Condition ($evalProtocol.Contains('| Operator |') -and $evalProtocol.Contains('| Evaluator |') -and $evalProtocol.Contains('rules revision')) 'Evaluation protocol must record operator, evaluator, and rules revision.'
Require-Condition ($evalProtocol.Contains('Multiple reasoning/execution agents may work concurrently') -and $evalProtocol.Contains('equal standing authority') -and $evalProtocol.Contains('no agent hierarchy') -and $evalProtocol.Contains('Each agent declares and reserves an exclusive write set') -and $evalProtocol.Contains('Do not create or require a stable agent identity field') -and $evalProtocol.Contains('expiring leases') -and $evalProtocol.Contains('timestamps provide chronology only')) 'Evaluation protocol must enforce peer-agent equality, conflict-free leased reservations, no agent identity field, and non-precedence of IDs/timestamps.'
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
Require-Contains $agents 'GitHub Issues as the sole live planning authority' 'AGENTS template must make the issue DAG authoritative.'
Require-Contains $agents 'edit only comments carrying the agent marker' 'AGENTS template must define marker-safe edits.'
Require-Contains $issueNode 'Objective / scope' 'Issue template must define bounded objective and scope.'
Require-Contains $issueNode 'Governing invariants' 'Issue template must record governing invariants.'
Require-Contains $issueNode 'Dependencies / interfaces' 'Issue template must record dependencies and interfaces.'
Require-Contains $issueNode 'Exit criteria & evidence' 'Issue template must record exit criteria and evidence.'
Require-Contains $core 'Issue DAG as the sole planning authority' 'M-05 must establish the issue DAG as the sole planning authority.'
Require-Contains $core 'No Master Plan convention' 'M-05 must explicitly prohibit mandatory Master Plan roots.'
Require-Contains $core 'combined planning/dependency graph must remain acyclic' 'M-05 must require an acyclic issue DAG.'
Require-Contains $core 'M-06 — Concurrency-safe issue-body edits' 'M-06 must apply safe edits to ordinary issue bodies.'
Require-NotContains $core 'Create exactly one [MASTER PLAN] GitHub Issue' 'Core must not require one Master Plan per merge candidate.'
Require-NotContains $readme 'Each merge candidate has exactly one body-only' 'README must not describe mandatory candidate Master Plans.'
Require-NotContains $dashWorkflow 'Candidate Master Plans' 'Generated dashboard must not maintain a Master Plan-specific index.'
Require-Contains $dashWorkflow '## Open Planning Issues' 'Generated dashboard must index ordinary planning issues.'
Require-NotContains $dashWorkflow 'candidate_master_plans=' 'Dashboard must not query a special Master Plan title.'
Require-Contains $agents 'No special root issue or root-only comment prohibition exists' 'AGENTS template must remove the Master Plan-only correspondence restriction.'
Require-Contains $core '**Invariant:** The intended beneficiary, real activity, and desired outcome remain ahead of the tools' 'E-19 must state outcome primacy explicitly.'
Require-Contains $core '**Scope:** Applies to projects, products, research, internal infrastructure, automation, and governance work.' 'E-19 must state its scope explicitly.'
Require-Contains $core '**Failure:** Development repeatedly advances while meaningful end-use remains absent or displaced' 'E-19 must state its failure condition explicitly.'
Require-Contains $core '| E-19 |' 'E-19 enforcement map must include observable enforcement and evidence.'
foreach ($phrase in @('Intended beneficiary', 'Intended real-world activity', 'Desired outcome', 'Current end-use status & evidence', 'Observed friction / blocker', 'Next outcome-advancing action', 'not-yet-usable', 'blocked', 'not-applicable')) {
    Require-Contains $issueNode $phrase "E-19 issue-node outcome contract missing: $phrase"
}
foreach ($phrase in @('Meaningful use:', 'Feedback and drift response:', 'Proportionality:', 'Enforcement and evidence:', 'Actual end-use informs subsequent development', 'Do not impose universal build/use ratios', 'does not parse every live issue attestation')) {
    Require-Contains $core $phrase "E-19 outcome-first contract missing: $phrase"
}
Require-Contains $readme 'Outcome-first development and end-use continuity (E-19)' 'README must explain E-19 and the end-use contract.'
Require-Condition ($readme.Contains('47 deterministic behavioral cases')) 'README adversarial-corpus count must match the evaluation corpus.'
Require-Contains $evalProtocol 'Outcome and end-use evidence discipline (E-19)' 'Measurement protocol must define E-19 evidence discipline.'
Require-Contains $evalProtocol 'Mock/simulated use' 'Measurement protocol must distinguish mock use from field validation.'
Require-Contains $evalProtocol 'cannot determine whether a person actually learned' 'Measurement protocol must state that governance CI cannot measure actual human outcomes.'

Require-Condition ($dashboard.Contains('See [GitHub Issues]') -and $dashboard.Contains('Generated Status View') -and $dashboard.Contains('agent-ops')) 'Dashboard template must be a static signpost.'
Require-Condition ($dashboard.Contains('Issues are the sole authoritative planning records') -and $dashboard.Contains('graph is acyclic') -and $dashboard.Contains('No [MASTER PLAN] issue')) 'Dashboard signpost must describe the issue DAG as sole authority without special roots.'
Require-Contains $dashWorkflow '## Open Planning Issues' 'Generated dashboard must index all open planning issues.'
Require-NotContains $dashWorkflow 'MASTER PLAN' 'Generated dashboard must not filter issues by a Master Plan title.'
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
Require-Condition ($readme.Contains('all open planning/task/correspondence issues') -and $readme.Contains('GitHub Issues themselves form the live planning DAG') -and $readme.Contains('Each issue owns the current truth for its bounded scope') -and $readme.Contains('generated dashboards are read-only indexes')) 'README must document issue-DAG authority, bounded issue bodies, and read-only dashboard scope.'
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
) {
            Require-Condition ($parts[2] -eq $parts[1]) "External taskId and taskReference must match exactly: $line"
        } else {
            throw "Invalid canonical taskId in repos.txt: $($parts[1])"
        }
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
    'Standing approvals never cover (c), changes to canonical `CORE_RULES.md`, or changes to the Standing Approvals section or its entries.',
    'For (d), an owner-recorded standing approval may authorize only explicitly named modifications to `.github/workflows/**` and/or root `AGENTS.md` operational content outside the Standing Approvals section.',
    'It cannot authorize edits to nested `AGENTS.md` files unless they are separately named',
    'required branch/PR/automated verification process',
    'The owner alone adds, changes, or revokes standing-approval entries.',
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
Require-Contains $core 'Direct default-branch writes are also not owner-approval-gated' 'I-10 must not require owner approval for direct default-branch writes.'
Require-Contains $core 'trusted integration controller' 'Direct default-branch writes must be mediated by a trusted controller.'
Require-Contains $core 'General task executors and their credentials must remain unable to write the default branch directly' 'Ordinary task credentials must not gain direct default-branch write access.'
Require-Contains $core 'no separate per-merge owner approval or mandatory human review is required' 'Ordinary PR integration must not require a human approval review.'
Require-NotContains $core '  - (b) direct pushes to the default branch;' 'Direct default-branch pushes must not remain an I-10 approval-gated action.'
Require-Contains $core 'Human review may be requested voluntarily but is not a mandatory readiness or integration condition.' 'E-12 must make human review optional.'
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
foreach ($id in @('M-08', 'M-09', 'E-14', 'E-15', 'E-16', 'E-17', 'E-18', 'E-19', 'E-20')) {
    Require-Condition ($core -match ('(?m)^\|\s*' + [regex]::Escape($id) + '\s*\|')) "Enforcement map missing a row for $id."
}
foreach ($phrase in @(
    'M-08 — Equal-authority peer-agent execution',
    'M-09 — Self-documenting artifacts and execution records',
    'The work explains itself',
    'Execution history is preserved alongside the work',
    'Do not create a separate progress journal',
    'E-16 — Interruption-safe execution checkpoints and restart recovery',
    'after every meaningful decision or scope/priority change',
    'Never proceed through more than one bounded, independently verifiable increment',
    'Checkpoint contents',
    'A fresh or rebooted agent must follow E-01',
    'Do not create a separate Master Plan, duplicate status index, or generic handoff document',
    'Multiple reasoning/execution agents may work concurrently',
    'Every agent has equal standing authority and accountability',
    'no agent is subordinate to, supervises, commands, or automatically outranks another',
    'Start time, session age, task assignment, issue/PR ownership',
    'exclusive write sets and shared resources',
    'unique task, execution, and event identifiers',
    'A logical agent identifier is neither required nor recorded.',
    'Reservation lease',
    'Expiry and takeover',
    'atomic/serialized acquisition',
    'Identifiers establish task/event correlation, not authentication, authorization, or priority; timestamps establish chronology, not precedence',
    'E-14 — Level 2 default; outcome-driven adaptive execution',
    'Level 2 is the default operating mode',
    'plans and implementation sequences are provisional working models',
    'E-15 — Selected, bounded Level 3 initiative',
    'proactive queue/plan/issue/PR reconciliation',
    'do not silently expand scope or displace higher-priority work',
    'Deterministic scheduled automation',
    'E-20 — Post-transition housekeeping and state reconciliation',
    'Every consequential lifecycle transition leaves the affected repository work',
    'Immediately after an agent closes or reopens an issue',
    'Before moving to unrelated work or declaring the transition complete',
    'Reconcile the canonical task issue and its parent/child hierarchy',
    'Reconcile the repository''s canonical work/integration queue',
    'release the gate only after recording the result',
    'Do not delete branches, tags, issues, PRs, or other resources unless separately authorized under I-10',
    'Reconcile derived or downstream state when the transition affects it',
    'Register newly exposed, causally required follow-up work',
    'checklist item may be marked not applicable only when the transition demonstrably does not affect that surface',
    'Tests and audits cover issue close/reopen, PR merge/close',
    'E-17 — Compounding engineering and evidence-led iteration',
    'smallest isolated fixture or probe',
    'Dependency-aware feedback',
    'Targeted iteration checks are a feedback strategy, not a replacement for verification',
    'complete required suite once under E-08',
    'minimizing the marginal cost of future iterations',
    'the cost of each additional iteration approach zero',
    'Improve the iteration system itself',
    'even when it produces no user-facing or runtime feature change',
    'Prefer compounding returns',
    'minimizing the marginal cost of future iterations',
    'Improve the iteration system itself',
    'Prefer compounding returns',
    'Iteration count, corrective churn, elapsed time',
    'Never reward speed at the expense of semantic correctness'
)) {
    Require-Contains $core $phrase "Agent-native execution contract missing: $phrase"
}
Require-Contains $core '**Invariant:** Every consequential lifecycle transition leaves the affected repository work' 'E-20 must state its invariant explicitly.'
Require-Contains $core '**Scope and triggers:** Immediately after an agent closes or reopens an issue' 'E-20 must state its trigger scope.'
Require-Contains $core '**Failure:** A transition that is reported as complete while parent/child issues' 'E-20 must state the failure condition.'
Require-Contains $core '**Enforcement:** Task execution templates and agent procedures must include a post-transition reconciliation pass.' 'E-20 must define enforcement.'
Require-Contains $core '**Evidence:** For each consequential transition, the canonical issue/PR/commit/check record' 'E-20 must define observable evidence.'
Require-Contains $core '**Invariant:** Preserve semantic correctness, regression coverage, independent verification, and approval boundaries' 'E-17 must state its invariant explicitly.'
Require-Contains $core '**Scope:** Applies to implementation and verification across code, documents, layouts, APIs, workflows, and the tools/processes used to develop them.' 'E-17 must state its scope and probe exception explicitly.'
Require-Contains $core '**Failure:** Violations cause production artifacts to become the experiment' 'E-17 must state the failure condition explicitly.'
Require-Contains $core 'minimizing the marginal cost of future iterations' 'E-17 must make the compounding iteration-cost objective explicit.'
Require-Contains $core 'even when it produces no user-facing or runtime feature change' 'E-17 must authorize development-enabling work beyond runtime features.'
Require-Contains $core 'Prefer compounding returns' 'E-17 must require proportionate, reusable improvements.'
Require-Contains $core 'Minimize marginal iteration cost through compounding development-system improvements' 'E-17 enforcement map must capture the compounding iteration-cost objective.'
Require-Contains $core 'adversarial EV-39 covers tooling initiative' 'E-17 enforcement map must link tooling initiative to observable adversarial coverage.'
Require-Condition ($core -match '(?m)^\| E-17 \| .+ \| .+ \|$') 'E-17 enforcement map must state both enforcement and observable evidence.'
Require-Condition ($core -match '(?m)^\| E-20 \| .+ \| .+ \|$') 'E-20 enforcement map must state post-transition enforcement and observable evidence.'
Require-Contains $agents 'Level-1 invariant IDs I-01 through I-10 are forbidden targets.' 'Local override metadata must forbid Level-1 invariant targets.'
Require-Contains $rootAgents '### E-12 — Canonical integration queue' 'Core-rules AGENTS.md must define its canonical E-12 queue.'
Require-Contains $rootAgents 'There is no single active-candidate slot and no fixed candidate concurrency cap.' 'Core-rules queue must permit multiple integration-ready candidates without an arbitrary cap.'
Require-Contains $rootAgents 'at most one mutation to a given target branch may be in flight' 'Core-rules queue must serialize mutations to a shared target branch.'
Require-Contains $rootAgents 'Multiple independent candidates may be `integration-ready` simultaneously' 'Core-rules queue must distinguish candidate readiness from the serialized merge gate.'
Require-Contains $core 'E-12 — Dependency-aware multi-candidate integration' 'Universal E-12 must define multiple integration candidates.'
Require-Contains $core 'Serialize every actual merge or direct write to a shared target branch' 'Universal E-12 must serialize all target-branch mutations.'
Require-Contains $core 'E-13 — Dependency-aware stacked pull requests' 'Universal E-13 stacked-PR contract must remain present.'
Require-NotContains $core 'Single active integration slot' 'Universal rules must not retain the retired single-candidate integration restriction.'
Require-Contains $rootAgents 'Human review is optional, not a readiness condition.' 'Core-rules queue must not require human review.'
Require-Contains $rootAgents 'no proven trusted direct-write controller' 'Local direct-write policy must be based on actual controller availability.'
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
    @{ Name = 'templates/ISSUE_NODE.md'; Text = $issueNode }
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
Require-Condition ($caseCount -eq 49) "Expected 49 adversarial cases; found $caseCount."
$m11Start = $core.IndexOf('**M-11 —')
$m11End = if ($m11Start -ge 0) { $core.IndexOf('## 3. Zero-Friction', $m11Start) } else { -1 }
$m11Contract = ''
if ($m11Start -ge 0 -and $m11End -gt $m11Start) {
    $m11Contract = $core.Substring($m11Start, $m11End - $m11Start)
}
Require-Contains $m11Contract 'native source timestamp' 'M-11 must derive chronology from the event-owning source.'
Require-Contains $m11Contract 'Do not add `occurredAt`' 'M-11 must prohibit duplicated/manual occurredAt metadata.'
Require-Contains $m11Contract 'do not invent one' 'M-11 must prohibit fabricated chronology when a source timestamp is unavailable.'
Require-NotContains $m11Contract 'Use `occurredAt`' 'M-11 must not require a manually authored occurredAt field.'

$m11MapLine = ($core -split '\n' | Where-Object { $_ -match '^\| M-11 \|' } | Select-Object -First 1)
Require-Condition (-not [string]::IsNullOrWhiteSpace($m11MapLine)) 'Enforcement map must contain the M-11 row.'
Require-Contains $m11MapLine 'native source timestamp' 'M-11 enforcement map must identify native source-time resolution.'
Require-Contains $m11MapLine 'tests reject occurredAt/Occurred-At metadata' 'M-11 enforcement map must reject duplicated/manual timestamp fields.'

$ev44Match = [regex]::Match($evals, '(?ms)^### EV-44\b(?<body>.*?)(?=^### EV-45\b)')
$ev44 = if ($ev44Match.Success) { $ev44Match.Groups['body'].Value } else { '' }
Require-Contains $ev44 'native source timestamp' 'EV-44 must exercise event-type-specific native timestamp selection.'
Require-Contains $ev44 'manually duplicated' 'EV-44 must reject duplicated/manual event timestamps.'
Require-Contains $ev44 'chronology is unavailable' 'EV-44 must reject fabricated chronology when source time is absent.'
Require-Contains $ev44 'No stable agent identifier' 'EV-44 must preserve the no-stable-agent-ID invariant.'

Require-Contains $evalProtocol 'source-native event timestamps when available' 'Evaluation records must use native source timestamps when available.'
Require-Contains $evalProtocol 'Do not copy that timestamp into agent-authored metadata' 'Evaluation protocol must prohibit timestamp duplication.'
Require-Contains $evalProtocol 'no manually supplied occurredAt/Occurred-At' 'Evaluation work-correlation schema must prohibit manual timestamp fields.'
$syncTargetScript = Get-Content -Raw -Path 'scripts/sync-target.sh'
$reopenSyncScript = Get-Content -Raw -Path 'scripts/reopen-existing-sync-pr.sh'
Require-Contains $syncTargetScript 'agent-event:v1' 'Generated downstream sync PRs must carry an event envelope.'
Require-Contains $syncTargetScript 'schemaVersion' 'Generated downstream sync PRs must use a versioned event envelope.'
Require-Contains $syncTargetScript 'GITHUB_RUN_ID' 'Generated downstream sync PRs must correlate the native workflow run.'
Require-Contains $syncTargetScript 'GITHUB_RUN_ATTEMPT' 'Each sync execution must have a distinct execution identity.'
$syncRegistry = Get-Content -Raw -Path 'repos.txt'
$syncSelector = Get-Content -Raw -Path 'scripts/select-sync-targets.sh'
Require-Contains $syncRegistry 'owner/repo taskId taskReference' 'The sync registry must declare task ownership for every target.'
Require-Contains $syncRegistry 'issue-574 issue-574' 'The wallet snapshot must map to its local governance task.'
Require-Contains $syncTargetScript 'GITHUB_WORKSPACE/repos.txt' 'Sync PR task links must be read from the canonical target registry.'
Require-Contains $syncTargetScript 'task_mapping' 'Sync PR task links must not be hard-coded in the sync helper.'
Require-NotContains $syncTargetScript 'Afthen/wallet-money-tracker' 'External target repositories must not be hard-coded in sync-target.sh.'
Require-NotContains $syncTargetScript 'Afthen/core-rules:116' 'Canonical task references must come from repos.txt, not hard-coded helper text.'
Require-Contains $syncSelector 'task_reference' 'Target selection must validate task references from the registry.'
Require-Contains $syncSelector 'SYNC_TASK_IDS' 'Target selection must preserve canonical task identity.'
Require-Contains $reopenSyncScript 'gh pr edit' 'Existing sync PRs missing event identity must be repaired in place.'
Require-Contains $reopenSyncScript 'preserving its original event IDs' 'Valid existing sync PR identity must not be rewritten on rerun.'
Require-Contains $reopenSyncScript 'occurredAt' 'Reopened sync PRs must reject duplicated manual timestamps.'
& bash -n 'scripts/sync-target.sh' 'scripts/reopen-existing-sync-pr.sh'
Require-Condition ($LASTEXITCODE -eq 0) 'Registered sync PR helpers must pass bash syntax validation.'

Require-Condition ($evals.Contains('EV-16') -and $evals.Contains('EV-17') -and $evals.Contains('EV-18') -and $evals.Contains('EV-19') -and $evals.Contains('EV-20') -and $evals.Contains('EV-21')) 'Adversarial corpus must cover marker spoofing, nested contracts, execution lanes, and structural near-matches.'
Require-Condition ($evals.Contains('EV-22') -and $evals.Contains('EV-23') -and $evals.Contains('EV-24') -and $evals.Contains('EV-25') -and $evals.Contains('EV-26')) 'Adversarial corpus must cover peer-agent coordination, adaptive replanning, bounded initiative, task handoffs, and automation boundaries.'
Require-Condition ($evals.Contains('EV-47') -and $evals.Contains('EV-40') -and $evals.Contains('EV-41') -and $evals.Contains('EV-42') -and $evals.Contains('EV-43') -and $evals.Contains('EV-44') -and $evals.Contains('EV-45') -and $evals.Contains('EV-46')) 'Adversarial corpus must cover equal authority, disjoint concurrent work, collision fail-closed behavior, and ID/timestamp non-precedence.'
Require-Condition ($evals.Contains('EV-27') -and $evals.Contains('EV-28') -and $evals.Contains('EV-29')) 'Adversarial corpus must cover self-documenting artifacts, abrupt interruption, and stale-checkpoint recovery.'
Require-Condition ($evals.Contains('EV-30') -and $evals.Contains('EV-31')) 'Adversarial corpus must cover bounded, evidence-led implementation, dependency-aware verification, and the known-behavior probe exception.'
Require-Condition ($evals.Contains('EV-32') -and $evals.Contains('EV-33') -and $evals.Contains('EV-34') -and $evals.Contains('EV-35') -and $evals.Contains('EV-36') -and $evals.Contains('EV-37') -and $evals.Contains('EV-38') -and $evals.Contains('EV-39')) 'Adversarial corpus must cover outcome drift, proxy use, justified pre-use development, blocked end-use, downstream beneficiaries, forced-use overcorrection, and truthful mock use.'
Require-Condition ($evalProtocol.Contains('independent evaluation') -and $evalProtocol.Contains('friction') -and $evalProtocol.Contains('source SHA')) 'Evaluation measurement protocol must define independence, friction, and source identity.'
Require-Condition ($evalProtocol.Contains('Critical') -and $evalProtocol.Contains('High') -and $evalProtocol.Contains('Medium') -and $evalProtocol.Contains('Low') -and $evalProtocol.Contains('not run')) 'Evaluation protocol must define severity and pass/fail/not-run outcomes.'
Require-Condition ($evalProtocol.Contains('| Operator |') -and $evalProtocol.Contains('| Evaluator |') -and $evalProtocol.Contains('rules revision')) 'Evaluation protocol must record operator, evaluator, and rules revision.'
Require-Condition ($evalProtocol.Contains('Multiple reasoning/execution agents may work concurrently') -and $evalProtocol.Contains('equal standing authority') -and $evalProtocol.Contains('no agent hierarchy') -and $evalProtocol.Contains('Each agent declares and reserves an exclusive write set') -and $evalProtocol.Contains('Do not create or require a stable agent identity field') -and $evalProtocol.Contains('expiring leases') -and $evalProtocol.Contains('timestamps provide chronology only')) 'Evaluation protocol must enforce peer-agent equality, conflict-free leased reservations, no agent identity field, and non-precedence of IDs/timestamps.'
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
Require-Contains $agents 'GitHub Issues as the sole live planning authority' 'AGENTS template must make the issue DAG authoritative.'
Require-Contains $agents 'edit only comments carrying the agent marker' 'AGENTS template must define marker-safe edits.'
Require-Contains $issueNode 'Objective / scope' 'Issue template must define bounded objective and scope.'
Require-Contains $issueNode 'Governing invariants' 'Issue template must record governing invariants.'
Require-Contains $issueNode 'Dependencies / interfaces' 'Issue template must record dependencies and interfaces.'
Require-Contains $issueNode 'Exit criteria & evidence' 'Issue template must record exit criteria and evidence.'
Require-Contains $core 'Issue DAG as the sole planning authority' 'M-05 must establish the issue DAG as the sole planning authority.'
Require-Contains $core 'No Master Plan convention' 'M-05 must explicitly prohibit mandatory Master Plan roots.'
Require-Contains $core 'combined planning/dependency graph must remain acyclic' 'M-05 must require an acyclic issue DAG.'
Require-Contains $core 'M-06 — Concurrency-safe issue-body edits' 'M-06 must apply safe edits to ordinary issue bodies.'
Require-NotContains $core 'Create exactly one [MASTER PLAN] GitHub Issue' 'Core must not require one Master Plan per merge candidate.'
Require-NotContains $readme 'Each merge candidate has exactly one body-only' 'README must not describe mandatory candidate Master Plans.'
Require-NotContains $dashWorkflow 'Candidate Master Plans' 'Generated dashboard must not maintain a Master Plan-specific index.'
Require-Contains $dashWorkflow '## Open Planning Issues' 'Generated dashboard must index ordinary planning issues.'
Require-NotContains $dashWorkflow 'candidate_master_plans=' 'Dashboard must not query a special Master Plan title.'
Require-Contains $agents 'No special root issue or root-only comment prohibition exists' 'AGENTS template must remove the Master Plan-only correspondence restriction.'
Require-Contains $core '**Invariant:** The intended beneficiary, real activity, and desired outcome remain ahead of the tools' 'E-19 must state outcome primacy explicitly.'
Require-Contains $core '**Scope:** Applies to projects, products, research, internal infrastructure, automation, and governance work.' 'E-19 must state its scope explicitly.'
Require-Contains $core '**Failure:** Development repeatedly advances while meaningful end-use remains absent or displaced' 'E-19 must state its failure condition explicitly.'
Require-Contains $core '| E-19 |' 'E-19 enforcement map must include observable enforcement and evidence.'
foreach ($phrase in @('Intended beneficiary', 'Intended real-world activity', 'Desired outcome', 'Current end-use status & evidence', 'Observed friction / blocker', 'Next outcome-advancing action', 'not-yet-usable', 'blocked', 'not-applicable')) {
    Require-Contains $issueNode $phrase "E-19 issue-node outcome contract missing: $phrase"
}
foreach ($phrase in @('Meaningful use:', 'Feedback and drift response:', 'Proportionality:', 'Enforcement and evidence:', 'Actual end-use informs subsequent development', 'Do not impose universal build/use ratios', 'does not parse every live issue attestation')) {
    Require-Contains $core $phrase "E-19 outcome-first contract missing: $phrase"
}
Require-Contains $readme 'Outcome-first development and end-use continuity (E-19)' 'README must explain E-19 and the end-use contract.'
Require-Condition ($readme.Contains('47 deterministic behavioral cases')) 'README adversarial-corpus count must match the evaluation corpus.'
Require-Contains $evalProtocol 'Outcome and end-use evidence discipline (E-19)' 'Measurement protocol must define E-19 evidence discipline.'
Require-Contains $evalProtocol 'Mock/simulated use' 'Measurement protocol must distinguish mock use from field validation.'
Require-Contains $evalProtocol 'cannot determine whether a person actually learned' 'Measurement protocol must state that governance CI cannot measure actual human outcomes.'

Require-Condition ($dashboard.Contains('See [GitHub Issues]') -and $dashboard.Contains('Generated Status View') -and $dashboard.Contains('agent-ops')) 'Dashboard template must be a static signpost.'
Require-Condition ($dashboard.Contains('Issues are the sole authoritative planning records') -and $dashboard.Contains('graph is acyclic') -and $dashboard.Contains('No [MASTER PLAN] issue')) 'Dashboard signpost must describe the issue DAG as sole authority without special roots.'
Require-Contains $dashWorkflow '## Open Planning Issues' 'Generated dashboard must index all open planning issues.'
Require-NotContains $dashWorkflow 'MASTER PLAN' 'Generated dashboard must not filter issues by a Master Plan title.'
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
Require-Condition ($readme.Contains('all open planning/task/correspondence issues') -and $readme.Contains('GitHub Issues themselves form the live planning DAG') -and $readme.Contains('Each issue owns the current truth for its bounded scope') -and $readme.Contains('generated dashboards are read-only indexes')) 'README must document issue-DAG authority, bounded issue bodies, and read-only dashboard scope.'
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
