$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'workflow-structure.ps1')

$workflowFiles = @(Get-ChildItem -LiteralPath (Join-Path $root '.github/workflows') -File -Filter '*.yml')
$workflowFiles += Get-Item -LiteralPath (Join-Path $root 'templates/update-dashboard.yml')
foreach ($file in $workflowFiles) {
    $lines = [System.IO.File]::ReadAllLines($file.FullName, [System.Text.Encoding]::UTF8)
    Test-WorkflowDocument $lines $file.FullName
}

$documents = @(
    @{ Path = 'CORE_RULES.md'; Required = @('0. Authority, Precedence & Inheritance', '1. Foundational Invariants', '2. Ephemeral Runtime & Durable Memory', '3. Zero-Friction Execution', '4. Rule Governance', '5. Definitions') },
    @{ Path = 'README.md'; Required = @('Start a Chat Session', 'Architecture', 'Inheritance Contract', 'Operational Boundaries', 'Security Model & Limits') },
    @{ Path = 'templates/AGENTS.md'; Required = @('1. Inherited Core Rules', '2. Project Authority & File Map', '3. Correspondence & Execution Protocol', '3a. Standing Approvals', '4. Domain Invariants', '5. Verification & Completion Gates') }
)
foreach ($document in $documents) {
    $content = [System.IO.File]::ReadAllText((Join-Path $root $document.Path), [System.Text.Encoding]::UTF8)
    $headings = Get-MarkdownHeadings $content
    foreach ($required in $document.Required) {
        $matchedHeading = @($headings | Where-Object { $_ -eq $required -or $_.StartsWith($required) })
        if ($matchedHeading.Count -eq 0) { throw "Markdown structure missing heading '$required' in $($document.Path)." }
    }
}

Write-Output "Structural validation passed: $($workflowFiles.Count) workflow documents and $($documents.Count) Markdown documents."
