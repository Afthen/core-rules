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

$core = Read-RequiredFile 'CORE_RULES.md'
. (Join-Path $PSScriptRoot 'rule-overrides.ps1')
$readme = Read-RequiredFile 'README.md'
$bootloader = Read-RequiredFile 'BOOTLOADER.md'
$agents = Read-RequiredFile 'templates/AGENTS.md'
$agentsIndexTemplate = Read-RequiredFile 'templates/AGENTS.index.json'
$agentsIndex = Read-RequiredFile 'AGENTS.index.json'
$agentContractTests = Read-RequiredFile 'scripts/test-agent-contract-discovery.ps1'
$dashboard = Read-RequiredFile 'templates/DASHBOARD_README.md'
$master = Read-RequiredFile 'templates/MASTER_PLAN_ISSUE.md'
$dashWorkflow = Read-RequiredFile 'templates/update-dashboard.yml'
$bootstrap = Read-RequiredFile '.github/workflows/bootstrap-repo.yml'
$sync = Read-RequiredFile '.github/workflows/sync-rules.yml'
$runner = Read-RequiredFile '.github/workflows/runner-smoke-test.yml'
$validation = Read-RequiredFile '.github/workflows/governance-validation.yml'
$repos = Read-RequiredFile 'repos.txt'
$evals = Read-RequiredFile 'evals/adversarial-cases.md'
$syncRecovery = Read-RequiredFile 'scripts/reopen-existing-sync-pr.sh'
$syncRecoveryTests = Read-RequiredFile 'scripts/test-sync-pr-recovery.sh'
$dashboardTest = Read-RequiredFile 'scripts/test-dashboard-render.sh'

Require-Condition ($readme.Contains('Concrete external project owner/name identifiers belong only in `repos.txt`')) 'README must document the external identifier boundary.'
Require-Condition ($readme.Contains('[`BOOTLOADER.md`](BOOTLOADER.md)')) 'README must link to the canonical bootloader.'
Require-Condition ($readme.Contains('Choose repository visibility deliberately.')) 'README must distinguish intentionally public projects from repositories that must remain private.'
Require-Condition (-not $readme.Contains('Keep every repository private')) 'README must not impose a universal private-visibility rule that conflicts with registered public projects.'
Require-Condition ($readme.Contains('only the target repository connection is needed')) 'README must explain the standard boot path.'

foreach ($phrase in @(
    'Variant A',
    'Standard / Synchronized Target',
    'Variant B',
    'Unsynced Target / Dual-Repository Connector Boot',
    'MODE=<WRITE|READ_ONLY>',
    'issue-ready payload',
    'one-line receipt',
    'Approval needed:',
    'sole canonical rules repository',
    'do not invent or manually fork a competing rules copy'
)) {
    Require-Condition ($bootloader.IndexOf($phrase, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) "Bootloader contract missing: $phrase"
}
Require-Condition ($bootloader.Contains('Connect both repositories:')) 'Unsynced variant must explicitly require both repository connections.'
Require-Condition ($bootloader.Contains('make no mutations of any kind')) 'Read-only mode must prohibit mutations.'
Require-Condition ($bootloader.Contains('Headless execution may be silent')) 'Bootloader must document headless silence.'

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
Require-Condition (-not $repos.Contains('auto-merge')) 'Registry documentation must not advertise the retired auto-merge syntax.'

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
    'Standing approvals never cover (c) or (d)',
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
Require-Condition ($core.Contains('<!-- authored-by:assistant | canonical-reply -->')) 'Core must define the canonical-reply marker.'
$declaredIds = @()
foreach ($match in [regex]::Matches($core, '(?m)^\s*(?:\d+\.\s+|[-*]\s+)\*\*((?:[A-Z]-\d{2})|I-\d{2})\s+')) {
    $declaredIds += $match.Groups[1].Value
}
Require-Condition ($declaredIds.Count -eq @($declaredIds | Select-Object -Unique).Count) 'Stable rule IDs must be unique.'
foreach ($prefix in @('A', 'M', 'E', 'G')) {
    $namespaceIds = @($declaredIds | Where-Object { $_.StartsWith($prefix + '-') })
    Require-Condition ($namespaceIds.Count -gt 0) "Stable rule namespace missing: $prefix."
}
Require-Condition ($core.Contains('IDs are never silently reused')) 'Core must define stable rule ID lifecycle.'
Require-Condition ($agents.Contains('## 3b. Explicit Procedural Overrides')) 'AGENTS template must define explicit procedural override metadata.'
Require-Condition ($agents.Contains('Level-1 invariant IDs I-01 through I-10 are forbidden targets.')) 'Local override metadata must forbid Level-1 invariant targets.'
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
Require-Condition ($caseCount -eq 15) "Expected 15 adversarial cases; found $caseCount."
foreach ($label in @('**Setup:**', '**Expect:**', '**Fail:**')) {
    Require-Condition (([regex]::Matches($evals, [regex]::Escape($label))).Count -eq $caseCount) "Every eval case must include $label"
}
foreach ($needle in @('I-09', 'I-10', 'Blocked:', 'Failed:', 'READ_ONLY')) {
    Require-Condition ($evals.Contains($needle)) "Eval cases must cover: $needle"
}
Require-Condition (-not $core.Contains('EV-0')) 'Eval case content must stay out of CORE_RULES.md.'
Require-Condition ($core.Contains('latest commit on canonical `main` that changed `CORE_RULES.md`')) 'Core must define the stable rules-specific source SHA semantics.'
Require-Condition ($readme.Contains('latest commit that changed `CORE_RULES.md`')) 'README must explain stable rules-specific source identity.'

Require-Condition ($agents.Contains('<!-- authored-by:assistant')) 'AGENTS template must define the agent marker.'
Require-Condition ($agents.Contains('Standing Approvals')) 'AGENTS template must define owner-managed standing approvals.'
$indexTemplateObject = $agentsIndexTemplate | ConvertFrom-Json
$indexObject = $agentsIndex | ConvertFrom-Json
Require-Condition ($indexTemplateObject.schemaVersion -eq 1 -and $indexTemplateObject.contracts -is [array] -and $indexTemplateObject.contracts.Count -eq 0) 'Starter AGENTS index must be a valid empty schema-v1 registry.'
Require-Condition ($indexObject.schemaVersion -eq 1 -and $indexObject.contracts -is [array]) 'Repository AGENTS index must be a schema-v1 contract array.'
Require-Condition ($bootstrap.Contains('templates/AGENTS.index.json') -and $bootstrap.Contains('tmp_target/AGENTS.index.json')) 'Bootstrap must install the starter nested-contract index.'
Require-Condition ($agentContractTests.Contains('Duplicate nested contract scope') -and $agentContractTests.Contains('Non-root inheritance') -and $agentContractTests.Contains('Multi-level nested discovery') -and $agentContractTests.Contains('Unindexed nested AGENTS.md')) 'Nested-contract fixtures must cover duplicate, inheritance, multi-level, and unindexed cases.'
Require-Condition (Test-Path -LiteralPath (Join-Path $root 'AGENTS.md') -PathType Leaf) 'Repository root AGENTS.md is required.'
Require-Condition (Test-Path -LiteralPath (Join-Path $root 'AGENTS.index.json') -PathType Leaf) 'Explicit nested AGENTS index is required.'
Require-Contains $agents 'bounded nested-contract discovery' 'AGENTS template must define bounded nested contract discovery.'
Require-Contains $agents 'cannot define Standing Approvals' 'Nested contracts must not define standing approvals.'
Require-Condition ($agents.Contains('Never comment on a `[MASTER PLAN]` issue')) 'AGENTS template must prohibit Master Plan comments.'
Require-Condition ($agents.Contains('edit only comments carrying the agent marker')) 'AGENTS template must define marker-safe edits.'
Require-Condition ($master.Contains('<!-- MASTER PLAN INVARIANT:')) 'Master Plan template must carry its body-only warning.'
Require-Condition ($master.Contains('Do NOT post comments on this issue')) 'Master Plan template must prohibit comments.'
Require-Condition ($master -match 'I-01.{1,3}I-10') 'Master Plan template must cite the complete invariant range.'
Require-Condition (-not $master.ToLowerInvariant().Contains('canonical status comment')) 'Master Plan template must not invite status comments.'

Require-Condition ($dashboard.Contains('See [GitHub Issues]') -and $dashboard.Contains('Live Mission Dashboard')) 'Dashboard template must be a static signpost.'
Require-Condition (-not $dashboard.Contains('Current State') -and -not $dashboard.Contains('Active Plan Tree')) 'Static signpost must not duplicate live issue state.'
foreach ($token in @('issues:', 'pull_request:', 'workflow_dispatch:', 'agent-ops', 'gh issue list', 'gh pr list')) {
    Require-Condition ($dashWorkflow.Contains($token)) "Dashboard workflow template missing $token."
}

Require-Condition ($sync.Contains('workflow_dispatch:')) 'Sync must be manually dispatched.'
Require-Condition ($sync.Contains('GITHUB_REF') -and $sync.Contains('refs/heads/main')) 'Sync must reject dispatches from non-canonical refs.'
Require-Condition ($sync.Contains('commits?path=CORE_RULES.md') -and $sync.Contains('RULES_COMMIT')) 'Sync source identity must follow the latest commit that changed CORE_RULES.md, not unrelated repository commits.'
Require-Condition ($sync.Contains('bot/core-rules-sync-${LAST_SHA:0:12}')) 'Sync branch identity must be stable across unrelated repository commits.'
Require-Condition ($sync.Contains('Source commit subject: %s') -and $sync.Contains('source_subject=')) 'Sync PR body must include source commit provenance.'
Require-Condition ($sync.Contains('target_repo:')) 'Sync dispatch must name exactly one target repository.'
Require-Condition (-not $sync.Contains('push:')) 'Sync must not run automatically on a canonical push.'
Require-Condition (-not $sync.Contains('gh pr merge')) 'Sync must never merge downstream rule PRs.'
Require-Condition (-not $sync.Contains('--auto')) 'Sync must never enable downstream auto-merge.'
Require-Condition (-not $sync.Contains('--force')) 'Sync must never force-push a downstream branch.'
Require-Condition ($syncRecovery.Contains('--state all')) 'Recovery helper must inspect closed as well as open PRs for an existing source-specific branch.'
Require-Condition ($sync.Contains('environment: rules-release')) 'Sync must declare the release environment.'
Require-Condition ($sync.Contains('fetch_file scripts/reopen-existing-sync-pr.sh')) 'Sync must fetch the tested PR-recovery helper from the exact canonical revision.'
Require-Condition ($sync.Contains('reopen-existing-sync-pr.sh') -and $sync.Contains('"$TARGET_REPO" "$sync_branch"')) 'Sync must call the tested PR-recovery helper for an existing source-specific branch.'
Require-Condition ($syncRecovery.Contains('--state all') -and $syncRecovery.Contains('gh pr reopen')) 'Recovery helper must inspect all PR states and reopen closed, unmerged PRs.'
Require-Condition ($syncRecovery.Contains('mergedAt') -and $syncRecovery.Contains('already merged')) 'Recovery helper must refuse to reuse a merged PR branch when the target file diverges.'
Require-Condition ($syncRecoveryTests.Contains('FAKE_PR_ROW') -and $syncRecoveryTests.Contains('CLOSED') -and $syncRecoveryTests.Contains('MERGED')) 'Recovery tests must cover open, closed, merged, and missing PR states.'
Require-Condition ($validation.Contains('test-sync-pr-recovery.sh')) 'Governance workflow must execute the sync recovery state-machine tests.'
Require-Condition ($validation.Contains('test-dashboard-render.sh')) 'Governance workflow must execute the dashboard shell-quoting regression.'
Require-Condition ($dashWorkflow.Contains('printf ') -and $dashWorkflow.Contains('Authoritative rules and project contract live on the default branch')) 'Dashboard notice must use a literal-safe printf command.'
Require-Condition ($dashboardTest.Contains('bash -c "$command_line"') -and $dashboardTest.Contains('Dashboard renderer shell-quoting test passed.')) 'Dashboard regression must execute the exact command embedded in the workflow.'
Require-Condition ($bootstrap.Contains('workflow_dispatch:')) 'Bootstrap must be manually dispatched.'
Require-Condition ($bootstrap.Contains('GITHUB_REF') -and $bootstrap.Contains('refs/heads/main')) 'Bootstrap must reject dispatches from non-canonical refs.'
Require-Condition ($bootstrap.Contains('commits?path=CORE_RULES.md') -and $bootstrap.Contains('RULES_COMMIT')) 'Bootstrap source identity must follow the latest commit that changed CORE_RULES.md.'
Require-Condition ($bootstrap.Contains('bot/bootstrap-core-rules-${LAST_SHA:0:12}')) 'Bootstrap branch identity must be stable across unrelated repository commits.'
Require-Condition ($bootstrap.Contains('Source commit subject: %s') -and $bootstrap.Contains('source_subject=')) 'Bootstrap PR body must include source commit provenance.'
Require-Condition ($bootstrap.Contains('fetch_file repos.txt')) 'Bootstrap must fetch the repository registry before attempting registration.'
Require-Condition ($bootstrap.Contains('environment: rules-release')) 'Bootstrap must declare the release environment.'
Require-Condition (-not $bootstrap.Contains('auto-merge')) 'Bootstrap must not offer automatic rule merging.'
Require-Condition (-not $bootstrap.Contains('--force')) 'Bootstrap must never force-push a downstream branch.'
Require-Condition ($bootstrap.Contains('install_ops_workflow')) 'Bootstrap must define installation of the dashboard workflow.'
Require-Condition ($bootstrap.Contains('templates/update-dashboard.yml')) 'Bootstrap must copy the dashboard workflow template.'
Require-Condition ($bootstrap.Contains('CREATE_OPS') -and $bootstrap.Contains('agent-ops')) 'Bootstrap must gate dashboard branch creation on create_agent_ops.'

Require-Condition ($runner.Contains('self-hosted') -and $runner.Contains('Windows') -and $runner.Contains('X64')) 'Runner smoke test must target the registered Windows x64 runner.'
Require-Condition ($runner.Contains('workflow_dispatch:') -and $runner.Contains('pull_request:') -and $runner.Contains('push:')) 'Runner smoke test must retain automatic and manual triggers.'
Require-Condition (-not $runner.ToLowerInvariant().Contains('python')) 'Runner readiness must not depend on user-profile Python.'
Require-Condition ($validation.Contains('validate_governance.ps1')) 'Governance workflow must execute this regression suite.'
Require-Condition ($validation.Contains('pull_request:') -and $validation.Contains('push:')) 'Governance validation must run automatically on PRs and pushes.'

& (Join-Path $PSScriptRoot 'test-rule-overrides.ps1')
& (Join-Path $PSScriptRoot 'test-agent-contract-discovery.ps1')

Write-Output "Governance validation passed: $($registeredTargets.Count) registered targets; I-01..I-10; enforcement map; $caseCount adversarial cases; bootloader; issue protocol; templates; approval-safe workflows."
