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

function Require([bool] $condition, [string] $message) {
    if (-not $condition) { throw $message }
}

$core = Read-RequiredFile 'CORE_RULES.md'
$readme = Read-RequiredFile 'README.md'
$agents = Read-RequiredFile 'templates/AGENTS.md'
$dashboard = Read-RequiredFile 'templates/DASHBOARD_README.md'
$master = Read-RequiredFile 'templates/MASTER_PLAN_ISSUE.md'
$dashWorkflow = Read-RequiredFile 'templates/update-dashboard.yml'
$bootstrap = Read-RequiredFile '.github/workflows/bootstrap-repo.yml'
$sync = Read-RequiredFile '.github/workflows/sync-rules.yml'
$runner = Read-RequiredFile '.github/workflows/runner-smoke-test.yml'
$validation = Read-RequiredFile '.github/workflows/governance-validation.yml'
$repos = Read-RequiredFile 'repos.txt'

Require ($readme.Contains('Concrete external project owner/name identifiers belong only in `repos.txt`')) 'README must document the external identifier boundary.'

$registeredTargets = @()
foreach ($raw in ($repos -split "\r?\n")) {
    $line = ($raw -split '#', 2)[0].Trim()
    if ($line) { $registeredTargets += (($line -split '\s+')[0]) }
}

$trackedFiles = Get-ChildItem -LiteralPath $root -File -Recurse | Where-Object {
    $relative = [System.IO.Path]::GetRelativePath($root, $_.FullName).Replace('\', '/')
    $relative -ne 'repos.txt' -and -not $relative.StartsWith('.git/')
}
foreach ($file in $trackedFiles) {
    $relative = [System.IO.Path]::GetRelativePath($root, $file.FullName).Replace('\', '/')
    $content = [System.IO.File]::ReadAllText($file.FullName, [System.Text.Encoding]::UTF8)
    foreach ($target in $registeredTargets) {
        Require (-not $content.Contains($target)) "External target $target is hard-coded outside repos.txt: $relative"
    }
}

for ($i = 1; $i -le 8; $i++) {
    Require ($core.Contains(("I-{0:D2}" -f $i))) "Missing foundational invariant I-$('{0:D2}' -f $i)"
}

$requiredCorePhrases = @(
    'Two-tier Issue separation',
    'body-only, zero comments',
    'Never post comments on a Master Plan issue',
    'Re-fetch the latest Master Plan issue body immediately before editing',
    'edit the latest canonical agent-authored comment in place',
    "Preserve these in the issue's decision/failure ledger"
)
foreach ($phrase in $requiredCorePhrases) {
    Require ($core.IndexOf($phrase, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) "Core issue protocol missing: $phrase"
}

Require ($agents.Contains('[MASTER PLAN]') -and $agents.Contains('body-only, zero comments')) 'AGENTS template must define the body-only Master Plan authority.'
Require ($agents.Contains('Never comment on a `[MASTER PLAN]` issue')) 'AGENTS template must prohibit Master Plan comments.'
Require ($agents.Contains('canonical agent-authored comment in place')) 'AGENTS template must define in-place correspondence updates.'
Require ($master.Contains('<!-- MASTER PLAN INVARIANT:')) 'Master Plan template must carry its body-only warning.'
Require ($master.Contains('Do NOT post comments on this issue')) 'Master Plan template must explicitly prohibit comments.'
Require (-not $master.ToLowerInvariant().Contains('canonical status comment')) 'Master Plan template must not invite status comments.'
Require ($dashboard.Contains('See [GitHub Issues]') -and $dashboard.Contains('Live Mission Dashboard')) 'Dashboard template must be a static signpost.'
Require (-not $dashboard.Contains('Current State') -and -not $dashboard.Contains('Active Plan Tree')) 'Static signpost must not duplicate live issue state.'

foreach ($token in @('issues:', 'pull_request:', 'workflow_dispatch:', 'agent-ops', 'gh issue list', 'gh pr list')) {
    Require ($dashWorkflow.Contains($token)) "Dashboard workflow template missing $token."
}
Require ((-not $dashWorkflow.Contains('Never')) -or $dashWorkflow.Contains('DO NOT EDIT MANUALLY')) 'Dashboard output must be clearly marked as generated.'
Require ($bootstrap.Contains('install_ops_workflow')) 'Bootstrap must define installation of the dashboard workflow.'
Require ($bootstrap.Contains('templates/update-dashboard.yml')) 'Bootstrap must copy the dashboard workflow template.'
Require ($bootstrap.Contains('CREATE_OPS') -and $bootstrap.Contains('agent-ops')) 'Bootstrap must gate dashboard branch creation on create_agent_ops.'

$entries = @()
foreach ($raw in ($repos -split "\r?\n")) {
    $line = ($raw -split '#', 2)[0].Trim()
    if (-not $line) { continue }
    $parts = @($line -split '\s+')
    Require ($parts.Count -in @(1, 2)) "Invalid repos.txt entry: $line"
    Require ($parts[0] -match '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$') "Invalid owner/repo entry: $($parts[0])"
    Require (($parts.Count -eq 1) -or ($parts[1] -eq 'auto-merge')) "Invalid sync mode: $line"
    $entries += $parts[0]
}
Require ($entries.Count -gt 0) 'repos.txt must register at least one project repository.'
Require (-not (@($entries | Where-Object { $_.ToLowerInvariant().Contains('your-username') }).Count -gt 0)) 'repos.txt must not contain template placeholder owners.'

Require ($sync.Contains('CORE_RULES.md') -and $sync.Contains('repos.txt')) 'Rules sync must react to both rule changes and repository registry changes.'
Require ($sync.Contains('paths:') -and $sync.Contains('repos.txt')) 'Repository registry edits must trigger synchronization.'
Require ($runner.Contains('self-hosted') -and $runner.Contains('Windows') -and $runner.Contains('X64')) 'Runner smoke test must target the registered Windows x64 runner.'
Require ($runner.Contains('workflow_dispatch:') -and $runner.Contains('pull_request:') -and $runner.Contains('push:')) 'Runner smoke test must retain automatic and manual triggers.'
Require (-not $runner.ToLowerInvariant().Contains('python')) 'Runner readiness must not depend on user-profile Python.'
Require ($validation.Contains('scripts/validate_governance.ps1')) 'Governance validation workflow must execute this regression suite.'
Require ($validation.Contains('pull_request:') -and $validation.Contains('push:')) 'Governance validation must run automatically on PRs and pushes.'

Write-Output "Governance validation passed: $($entries.Count) registered repositories; I-01..I-08; issue protocol; templates; workflow wiring."
