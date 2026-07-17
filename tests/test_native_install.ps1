[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$PackageDir = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$Install = Join-Path $PackageDir 'install.ps1'
$BeginMarker = '<!-- WHOLE-TASK-CONTROL BEGIN (Codex root only) -->'
$EndMarker = '<!-- WHOLE-TASK-CONTROL END -->'
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Fail-Test {
    param([string]$Message)
    throw "FAIL: $Message"
}

function Write-TestText {
    param([string]$Path, [string]$Text)
    $parent = Split-Path -Parent $Path
    if ($parent) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
    [System.IO.File]::WriteAllText($Path, $Text, $Utf8NoBom)
}

$TestRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('wtc-native-' + [Guid]::NewGuid().ToString('N').Substring(0, 12))
$OriginalCodexHome = $env:CODEX_HOME
New-Item -ItemType Directory -Force -Path $TestRoot | Out-Null

try {
    $clean = Join-Path $TestRoot 'clean'
    New-Item -ItemType Directory -Force -Path $clean | Out-Null
    $env:CODEX_HOME = $clean
    & $Install *> $null
    if (Test-Path -LiteralPath (Join-Path $clean 'AGENTS.md')) {
        Fail-Test 'clean native install created AGENTS.md'
    }
    if (-not (Test-Path -LiteralPath (Join-Path $clean 'skills/whole-task-control/SKILL.md') -PathType Leaf)) {
        Fail-Test 'clean native install did not install the skill'
    }

    $coexist = Join-Path $TestRoot 'coexist'
    New-Item -ItemType Directory -Force -Path $coexist | Out-Null
    $coexistAgents = Join-Path $coexist 'AGENTS.md'
    Write-TestText $coexistAgents ("EXISTING-RULE`r`n")
    $beforeHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $coexistAgents).Hash
    $env:CODEX_HOME = $coexist
    & $Install *> $null
    $afterHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $coexistAgents).Hash
    if ($afterHash -ne $beforeHash) { Fail-Test 'native install changed unrelated AGENTS.md' }

    $legacy = Join-Path $TestRoot 'legacy'
    New-Item -ItemType Directory -Force -Path $legacy | Out-Null
    $legacyAgents = Join-Path $legacy 'AGENTS.md'
    Write-TestText $legacyAgents ("BEFORE`r`n$BeginMarker`r`nOLD-V2-RULE`r`n$EndMarker`r`nAFTER`r`n")
    $env:CODEX_HOME = $legacy
    & $Install *> $null
    $migrated = [System.IO.File]::ReadAllText($legacyAgents)
    if ($migrated.Contains($BeginMarker) -or $migrated.Contains($EndMarker) -or $migrated.Contains('OLD-V2-RULE')) {
        Fail-Test 'native install left the legacy global rule in AGENTS.md'
    }
    if (-not $migrated.Contains('BEFORE') -or -not $migrated.Contains('AFTER')) {
        Fail-Test 'legacy migration removed unrelated AGENTS.md content'
    }

    Write-Output 'ALL_NATIVE_INSTALL_TESTS_PASSED'
} finally {
    $env:CODEX_HOME = $OriginalCodexHome
    if (Test-Path -LiteralPath $TestRoot) { Remove-Item -LiteralPath $TestRoot -Recurse -Force }
}
