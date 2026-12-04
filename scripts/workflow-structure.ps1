function Get-YamlIndent([string] $line) {
    return ([regex]::Match($line, '^ *')).Length
}

function Get-YamlDirectKeys([string[]] $lines, [int] $indent) {
    $keys = @()
    foreach ($line in $lines) {
        if ([string]::IsNullOrWhiteSpace($line) -or $line.TrimStart().StartsWith('#')) { continue }
        if ((Get-YamlIndent $line) -ne $indent) { continue }
        $match = [regex]::Match($line, ('^ {' + $indent + '}([A-Za-z0-9_-]+):(?:\s|$)'))
        if ($match.Success) { $keys += $match.Groups[1].Value }
    }
    return ,$keys
}

function Get-YamlBlock([string[]] $lines, [string] $key, [int] $indent) {
    $pattern = '^ {' + $indent + '}' + [regex]::Escape($key) + ':(?:\s*(?:#.*)?)?$'
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -notmatch $pattern) { continue }
        $block = @()
        for ($j = $i + 1; $j -lt $lines.Count; $j++) {
            $line = $lines[$j]
            if ([string]::IsNullOrWhiteSpace($line) -or $line.TrimStart().StartsWith('#')) {
                $block += $line
                continue
            }
            if ((Get-YamlIndent $line) -le $indent) { break }
            $block += $line
        }
        return ,$block
    }
    return $null
}

function Get-YamlDirectPairs([string[]] $lines, [int] $indent) {
    $pairs = @()
    $pattern = '^ {' + $indent + '}([A-Za-z0-9_-]+): *(read|write|none)( *#.*)?
    foreach ($line in $lines) {
        if ([string]::IsNullOrWhiteSpace($line) -or $line.TrimStart().StartsWith('#')) { continue }
        if ($line -match $pattern) {
            $pairs += [pscustomobject]@{ Key=$Matches[1]; Value=$Matches[2].Trim() }
        }
    }
    return $pairs
}

function Get-YamlScalar([string[]] $lines, [string] $key, [int] $indent) {
    $pattern = '^ {' + $indent + '}' + [regex]::Escape($key) + ': *(.*)$'
    foreach ($line in $lines) {
        if ($line -match $pattern) { return $Matches[1].Trim() }
    }
    return $null
}
function Assert-UniqueKeys([string[]] $keys, [string] $context) {
    $unique = @($keys | Select-Object -Unique)
    if ($keys.Count -ne $unique.Count) { throw "Duplicate YAML mapping key in $context." }
}

function Test-WorkflowDocument([string[]] $lines, [string] $name) {
    $topKeys = Get-YamlDirectKeys $lines 0
    Assert-UniqueKeys $topKeys "$name top level"
    foreach ($required in @('name', 'on', 'permissions', 'jobs')) {
        if ($topKeys -notcontains $required) { throw "Workflow $name is missing top-level mapping: $required." }
    }

    $triggers = Get-YamlBlock $lines 'on' 0
    if ($null -eq $triggers) { throw "Workflow $name has no structurally declared event triggers." }
    $triggerKeys = Get-YamlDirectKeys $triggers 2
    if ($triggerKeys.Count -eq 0) { throw "Workflow $name has no structurally declared event triggers." }
    Assert-UniqueKeys $triggerKeys "$name event triggers"
    $permissions = Get-YamlBlock $lines 'permissions' 0
    if ($null -eq $permissions) { throw "Workflow $name has no explicit permission mapping." }
    $permissionKeys = Get-YamlDirectKeys $permissions 2
    if ($permissionKeys.Count -eq 0) { throw "Workflow $name has no explicit permission mapping." }
    Assert-UniqueKeys $permissionKeys "$name permissions"
    $permissionPairs = @(Get-YamlDirectPairs $permissions 2)
    if ($permissionPairs.Count -ne $permissionKeys.Count) { throw "Workflow $name has an invalid permission value or malformed mapping." }
    foreach ($permission in $permissionPairs) {
        if ($permission.Value -notin @('read', 'write', 'none')) {
            throw "Workflow $name has invalid permission value '$($permission.Value)' for '$($permission.Key)'."
        }
    }

    $jobs = Get-YamlBlock $lines 'jobs' 0
    $jobNames = Get-YamlDirectKeys $jobs 2
    if ($jobNames.Count -eq 0) { throw "Workflow $name has no jobs." }
    Assert-UniqueKeys $jobNames "$name jobs"

    foreach ($jobName in $jobNames) {
        $job = Get-YamlBlock $jobs $jobName 2
        $jobKeys = Get-YamlDirectKeys $job 4
        Assert-UniqueKeys $jobKeys "$name job $jobName"
        $runner = Get-YamlScalar $job 'runs-on' 4
        if ([string]::IsNullOrWhiteSpace($runner)) { throw "Workflow $name job $jobName has no direct runs-on mapping." }
        $steps = Get-YamlBlock $job 'steps' 4
        if ($null -eq $steps) { throw "Workflow $name job $jobName has no steps mapping." }

        $stepIndexes = @()
        for ($i = 0; $i -lt $steps.Count; $i++) {
            if ($steps[$i] -match '^ {6}-\s+name:\s*(.+?)\s*$') {
                $stepIndexes += [pscustomobject]@{ Index = $i; Name = $Matches[1] }
            }
        }
        if ($stepIndexes.Count -eq 0) { throw "Workflow $name job $jobName has no named steps." }
        Assert-UniqueKeys @($stepIndexes | ForEach-Object { $_.Name }) "$name job $jobName steps"

        for ($i = 0; $i -lt $stepIndexes.Count; $i++) {
            $start = $stepIndexes[$i].Index
            $end = if ($i + 1 -lt $stepIndexes.Count) { $stepIndexes[$i + 1].Index } else { $steps.Count }
            $stepLines = @($steps[$start..($end - 1)])
            $stepKeys = Get-YamlDirectKeys $stepLines 8
            Assert-UniqueKeys $stepKeys "$name job $jobName step $($stepIndexes[$i].Name)"
            if (($stepKeys -notcontains 'run') -and ($stepKeys -notcontains 'uses')) {
                throw "Workflow $name job $jobName step '$($stepIndexes[$i].Name)' has neither a direct run nor uses key."
            }
        }
    }
}

function Get-MarkdownHeadings([string] $content) {
    $headings = @()
    $fenceChar = $null
    $fenceLength = 0
    foreach ($line in ($content -split '\r?\n')) {
        if ($null -eq $fenceChar) {
            if ($line -match '^ {0,3}(`{3,}|~{3,})(.*)$') {
                $marker = $Matches[1]
                $info = $Matches[2]
                if ($marker[0] -eq '`' -and $info.Contains('`')) { continue }
                $fenceChar = $marker[0]
                $fenceLength = $marker.Length
                continue
            }
        } else {
            if ($line -match '^ {0,3}(`+|~+)([ \t]*)$') {
                $closing = $Matches[1]
                if ($closing[0] -eq $fenceChar -and $closing.Length -ge $fenceLength) {
                    $fenceChar = $null
                    $fenceLength = 0
                    continue
                }
            }
            continue
        }
        if ($line -match '^ {0,3}(#{1,6})\s+(.+?)\s*#*\s*$') {
            $headings += $Matches[2].Trim()
        }
    }
    return ,$headings
}

    foreach ($line in $lines) {
        if ([string]::IsNullOrWhiteSpace($line) -or $line.TrimStart().StartsWith('#')) { continue }
        if ($line -match $pattern) {
            $pairs += [pscustomobject]@{ Key=$Matches[1]; Value=$Matches[2].Trim() }
        }
    }
    return $pairs
}

function Get-YamlScalar([string[]] $lines, [string] $key, [int] $indent) {
    $pattern = '^ {' + $indent + '}' + [regex]::Escape($key) + ': *(.*)$'
    foreach ($line in $lines) {
        if ($line -match $pattern) { return $Matches[1].Trim() }
    }
    return $null
}
function Assert-UniqueKeys([string[]] $keys, [string] $context) {
    $unique = @($keys | Select-Object -Unique)
    if ($keys.Count -ne $unique.Count) { throw "Duplicate YAML mapping key in $context." }
}

function Test-WorkflowDocument([string[]] $lines, [string] $name) {
    $topKeys = Get-YamlDirectKeys $lines 0
    Assert-UniqueKeys $topKeys "$name top level"
    foreach ($required in @('name', 'on', 'permissions', 'jobs')) {
        if ($topKeys -notcontains $required) { throw "Workflow $name is missing top-level mapping: $required." }
    }

    $triggers = Get-YamlBlock $lines 'on' 0
    if ($null -eq $triggers) { throw "Workflow $name has no structurally declared event triggers." }
    $triggerKeys = Get-YamlDirectKeys $triggers 2
    if ($triggerKeys.Count -eq 0) { throw "Workflow $name has no structurally declared event triggers." }
    Assert-UniqueKeys $triggerKeys "$name event triggers"
    $permissions = Get-YamlBlock $lines 'permissions' 0
    if ($null -eq $permissions) { throw "Workflow $name has no explicit permission mapping." }
    $permissionKeys = Get-YamlDirectKeys $permissions 2
    if ($permissionKeys.Count -eq 0) { throw "Workflow $name has no explicit permission mapping." }
    Assert-UniqueKeys $permissionKeys "$name permissions"
    $permissionPairs = @(Get-YamlDirectPairs $permissions 2)
    if ($permissionPairs.Count -ne $permissionKeys.Count) { throw "Workflow $name has a malformed permission mapping value." }
    foreach ($permission in $permissionPairs) {
        if ($permission.Value -notin @('read', 'write', 'none')) {
            throw "Workflow $name has invalid permission value '$($permission.Value)' for '$($permission.Key)'."
        }
    }

    $jobs = Get-YamlBlock $lines 'jobs' 0
    $jobNames = Get-YamlDirectKeys $jobs 2
    if ($jobNames.Count -eq 0) { throw "Workflow $name has no jobs." }
    Assert-UniqueKeys $jobNames "$name jobs"

    foreach ($jobName in $jobNames) {
        $job = Get-YamlBlock $jobs $jobName 2
        $jobKeys = Get-YamlDirectKeys $job 4
        Assert-UniqueKeys $jobKeys "$name job $jobName"
        $runner = Get-YamlScalar $job 'runs-on' 4
        if ([string]::IsNullOrWhiteSpace($runner)) { throw "Workflow $name job $jobName has no direct runs-on mapping." }
        $steps = Get-YamlBlock $job 'steps' 4
        if ($null -eq $steps) { throw "Workflow $name job $jobName has no steps mapping." }

        $stepIndexes = @()
        for ($i = 0; $i -lt $steps.Count; $i++) {
            if ($steps[$i] -match '^ {6}-\s+name:\s*(.+?)\s*$') {
                $stepIndexes += [pscustomobject]@{ Index = $i; Name = $Matches[1] }
            }
        }
        if ($stepIndexes.Count -eq 0) { throw "Workflow $name job $jobName has no named steps." }
        Assert-UniqueKeys @($stepIndexes | ForEach-Object { $_.Name }) "$name job $jobName steps"

        for ($i = 0; $i -lt $stepIndexes.Count; $i++) {
            $start = $stepIndexes[$i].Index
            $end = if ($i + 1 -lt $stepIndexes.Count) { $stepIndexes[$i + 1].Index } else { $steps.Count }
            $stepLines = @($steps[$start..($end - 1)])
            $stepKeys = Get-YamlDirectKeys $stepLines 8
            Assert-UniqueKeys $stepKeys "$name job $jobName step $($stepIndexes[$i].Name)"
            if (($stepKeys -notcontains 'run') -and ($stepKeys -notcontains 'uses')) {
                throw "Workflow $name job $jobName step '$($stepIndexes[$i].Name)' has neither a direct run nor uses key."
            }
        }
    }
}

function Get-MarkdownHeadings([string] $content) {
    $headings = @()
    $fenceChar = $null
    $fenceLength = 0
    foreach ($line in ($content -split '\r?\n')) {
        if ($null -eq $fenceChar) {
            if ($line -match '^ {0,3}(`{3,}|~{3,})(.*)$') {
                $marker = $Matches[1]
                $info = $Matches[2]
                if ($marker[0] -eq '`' -and $info.Contains('`')) { continue }
                $fenceChar = $marker[0]
                $fenceLength = $marker.Length
                continue
            }
        } else {
            if ($line -match '^ {0,3}(`+|~+)([ \t]*)$') {
                $closing = $Matches[1]
                if ($closing[0] -eq $fenceChar -and $closing.Length -ge $fenceLength) {
                    $fenceChar = $null
                    $fenceLength = 0
                    continue
                }
            }
            continue
        }
        if ($line -match '^ {0,3}(#{1,6})\s+(.+?)\s*#*\s*$') {
            $headings += $Matches[2].Trim()
        }
    }
    return ,$headings
}
