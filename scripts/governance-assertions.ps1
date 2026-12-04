function Require-Condition([bool] $condition, [string] $message) {
    if (-not $condition) { throw $message }
}

function Require-Contains([string] $actual, [string] $expected, [string] $message) {
    Require-Condition ($actual.Contains($expected)) $message
}

function Require-NotContains([string] $actual, [string] $unexpected, [string] $message) {
    Require-Condition (-not $actual.Contains($unexpected)) $message
}

function Require-Matches([string] $actual, [string] $pattern, [string] $message) {
    Require-Condition ($actual -match $pattern) $message
}

function Require-Count([int] $actual, [int] $expected, [string] $message) {
    Require-Condition ($actual -eq $expected) $message
}
