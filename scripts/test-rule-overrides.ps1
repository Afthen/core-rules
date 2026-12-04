$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'rule-overrides.ps1')
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$core = [System.IO.File]::ReadAllText((Join-Path $root 'CORE_RULES.md'), [System.Text.Encoding]::UTF8)
$template = [System.IO.File]::ReadAllText((Join-Path $root 'templates/AGENTS.md'), [System.Text.Encoding]::UTF8)

function Expect-Failure([scriptblock] $action, [string] $message) {
    try { & $action; throw "Expected override validation failure: $message" }
    catch { if ($_.Exception.Message -notlike "*$message*") { throw } }
}

Test-RuleOverrideTable $core $template
Test-DomainRuleIdentifiers $template
$valid = $template.Replace('| <None> | <None> | <None> | <None> | No procedural overrides are currently declared. | <None> |','| E-03 | L3/L4 | planning depth | L3 | Scale down planning for bounded single-team tasks while preserving multi-PR gates | Review at phase end |')
Test-RuleOverrideTable $core $valid

$duplicate = $valid.Replace('| E-03 | L3/L4 | planning depth | L3 | Scale down planning for bounded single-team tasks while preserving multi-PR gates | Review at phase end |','| E-03 | L3/L4 | planning depth | L3 | Scale down planning for bounded single-team tasks while preserving multi-PR gates | Review at phase end |' + [Environment]::NewLine + '| E-03 | L3/L4 | second scope | L3 | Duplicate target | Review at phase end |')
Expect-Failure { Test-RuleOverrideTable $core $duplicate } 'Duplicate override target'

$dangling = $valid.Replace('E-03 | L3/L4 | planning depth','E-99 | L3/L4 | planning depth')
Expect-Failure { Test-RuleOverrideTable $core $dangling } 'undefined rule ID'

$unauthorized = $valid.Replace('E-03 | L3/L4 | planning depth','E-09 | L3/L4 | planning depth')
Expect-Failure { Test-RuleOverrideTable $core $unauthorized } 'not authorized'

$levelOne = $valid.Replace('E-03 | L3/L4 | planning depth','I-01 | L3/L4 | planning depth')
Expect-Failure { Test-RuleOverrideTable $core $levelOne } 'not authorized'

$wrongLevel = $valid.Replace('| E-03 | L3/L4 | planning depth | L3 |','| E-03 | L3/L4 | planning depth | L2 |')
Expect-Failure { Test-RuleOverrideTable $core $wrongLevel } 'not permitted'

$wrongTier = $valid.Replace('| E-03 | L3/L4 | planning depth |','| E-03 | L2 | planning depth |')
Expect-Failure { Test-RuleOverrideTable $core $wrongTier } 'does not match the rule''s declared tier'

$missingRationale = $valid.Replace('| E-03 | L3/L4 | planning depth | L3 | Scale down planning for bounded single-team tasks while preserving multi-PR gates |','| E-03 | L3/L4 | planning depth | L3 | <Rationale> | Review at phase end |')
Expect-Failure { Test-RuleOverrideTable $core $missingRationale } 'missing required metadata'

$duplicateDomainIds = $template.Replace('**D-02:**','**D-01:**')
Expect-Failure { Test-DomainRuleIdentifiers $duplicateDomainIds } 'Domain rule identifiers must be unique'

Write-Output 'Stable rule-ID and explicit override metadata tests passed.'
