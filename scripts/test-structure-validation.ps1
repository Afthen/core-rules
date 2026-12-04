$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'workflow-structure.ps1')

function Expect-Failure([scriptblock] $action, [string] $expected) {
    try {
        & $action
        throw "Expected structural validation failure: $expected"
    }
    catch {
        if ($_.Exception.Message -notlike "*$expected*") { throw }
    }
}

$valid = @(
'name: valid',
'on:',
'  push:',
'    branches: [main]',
'permissions:',
'  contents: read',
'jobs:',
'  validate:',
'    runs-on: ubuntu-latest',
'    steps:',
'      - name: validate',
'        run: echo ok'
)
Test-WorkflowDocument $valid 'valid fixture'

$tabIndentation = @(
'name: invalid',
'on:',
"`tpush:",
'permissions:',
'  contents: read',
'jobs:',
'  validate:',
'    runs-on: ubuntu-latest',
'    steps:',
'      - name: validate',
'        run: echo ok'
)
Expect-Failure { Test-WorkflowDocument $tabIndentation 'tab indentation fixture' } 'tab in YAML indentation'

$unnamedStep = @(
'name: invalid',
'on:',
'  push:',
'permissions:',
'  contents: read',
'jobs:',
'  validate:',
'    runs-on: ubuntu-latest',
'    steps:',
'      - uses: actions/checkout@v4'
)
Expect-Failure { Test-WorkflowDocument $unnamedStep 'unnamed step fixture' } 'unnamed or malformed step item'

$missingTopLevelColon = @(
'name: invalid',
'on:',
'  push:',
'permissions:',
'  contents: read',
'jobs',
'  validate:',
'    runs-on: ubuntu-latest',
'    steps:',
'      - name: validate',
'        run: echo ok'
)
Expect-Failure { Test-WorkflowDocument $missingTopLevelColon 'malformed mapping fixture' } 'missing top-level mapping: jobs'

$commentOnlyRunner = @(
'name: invalid',
'on:',
'  push:',
'permissions:',
'  contents: read',
'jobs:',
'  validate:',
'    # runs-on: ubuntu-latest',
'    steps:',
'      - name: validate',
'        run: echo ok'
)
Expect-Failure { Test-WorkflowDocument $commentOnlyRunner 'comment fixture' } 'no direct runs-on'

$invalidPermission = @(
'name: invalid',
'on:',
'  push:',
'permissions:',
'  contents: admin',
'jobs:',
'  validate:',
'    runs-on: ubuntu-latest',
'    steps:',
'      - name: validate',
'        run: echo ok'
)
Expect-Failure { Test-WorkflowDocument $invalidPermission 'invalid permission fixture' } 'invalid permission value'

$misplacedRunner = @(
'name: invalid',
'on:',
'  push:',
'permissions:',
'  contents: read',
'runs-on: ubuntu-latest',
'jobs:',
'  validate:',
'    steps:',
'      - name: validate',
'        run: echo ok'
)
Expect-Failure { Test-WorkflowDocument $misplacedRunner 'misplaced fixture' } 'no direct runs-on'

$missingStepAction = @(
'name: invalid',
'on:',
'  push:',
'permissions:',
'  contents: read',
'jobs:',
'  validate:',
'    runs-on: ubuntu-latest',
'    steps:',
'      - name: empty step'
)
Expect-Failure { Test-WorkflowDocument $missingStepAction 'empty step fixture' } 'must contain exactly one direct run or uses key'

$duplicateJobs = @(
'name: invalid',
'on:',
'  push:',
'permissions:',
'  contents: read',
'jobs:',
'  validate:',
'    runs-on: ubuntu-latest',
'    steps:',
'      - name: validate',
'        run: echo ok',
'  validate:',
'    runs-on: ubuntu-latest',
'    steps:',
'      - name: duplicate',
'        run: echo ok'
)
Expect-Failure { Test-WorkflowDocument $duplicateJobs 'duplicate fixture' } 'Duplicate YAML mapping key'

$duplicateJobKeys = @(
'name: invalid',
'on:',
'  push:',
'permissions:',
'  contents: read',
'jobs:',
'  validate:',
'    runs-on: ubuntu-latest',
'    runs-on: windows-latest',
'    steps:',
'      - name: validate',
'        run: echo ok'
)
Expect-Failure { Test-WorkflowDocument $duplicateJobKeys 'duplicate job-key fixture' } 'Duplicate YAML mapping key'

$duplicateStepKeys = @(
'name: invalid',
'on:',
'  push:',
'permissions:',
'  contents: read',
'jobs:',
'  validate:',
'    runs-on: ubuntu-latest',
'    steps:',
'      - name: validate',
'        run: echo ok',
'        run: echo second'
)
Expect-Failure { Test-WorkflowDocument $duplicateStepKeys 'duplicate step-key fixture' } 'Duplicate YAML mapping key'

$mixedStepActions = @(
'name: invalid',
'on:',
'  push:',
'permissions:',
'  contents: read',
'jobs:',
'  validate:',
'    runs-on: ubuntu-latest',
'    steps:',
'      - name: validate',
'        run: echo ok',
'        uses: actions/checkout@v4'
)
Expect-Failure { Test-WorkflowDocument $mixedStepActions 'mixed step-action fixture' } 'must contain exactly one direct run or uses key'

$duplicateTriggers = @(
'name: invalid',
'on:',
'  push:',
'  push:',
'permissions:',
'  contents: read',
'jobs:',
'  validate:',
'    runs-on: ubuntu-latest',
'    steps:',
'      - name: validate',
'        run: echo ok'
)
Expect-Failure { Test-WorkflowDocument $duplicateTriggers 'duplicate trigger fixture' } 'Duplicate YAML mapping key'

$fence4 = [string]::new([char]96, 4)
$fence3 = [string]::new([char]96, 3)
$markdown = "# Real heading" + [Environment]::NewLine + $fence4 + "md" + [Environment]::NewLine + $fence3 + [Environment]::NewLine + "# Still code" + [Environment]::NewLine + $fence4 + [Environment]::NewLine + "~~~md" + [Environment]::NewLine + "# Fake heading" + [Environment]::NewLine + "~~~" + [Environment]::NewLine + "# After fence"
$headings = Get-MarkdownHeadings $markdown
if ($headings -notcontains 'Real heading' -or $headings -contains 'Fake heading' -or $headings -contains 'Still code' -or $headings -notcontains 'After fence') {
    throw 'Markdown heading parser included a fenced-code heading or missed a real heading.'
}

Write-Output 'Workflow and Markdown structural fixture tests passed.'
