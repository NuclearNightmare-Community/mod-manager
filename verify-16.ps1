<#
.SYNOPSIS
  Story 16 verification: unit tests, then the screen, layout, keys and hints scenarios in the VM, each step logged to
  its own file under -Scratch, one PASS/FAIL/SKIP line per step (and a summary.txt).
.EXAMPLE
  pwsh -NoProfile -File verify-16.ps1 -Instance <workspace>\game-instances\v8.3.7-build27332074
#>
param(
    [Parameter(Mandatory)] [string] $Instance,
    [string] $Scratch = (Join-Path $env:TEMP 'verify-16'),
    [string[]] $Only = @(),
    [string] $ExtraArgs = ''
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
New-Item -ItemType Directory -Force $Scratch | Out-Null
$summary = Join-Path $Scratch 'summary.txt'
Set-Content $summary ''
function Step($id, [scriptblock] $Body) {
    if ($Only.Count -and $id -notin $Only) { Add-Content $summary "SKIP $id (not selected)"; Write-Host "SKIP $id"; return }
    $log = Join-Path $Scratch "$id.log"
    try { & $Body *> $log; $code = $LASTEXITCODE } catch { $_ | Out-String | Add-Content $log; $code = 99 }
    $line = "$(if ($code -eq 0) { 'PASS' } else { 'FAIL' }) $id (exit $code) $log"
    Add-Content $summary $line; Write-Host $line
}
Step 'unit' { & pwsh -NoProfile -File (Join-Path $here 'test.ps1') }
foreach ($s in 'screen', 'layout', 'keys', 'hints') {
    Step $s { & pwsh -NoProfile -File (Join-Path $here 'run.ps1') -Instance $Instance -Scenario $s -Target vm }
}
Get-Content $summary
