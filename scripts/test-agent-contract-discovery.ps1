$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$root = Join-Path ([System.IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
try {
    New-Item -ItemType Directory -Force -Path $root | Out-Null
    foreach ($dir in @('scripts', 'scripts/deep', 'docs', 'evals', 'unindexed')) {
        New-Item -ItemType Directory -Force -Path (Join-Path $root $dir) | Out-Null
    }
    Set-Content -LiteralPath (Join-Path $root 'AGENTS.md') -Value '# root' -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $root 'AGENTS.index.json') -Value '{"schemaVersion":1,"contracts":[{"path":"scripts/AGENTS.md","scope":"scripts/**","inherits":"AGENTS.md"},{"path":"scripts/deep/AGENTS.md","scope":"scripts/deep/**","inherits":"AGENTS.md"},{"path":"docs/AGENTS.md","scope":"docs/**","inherits":"AGENTS.md"},{"path":"evals/AGENTS.md","scope":"evals/**","inherits":"AGENTS.md"}]}' -Encoding UTF8
    foreach ($dir in @('scripts', 'scripts/deep', 'docs', 'evals')) {
        Set-Content -LiteralPath (Join-Path $root "$dir/AGENTS.md") -Value "# $dir" -Encoding UTF8
    }
    $resolver = Join-Path $PSScriptRoot 'resolve-agent-contracts.ps1'
    $rootOnly = @(& $resolver -TargetPath 'README.md' -RepositoryRoot $root)
    if ($rootOnly.Count -ne 1 -or $rootOnly[0] -notlike '*AGENTS.md') { throw 'Root-only discovery returned an unexpected chain.' }
    $nested = @(& $resolver -TargetPath 'scripts/validate.ps1' -RepositoryRoot $root)
    if ($nested.Count -ne 2 -or $nested[1] -notlike '*scripts*AGENTS.md') { throw 'Nested discovery did not return root-to-leaf chain.' }
    $deep = @(& $resolver -TargetPath 'scripts/deep/worker.ps1' -RepositoryRoot $root)
    if ($deep.Count -ne 3 -or $deep[2] -notlike '*scripts*deep*AGENTS.md') { throw 'Multi-level nested discovery did not return the complete root-to-leaf chain.' }
    try {
        & $resolver -TargetPath '../outside/file' -RepositoryRoot $root | Out-Null
        throw 'Path traversal was not rejected.'
    } catch {
        if ($_.Exception.Message -notlike '*inside the repository root*') { throw }
    }
    Remove-Item -LiteralPath (Join-Path $root 'docs/AGENTS.md') -Force
    try {
        & $resolver -TargetPath 'scripts/file.ps1' -RepositoryRoot $root | Out-Null
        throw 'Missing indexed contract was not rejected.'
    } catch {
        if ($_.Exception.Message -notlike '*Indexed nested contract is missing*') { throw }
    }
    Set-Content -LiteralPath (Join-Path $root 'unindexed/AGENTS.md') -Value '# unindexed' -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $root 'AGENTS.index.json') -Value '{"schemaVersion":1,"contracts":[]}' -Encoding UTF8
    try {
        & $resolver -TargetPath 'unindexed/file.txt' -RepositoryRoot $root | Out-Null
        throw 'Unindexed ancestor contract was not rejected.'
    } catch {
        if ($_.Exception.Message -notlike '*Unindexed nested AGENTS.md*') { throw }
    }
    # Duplicate scopes must not silently overwrite an earlier contract.
    Set-Content -LiteralPath (Join-Path $root 'AGENTS.index.json') -Value '{"schemaVersion":1,"contracts":[{"path":"scripts/AGENTS.md","scope":"scripts/**","inherits":"AGENTS.md"},{"path":"scripts/AGENTS.md","scope":"scripts/**","inherits":"AGENTS.md"}]}' -Encoding UTF8
    try {
        & $resolver -TargetPath 'scripts/file.ps1' -RepositoryRoot $root | Out-Null
        throw 'Duplicate nested scope was not rejected.'
    } catch {
        if ($_.Exception.Message -notlike '*Duplicate nested contract scope*') { throw }
    }
    # A nested contract cannot introduce an inheritance cycle or a new authority root.
    Set-Content -LiteralPath (Join-Path $root 'AGENTS.index.json') -Value '{"schemaVersion":1,"contracts":[{"path":"scripts/AGENTS.md","scope":"scripts/**","inherits":"scripts/AGENTS.md"}]}' -Encoding UTF8
    try {
        & $resolver -TargetPath 'scripts/file.ps1' -RepositoryRoot $root | Out-Null
        throw 'Non-root inheritance was not rejected.'
    } catch {
        if ($_.Exception.Message -notlike '*must inherit root AGENTS.md*') { throw }
    }
    # The index schema must remain an array, including the empty starter index.
    Set-Content -LiteralPath (Join-Path $root 'AGENTS.index.json') -Value '{"schemaVersion":1,"contracts":{"path":"scripts/AGENTS.md"}}' -Encoding UTF8
    try {
        & $resolver -TargetPath 'scripts/file.ps1' -RepositoryRoot $root | Out-Null
        throw 'Object-valued contracts were not rejected.'
    } catch {
        if ($_.Exception.Message -notlike '*Unsupported or malformed AGENTS.index.json schema*') { throw }
    }
    Write-Output 'Bounded AGENTS contract discovery tests passed.'
}
finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
