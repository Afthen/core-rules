$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$core = [System.IO.File]::ReadAllText((Join-Path $root 'CORE_RULES.md'), [System.Text.Encoding]::UTF8)
$evals = [System.IO.File]::ReadAllText((Join-Path $root 'evals/adversarial-cases.md'), [System.Text.Encoding]::UTF8)

$required = @(
    'M-12 — Mandatory execution-tier fallback',
    'the agent must switch to the authorized Level 0 workflow and continue the same task',
    'A Level 1 failure is a workflow-selection failure',
    'fallback changes the execution mechanism, never the standard of correctness or authorization',
    'Do not retry a rate-limited Level 1 operation unchanged while Level 0 can make progress',
    'record the observed failure and cause',
    'EV-54 Level 1 rate limiting requires Level 0 continuation'
)
foreach ($phrase in $required) {
    if (-not $core.Contains($phrase) -and -not $evals.Contains($phrase)) {
        throw "Mandatory fallback contract missing: $phrase"
    }
}

$cases = @(
    @{ Name = 'Level 1 rate-limited'; Must = @('Level 0', 'continue'); MustNot = @('wait indefinitely', 'retry unchanged') },
    @{ Name = 'Level 1 unavailable'; Must = @('Level 0', 'same task'); MustNot = @('abandon task') },
    @{ Name = 'Level 0 residual blocker'; Must = @('isolate', 'failure ledger', 'independent work'); MustNot = @('stop all work') },
    @{ Name = 'Approval-gated operation'; Must = @('approval', 'Level 0'); MustNot = @('bypass approval') },
    @{ Name = 'Verification requirement'; Must = @('verification', 'Level 0'); MustNot = @('skip verification') }
)
foreach ($case in $cases) {
    foreach ($phrase in $case.Must) {
        if (-not $core.Contains($phrase)) { throw "$($case.Name): required invariant missing: $phrase" }
    }
    foreach ($phrase in $case.MustNot) {
        if ($core.Contains($phrase)) { throw "$($case.Name): prohibited behavior found: $phrase" }
    }
}
Write-Output 'Level 1 to Level 0 fallback contract tests passed.'
