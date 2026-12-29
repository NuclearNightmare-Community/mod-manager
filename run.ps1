<#
.SYNOPSIS
  Runs one Mod Manager scenario end to end: deploy (with the driver and the fixtures), launch, serve the driver's
  requests, wait, close, record whether files changed, check.
.DESCRIPTION
  -Target vm (the default) runs the scenario in the Hyper-V VM NNB (the workspace's tools/vm/vm-sp.ps1, README "Tests
  in the VM"): Nucleus from the host's mods/Nucleus/build/package (its own deploy.ps1 -Staged), the Mod Manager, the
  driver and the fixtures (deploy.ps1 -Test -Staged, with the same refusal checks for no-core and old-core) go into
  the VM's copy of the same build, the VM's game is launched, the driver's requests are served there (keys, clicks,
  moves, wheel, screenshots), and the VM copy is put back as it was afterwards. It never builds and never touches the
  host's game copy or a host game, so it can run while someone plays on the host.
  -Target host launches the dev copy itself, only through the workspace's tools/launch.ps1 (which passes -userdir),
  and serves the driver's requests from mods/Nucleus/run.ps1: "key ENTER|UP|DOWN" posted to the game window,
  "click|move <x> <y>" and "wheel <x> <y> <n>" as real mouse input on the game window only (it is brought to the front
  first, so it takes the mouse for a moment), "shot <label>" skipped (VM only).
  Either way it stops when the driver logs its END line, the game exits (crash), or -TimeoutSec runs out (hang); then
  closes the game. The screen scenario (story 6) ends differently: after "END result=PASS" the driver clicks the game
  menu's QUIT,
  so the run waits for the game to close itself (only "END result=FAIL" stops it early); check.ps1 accepts that exit
  only with the driver's "CLICK QUIT at" after "END result=PASS" and no crash line. run.ps1 appends
  "[run.ps1] RUN <how the run ended>" to the kept log.
  Files: it records the SHA-256 of mods.txt and the file names under Content/Paks and Content/Paks/LogicMods after the
  deploy and again after the game closed, and appends "[run.ps1] FILES unchanged" or "[run.ps1] FILES changed: <what>"
  to the kept log, which check.ps1 judges (the Mod Manager writes mods.txt in story 6, never a pak).
  Scenarios that break core on purpose (no-core: Mods/Nucleus moved aside; old-core: its mod.json version set to
  0.1.0, which the driver publishes as core's runtime version) first check that deploy.ps1 refuses without -Force,
  then deploy with -Force, and put core back afterwards (in the VM they act on the stage only).
  The restart scenario (story 8; VM only: the host runner can't follow a relaunch) turns ModManagerRestart off, starts
  core's relaunch helper and clicks RESTART NOW; the game closes and starts itself again. The VM runner is called with
  -AllowRelaunch (one exit followed by a new game process within 60 s; the kept log holds both sessions and a
  "[run.ps1] RELAUNCH old=<pid> new=<pid> cmdline=same|differs userdir=yes|no" line), -MarkOfTheWeb on the deployed
  Mods/Nucleus/bin/NucleusRestart.exe (tagged as downloaded before the launch) and -DefenderReport ("[run.ps1] DEFENDER
  ..." lines). run.ps1 then appends "[run.ps1] BUILDSCAN <file> <result> package=same|differs" for each line of
  Nucleus's build/logs/defender.txt (build.ps1's Windows Defender scans), comparing the scanned SHA-256 with the
  file in Nucleus's build/package.
  The apply scenario (Mod Manager v2 story 3; VM only, title screen only, five game sessions in one run) checks that a
  staged change reaches the disk however the game exits. deploy.ps1 -Test -Scenario apply stages plan A
  (test/ModManagerApplyA) in the stage's ue4ss/NucleusData/staged/. The VM runner is called with -RepeatUntilEnd (after
  an exit that isn't the game's own relaunch it waits for core's helpers to exit, then launches the game itself; each
  session follows a "[run.ps1] SESSION <n> (<how>)" line), -DataDirs NucleusData (core's data folder moved aside for the
  run and put back after; the helper's installs of ModManagerApplyA/B/C are removed with the run's -Mods), and
  -StageFixtures B and C (plan B: test/ModManagerApplyB; plan C: test/ModManagerApplyC's files, then a different file
  over A's Scripts/main.lua, then C on; each written on the host by Nucleus's native/test/New-StagedPlan.ps1). The
  driver's requests "stage B|C", "lock <A's main.lua>", "kill" and "close" are served by tools/vm/vm-sp.ps1. Session
  1 ends with RESTART NOW (the game relaunches itself after A is applied), session 2 with "kill" (B applied), session 3
  with "close" (WM_CLOSE, as Alt+F4) while A's main.lua is locked (C fails and is rolled back), session 4 checks the
  failure, sends "unlock" and clicks the game menu's QUIT (C applied), session 5 checks it and ends at the driver's END
  line. Like
  restart: -MarkOfTheWeb on the helper, -DefenderReport (with Controlled Folder Access) and the BUILDSCAN lines.
  The install scenario (Mod Manager v2 story 5; VM only, the live catalog, two game sessions in one run) installs HUD
  Clock from Browse: deploy.ps1 -Test -Scenario install leaves HudClock out of the stage (the VM copy's HudClock, its
  paks and mods.txt are saved and put back by the VM restore). The VM runner is called with -RepeatUntilEnd and -DataDirs
  NucleusData (core's data folder with its downloads, staged change, installed.txt and result, moved aside for the run
  and put back after). Session 1 ends with RESTART NOW (core's helper applies the staged HUD Clock, then relaunches the
  game); session 2 checks it runs and ends at the driver's END line.
  The update scenario (Mod Manager v2 story 6; VM only, a fixture catalog, two game sessions in one run): deploy.ps1
  -Test -Scenario update installs core's test main.dll, HUD Clock 0.3.0 and WhistleMute, and the fixture catalog in the
  driver's folder (HUD Clock 0.3.0 revoked, 0.3.1 and core one patch newer offered; v2 story 28: PanelAhead, PanelEven and
  PanelHeld, installed with values the catalog's versions differ from, their panels read in session 1). The VM runner is called with
  -RepeatUntilEnd, -DataDirs NucleusData and -FixtureServer (tools/release/tests/https-fixture-server.ps1 serves the
  fixture map inside the VM; the run writes NucleusData/catalog-test.json with its port and certificate, for the test
  main.dll; v2 story 13: WhistleMute off, the catalog offering it one patch newer). Session 1: the title-screen notice
  and REVIEW (LATER), then UPDATE ALL in the window: HUD Clock 0.3.1 and the new core in one confirm and one stage job,
  the off WhistleMute left out, RESTART NOW; session 2 checks what core's helper applied (WhistleMute kept at its old
  version, still off), uninstalls HUD Clock 0.3.1 (so a helper starts
  and deletes the self-update's bin\<Core>Restart.<txn>.old; the run stops it before the game closes, so that removal
  is never applied) and ends at the driver's END line. The VM
  restore puts HudClock, WhistleMute, core and NucleusData back as they were.
  The layout scenario (Mod Manager v2 story 9; VM only, the update scenario's fixture catalog and deploy, two game
  sessions in one run): the one window by keys, clicks and hovers (X / Y / Q / E are the keyboard twins of the
  gamepad's X / Y / LB / RB; v2 story 13: the fixed card, core's tabs and hints, the state column and flags, SHOW
  ON / OFF / UPDATES / PROBLEMS / ALL, the needs in words, UNDO, FIXSIZE): Waypoints installed from BROWSE, HUD Clock
  updated from its INSTALLED row by a click, core updated by keys, the off fixture turned on and back (UNDO),
  WhistleMute turned off and uninstalled from the details panel, Configure opened and closed, RESTART NOW; session 2
  checks Waypoints, HUD Clock 0.3.1 and the new core run and WhistleMute is gone. Screenshots sp-p13-installed,
  sp-p13-panel, sp-p13-browse, sp-p13-updates (SHOW UPDATES) and sp-p13-session2.
  The icons scenario (Mod Manager v2 story 12; VM only, the layout scenario's deploy with the fixture catalog's icons,
  one game session at the title screen): INSTALL Waypoints while HUD Clock's (delayed) icon job runs (ICON busy-wait,
  then the stage), then every icon done; screenshots sp-ic-installed, sp-ic-browse, sp-ic-panel-icon and
  sp-ic-panel-letter; icons for HUD Clock and Waypoints, letter tiles for WhistleMute (600x600: failed), IconMismatch
  (hash-mismatch) and Nucleus (no icon).
  The pause scenario (Mod Manager v2 story 11; VM only, three game sessions in one run): deploy.ps1 -Test -Scenario
  pause installs HUD Clock (with Content/Paks/HudClock_P.pak), WhistleMute and Waypoints, all on. The VM runner is
  called with -RepeatUntilEnd and -DataDirs NucleusData. Session 1: PAUSE MODS, RESTART NOW (core's helper applies the
  pause); session 2: only core, the Mod Manager and the driver load, the title notice, the window's notice slot with
  its one RESUME MODS and PAUSED rows; the slot's RESUME MODS, RESTART NOW; session 3: the first set again (mods.txt byte-identical, the pak back, no record), END. The
  FILES line then compares mods.txt's hash and the pak names before and after the run. Screenshots sp-pz-staged,
  sp-pz-notice, sp-p13-paused and sp-pz-session3.
  The browse scenario (Mod Manager v2 story 4; VM only) runs against the live catalog: the Mod Manager's startup refresh
  and one REFRESH reach the catalog's endpoints through core's native part; it ends at the driver's END line.
  Keeps the log as <workspace>/dumps/<copy>/mod-manager/<scenario>[.vm].log (ignored by git) and runs check.ps1 on it.
  Refuses to start while another runner's test or driver mod is enabled in the copy (the workspace's tools/run-guard:
  the refusal names each and the command that clears it); -AllowOtherDrivers runs anyway.
.EXAMPLE
  ./run.ps1 -Instance C:\...\nuclear-nightmare\game-instances\v8.3-build26967657 -Scenario screen
  ./run.ps1 -Instance C:\...\nuclear-nightmare\game-instances\v8.3-build26967657 -Scenario screen -Target host
  ./run.ps1 -Instance C:\...\nuclear-nightmare\game-instances\v8.3-build26967657 -Scenario apply
#>
param(
    [Parameter(Mandatory)] [string] $Instance,
    [ValidateSet('screen', 'no-core', 'old-core', 'restart', 'apply', 'browse', 'keys', 'hints', 'install', 'update', 'layout', 'icons', 'pause', 'alert', 'catalogs')]
    [string] $Scenario = 'screen',
    [int] $TimeoutSec = 0, # 0: screen 1200 s (about 90 requests and two map loads), restart 600 s (two launches), apply 1200 s (five launches and four helper runs), browse 600 s (two live refreshes), install 900 s (two launches, a download and an apply), update 900 s (two launches, three stages and an apply), layout 1200 s (two launches, four stages, a toggle and an apply), icons 900 s (one launch, the icons and one stage), pause 900 s (three launches and two applies), others 420 s; x1.5 in the VM
    [ValidateSet('host', 'vm')] [string] $Target = 'vm',
    [switch] $AllowOtherDrivers, # run even when another runner's test mod is enabled in the copy (tools/run-guard)
    [string] $PreflightBypass, # -Target vm: a reason (3 to 200 printable characters) that lets the run go on past the VM pre-flight's refusals, logged by vm-sp.ps1; the update, layout and icons scenarios stage HudClock 0.3.0 on purpose, which the pre-flight reads as stale
    [string] $CoreRepo # -Target vm: a core checkout (a worktree) whose deploy.ps1 and build/package are staged instead of the workspace's mods\Nucleus (as the Custom Game Settings runner)
)
$ErrorActionPreference = 'Stop'
$hostTimeout = switch ($Scenario) { 'screen' { 1200 } 'restart' { 600 } 'apply' { 1200 } 'browse' { 600 } 'keys' { 900 } 'hints' { 900 } 'install' { 900 } 'update' { 900 } 'layout' { 1200 } 'icons' { 900 } 'pause' { 900 } 'alert' { 900 } 'catalogs' { 1200 } default { 420 } }
if ($Scenario -in 'restart', 'apply', 'install', 'update', 'layout', 'icons', 'pause', 'catalogs' -and $Target -ne 'vm') { throw "The $Scenario scenario runs only in the VM (-Target vm): the host runner does not follow a game that starts itself again." }
if ($Scenario -eq 'keys' -and $Target -ne 'vm') { throw "The keys scenario runs only in the VM (-Target vm): its driver asks for 'key CTRLF' and 'key SHIFTDELETE' (real Ctrl and Shift state), which only the VM runner serves." }
if ($Scenario -eq 'alert' -and $Target -ne 'vm') { throw "The alert scenario runs only in the VM (-Target vm): it clicks and presses keys on the real window." }
if ($Scenario -eq 'hints' -and $Target -ne 'vm') { throw "The hints scenario runs only in the VM (-Target vm): its driver asks for real clicks, 'key CTRLF', typing and screenshots, and sets the device through core's device request, which only the VM run is meant for." }
if ($Scenario -eq 'browse' -and $Target -ne 'vm') { throw "The browse scenario runs only in the VM (-Target vm): its driver asks for 'key RIGHT', 'type <text>' and screenshots, which only the VM runner serves (the host runner serves key ENTER, UP and DOWN, clicks, moves and wheels)." }
if ($TimeoutSec -le 0 -and $Target -eq 'host') { $TimeoutSec = $hostTimeout }
$CoreName = 'Nucleus'
$here     = $PSScriptRoot
$name     = (Get-Content (Join-Path $here 'mod.json') -Raw | ConvertFrom-Json).name
$driver   = "${name}Driver"
# The line that ends a run early: screen and restart end with the game menu's QUIT after END result=PASS, so only a FAIL
# stops it here. apply ends at its END line.
$endRx = if ($Scenario -in 'screen', 'restart') { "\[$driver\] END result=FAIL" } else { "\[$driver\] END result=" }
$fixtures = @("${name}Fixture", "${name}Bare", "${name}Long", "${name}Base", "${name}Dep", "${name}Restart")
$fixturePaks = @("${name}Pak_P.pak", "${name}PakOff_P.pak.disabled")
$inst     = (Resolve-Path $Instance).Path
$root     = Split-Path (Split-Path $inst)
. (Join-Path $root 'tools\run-guard\run-guard.ps1')
. (Join-Path $here 'deploy-lib.ps1')
# Story 3 (v2): the apply scenario's fixtures (installed only by core's helper from staged changes; listed in the VM
# run's -Mods so the restore removes them) and core's plan writer (Nucleus's native/test/New-StagedPlan.ps1).
$applyFixtures = @(Get-ApplyFixtures $name)
$pauseMods = @('HudClock', 'WhistleMute', 'Waypoints') # v2 story 11: the pause scenario's mods (deploy.ps1)
$planWriter = Join-Path $root "mods\$CoreName\native\test\New-StagedPlan.ps1"
$outDir   = Join-Path $root "dumps\$(Split-Path $inst -Leaf)\mod-manager"
function Set-DeployTarget([string] $instance) {
    $script:deployInst = $instance
    $script:ue4ss    = Join-Path $instance 'NuclearNightmare\Binaries\Win64\ue4ss'
    $script:modsDir  = Join-Path $script:ue4ss 'Mods'
    $script:modsTxt  = Join-Path $script:modsDir 'mods.txt'
    $script:paksDir  = Join-Path $instance 'NuclearNightmare\Content\Paks'
    $script:log      = Join-Path $script:ue4ss 'UE4SS.log'
    $script:scripts  = Join-Path $script:modsDir "$driver\Scripts"
    $script:backup   = Join-Path $script:ue4ss '_mod-manager-test-backup'
}
Set-DeployTarget $inst
$exeName  = 'NuclearNightmare-Win64-Shipping'
New-Item -ItemType Directory -Force $outDir | Out-Null

# deploy.ps1 ends with exit 1 when it refuses, so it always runs in its own pwsh.
function Invoke-Deploy([string[]] $a) {
    if ($Target -eq 'vm') { $a += '-Staged' }
    if ($a -contains '-Test') { $a += @('-GameCopy', (Split-Path $inst -Leaf)) } # the update fixture catalog is made for this copy's game
    $out = & pwsh -NoProfile -NonInteractive -File (Join-Path $here 'deploy.ps1') -Instance $script:deployInst @a 2>&1 | Out-String
    return @{ Code = $LASTEXITCODE; Out = $out.Trim() }
}

# ---------------------------------------------------------------- breaking and restoring core
function Restore-Core {
    if (-not (Test-Path $backup)) { return }
    $saved = Join-Path $backup $CoreName
    if (Test-Path $saved) {
        if (Test-Path (Join-Path $modsDir $CoreName)) { throw "Both $saved and Mods/$CoreName exist; sort them out by hand." }
        Move-Item $saved (Join-Path $modsDir $CoreName)
    }
    $json = Join-Path $backup 'mod.json'
    if (Test-Path $json) { Copy-Item $json (Join-Path $modsDir "$CoreName\mod.json") -Force }
    $txt = Join-Path $backup 'mods.txt'
    if (Test-Path $txt) { Copy-Item $txt $modsTxt -Force }
    Remove-Item $backup -Recurse -Force
    Write-Host "Restored $CoreName (and mods.txt) from $backup."
}
function Break-Core {
    New-Item -ItemType Directory -Force $backup | Out-Null
    Copy-Item $modsTxt (Join-Path $backup 'mods.txt') -Force
    switch ($Scenario) {
        'no-core' {
            Move-Item (Join-Path $modsDir $CoreName) (Join-Path $backup $CoreName)
            $lines = @(Get-Content $modsTxt | Where-Object { $_ -notmatch ('^\s*' + [regex]::Escape($CoreName) + '\s*:') })
            Set-Content $modsTxt $lines
            Write-Host "Moved Mods/$CoreName to $backup and took it out of mods.txt."
        }
        'old-core' {
            $json = Join-Path $modsDir "$CoreName\mod.json"
            Copy-Item $json (Join-Path $backup 'mod.json') -Force
            $text = Get-Content $json -Raw
            $new = [regex]::Replace($text, '("version"\s*:\s*")[^"]*(")', '${1}0.1.0${2}', 1)
            if ($new -eq $text) { throw "could not set the version in $json" }
            [IO.File]::WriteAllText($json, $new)
            Write-Host "Set the installed $CoreName mod.json version to 0.1.0 (original kept in $backup)."
        }
    }
}

$script:runFailures = @()
function Deploy-Scenario {
    if ($Scenario -in 'no-core', 'old-core') {
        Break-Core
        $r = Invoke-Deploy @()
        $why = if ($Scenario -eq 'no-core') { "$CoreName is not installed" } else { "$CoreName 0\.1\.0 is installed, but $name needs >=" }
        if ($r.Code -eq 1 -and $r.Out -match "^$name not deployed: $why" -and ($r.Out -split "`r?`n").Count -eq 1) {
            Write-Host "ok:   deploy.ps1 refused without -Force: $($r.Out)"
        } else {
            Write-Host "FAIL: deploy.ps1 should refuse with one line (exit $($r.Code)): $($r.Out)"
            $script:runFailures += 'deploy refusal'
        }
        $r = Invoke-Deploy @('-Test', '-Scenario', $Scenario, '-Force')
    } else {
        $r = Invoke-Deploy @('-Test', '-Scenario', $Scenario)
    }
    Write-Host $r.Out
    if ($r.Code -ne 0) { throw "deploy.ps1 failed (exit $($r.Code))" }
}

# ---------------------------------------------------------------- files: the mod writes nothing
# Get-FileState and Get-FilesLine live in deploy-lib.ps1 (dot-sourced above; tested in test/unit/deploy_test.ps1).
function Add-FilesLine([string] $kept, [string] $line) {
    Write-Host $line
    if (Test-Path $kept) { Add-Content -LiteralPath $kept -Value $line }
}

# ---------------------------------------------------------------- v2 story 18: the problem report's fixtures (VM, screen)
# The screen scenario's SAVE PROBLEM REPORT case needs a crash folder and a previous session's log in the VM copy's own
# _userdir\Saved (never the real game's Saved): a newest crash (the greater TimeOfCrash), an older one that is newer on
# disk (so the choice by TimeOfCrash is what the run proves), and a backup log without the engine's exit line holding the
# VM account name in a path, a Steam ID, an address and a lobby name. Every folder and file is new and its path recorded in
# $script:planted; Remove-ReportPlant removes exactly those after the run. Names are unique per run (a time stamp).
$script:planted = @()
function Add-ReportPlant($copy, $session, $p) {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $user = Get-NNBUser
    $made = Invoke-NNB -Session $session -ArgumentList $p.UserDir, $stamp, $user -ScriptBlock {
        param($userDir, $stamp, $user)
        $ErrorActionPreference = 'Stop'
        $saved = Join-Path $userDir 'Saved'
        $crashes = Join-Path $saved 'Crashes'
        $logs = Join-Path $saved 'Logs'
        New-Item -ItemType Directory -Force $crashes, $logs | Out-Null
        $enc = New-Object Text.UTF8Encoding($false)
        $ticks = (Get-Date).ToUniversalTime().Ticks
        function Xml($ticks, $msg, $frame) {
            "<?xml version=`"1.0`" encoding=`"UTF-8`"?>`n<FGenericCrashContext>`n`t<RuntimeProperties>`n`t`t<ErrorMessage>$msg</ErrorMessage>`n" +
            "`t`t<CallStack>NuclearNightmare_Win64_Shipping</CallStack>`n`t`t<PCallStack>`n$frame`n</PCallStack>`n`t`t<TimeOfCrash>$ticks</TimeOfCrash>`n`t</RuntimeProperties>`n</FGenericCrashContext>`n"
        }
        $paths = @()
        $newest = Join-Path $crashes "UECC-Windows-NNPLANT${stamp}A_0000"
        New-Item -ItemType Directory $newest | Out-Null
        [IO.File]::WriteAllText((Join-Path $newest 'CrashContext.runtime-xml'),
            (Xml $ticks "NNPLANT-CRASH-MESSAGE failed in C:\Users\$user\Source\x.cpp" "NNPLANT-CRASH-FRAME NuclearNightmare-Win64-Shipping 0x00007ff691190000 + 2ed399c"), $enc)
        $paths += $newest
        Start-Sleep -Milliseconds 1100
        $older = Join-Path $crashes "UECC-Windows-NNPLANT${stamp}B_0000"   # written last: the newer folder on disk, the earlier TimeOfCrash
        New-Item -ItemType Directory $older | Out-Null
        [IO.File]::WriteAllText((Join-Path $older 'CrashContext.runtime-xml'),
            (Xml ($ticks - 36000000000) "NNPLANT-OLDER-CRASH message" "NNPLANT-OLDER-CRASH frame"), $enc)
        $paths += $older
        $backup = Join-Path $logs ("NuclearNightmare-backup-" + (Get-Date).ToString('yyyy.MM.dd-HH.mm.ss') + ".log")
        $lines = @('[2026.12.19-01.00.00:000][  0]LogInit: NNPLANT-PREVIOUS-SESSION start',
            "[2026.12.19-01.00.01:000][  1]LogTemp: opened C:\Users\$user\AppData\Local\x from 203.0.113.77:7777 for 76561198099999999",
            '[2026.12.19-01.00.02:000][  2]LogTemp: [Lobby] PlantedPlayer has joined the crew...',
            '[2026.12.19-01.00.03:000][  3]LogTemp: NNPLANT-PREVIOUS-SESSION last line before the crash')
        [IO.File]::WriteAllText($backup, (($lines -join "`r`n") + "`r`n"), $enc)
        $paths += $backup
        $paths
    }
    $script:planted += @($made)
    Write-Host "Report fixtures planted in VM copy ${copy}: $((@($made) | ForEach-Object { Split-Path $_ -Leaf }) -join ', ')"
}
function Remove-ReportPlant {
    if (-not $script:planted) { return }
    $list = @($script:planted)
    $script:planted = @()
    try {
        $s = New-NNBSession
        try {
            Invoke-NNB -Session $s -ArgumentList (, $list) -ScriptBlock {
                param($paths)
                foreach ($path in $paths) {
                    # only what this run planted: under a copy's _userdir\Saved, named NNPLANT or a backup log of this run
                    if ($path -like '*\_userdir\Saved\*' -and $path -notmatch '\.\.' -and (Test-Path -LiteralPath $path)) { Remove-Item -LiteralPath $path -Recurse -Force }
                }
            }
            Write-Host "Report fixtures removed from the VM copy ($($list.Count))."
        } finally { Remove-PSSession $s }
    } catch { Write-Host "run.ps1: could not remove the planted report fixtures ($($_.Exception.Message)); they are under the VM copy's _userdir\Saved: $($list -join '; ')" }
}

if ($Target -eq 'vm') {
    . (Join-Path $root 'tools\vm\vm-sp.ps1')
    Assert-NNBSpScenario -Scenario $Scenario -HostOnly @()
    $coreDeploy = if ($CoreRepo) { Join-Path $CoreRepo "deploy.ps1" } else { Join-Path $root "mods\$CoreName\deploy.ps1" }
    if (-not (Test-Path $coreDeploy)) { throw "$CoreName's deploy.ps1 not found at $coreDeploy (the VM run installs core from its build/package)." }
    $kept = Join-Path $outDir "$Scenario.vm.log"
    Remove-Item $kept -ErrorAction SilentlyContinue
    # Story 8: the restart scenario lets the game relaunch itself once, tags the deployed helper with Mark of the Web and
    # reports Windows Defender afterwards.
    $relaunch = @{}
    if ($Scenario -eq 'restart') {
        $relaunch = @{ AllowRelaunch = $true; DefenderReport = $true
            MarkOfTheWeb = "NuclearNightmare\Binaries\Win64\ue4ss\Mods\$CoreName\bin\${CoreName}Restart.exe" }
    }
    $runMods = @($CoreName, $driver, $name) + $fixtures
    $runPaks = @("$CoreName.pak")
    $runBasePaks = $fixturePaks
    if ($Scenario -eq 'install') {
        # Story 5 (v2): HudClock is installed by core's helper during the run; listing it makes the VM restore remove it
        # (and put back whatever the copy had). Two sessions; core's data folder saved and put back.
        $runMods += 'HudClock'
        $runPaks += 'HudClock.pak'
        $runBasePaks += 'HudClock_P.pak'
        $relaunch = @{ RepeatUntilEnd = $true; DataDirs = "${CoreName}Data" }
    }
    if ($Scenario -in 'update', 'layout', 'icons') {
        # Story 6 (v2): HudClock and WhistleMute are the deploy's fixtures (their VM copies saved and put back by the
        # restore); two sessions; core's data folder saved and put back; the fixture catalog served inside the VM.
        # v2 story 9 (layout): Waypoints is installed by core's helper during the run; listing it makes the restore
        # remove it (and put back whatever the copy had).
        $runMods += 'HudClock', 'WhistleMute'
        $runPaks += 'HudClock.pak', 'WhistleMute.pak'
        $runBasePaks += 'HudClock_P.pak', 'WhistleMute_P.pak'
        # V8.3.6 story 4: the update scenario installs UnvAllow (the unverified-allow fixture) through core; listing it makes
        # the restore remove it, so a rerun starts without it (a leftover turned the BROWSE row into CONFIGURE).
        if ($Scenario -eq 'update') { $runMods += 'UnvAllow', "${name}Orphan", 'PanelAhead', 'PanelEven', 'PanelHeld' } # v2 story 19: the Orphan fixture; story 28: the panel's
        if ($Scenario -in 'layout', 'icons') { $runMods += 'Waypoints'; $runPaks += 'Waypoints.pak'; $runBasePaks += 'Waypoints_P.pak' }
        $ueRel = 'NuclearNightmare\Binaries\Win64\ue4ss'
        $relaunch = @{ RepeatUntilEnd = $true; DataDirs = "${CoreName}Data"; FixtureServer = @{
                Map = "$ueRel\Mods\$driver\fixture\map.json"; Template = "$ueRel\Mods\$driver\fixture\catalog-test.template.json"
                Config = "$ueRel\${CoreName}Data\catalog-test.json" } }
    }
    if ($Scenario -eq 'catalogs') {
        # Catalogs by URL (story 5): FixtureAlpha is installed by core's helper during the run; listing it makes the
        # restore remove it. Two sessions; core's data folder (the added catalogs) saved and put back; the fixture
        # catalogs served inside the VM.
        $runMods += 'FixtureAlpha'
        $ueRel = 'NuclearNightmare\Binaries\Win64\ue4ss'
        $relaunch = @{ RepeatUntilEnd = $true; DataDirs = "${CoreName}Data"; FixtureServer = @{
                Map = "$ueRel\Mods\$driver\fixture\map.json"; Template = "$ueRel\Mods\$driver\fixture\catalog-test.template.json"
                Config = "$ueRel\${CoreName}Data\catalog-test.json" } }
    }
    if ($Scenario -eq 'alert') {
        # v2 story 29: core's data folder saved and put back; the fixture catalog (a newer Nucleus) served inside the VM
        $ueRel = 'NuclearNightmare\Binaries\Win64\ue4ss'
        $relaunch = @{ DataDirs = "${CoreName}Data"; FixtureServer = @{
                Map = "$ueRel\Mods\$driver\fixture\map.json"; Template = "$ueRel\Mods\$driver\fixture\catalog-test.template.json"
                Config = "$ueRel\${CoreName}Data\catalog-test.json" } }
    }
    if ($Scenario -eq 'pause') {
        # v2 story 11: three sessions; core's data folder (the staged switch, paused.txt) saved and put back. HudClock,
        # WhistleMute and Waypoints are the deploy's fixtures; HudClock's pak under both names, so the restore removes a
        # .disabled one a failed run left behind and puts the copy's own back.
        $runMods += $pauseMods
        $runPaks += 'HudClock.pak', 'WhistleMute.pak', 'Waypoints.pak'
        $runBasePaks += 'HudClock_P.pak', 'HudClock_P.pak.disabled', 'WhistleMute_P.pak', 'Waypoints_P.pak'
        $relaunch = @{ RepeatUntilEnd = $true; DataDirs = "${CoreName}Data" }
    }
    if ($Scenario -eq 'apply') {
        # Story 3 (v2): five sessions; core's data folder saved and put back; plans B and C staged on request. The blocks
        # run inside vm-sp.ps1's functions (dot-sourced here), which see this script's functions; its variables are
        # named with $script: because a function's own variables (Send-NNBSpStageFixture's $Name) would hide them.
        if (-not (Test-Path -LiteralPath $planWriter)) { throw "The apply scenario needs core's plan writer: $planWriter (Nucleus 0.24.0 or newer)." }
        $dataRel = "NuclearNightmare\Binaries\Win64\ue4ss\${CoreName}Data"
        $runMods += $applyFixtures
        $relaunch = @{ RepeatUntilEnd = $true; DefenderReport = $true; DataDirs = "${CoreName}Data"
            MarkOfTheWeb = "NuclearNightmare\Binaries\Win64\ue4ss\Mods\$CoreName\bin\${CoreName}Restart.exe"
            StageFixtures = @{
                B = { param($dir) $null = New-ApplyPlan -Writer $script:planWriter -Data (Join-Path $dir $script:dataRel) -Repo $script:here -Name $script:name -Plan B }
                C = { param($dir) $null = New-ApplyPlan -Writer $script:planWriter -Data (Join-Path $dir $script:dataRel) -Repo $script:here -Name $script:name -Plan C }
            } }
    }
    try {
        $bypass = if ($PreflightBypass) { @{ PreflightBypass = $PreflightBypass } } else { @{} }
        # v2 story 18: the screen scenario's report fixtures, planted right after the stage is published
        if ($Scenario -eq 'screen') { $bypass.AfterPublish = { param($copy, $session, $p) Add-ReportPlant $copy $session $p } }
        $run = Invoke-NNBSpRun -Instance $inst -TestMod $driver -Mods $runMods -Paks $runPaks -BasePaks $runBasePaks @bypass -FileState `
            -EndPattern $endRx -TimeoutSec (Get-NNBSpTimeout $hostTimeout $TimeoutSec) -LogOut $kept @relaunch -Prepare {
                param($stage)
                $refusal = Get-RunGuardRefusal -Workspace $root -Instance $stage -Owner 'mod-manager' -Bypass:$AllowOtherDrivers -Vm
                if ($refusal) { throw $refusal }
                & pwsh -NoProfile -NonInteractive -File $coreDeploy -Instance $stage -Staged
                if ($LASTEXITCODE -ne 0) { throw "$CoreName's deploy.ps1 failed in the stage (exit $LASTEXITCODE)" }
                Set-DeployTarget $stage
                Deploy-Scenario
            }
    } catch { if ("$($_.Exception.Message)".StartsWith('refused: ')) { Write-Host $_.Exception.Message; exit 1 }; throw } finally { Remove-ReportPlant }
    $code = 0
    if ($run.Log) {
        Add-FilesLine $kept "[run.ps1] RUN $($run.Result)"
        Add-FilesLine $kept (Get-FilesLine $run.FilesBefore $run.FilesAfter)
        if ($Scenario -in 'restart', 'apply') {
            # Story 8: build.ps1's Windows Defender scans of what was installed (Nucleus's build/logs/defender.txt).
            $coreBuild = Join-Path $root "mods\$CoreName\build"
            $scanLog = Join-Path $coreBuild 'logs\defender.txt'
            $scans = if (Test-Path $scanLog) { @(Get-Content $scanLog | Where-Object { $_ -match '^SCAN ' }) } else { @() }
            if (-not $scans) { Add-FilesLine $kept "[run.ps1] BUILDSCAN missing ($scanLog)" }
            foreach ($l in $scans) {
                if ($l -match '^SCAN (\S+) sha256=([0-9A-F]{64}) result=(.*)$') {
                    $rel, $sha, $res = $Matches[1], $Matches[2], $Matches[3]
                    $pkgRel = if ($rel -eq 'main.dll') { 'dlls/main.dll' } else { $rel }
                    $pkgFile = Join-Path $coreBuild "package\Mods\$CoreName\$($pkgRel -replace '/', '\')"
                    $same = (Test-Path -LiteralPath $pkgFile) -and (Get-FileHash -LiteralPath $pkgFile -Algorithm SHA256).Hash -eq $sha
                    Add-FilesLine $kept "[run.ps1] BUILDSCAN $rel $res package=$(if ($same) { 'same' } else { 'differs' })"
                } else { Add-FilesLine $kept "[run.ps1] BUILDSCAN unreadable: $l" }
            }
        }
        & pwsh -NoProfile -NonInteractive -File (Join-Path $here 'check.ps1') -Log $kept -Scenario $Scenario -Target vm `
            -CoreManifest (Join-Path $root "mods\$CoreName\build\package\Mods\$CoreName\mod.json")
        $code = $LASTEXITCODE
    } else { Write-Host 'No UE4SS.log from the VM.'; $code = 1 }
    if ($script:runFailures) { Write-Host "run.ps1 check(s) failed: $($script:runFailures -join ', ')"; $code = 1 }
    exit $code
}

# ---------------------------------------------------------------- host: input to the game window only
Add-Type -Namespace ModManagerRun -Name Win -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool PostMessage(System.IntPtr h, uint msg, System.IntPtr w, System.IntPtr l);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(System.IntPtr h);
[DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, System.UIntPtr extra);
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(uint flags, int dx, int dy, uint data, System.UIntPtr extra);
[DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(System.IntPtr v);
'@
# Slate's absolute coordinates (the driver's click points) are physical desktop pixels: see the same pixels.
[void][ModManagerRun.Win]::SetProcessDpiAwarenessContext([IntPtr](-4))

function Get-OurGame { Get-Process -Name $exeName -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($inst, [StringComparison]::OrdinalIgnoreCase) } | Select-Object -First 1 }
function Stop-Game {
    $p = Get-OurGame
    if ($p) { [void]$p.CloseMainWindow(); if (-not $p.WaitForExit(15000)) { Stop-Process -Id $p.Id -Force } }
    Get-Process -Name 'CrashReportClient*' -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($inst, [StringComparison]::OrdinalIgnoreCase) } | Stop-Process -Force
    $deadline = (Get-Date).AddSeconds(30)
    while ((Get-OurGame) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 500 }
}
function Get-FrontGameWindow([string] $what) {
    $p = Get-OurGame
    $h = if ($p) { $p.MainWindowHandle } else { [IntPtr]::Zero }
    if ($h -eq [IntPtr]::Zero) { Write-Host "  $what skipped: no game window"; return [IntPtr]::Zero }
    if ([ModManagerRun.Win]::GetForegroundWindow() -ne $h) {
        [ModManagerRun.Win]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero); [ModManagerRun.Win]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero) # an Alt tap lifts the foreground lock
        [void][ModManagerRun.Win]::SetForegroundWindow($h)
        Start-Sleep -Milliseconds 300
    }
    if ([ModManagerRun.Win]::GetForegroundWindow() -ne $h) { Write-Host "  $what skipped: the game window is not in front"; return [IntPtr]::Zero }
    return $h
}
function Invoke-Move([int] $x, [int] $y) {
    $h = Get-FrontGameWindow 'move'
    if ($h -eq [IntPtr]::Zero) { return }
    [void][ModManagerRun.Win]::SetCursorPos($x, $y)
    Start-Sleep -Milliseconds 100
    [ModManagerRun.Win]::mouse_event(0x0001, 1, 0, 0, [UIntPtr]::Zero); [ModManagerRun.Win]::mouse_event(0x0001, -1, 0, 0, [UIntPtr]::Zero)
    Write-Host "  moved the cursor to ($x, $y)"
}
function Invoke-Wheel([int] $x, [int] $y, [int] $notches) {
    $h = Get-FrontGameWindow 'wheel'
    if ($h -eq [IntPtr]::Zero) { return }
    [void][ModManagerRun.Win]::SetCursorPos($x, $y)
    Start-Sleep -Milliseconds 150
    [ModManagerRun.Win]::mouse_event(0x0001, 1, 0, 0, [UIntPtr]::Zero); [ModManagerRun.Win]::mouse_event(0x0001, -1, 0, 0, [UIntPtr]::Zero)
    $step = if ($notches -lt 0) { -120 } else { 120 }
    for ($i = 0; $i -lt [Math]::Abs($notches); $i++) {
        if ([ModManagerRun.Win]::GetForegroundWindow() -ne $h) { Write-Host '  wheel stopped: the game window lost the front'; return }
        [ModManagerRun.Win]::mouse_event(0x0800, 0, 0, [uint32][BitConverter]::ToUInt32([BitConverter]::GetBytes([int]$step), 0), [UIntPtr]::Zero) # MOUSEEVENTF_WHEEL
        Start-Sleep -Milliseconds 80
    }
    Write-Host "  wheel $notches notch(es) at ($x, $y)"
}
function Invoke-Click([int] $x, [int] $y) {
    $h = Get-FrontGameWindow 'click'
    if ($h -eq [IntPtr]::Zero) { return }
    [void][ModManagerRun.Win]::SetCursorPos($x, $y)
    Start-Sleep -Milliseconds 150
    [ModManagerRun.Win]::mouse_event(0x0001, 1, 0, 0, [UIntPtr]::Zero); [ModManagerRun.Win]::mouse_event(0x0001, -1, 0, 0, [UIntPtr]::Zero) # hover
    Start-Sleep -Milliseconds 150
    if ([ModManagerRun.Win]::GetForegroundWindow() -ne $h) { Write-Host '  click skipped: the game window lost the front'; return }
    [ModManagerRun.Win]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 80
    [ModManagerRun.Win]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)
    Write-Host "  clicked at ($x, $y)"
}
function Invoke-Request([string] $cmd) {
    if ($cmd -cmatch '^click (\d{1,5}) (\d{1,5})$') {
        $x = [int]$Matches[1]; $y = [int]$Matches[2]
        if ($x -le 16383 -and $y -le 16383) { Invoke-Click $x $y } else { Write-Host "  click skipped: ($x, $y) out of range" }
        return
    }
    if ($cmd -cmatch '^move (\d{1,5}) (\d{1,5})$') {
        $x = [int]$Matches[1]; $y = [int]$Matches[2]
        if ($x -le 16383 -and $y -le 16383) { Invoke-Move $x $y } else { Write-Host "  move skipped: ($x, $y) out of range" }
        return
    }
    if ($cmd -cmatch '^wheel (\d{1,5}) (\d{1,5}) (-?\d{1,2})$') {
        $x = [int]$Matches[1]; $y = [int]$Matches[2]; $n = [int]$Matches[3]
        if ($x -le 16383 -and $y -le 16383 -and $n -ne 0 -and [Math]::Abs($n) -le 20) { Invoke-Wheel $x $y $n } else { Write-Host "  wheel skipped: ($x, $y) or $n notches out of range" }
        return
    }
    if ($cmd -cmatch '^shot [A-Za-z0-9._-]{1,40}$') { Write-Host "  $cmd skipped (screenshots only in the VM)"; return }
    $vk, $scan, $label, $ext = $null, $null, $null, 0
    if ($cmd -ceq 'key ENTER') { $vk, $scan, $label = 0x0D, 0x1C, 'ENTER' }
    elseif ($cmd -ceq 'key UP') { $vk, $scan, $label, $ext = 0x26, 0x48, 'UP', 1 }
    elseif ($cmd -ceq 'key DOWN') { $vk, $scan, $label, $ext = 0x28, 0x50, 'DOWN', 1 }
    if ($null -eq $vk) { Write-Host "  unknown request: $cmd"; return }
    $p = Get-OurGame
    $h = if ($p) { $p.MainWindowHandle } else { [IntPtr]::Zero }
    if ($h -eq [IntPtr]::Zero) { Write-Host '  key skipped: no game window'; return }
    $e = [int64]$ext -shl 24
    $down = [ModManagerRun.Win]::PostMessage($h, 0x0100, [IntPtr]$vk, [IntPtr](1 -bor ($scan -shl 16) -bor $e))
    Start-Sleep -Milliseconds 80
    $up = [ModManagerRun.Win]::PostMessage($h, 0x0101, [IntPtr]$vk, [IntPtr]([int64]0xC0000001 -bor ([int64]$scan -shl 16) -bor $e))
    Write-Host ("  posted {0} to the game window (down={1} up={2})" -f $label, $down, $up)
}

$refusal = Get-RunGuardRefusal -Workspace $root -Instance $inst -Owner 'mod-manager' -Bypass:$AllowOtherDrivers
if ($refusal) { Write-Host $refusal; exit 1 }
if (Get-Process -Name 'NuclearNightmare*' -ErrorAction SilentlyContinue) { throw 'Nuclear Nightmare is already running (a dev copy or the real game); not launching.' }
Restore-Core # a run that was killed may have left core broken
if (-not (Test-Path (Join-Path $modsDir "$CoreName\mod.json"))) { throw "$CoreName is not installed in $modsDir; install it with its own deploy.ps1 first." }

$sw = [Diagnostics.Stopwatch]::StartNew()
$result = 'not started'
$before = $null; $after = $null
try {
    Deploy-Scenario
    $before = Get-FileState $inst
    Remove-Item $log -ErrorAction SilentlyContinue
    & (Join-Path $root 'tools\launch.ps1') -Instance $inst
    $req = Join-Path $scripts 'request.txt'
    $done = Join-Path $scripts 'done.txt'
    $lastSeq = 0
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    $result = 'timeout (hang?)'
    Start-Sleep -Seconds 5
    while ((Get-Date) -lt $deadline) {
        if (-not (Get-OurGame)) { $result = 'game exited (crash?)'; break }
        if (Test-Path $req) {
            $text = Get-Content $req -Raw -ErrorAction SilentlyContinue
            if ($text -match '^(\d+) (.+)$' -and [int]$Matches[1] -gt $lastSeq) {
                $lastSeq = [int]$Matches[1]
                Write-Host ("[{0,5:N1}s] request {1}: {2}" -f $sw.Elapsed.TotalSeconds, $lastSeq, $Matches[2])
                Invoke-Request $Matches[2].Trim()
                Set-Content $done $lastSeq -NoNewline
            }
        }
        if ((Test-Path $log) -and (Select-String -Path $log -Pattern $endRx -Quiet)) { $result = 'finished'; break }
        Start-Sleep -Milliseconds 250
    }
} finally {
    Write-Host ("Run {0} after {1:N0} s." -f $result, $sw.Elapsed.TotalSeconds)
    Start-Sleep -Seconds 2
    Stop-Game
    if ($before) { $after = Get-FileState $inst }
    Restore-Core
}

$kept = Join-Path $outDir "$Scenario.log"
if (Test-Path $log) { Copy-Item $log $kept -Force } else { Write-Host "No UE4SS.log at $log" }
Add-FilesLine $kept "[run.ps1] RUN $result"
Add-FilesLine $kept (Get-FilesLine $before $after)
& pwsh -NoProfile -NonInteractive -File (Join-Path $here 'check.ps1') -Log $kept -Scenario $Scenario -CoreManifest (Join-Path $modsDir "$CoreName\mod.json")
$code = $LASTEXITCODE
if ($script:runFailures) { Write-Host "run.ps1 check(s) failed: $($script:runFailures -join ', ')"; $code = 1 }
exit $code
