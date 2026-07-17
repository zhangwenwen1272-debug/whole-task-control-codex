[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$PackageDir = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$Install = Join-Path $PackageDir 'install.ps1'
$Uninstall = Join-Path $PackageDir 'uninstall.ps1'
$Restore = Join-Path $PackageDir 'restore.ps1'
$NativeTest = Join-Path $PackageDir 'tests/test_native_install.ps1'
$BeginMarker = '<!-- WHOLE-TASK-CONTROL BEGIN (Codex root only) -->'
$EndMarker = '<!-- WHOLE-TASK-CONTROL END -->'
$ManagedFile = '.managed-by-whole-task-control'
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

function Assert-File {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { Fail-Test "missing file: $Path" }
}

function Assert-Absent {
    param([string]$Path)
    if (Test-Path -LiteralPath $Path) { Fail-Test "unexpected path: $Path" }
}

function Assert-Contains {
    param([string]$Path, [string]$Expected)
    if (-not ([System.IO.File]::ReadAllText($Path).Contains($Expected))) { Fail-Test "$Path does not contain: $Expected" }
}

function Assert-NotContains {
    param([string]$Path, [string]$Unexpected)
    if ([System.IO.File]::ReadAllText($Path).Contains($Unexpected)) { Fail-Test "$Path unexpectedly contains: $Unexpected" }
}

function Assert-Equal {
    param($Actual, $Expected, [string]$Message)
    if ($Actual -ne $Expected) { Fail-Test "$Message; expected=$Expected actual=$Actual" }
}

function Invoke-Quiet {
    param([scriptblock]$Action)
    & $Action *> $null
}

function Expect-Failure {
    param([scriptblock]$Action, [string]$Message)
    $failed = $false
    try { & $Action *> $null } catch { $failed = $true }
    if (-not $failed) { Fail-Test $Message }
}

function New-TestCodexHome {
    param([string]$Root, [string]$Name)
    $path = Join-Path $Root $Name
    New-Item -ItemType Directory -Force -Path $path | Out-Null
    return $path
}

function Assert-Utf8Bom {
    param([string]$Path)
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -lt 3 -or $bytes[0] -ne 0xEF -or $bytes[1] -ne 0xBB -or $bytes[2] -ne 0xBF) {
        Fail-Test "$Path is not UTF-8 BOM encoded"
    }
}

$TestRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('wtc300-' + [Guid]::NewGuid().ToString('N').Substring(0, 12))
$OriginalCodexHome = $env:CODEX_HOME
New-Item -ItemType Directory -Force -Path $TestRoot | Out-Null

try {
    foreach ($file in @('install.ps1', 'uninstall.ps1', 'restore.ps1', 'lib.ps1')) {
        Assert-Utf8Bom (Join-Path $PackageDir $file)
    }

    $clean = New-TestCodexHome $TestRoot 'clean codex'
    $env:CODEX_HOME = $clean
    Invoke-Quiet { & $Install }
    $cleanSkill = Join-Path $clean 'skills/whole-task-control'
    Assert-File (Join-Path $cleanSkill 'SKILL.md')
    Assert-File (Join-Path $cleanSkill 'agents/openai.yaml')
    Assert-Contains (Join-Path $cleanSkill $ManagedFile) '3.0.0-rc.1'
    Assert-Absent (Join-Path $clean 'AGENTS.md')
    $firstHash = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $cleanSkill 'SKILL.md')).Hash
    Invoke-Quiet { & $Install }
    Assert-Equal (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $cleanSkill 'SKILL.md')).Hash $firstHash 'repeat install changed SKILL.md'
    Assert-Absent (Join-Path $clean 'AGENTS.md')

    $coexist = New-TestCodexHome $TestRoot 'coexist'
    $coexistAgents = Join-Path $coexist 'AGENTS.md'
    Write-TestText $coexistAgents ("EXISTING-RULE`r`n")
    $coexistHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $coexistAgents).Hash
    $env:CODEX_HOME = $coexist
    Invoke-Quiet { & $Install }
    Assert-Equal (Get-FileHash -Algorithm SHA256 -LiteralPath $coexistAgents).Hash $coexistHash 'install changed unrelated AGENTS.md'
    [System.IO.File]::AppendAllText($coexistAgents, "LATER-RULE`r`n", $Utf8NoBom)
    Invoke-Quiet { & $Restore }
    Assert-Contains $coexistAgents 'EXISTING-RULE'
    Assert-Contains $coexistAgents 'LATER-RULE'
    Assert-Absent (Join-Path $coexist 'skills/whole-task-control')

    $reversed = New-TestCodexHome $TestRoot 'reversed'
    $reversedAgents = Join-Path $reversed 'AGENTS.md'
    Write-TestText $reversedAgents ("KEEP`n$EndMarker`nMIDDLE`n$BeginMarker`nAFTER`n")
    $reversedHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $reversedAgents).Hash
    $env:CODEX_HOME = $reversed
    Expect-Failure { & $Install } 'reversed legacy markers unexpectedly installed'
    Assert-Equal (Get-FileHash -Algorithm SHA256 -LiteralPath $reversedAgents).Hash $reversedHash 'reversed marker failure mutated AGENTS.md'
    Assert-Absent (Join-Path $reversed 'skills/whole-task-control')

    $custom = New-TestCodexHome $TestRoot 'custom'
    $customSkill = Join-Path $custom 'skills/whole-task-control/SKILL.md'
    Write-TestText $customSkill ("CUSTOM-SKILL`n")
    Write-TestText (Join-Path $custom 'AGENTS.md') ("CUSTOM-AGENTS`n")
    $env:CODEX_HOME = $custom
    Expect-Failure { & $Install } 'custom skill was overwritten without -Replace'
    Assert-Contains $customSkill 'CUSTOM-SKILL'
    Invoke-Quiet { & $Install -Replace }
    $customBackup = ([System.IO.File]::ReadAllText((Join-Path $custom 'whole-task-control-last-backup'))).Trim()
    Assert-Contains (Join-Path $customBackup 'whole-task-control-original/SKILL.md') 'CUSTOM-SKILL'
    Assert-Contains (Join-Path $customBackup 'agents-managed') '0'

    $legacy = New-TestCodexHome $TestRoot 'legacy-upgrade'
    $legacySkill = Join-Path $legacy 'skills/whole-task-control'
    Write-TestText (Join-Path $legacySkill 'SKILL.md') ("OLD-V2-SKILL`n")
    Write-TestText (Join-Path $legacySkill $ManagedFile) ("2.1.1`n")
    $legacyAgents = Join-Path $legacy 'AGENTS.md'
    Write-TestText $legacyAgents ("BEFORE`n$BeginMarker`nOLD-V2-RULE`n$EndMarker`nAFTER`n")
    $legacyOriginalHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $legacyAgents).Hash
    $env:CODEX_HOME = $legacy
    Invoke-Quiet { & $Install }
    Assert-Contains $legacyAgents 'BEFORE'
    Assert-Contains $legacyAgents 'AFTER'
    Assert-NotContains $legacyAgents $BeginMarker
    $legacyBackup = ([System.IO.File]::ReadAllText((Join-Path $legacy 'whole-task-control-last-backup'))).Trim()
    Assert-Contains (Join-Path $legacyBackup 'agents-managed') '1'
    Invoke-Quiet { & $Restore }
    Assert-Equal (Get-FileHash -Algorithm SHA256 -LiteralPath $legacyAgents).Hash $legacyOriginalHash 'legacy restore did not restore exact AGENTS.md'
    Assert-Contains (Join-Path $legacySkill 'SKILL.md') 'OLD-V2-SKILL'

    $dry = New-TestCodexHome $TestRoot 'dry'
    $dryAgents = Join-Path $dry 'AGENTS.md'
    Write-TestText $dryAgents ("DRY-KEEP`n")
    $dryHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $dryAgents).Hash
    $env:CODEX_HOME = $dry
    Invoke-Quiet { & $Install -DryRun }
    Assert-Equal (Get-FileHash -Algorithm SHA256 -LiteralPath $dryAgents).Hash $dryHash 'dry run mutated AGENTS.md'
    Assert-Absent (Join-Path $dry 'skills/whole-task-control')
    Assert-Absent (Join-Path $dry 'backups')

    $uninstallHome = New-TestCodexHome $TestRoot 'uninstall'
    $uninstallAgents = Join-Path $uninstallHome 'AGENTS.md'
    Write-TestText $uninstallAgents ("ORIGINAL-RULE`n")
    $env:CODEX_HOME = $uninstallHome
    Invoke-Quiet { & $Install }
    [System.IO.File]::AppendAllText($uninstallAgents, "LATER-RULE`n", $Utf8NoBom)
    Invoke-Quiet { & $Uninstall }
    Assert-Contains $uninstallAgents 'ORIGINAL-RULE'
    Assert-Contains $uninstallAgents 'LATER-RULE'
    Assert-Absent (Join-Path $uninstallHome 'skills/whole-task-control')
    Invoke-Quiet { & $Restore }
    Assert-Contains $uninstallAgents 'LATER-RULE'
    Assert-File (Join-Path $uninstallHome 'skills/whole-task-control/SKILL.md')

    $emptyUninstall = New-TestCodexHome $TestRoot 'empty-uninstall'
    $env:CODEX_HOME = $emptyUninstall
    Invoke-Quiet { & $Uninstall }
    Assert-Absent (Join-Path $emptyUninstall 'backups')
    Assert-Absent (Join-Path $emptyUninstall 'whole-task-control-last-backup')

    $outside = New-TestCodexHome $TestRoot 'outside-pointer'
    $outsideTarget = New-TestCodexHome $TestRoot 'outside-target'
    Write-TestText (Join-Path $outside 'whole-task-control-last-backup') ($outsideTarget + "`n")
    $env:CODEX_HOME = $outside
    Expect-Failure { & $Restore } 'restore accepted a backup pointer outside its backup root'

    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        $env:CODEX_HOME = Join-Path $TestRoot ('deep-' + ('x' * 180))
        Expect-Failure { & $Install -DryRun } 'deep Windows CODEX_HOME passed path preflight'
        Assert-Absent $env:CODEX_HOME
    }

    Invoke-Quiet { & $NativeTest }
    Write-Output 'ALL_V300_POWERSHELL_TESTS_PASSED'
} finally {
    $env:CODEX_HOME = $OriginalCodexHome
    if (Test-Path -LiteralPath $TestRoot) { Remove-Item -LiteralPath $TestRoot -Recurse -Force }
}
