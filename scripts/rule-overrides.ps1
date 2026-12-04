function Get-OverrideTableRows([string] $agentsContent) {
    $lines = $agentsContent -split '\r?\n'
    $header = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\|\s*Rule ID\s*\|\s*Authority tier\s*\|\s*Scope') { $header = $i; break }
    }
    if ($header -lt 0) { throw 'AGENTS override metadata table is missing its header.' }
    $rows = @()
    for ($i = $header + 2; $i -lt $lines.Count; $i++) {
        $line = $lines[$i].Trim()
        if (-not $line.StartsWith('|')) { break }
        $cells = @($line.Trim('|').Split('|') | ForEach-Object { $_.Trim() })
        if ($cells.Count -ne 6) { throw "Override metadata row must contain six columns: $line" }
        $rows += [pscustomobject]@{ RuleId=$cells[0]; AuthorityTier=$cells[1]; Scope=$cells[2]; Level=$cells[3]; Rationale=$cells[4]; Review=$cells[5] }
    }
    return ,$rows
}

function Test-RuleOverrideTable([string] $coreContent, [string] $agentsContent) {
    $declared = @{}
    foreach ($match in [regex]::Matches($coreContent, '(?m)^\s*(?:\d+\.\s+|[-*]\s+)\*\*((?:[A-Z]-\d{2})|I-\d{2})\s+')) {
        $declared[$match.Groups[1].Value] = $true
    }
    $start = $coreContent.IndexOf('### Local override eligibility')
    $end = $coreContent.IndexOf('## 5. Definitions', $start)
    if ($start -lt 0 -or $end -lt 0) { throw 'Core local override eligibility registry is missing.' }
    $policy = $coreContent.Substring($start, $end - $start)
    $allowed = @{}
    foreach ($match in [regex]::Matches($policy, '(?m)^\|\s*(E-\d{2})\s*\|\s*([^|]+)\|\s*([^|]+)\|')) {
        $id = $match.Groups[1].Value
        if ($allowed.ContainsKey($id)) { throw "Duplicate override eligibility entry: $id" }
        $allowed[$id] = [pscustomobject]@{ AuthorityTier=$match.Groups[2].Value.Trim(); Levels=@($match.Groups[3].Value.Trim() -split '/') }
        if (-not $declared.ContainsKey($id)) { throw "Override eligibility references an undefined rule: $id" }
    }
    if ($allowed.Count -eq 0) { throw 'Core must explicitly declare any locally overrideable rules.' }
    $rows = @(Get-OverrideTableRows $agentsContent)
    if ($rows.Count -eq 0) { throw 'AGENTS override metadata must contain one explicit <None> row or valid override rows.' }
    $noneRows = @($rows | Where-Object { $_.RuleId -eq '<None>' })
    if ($noneRows.Count -gt 0) {
        if ($rows.Count -ne 1 -or $noneRows.Count -ne 1 -or $noneRows[0].AuthorityTier -ne '<None>' -or $noneRows[0].Scope -ne '<None>' -or $noneRows[0].Level -ne '<None>' -or $noneRows[0].Rationale -notmatch 'No procedural overrides' -or $noneRows[0].Review -ne '<None>') {
            throw 'The <None> override row must be the only row and must explicitly declare no procedural overrides.'
        }
        return
    }
    $seen = @{}
    foreach ($row in $rows) {
        if ($seen.ContainsKey($row.RuleId)) { throw "Duplicate override target: $($row.RuleId)" }
        $seen[$row.RuleId] = $true
        if (-not $declared.ContainsKey($row.RuleId)) { throw "Override references undefined rule ID: $($row.RuleId)" }
        if (-not $allowed.ContainsKey($row.RuleId)) { throw "Override target is not authorized for local specialization: $($row.RuleId)" }
        if ($row.AuthorityTier -ne $allowed[$row.RuleId].AuthorityTier) { throw "Override authority tier $($row.AuthorityTier) does not match the rule's declared tier for $($row.RuleId)." }
        if ($row.Level -notin $allowed[$row.RuleId].Levels) { throw "Override level $($row.Level) is not permitted for $($row.RuleId)." }
        foreach ($field in @('Scope','Rationale','Review')) {
            $value = [string]$row.$field
            if ([string]::IsNullOrWhiteSpace($value) -or $value -match '^<.*>$') {
                throw "Override $($row.RuleId) is missing required metadata: $field."
            }
        }
    }
}

function Test-DomainRuleIdentifiers([string] $agentsContent) {
    $ids = @()
    foreach ($match in [regex]::Matches($agentsContent, '\*\*(D-\d{2})\b')) {
        $ids += $match.Groups[1].Value
    }
    if ($ids.Count -eq 0) { throw 'AGENTS contract must declare its D-xx domain rule namespace.' }
    if ($ids.Count -ne @($ids | Select-Object -Unique).Count) {
        throw 'Domain rule identifiers must be unique within their AGENTS.md contract scope.'
    }
}
