$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

. (Join-Path $PSScriptRoot 'governance-assertions.ps1')

function Expect-Failure([scriptblock] $action, [string] $expectedMessage) {
    try {
        & $action
        throw "Expected assertion failure containing: $expectedMessage"
    }
    catch {
        if ($_.Exception.Message -notlike "*$expectedMessage*") {
            throw
        }
    }
}

Require-Condition $true 'true condition should pass'
Require-Contains 'governance contract' 'contract' 'substring should be found'
Require-NotContains 'governance contract' 'untrusted' 'unexpected substring should be absent'
Require-Matches 'I-09 Instruction Sources' '^I-\d\d ' 'pattern should match'
Require-Count 15 15 'matching counts should pass'

Expect-Failure { Require-Condition $false 'condition failure' } 'condition failure'
Expect-Failure { Require-Contains 'canonical' 'missing' 'contains failure' } 'contains failure'
Expect-Failure { Require-NotContains 'canonical' 'canon' 'absence failure' } 'absence failure'
Expect-Failure { Require-Matches 'plain text' '^I-\d\d ' 'pattern failure' } 'pattern failure'
Expect-Failure { Require-Count 14 15 'count failure' } 'count failure'

Write-Output 'Governance assertion helper tests passed.'
