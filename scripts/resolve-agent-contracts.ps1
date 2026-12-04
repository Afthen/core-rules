param(
    [Parameter(Mandatory = $true)]
    [string] $TargetPath,
    [string] $RepositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$root = [System.IO.Path]::GetFullPath($RepositoryRoot).TrimEnd([System.IO.Path]::DirectorySeparatorChar)
$rootPrefix = $root + [System.IO.Path]::DirectorySeparatorChar
$target = [System.IO.Path]::GetFullPath((Join-Path $root $TargetPath))
if (-not $target.Equals($root, [System.StringComparison]::OrdinalIgnoreCase) -and
    -not $target.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw 'Target path must remain inside the repository root.'
}

$rootContract = Join-Path $root 'AGENTS.md'
if (-not (Test-Path -LiteralPath $rootContract -PathType Leaf)) {
    throw 'Root AGENTS.md is required before nested-contract discovery.'
}

$indexPath = Join-Path $root 'AGENTS.index.json'
if (-not (Test-Path -LiteralPath $indexPath -PathType Leaf)) {
    throw 'AGENTS.index.json is required for bounded nested-contract discovery.'
}
$index = Get-Content -LiteralPath $indexPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($index.schemaVersion -ne 1 -or $index.contracts -isnot [System.Array]) {
    throw 'Unsupported or malformed AGENTS.index.json schema.'
}

$registered = @{}
foreach ($entry in $index.contracts) {
    $relative = [string]$entry.path
    $scope = [string]$entry.scope
    if (-not $relative -or [System.IO.Path]::IsPathRooted($relative) -or
        $relative -match '(^|[\\/])\.\.([\\/]|$)' -or $relative -notmatch '(^|/)AGENTS\.md$') {
        throw "Invalid nested contract path in index: $relative"
    }
    if ($scope -notmatch '^[A-Za-z0-9_.-]+(?:/[A-Za-z0-9_.-]+)*/\*\*$') {
        throw "Invalid nested contract scope in index: $scope"
    }
    if ($entry.inherits -ne 'AGENTS.md') {
        throw "Nested contract must inherit root AGENTS.md: $relative"
    }

    $full = [System.IO.Path]::GetFullPath((Join-Path $root $relative))
    if (-not $full.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Nested contract path escapes repository root: $relative"
    }
    if (-not (Test-Path -LiteralPath $full -PathType Leaf)) {
        throw "Indexed nested contract is missing: $relative"
    }

    $scopeRoot = $scope.Substring(0, $scope.Length - 3)
    $expectedRelative = $scopeRoot + '/AGENTS.md'
    if ($relative -ne $expectedRelative) {
        throw "Indexed contract path does not match its declared scope: $relative ($scope)"
    }
    if ($registered.ContainsKey($scopeRoot)) {
        throw "Duplicate nested contract scope in index: $scope"
    }
    if ($registered.Values -contains $relative) {
        throw "Duplicate nested contract path in index: $relative"
    }
    $registered[$scopeRoot] = $relative
}

$targetDirectory = if (Test-Path -LiteralPath $target -PathType Container) {
    $target
} else {
    Split-Path -Parent $target
}
if (-not (Test-Path -LiteralPath $targetDirectory -PathType Container)) {
    throw "Target parent directory does not exist: $targetDirectory"
}

$matches = @()
$current = $targetDirectory
while ($current -and
    ($current.Equals($root, [System.StringComparison]::OrdinalIgnoreCase) -or
     $current.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase))) {
    if (-not $current.Equals($root, [System.StringComparison]::OrdinalIgnoreCase)) {
        $relativeDirectory = $current.Substring($root.Length).TrimStart([System.IO.Path]::DirectorySeparatorChar).Replace([System.IO.Path]::DirectorySeparatorChar, '/')
        $candidate = Join-Path $current 'AGENTS.md'
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            if (-not $registered.ContainsKey($relativeDirectory)) {
                throw "Unindexed nested AGENTS.md on target ancestor chain: $relativeDirectory/AGENTS.md"
            }
            $matches += $registered[$relativeDirectory]
        }
    }
    if ($current.Equals($root, [System.StringComparison]::OrdinalIgnoreCase)) { break }
    $current = Split-Path -Parent $current
}

[System.Array]::Reverse($matches)
Write-Output $rootContract
foreach ($relative in $matches) {
    Write-Output (Join-Path $root $relative)
}
