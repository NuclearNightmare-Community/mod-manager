<#
.SYNOPSIS
  Installs the Mod Manager into a dev copy of Nuclear Nightmare, or removes it.
.DESCRIPTION
  Refuses (exit 1, one line) unless Nucleus (core) is installed in the copy, enabled in mods.txt, and its installed
  mod.json version satisfies the Mod Manager's dependsOn (a minimum, not below the installed core's compat.floor;
  deploy-lib.ps1). Core's dependsOn entry is the one whose id names Nucleus (nuclearnightmare-community.nucleus,
  compared through the id normalizer). -Force installs anyway, for the failure scenarios (the
  mod's own runtime check then has to catch it).
  Installs ue4ss/Mods/ModManager/{mod.json, Scripts/*.lua} and writes "ModManager : 1" into mods.txt right below
  Nucleus's line and above "Keybinds : 1", moving it there if it was elsewhere. Never bundles any of core's files.
  -Test also installs the test driver (test/ModManagerDriver as Mods/ModManagerDriver, between Nucleus and the Mod
  Manager) with the scenario in its Scripts/scenario.txt, and the fixtures the screen scenario reads:
    Mods/ModManagerFixture   mod.json only, "ModManagerFixture : 0" in mods.txt
    Mods/ModManagerBare      an empty Scripts/, no mods.txt line
    Mods/ModManagerLong      mod.json with a 64-character displayName, no mods.txt line
    Mods/ModManagerBase      mod.json only (story 6: a mod others need), "ModManagerBase : 1"
    Mods/ModManagerDep       mod.json only, needing ModManagerBase, "ModManagerDep : 1"
    Content/Paks/ModManagerPak_P.pak and ModManagerPakOff_P.pak.disabled (build/fixtures/ModManagerPak_P.pak,
                             built by build.ps1 -Fixtures, which this runs when the file is missing)
    Mods/ModManagerRestart   story 8, only with -Scenario restart: mod.json and a Scripts/main.lua that logs
                             "[ModManagerRestart] loaded", "ModManagerRestart : 1"
  Mod Manager v2 story 3, only with -Scenario apply: no fixture mod of its own. test/ModManagerApplyA is staged as a
  change (plan A, written by Nucleus's native/test/New-StagedPlan.ps1 from the workspace that holds the instance) into
  ue4ss/NucleusData/staged/, for core's relaunch helper to install; a copy of its files goes to the driver's
  Scripts/apply-expect/ModManagerApplyA/ (what session 4 compares A's installed files with). It refuses when a change
  that is not the scenario's is already staged there. ModManagerApplyB and C are staged by the run ("stage B|C").
  Mod Manager v2 story 5, only with -Scenario install (VM only: -Staged): no fixture of its own; the copy must have no
  HudClock (the live catalog's HUD Clock, which the scenario installs through core): Mods/HudClock, its paks and its
  mods.txt line are taken out of the stage, so the VM run moves the VM copy's HudClock aside and its restore puts it back.
  Mod Manager v2 story 6, only with -Scenario update (VM only: -Staged): core's test flavour of main.dll (the
  workspace's mods/<Core>/native/build-test/main.dll, build.ps1 -TestCatalog; refused when missing or without its
  marker) replaces the stage's Mods/<Core>/dlls/main.dll; the fixture catalog (test/update-fixture.ps1: release zips of
  HUD Clock 0.3.0 and 0.3.1, WhistleMute and core one patch above its build/package, an index and revoked list signed
  with keys made for this deploy, the fixture server's map and the catalog-test template) goes into the driver's
  fixture/ folder; HUD Clock 0.3.0 (with its old-only file) and WhistleMute are installed in the installer's layout
  (no installed.txt) with "HudClock : 1" and "WhistleMute : 1" (v2 story 13: "WhistleMute : 0" for the update scenario,
  whose catalog offers WhistleMute one patch newer: New-UpdateFixture -WhistleUpdate). The VM run (run.ps1 -Scenario update) serves the
  catalog in the VM and writes NucleusData/catalog-test.json; its restore puts the VM copy back. The fixture catalog also
  offers Waypoints (mods/waypoints, not installed).
  Mod Manager v2 story 9, -Scenario layout (VM only: -Staged): the same as update (the layout scenario installs
  Waypoints, updates HUD Clock and core, and uninstalls WhistleMute through the one window).
  Mod Manager v2 story 12, -Scenario icons (VM only: -Staged): the same as layout, with the fixture catalog's icons
  (New-UpdateFixture -Icons: PNGs drawn at deploy time, never committed; an IconMismatch package whose icon the server
  answers with other bytes; HUD Clock's icon answered after a delay, so an INSTALL meets a running icon job).
  Mod Manager v2 story 11: every -Test deploy writes Mods/ModManager/pause-keep.txt naming the driver (the Mod Manager
  leaves the names it lists out of DISABLE MODS and logs PAUSE keep=; the package never has the file, and a deploy
  without -Test, which rewrites Mods/ModManager/, leaves it out). -Scenario pause (VM only: -Staged): HUD Clock (with the
  fixture pak as Content/Paks/HudClock_P.pak), WhistleMute and Waypoints from the workspace's mod repos at their own
  versions, all on; ModManagerBase and ModManagerDep off and no ModManagerPak_P.pak (only the .disabled one), so a pause
  turns off exactly those three.
  A deploy without -Test removes the driver and the fixtures. -Remove deletes all of it and their mods.txt lines;
  nothing else changes (mods.txt keeps its bytes when it had none of these lines). Both also delete the apply
  fixtures' folders (core's helper installs them) and a staged change of only those fixtures (NucleusData/staged/).
  -Staged: $Instance is the host-side staging folder of a VM run (run.ps1 -Target vm, tools/vm/vm-sp.ps1), not a game
  copy; only the running-game check is skipped.
  Pass the main checkout's instance path when running from a worktree.
.EXAMPLE
  ./deploy.ps1 -Instance C:\...\nuclear-nightmare\game-instances\v8.3-build26967657
  ./deploy.ps1 -Instance C:\...\nuclear-nightmare\game-instances\v8.3-build26967657 -Test -Scenario screen
  ./deploy.ps1 -Instance C:\...\nuclear-nightmare\game-instances\v8.3-build26967657 -Remove
#>
param(
    [Parameter(Mandatory)] [string] $Instance,
    [switch] $Test,
    [ValidateSet('screen', 'no-core', 'old-core', 'restart', 'apply', 'browse', 'keys', 'hints', 'install', 'update', 'layout', 'icons', 'pause', 'alert', 'catalogs')]
    [string] $Scenario = 'screen',
    [switch] $Force,
    [switch] $Remove,
    [switch] $Staged,
    [string] $GameCopy # the real game copy's folder name (run.ps1 passes it: -Staged sees only the stage path); the update fixture catalog is made for that game
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'deploy-lib.ps1')
Update-NeedLua $PSScriptRoot # Scripts/need.lua from mod.json dependsOn (only where the workspace's tool is found)

$CoreName = 'Nucleus' # core's folder and mods.txt name: the one place this script spells it
$here     = $PSScriptRoot
$manifest = Get-Content (Join-Path $here 'mod.json') -Raw | ConvertFrom-Json
$name     = $manifest.name
$driver   = "${name}Driver"
$fixtures = @("${name}Fixture", "${name}Bare", "${name}Long", "${name}Base", "${name}Dep", "${name}Restart") # Restart: story 8, restart scenario only
$fixturePaks = @("${name}Pak_P.pak", "${name}PakOff_P.pak.disabled")
$applyFixtures = @(Get-ApplyFixtures $name) # Mod Manager v2 story 3: installed only by core's helper, from staged changes
$inst     = (Resolve-Path $Instance).Path
$win64    = Join-Path $inst 'NuclearNightmare\Binaries\Win64'
$ue4ss    = Join-Path $win64 'ue4ss'
$modsDir  = Join-Path $ue4ss 'Mods'
$modsTxt  = Join-Path $modsDir 'mods.txt'
$paksDir  = Join-Path $inst 'NuclearNightmare\Content\Paks'
$coreData = Join-Path $ue4ss "${CoreName}Data"   # core's data folder (staged changes: staged\)
$installTarget = 'HudClock' # Mod Manager v2 story 5: the install scenario's mod (the live catalog's HUD Clock)
$updateMods = @('HudClock', 'WhistleMute') # Mod Manager v2 story 6: the update scenario's installed fixtures
$panelMods = @('PanelAhead', 'PanelEven', 'PanelHeld') # Mod Manager v2 story 28: the update scenario's details panel cases
$orphanMod = "${name}Orphan" # Mod Manager v2 story 19: the update scenario's mod that no catalog lists, recorded in installed.txt
$layoutTarget = 'Waypoints' # Mod Manager v2 story 9: the layout scenario installs it from the fixture catalog
$pauseMods = @('HudClock', 'WhistleMute', 'Waypoints') # Mod Manager v2 story 11: the pause scenario's mods (all on)
$testMarker = 'NN-CORE-CATALOG-TEST-BUILD-NEVER-PACKAGE' # core's test main.dll (build.ps1 -TestCatalog) carries it

function Stop-Deploy([string] $why) { Write-Host "$name not deployed: $why"; exit 1 }

if (-not (Test-Path (Join-Path $win64 'NuclearNightmare-Win64-Shipping.exe'))) { Stop-Deploy "not a game instance: $inst" }
if (-not (Test-Path (Join-Path $ue4ss 'UE4SS.dll'))) { Stop-Deploy "UE4SS is not installed in $win64" }
if (-not (Test-Path $modsTxt)) { Stop-Deploy "no mods.txt in $modsDir" }
if (-not $Staged -and (Get-Process -Name 'NuclearNightmare*' -ErrorAction SilentlyContinue)) { Stop-Deploy 'Nuclear Nightmare is running; close it first.' }

$file  = Read-ModsTxt $modsTxt
$mine  = @($name, $driver) + $fixtures + $applyFixtures
# Story 5 (v2): the install scenario installs HudClock itself, so the copy starts without it (VM stage only).
if ($Test -and $Scenario -eq 'install') {
    if (-not $Staged) { Stop-Deploy 'the install scenario runs only in the VM (run.ps1 -Scenario install), which deploys into its stage with -Staged.' }
    $mine += $installTarget
}
# Story 6 (v2): the update scenario installs its own HudClock and WhistleMute (VM stage only); v2 story 9's layout
# scenario uses the same fixture.
if ($Test -and $Scenario -eq 'alert' -and -not $Staged) { Stop-Deploy "the alert scenario runs only in the VM (run.ps1 -Scenario alert), which deploys into its stage with -Staged: the driver rewrites core's mod.json." }
# Mod Manager v2 story 29: the alert scenario takes the fixture catalog too (it offers a newer Nucleus), no fixture mods.
$usesUpdateFixture = $Test -and $Scenario -in 'update', 'layout', 'icons', 'alert'
if ($usesUpdateFixture) {
    if (-not $Staged) { Stop-Deploy "the $Scenario scenario runs only in the VM (run.ps1 -Scenario $Scenario), which deploys into its stage with -Staged." }
    if ($Scenario -ne 'alert') { $mine += $updateMods }
    if ($Scenario -eq 'update') { $mine += @($orphanMod) + $panelMods }
    if ($Scenario -in 'layout', 'icons') { $mine += $layoutTarget }
}
# Catalogs by URL (story 5): the catalogs scenario installs FixtureAlpha from a fixture catalog (VM stage only).
$catalogsMods = @('FixtureAlpha', 'SharedGauge')
if ($Test -and $Scenario -eq 'catalogs') {
    if (-not $Staged) { Stop-Deploy 'the catalogs scenario runs only in the VM (run.ps1 -Scenario catalogs), which deploys into its stage with -Staged.' }
    $mine += $catalogsMods
}
# v2 story 11: the pause scenario installs its own HudClock (with a pak), WhistleMute and Waypoints (VM stage only).
if ($Test -and $Scenario -eq 'pause') {
    if (-not $Staged) { Stop-Deploy 'the pause scenario runs only in the VM (run.ps1 -Scenario pause), which deploys into its stage with -Staged.' }
    $mine += $pauseMods
}
$clean = Edit-ModsTxt -Lines $file.Lines -Remove $mine

# Story 3 (v2): a staged change of the apply scenario's fixtures only; any other staged change is left alone.
function Remove-ApplyStaged {
    $staged = Join-Path $coreData 'staged'
    if (Test-ApplyPlanOurs -Plan (Join-Path $staged 'plan.txt') -Name $name) { Remove-Item $staged -Recurse -Force }
}
function Remove-Test {
    foreach ($d in @($driver) + $fixtures + $applyFixtures) { Remove-Item (Join-Path $modsDir $d) -Recurse -Force -ErrorAction SilentlyContinue }
    foreach ($p in $fixturePaks) { Remove-Item (Join-Path $paksDir $p) -Force -ErrorAction SilentlyContinue }
    Remove-ApplyStaged
}

if ($Remove) {
    Remove-Item (Join-Path $modsDir $name) -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Test
    if ($clean.Count -ne $file.Lines.Count) { Write-ModsTxt $modsTxt $file $clean }
    Write-Host "$name removed (and its driver and fixtures, if they were installed)."
    return
}

# Core: installed, enabled, and a version the Mod Manager's dependsOn accepts.
$dep = @($manifest.dependsOn | Where-Object { Test-CoreId $_.id })[0]
if (-not $dep) { throw "mod.json has no dependsOn entry for $CoreId" }
$coreJson = Join-Path $modsDir "$CoreName\mod.json"
$problem = $null
if (-not (Test-Path $coreJson)) {
    $problem = "$CoreName is not installed in $modsDir (no $CoreName\mod.json); install it first with its own deploy.ps1."
} else {
    $core = $null
    try { $core = Get-Content $coreJson -Raw | ConvertFrom-Json } catch { }
    $state = Get-ModsTxtState -Lines $clean -Name $CoreName
    $floor = $null
    try { $floor = $core.compat.floor } catch { }
    $fit = if ($core) { Test-VersionNeed -Version $core.version -Need $dep.version -Floor $floor }
    if (-not $core -or -not (Test-CoreId $core.id)) {
        $problem = "$coreJson is not $CoreName's manifest (id '$($core.id)', expected '$CoreId')."
    } elseif ($fit -in 'core-too-old', 'bad-have') {
        $problem = "$CoreName $($core.version) is installed, but $name needs $($dep.version); update $CoreName."
    } elseif ($fit -eq 'mod-too-old') {
        $problem = "$name was made for $CoreName $($dep.version), which this $CoreName $($core.version) no longer supports (oldest: $floor); update $name."
    } elseif ($state -ne 'enabled') {
        $problem = "$CoreName is installed but $state in mods.txt; enable it ('$CoreName : 1', its first line)."
    }
}
if ($problem) {
    if (-not $Force) { Stop-Deploy $problem }
    Write-Warning "forced: $problem"
}

# Story 3 (v2): the apply scenario stages plan A with core's plan writer, from the workspace holding the instance (the
# stage of a VM run is <workspace>\game-instances\_vmstage). Checked before anything is written.
$planWriter = Join-Path (Split-Path (Split-Path $inst)) "mods\$CoreName\native\test\New-StagedPlan.ps1"
if ($Test -and $Scenario -eq 'apply') {
    if (-not (Test-Path -LiteralPath $planWriter)) { Stop-Deploy "the apply scenario needs core's plan writer, missing at $planWriter (Nucleus 0.24.0 or newer, its native/test/New-StagedPlan.ps1)." }
    $plan = Join-Path $coreData 'staged\plan.txt'
    if ((Test-Path -LiteralPath $plan) -and -not (Test-ApplyPlanOurs -Plan $plan -Name $name)) { Stop-Deploy "a change is already staged in $(Split-Path $plan) that is not the apply scenario's; leave it to core, or remove it by hand." }
}

# Story 6 (v2): the update scenario's test main.dll and fixture catalog, from the workspace holding the instance (the
# stage is <workspace>\game-instances\_vmstage). Checked and built before anything is written.
$updateFixture = $null
if ($usesUpdateFixture) {
    $ws = Split-Path (Split-Path $inst)
    $testDll = Join-Path $ws "mods\$CoreName\native\build-test\main.dll"
    if (-not (Test-Path -LiteralPath $testDll)) { Stop-Deploy "the $Scenario scenario needs core's test main.dll at $testDll ($CoreName's build.ps1 -TestCatalog)." }
    if (-not [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($testDll)).Contains($testMarker)) { Stop-Deploy "$testDll is not core's test flavour (no $testMarker)." }
    if ($Scenario -eq 'alert') {
        # Mod Manager v2 story 29: the driver switches resolutions with the workspace's test-only helper
        $nnRes = Join-Path $ws 'tools\driver-lua\nn_res.lua'
        if (-not (Test-Path -LiteralPath $nnRes)) { Stop-Deploy "the alert scenario needs the workspace's tools\driver-lua\nn_res.lua (not found at $nnRes)." }
    }
    . (Join-Path $here 'test\update-fixture.ps1')
    $fixtureTmp = Join-Path ([IO.Path]::GetTempPath()) ("mm-update-fixture-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $updateFixture = New-UpdateFixture -Workspace $ws -Out $fixtureTmp -CoreName $CoreName -Icons:($Scenario -eq 'icons') -WhistleUpdate:($Scenario -eq 'update') -UnverifiedAllow:($Scenario -eq 'update') -PanelCases:($Scenario -eq 'update') -GameCopy $GameCopy -CoreStep $(if ($Scenario -eq 'alert') { 10 } else { 1 })
}
# v2 story 11: the pause scenario's three mods, each at its own version, from the workspace's mod repos (the update
# fixture's packaging: mod.json and Scripts/; no catalog). Built before anything is written.
$pauseFiles = $null
if ($Test -and $Scenario -eq 'pause') {
    $ws = Split-Path (Split-Path $inst)
    . (Join-Path $here 'test\update-fixture.ps1')
    $pauseFiles = [ordered]@{}
    foreach ($repo in 'hud-clock', 'whistle-mute', 'waypoints') {
        $dir = Join-Path $ws "mods\$repo"
        if (-not (Test-Path -LiteralPath (Join-Path $dir 'mod.json'))) { Stop-Deploy "the pause scenario needs $dir (its mod.json)." }
        $m = Get-UpdateFixtureLuaMod $dir ([string](Get-Content (Join-Path $dir 'mod.json') -Raw | ConvertFrom-Json).version)
        foreach ($k in $m.Files.Keys) { $pauseFiles[$k] = $m.Files[$k] }
    }
}

# Catalogs by URL (story 5): core's test main.dll and the catalogs scenario's fixture catalogs. Built before anything is written.
$catalogsTmp = $null
if ($Test -and $Scenario -eq 'catalogs') {
    $ws = Split-Path (Split-Path $inst)
    $testDll = Join-Path $ws "mods\$CoreName\native\build-test\main.dll"
    if (-not (Test-Path -LiteralPath $testDll)) { Stop-Deploy "the catalogs scenario needs core's test main.dll at $testDll ($CoreName's build.ps1 -TestCatalog)." }
    if (-not [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($testDll)).Contains($testMarker)) { Stop-Deploy "$testDll is not core's test flavour (no $testMarker)." }
    . (Join-Path $here 'test\catalogs-fixture.ps1')
    $catalogsTmp = Join-Path ([IO.Path]::GetTempPath()) ("mm-catalogs-fixture-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-CatalogsFixture -Workspace $ws -Out $catalogsTmp -GameCopy $GameCopy
}

# The fixture pak (screen scenario): built once by build.ps1 -Fixtures.
$fixturePak = Join-Path $here "build\fixtures\${name}Pak_P.pak"
if ($Test -and -not (Test-Path $fixturePak)) {
    & pwsh -NoProfile -NonInteractive -File (Join-Path $here 'build.ps1') -Fixtures | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $fixturePak)) { throw "build.ps1 -Fixtures did not make $fixturePak" }
}

# The Mod Manager's files.
Remove-Item (Join-Path $modsDir $name) -Recurse -Force -ErrorAction SilentlyContinue
Remove-Test
$dest = Join-Path $modsDir "$name\Scripts"
New-Item -ItemType Directory -Force $dest | Out-Null
Copy-Item (Join-Path $here 'mod.json') (Join-Path $modsDir $name) -Force
foreach ($f in $ModScripts) { Copy-Item (Join-Path $here "Scripts\$f") $dest -Force }
$imgDest = Join-Path $modsDir "$name\img"
New-Item -ItemType Directory -Force $imgDest | Out-Null
foreach ($f in $ModImages) { Copy-Item (Join-Path $here "img\$f") $imgDest -Force }
$iconsDest = Join-Path $modsDir "$name\$ModIconsDir"
New-Item -ItemType Directory -Force $iconsDest | Out-Null
Copy-Item (Join-Path $here "$ModIconsDir\$ModIconsFile") $iconsDest -Force

# mods.txt: below core, above Keybinds. The driver goes between core and the Mod Manager (its old-core mode must run
# before the Mod Manager's main.lua); the fixture's line is off.
$add = @($name)
$off = @()
if ($Test) {
    Copy-Item (Join-Path $here "test\$driver") (Join-Path $modsDir $driver) -Recurse -Force
    if ($Scenario -eq 'alert') { Copy-Item -LiteralPath $nnRes (Join-Path $modsDir "$driver\Scripts\nn_res.lua") -Force }
    foreach ($f in 'scenario.txt', 'request.txt', 'done.txt', 'restart-facts.txt', 'apply-session.txt', 'install-session.txt', 'install-version.txt', 'update-session.txt', 'layout-session.txt', 'icons-session.txt', 'pause-session.txt', 'catalogs-session.txt') { Remove-Item (Join-Path $modsDir "$driver\Scripts\$f") -ErrorAction SilentlyContinue }
    Get-ChildItem (Join-Path $modsDir "$driver\Scripts") -Filter 'pause-s1-*.txt' -File -ErrorAction SilentlyContinue | Remove-Item -Force
    [IO.File]::WriteAllText((Join-Path $modsDir "$driver\Scripts\scenario.txt"), $Scenario)
    # v2 story 11 (test only, never packaged): the names the Mod Manager leaves out of DISABLE MODS (its log: PAUSE keep=).
    # A deploy without -Test rewrites Mods/<name>/ above, so the file goes with it.
    [IO.File]::WriteAllText((Join-Path $modsDir "$name\pause-keep.txt"), "$driver`r`n")
    New-Item -ItemType Directory -Force (Join-Path $modsDir "${name}Fixture"), (Join-Path $modsDir "${name}Bare\Scripts"), (Join-Path $modsDir "${name}Long") | Out-Null
    Copy-Item (Join-Path $here "test\${name}Fixture\mod.json") (Join-Path $modsDir "${name}Fixture") -Force
    Copy-Item (Join-Path $here "test\${name}Long\mod.json") (Join-Path $modsDir "${name}Long") -Force
    foreach ($f in "${name}Base", "${name}Dep") {
        New-Item -ItemType Directory -Force (Join-Path $modsDir $f) | Out-Null
        Copy-Item (Join-Path $here "test\$f\mod.json") (Join-Path $modsDir $f) -Force
    }
    New-Item -ItemType Directory -Force $paksDir | Out-Null
    Copy-Item $fixturePak (Join-Path $paksDir $fixturePaks[0]) -Force
    Copy-Item $fixturePak (Join-Path $paksDir $fixturePaks[1]) -Force
    $add = @($driver, $name, "${name}Base", "${name}Dep")
    $off = @("${name}Fixture")
    # v2 story 19: the orphan fixture is only in the update scenario's stage (a stale one is removed in every other deploy)
    foreach ($m in @($orphanMod) + $panelMods) { Remove-Item (Join-Path $modsDir $m) -Recurse -Force -ErrorAction SilentlyContinue }
    if ($Scenario -eq 'restart') {
        # Story 8: the mod the scenario turns off before RESTART NOW (the relaunched game must not load it).
        Copy-Item (Join-Path $here "test\${name}Restart") (Join-Path $modsDir "${name}Restart") -Recurse -Force
        $add += "${name}Restart"
    }
    if ($Scenario -eq 'install') {
        # Story 5 (v2): no HudClock in the stage (its folder and paks; its mods.txt line went with $mine above).
        Remove-Item (Join-Path $modsDir $installTarget) -Recurse -Force -ErrorAction SilentlyContinue
        foreach ($p in (Join-Path $paksDir "LogicMods\$installTarget.pak"), (Join-Path $paksDir "${installTarget}_P.pak")) { Remove-Item $p -Force -ErrorAction SilentlyContinue }
        Write-Host "No $installTarget in the stage: the install scenario installs it through core."
    }
    if ($Scenario -eq 'alert') {
        # v2 story 29: core's test main.dll and the fixture catalog (it offers a newer Nucleus); no fixture mods installed
        Copy-Item -LiteralPath $testDll (Join-Path $modsDir "$CoreName\dlls\main.dll") -Force
        $fx = Join-Path $modsDir "$driver\fixture"
        Remove-Item $fx -Recurse -Force -ErrorAction SilentlyContinue
        Move-Item -LiteralPath $fixtureTmp -Destination $fx
        Write-Host "alert scenario: core's test main.dll and the fixture catalog (core $($updateFixture.Core) offered) in Mods/$driver/fixture."
    }
    if ($Scenario -eq 'catalogs') {
        Copy-Item -LiteralPath $testDll (Join-Path $modsDir "$CoreName\dlls\main.dll") -Force
        $fx = Join-Path $modsDir "$driver\fixture"
        Remove-Item $fx -Recurse -Force -ErrorAction SilentlyContinue
        Move-Item -LiteralPath $catalogsTmp -Destination $fx
        foreach ($m in $catalogsMods) { Remove-Item (Join-Path $modsDir $m) -Recurse -Force -ErrorAction SilentlyContinue }
        Write-Host "catalogs scenario: core's test main.dll and the fixture catalogs in Mods/$driver/fixture."
    }
    if ($Scenario -in 'update', 'layout', 'icons') {
        # Story 6 (v2): core's test main.dll, the fixture catalog in the driver's folder, HudClock 0.3.0 and WhistleMute as
        # the installer lays them out (no installed.txt).
        Copy-Item -LiteralPath $testDll (Join-Path $modsDir "$CoreName\dlls\main.dll") -Force
        $fx = Join-Path $modsDir "$driver\fixture"
        Remove-Item $fx -Recurse -Force -ErrorAction SilentlyContinue
        Move-Item -LiteralPath $fixtureTmp -Destination $fx
        foreach ($m in $updateMods) { Remove-Item (Join-Path $modsDir $m) -Recurse -Force -ErrorAction SilentlyContinue }
        foreach ($rel in $updateFixture.Files.Keys) {
            if ($rel -notmatch '^Mods/([A-Za-z0-9_-]+)/') { throw "unexpected fixture path $rel" }
            $to = Join-Path $ue4ss ($rel -replace '/', '\')
            New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
            [IO.File]::WriteAllBytes($to, [byte[]]$updateFixture.Files[$rel])
        }
        $add += $updateMods
        if ($Scenario -eq 'update') {
            $add += $panelMods # v2 story 28: written with the fixture's files above
            # v2 story 19: ModManagerOrphan, as core's installer lays a mod out and records it (installed.txt: owner, SHA-256, target);
            # no catalog lists it, and not in mods.txt, so nothing loads it. ModManagerBase is the hand-installed one (no record).
            $od = Join-Path $modsDir $orphanMod
            New-Item -ItemType Directory -Force $od | Out-Null
            Copy-Item (Join-Path $here "test\$orphanMod\mod.json") $od -Force
            $h = (Get-FileHash -LiteralPath (Join-Path $od 'mod.json') -Algorithm SHA256).Hash.ToLowerInvariant()
            New-Item -ItemType Directory -Force $coreData | Out-Null
            [IO.File]::WriteAllText((Join-Path $coreData 'installed.txt'), "nucleus-installed`t1`n$orphanMod`t$h`tNuclearNightmare\Binaries\Win64\ue4ss\Mods\$orphanMod\mod.json`n", [Text.UTF8Encoding]::new($false))
        }
        # v2 story 13: the update scenario's WhistleMute is off (its update offered: UPDATE ALL leaves it out)
        if ($Scenario -eq 'update') { $add = @($add | Where-Object { $_ -ne 'WhistleMute' }); $off += 'WhistleMute' }
        if ($Scenario -in 'layout', 'icons') {
            # v2 story 9: no Waypoints in the stage (its folder and paks; its mods.txt line went with $mine above): the
            # scenario installs it through core, and the VM restore puts the copy's own back.
            Remove-Item (Join-Path $modsDir $layoutTarget) -Recurse -Force -ErrorAction SilentlyContinue
            foreach ($p in (Join-Path $paksDir "LogicMods\$layoutTarget.pak"), (Join-Path $paksDir "${layoutTarget}_P.pak")) { Remove-Item $p -Force -ErrorAction SilentlyContinue }
        }
        Write-Host "$Scenario scenario: core's test main.dll, the fixture catalog (core $($updateFixture.Core) offered) in Mods/$driver/fixture, $($updateMods -join ' and ') installed."
    }
    if ($Scenario -eq 'pause') {
        # v2 story 11: HudClock (and the fixture pak as its HudClock_P.pak), WhistleMute and Waypoints on; the other
        # fixtures off (ModManagerBase and ModManagerDep's lines 0, no ModManagerPak_P.pak: only the .disabled one), so
        # a pause turns off exactly these three. A pak and its .disabled name never both exist.
        foreach ($m in $pauseMods) { Remove-Item (Join-Path $modsDir $m) -Recurse -Force -ErrorAction SilentlyContinue }
        foreach ($rel in $pauseFiles.Keys) {
            if ($rel -notmatch '^Mods/([A-Za-z0-9_-]+)/') { throw "unexpected pause fixture path $rel" }
            $to = Join-Path $ue4ss ($rel -replace '/', '\')
            New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
            [IO.File]::WriteAllBytes($to, [byte[]]$pauseFiles[$rel])
        }
        foreach ($m in $pauseMods) {
            foreach ($p in (Join-Path $paksDir "LogicMods\$m.pak"), (Join-Path $paksDir "LogicMods\$m.pak.disabled"), (Join-Path $paksDir "${m}_P.pak"), (Join-Path $paksDir "${m}_P.pak.disabled")) { Remove-Item $p -Force -ErrorAction SilentlyContinue }
        }
        Copy-Item $fixturePak (Join-Path $paksDir 'HudClock_P.pak') -Force
        Remove-Item (Join-Path $paksDir $fixturePaks[0]) -Force
        $add = @($driver, $name) + $pauseMods
        $off += "${name}Base", "${name}Dep"
        Write-Host "pause scenario: $($pauseMods -join ', ') installed and on (HudClock with Content/Paks/HudClock_P.pak); $name's pause-keep.txt names $driver."
    }
    if ($Scenario -eq 'apply') {
        # Story 3 (v2): plan A staged for core's helper (the Mod Manager starts it at launch), and the driver's copy of A's
        # files to compare the installed ones with after plan C's rollback.
        $expect = Join-Path $modsDir "$driver\Scripts\apply-expect"
        New-Item -ItemType Directory -Force $expect | Out-Null
        Copy-Item (Join-Path $here "test\$($applyFixtures[0])") (Join-Path $expect $applyFixtures[0]) -Recurse -Force
        $txn = New-ApplyPlan -Writer $planWriter -Data $coreData -Repo $here -Name $name -Plan A
        Write-Host "Staged plan A (txn $txn) in $(Join-Path $coreData 'staged')"
    }
}
$lines = Edit-ModsTxt -Lines $clean -Add $add -Disabled $off -After $CoreName
Write-ModsTxt $modsTxt $file $lines

Write-Host "$name $($manifest.version) deployed$(if ($Test) { " with $driver (scenario $Scenario) and the fixtures" }):"
Get-ChildItem (Join-Path $modsDir $name) -Recurse -File | ForEach-Object { Write-Host "  Mods/$name/$($_.FullName.Substring((Join-Path $modsDir $name).Length + 1)) ($($_.Length) bytes)" }
if ($Test) { foreach ($p in $fixturePaks) { if (Test-Path (Join-Path $paksDir $p)) { Write-Host "  Content/Paks/$p" } } }
Write-Host "mods.txt: $(($lines | Where-Object { $_ -match '^\s*[\w-]+\s*:\s*\d' }) -join ', ')"
