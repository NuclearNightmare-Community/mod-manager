<#
.SYNOPSIS
  Unit tests for deploy-lib.ps1 (version needs, core ids, mods.txt editing) and deploy.ps1 end to end against a fake
  game instance in a temp folder (never a real copy: no game, no UE4SS, only the files deploy.ps1 looks at), and
  build.ps1's package.
.EXAMPLE
  pwsh -NoProfile -File test/unit/deploy_test.ps1
#>
$ErrorActionPreference = 'Stop'
$repo = Split-Path (Split-Path $PSScriptRoot)
. (Join-Path $repo 'deploy-lib.ps1')
$script:passed = 0; $script:failed = 0
function Ok([bool] $cond, [string] $name, $detail) {
    if ($cond) { $script:passed++ } else { $script:failed++; Write-Host "FAIL $name$(if ($null -ne $detail) { " -- $detail" })" }
}
function Eq($got, $want, [string] $name) { Ok ($got -eq $want) $name "got '$got', want '$want'" }
function Throws([scriptblock] $b, [string] $text, [string] $name) {
    try { & $b; Ok $false $name 'did not throw' } catch { Ok ($_.Exception.Message -like "*$text*") $name $_.Exception.Message }
}

# ---------------------------------------------------------------- version needs (core story 18's rule, as Clock's)
$cases = @(
    @('0.8.0', '>=0.8.0', $null, 'ok'), @('0.9.0', '>=0.8.0', $null, 'ok'), @('1.0.0', '>=0.8.0', '0.1.0', 'ok'),
    @('0.7.0', '>=0.8.0', $null, 'core-too-old'), @('0.1.0', '>=0.8.0', $null, 'core-too-old'),
    @('0.9.0', '>=0.8.0', '0.9.0', 'mod-too-old'), @('0.9.0', '>=0.8.0', 'x', 'ok'),
    @('0.8', '>=0.8.0', $null, 'bad-have'), @($null, '>=0.8.0', $null, 'bad-have')
)
foreach ($c in $cases) { Eq (Test-VersionNeed -Version $c[0] -Need $c[1] -Floor $c[2]) $c[3] "need: '$($c[0])' for '$($c[1])' (floor '$($c[2])')" }
Throws { Test-VersionNeed -Version '0.8.0' -Need '<0.9.0' } 'unsupported version need' 'need: a bad need throws'

# ---------------------------------------------------------------- core ids (the shared cases of core's nucleus.modid)
# The workspace's shared cases (tools/release/tests/modid-cases.json): ConvertTo-ModId must accept and refuse the same
# ids and return the same normalized id (it returns no message). The file is $env:NN_MODID_CASES when set (the ci
# workflow: the ci repo's synced copy), else in the workspace, the parent of mods/, found from the repo's git common
# dir so a worktree finds it too.
$common = git -C $repo rev-parse --path-format=absolute --git-common-dir 2>$null
$casesFile = if ($env:NN_MODID_CASES) { $env:NN_MODID_CASES } elseif ($common) { Join-Path (Split-Path (Split-Path (Split-Path $common))) 'tools/release/tests/modid-cases.json' }
if ($casesFile -and (Test-Path -LiteralPath $casesFile)) {
    $shared = Get-Content -LiteralPath $casesFile -Raw | ConvertFrom-Json
    $n = 0
    foreach ($c in $shared.cases) {
        $n++
        $want = if ($c.PSObject.Properties.Name -ccontains 'id') { $c.id } else { $null }
        $got = ConvertTo-ModId $c.input
        Ok ($got -ceq $want) "shared case '$($c.name)'" "got '$got', want '$want'"
    }
    Ok ($n -ge 40) 'shared cases: read' $n
} elseif ($env:NN_MODID_CASES) {
    # Set but missing: a misconfigured CI must fail, not skip.
    Ok $false 'shared cases: NN_MODID_CASES names an existing file' "missing: $env:NN_MODID_CASES"
} else {
    Write-Host "NOTE the workspace's tools/release/tests/modid-cases.json is absent: the shared id cases are skipped"
}
Ok (Test-CoreId 'nuclearnightmare-community.nucleus') 'core id: the namespaced id'
Ok (Test-CoreId 'github.com/NuclearNightmare-Community.Nucleus') 'core id: the long form'
Ok (-not (Test-CoreId 'nucleus') -and -not (Test-CoreId 'Nucleus')) 'core id: the bare nucleus is not core (the legacy alias is gone)'
Ok (-not (Test-CoreId 'other.nucleus') -and -not (Test-CoreId 'www.github.com/NuclearNightmare-Community.nucleus') -and -not (Test-CoreId $null)) 'core id: others are not core'

# ---------------------------------------------------------------- mods.txt editing
$stock = @('CheatManagerEnablerMod : 1', 'BPModLoaderMod : 1', 'Keybinds : 1', '', '; comment')
$withCore = @('Nucleus : 1') + $stock
$r = Edit-ModsTxt -Lines $withCore -Add @('ModManagerDriver', 'ModManager') -Disabled @('ModManagerFixture') -After 'Nucleus'
Eq ($r -join '|') (@('Nucleus : 1', 'ModManagerDriver : 1', 'ModManager : 1', 'ModManagerFixture : 0') + $stock -join '|') 'mods.txt: driver, mod, then the fixture off, below Nucleus'
$r = Edit-ModsTxt -Lines (@('ModManagerFixture : 1', 'ModManager : 1') + $withCore) -Add @('ModManager') -Disabled @('ModManagerFixture') -After 'Nucleus'
Eq ($r -join '|') (@('Nucleus : 1', 'ModManager : 1', 'ModManagerFixture : 0') + $stock -join '|') 'mods.txt: old lines (above Nucleus, on) replaced'
$r = Edit-ModsTxt -Lines @('Nucleus : 1', 'ModManager : 1', 'ModManagerX : 1', 'Keybinds : 1') -Remove @('ModManager')
Eq ($r -join '|') 'Nucleus : 1|ModManagerX : 1|Keybinds : 1' 'mods.txt: remove only ModManager (not ModManagerX)'
$r = Edit-ModsTxt -Lines $stock -Add @('ModManager') -After 'Nucleus'
Eq ($r[2]) 'ModManager : 1' 'mods.txt: no Nucleus line -> above Keybinds'
$r = Edit-ModsTxt -Lines @('Keybinds : 1', 'Nucleus : 1') -Add @('ModManager') -After 'Nucleus'
Eq ($r -join '|') 'ModManager : 1|Keybinds : 1|Nucleus : 1' 'mods.txt: Nucleus below Keybinds -> still above Keybinds'

# ---------------------------------------------------------------- mod.json and main.lua
$m = Get-Content (Join-Path $repo 'mod.json') -Raw | ConvertFrom-Json
Ok ($m.id -eq 'nuclearnightmare-community.mod-manager' -and $m.name -eq 'ModManager' -and $m.displayName -eq 'Mod Manager' -and $m.scope -eq 'client') 'mod.json: id, name, displayName, scope'
Ok ($m.version -match '^\d+\.\d+\.\d+$') 'mod.json: semver version'
Ok ($m.name -cmatch '^[A-Za-z0-9][A-Za-z0-9_-]*$') 'mod.json: name is a folder name (no space: UE4SS removes spaces from mods.txt lines)'
Ok ($m.dependsOn.Count -eq 1 -and $m.dependsOn[0].id -eq 'nuclearnightmare-community.nucleus' -and $m.dependsOn[0].version -match '^>=\d+\.\d+\.\d+$') 'mod.json: dependsOn nuclearnightmare-community.nucleus >=X.Y.Z'
Ok ($m.ue4ss -eq 'v3.0.1-1181-g83330635' -and $m.game.version -eq 'V8.3.8' -and $m.game.build -eq '27470737') 'mod.json: ue4ss and game build'
Ok ($null -eq $m.settings) 'mod.json: no settings (the gear is dimmed)'
$mainLua = Get-Content (Join-Path $repo 'Scripts\main.lua') -Raw
# Release scripts story 2: the runtime need is Scripts/need.lua, generated from mod.json's dependsOn, never a literal in main.lua.
$needLua = [IO.File]::ReadAllText((Join-Path $repo 'Scripts\need.lua')).Replace("`r`n", "`n")
Eq $needLua ("-- Generated from mod.json dependsOn by tools/release/need.ps1 (the build and deploy step runs it). Do not edit.`n" + "return { core = `"$CoreId`", need = `"$($m.dependsOn[0].version)`" }`n") 'need.lua: equals what tools/release/need.ps1 writes for mod.json dependsOn'
Ok ($mainLua -match 'local NEED = require\("need"\)\.need' -and $mainLua -notmatch 'local CORE, NEED') 'main.lua: NEED comes from require("need").need, no literal'
Ok ($ModScripts -contains 'need.lua') 'ModScripts: need.lua is installed and shipped'
Ok ((Get-Content (Join-Path $repo 'build.ps1') -Raw) -match '(?m)^Update-NeedLua ' -and (Get-Content (Join-Path $repo 'deploy.ps1') -Raw) -match '(?m)^Update-NeedLua ') 'build.ps1 and deploy.ps1 call Update-NeedLua'
foreach ($f in $ModScripts) { Ok (Test-Path (Join-Path $repo "Scripts\$f")) "Scripts/$f exists" }
# Every module a shipped script requires (core's nucleus.* aside) is shipped: rows.lua and manager.lua were once missed.
foreach ($sf in Get-ChildItem (Join-Path $repo 'Scripts') -Filter '*.lua') {
    foreach ($rm in [regex]::Matches((Get-Content $sf.FullName -Raw), 'require\(\s*["'']([^"'']+)["'']\s*\)')) {
        $mod = $rm.Groups[1].Value
        if ($mod -like 'nucleus.*') { continue }
        Ok ($ModScripts -contains "$mod.lua") "Scripts/$($sf.Name) requires '$mod': $mod.lua is in `$ModScripts"
    }
}
$long = Get-Content (Join-Path $repo 'test\ModManagerLong\mod.json') -Raw | ConvertFrom-Json
Ok ($long.displayName.Length -eq 64 -and $long.displayName.StartsWith('ModManagerLong') -and $long.dependsOn[0].id -eq 'nuclearnightmare-community.nucleus' -and $long.dependsOn[0].version -eq '>=0.2.0') 'fixture Long: 64-character displayName, nuclearnightmare-community.nucleus >=0.2.0'
$fx = Get-Content (Join-Path $repo 'test\ModManagerFixture\mod.json') -Raw | ConvertFrom-Json
Ok ($fx.version -eq '9.9.9' -and $fx.game.version -eq 'V0.0.0' -and $fx.game.build -eq '1' -and $fx.dependsOn[0].version -eq '>=0.1.0') 'fixture: 9.9.9, V0.0.0/1, >=0.1.0'
# Story 6: the fixture's settings (one of each kind of the Settings matrix row) and its two dependency problems.
$st = $fx.settings
Ok ($st.flag.type -eq 'bool' -and $st.example.type -eq 'int' -and $st.example.min -eq 1 -and $st.example.max -eq 9 -and $st.ratio.type -eq 'number' -and $st.ratio.step -eq 0.1 -and
    $st.mode.type -eq 'enum' -and $st.later.changeable -eq 'restart' -and $st.preset.source -eq 'presets' -and $st.free.type -eq 'int' -and $null -eq $st.free.min) 'fixture: bool, int 1-9, number 0-1 step 0.1, enum, restart, source presets, int without bounds'
Ok (@($fx.dependsOn | Where-Object { $_.id -eq 'nuclearnightmare-community.mod-manager-missing' }).Count -eq 1 -and @($fx.dependsOn | Where-Object { $_.id -eq 'nuclearnightmare-community.mod-manager-base' -and $_.version -eq '>=2.0.0' }).Count -eq 1) 'fixture: needs a missing id and base >=2.0.0'
$base = Get-Content (Join-Path $repo 'test\ModManagerBase\mod.json') -Raw | ConvertFrom-Json
$depm = Get-Content (Join-Path $repo 'test\ModManagerDep\mod.json') -Raw | ConvertFrom-Json
Ok ($base.id -eq 'nuclearnightmare-community.mod-manager-base' -and $base.version -eq '1.0.0' -and $base.displayName -eq 'Mod Manager Base' -and $base.game.version -eq 'V8.3.8') 'fixture Base: id, 1.0.0, Mod Manager Base, V8.3.8'
Ok ($depm.id -eq 'nuclearnightmare-community.mod-manager-dep' -and $depm.displayName -eq 'Mod Manager Dep' -and $depm.dependsOn[0].id -eq $base.id -and $depm.dependsOn[0].version -eq '>=1.0.0') 'fixture Dep: needs Base >=1.0.0'

# ---------------------------------------------------------------- Update-NeedLua (release scripts story 2)
$nuTmp = Join-Path ([IO.Path]::GetTempPath()) ("mm-need-" + [guid]::NewGuid().ToString('N'))
try {
    function New-NeedRepo([string] $Root, [string] $Name, [bool] $WithTool, [bool] $WithNeed, [bool] $Core = $true) {
        $r = Join-Path $Root "mods\$Name"
        $null = New-Item -ItemType Directory -Force (Join-Path $r 'Scripts')
        git -C $r init -q 2>$null
        $deps = if ($Core) { '[ { "id": "nuclearnightmare-community.nucleus", "version": ">=0.9.0" } ]' } else { '[]' }
        [IO.File]::WriteAllText((Join-Path $r 'mod.json'), "{ `"id`": `"x.y`", `"dependsOn`": $deps }")
        if ($WithNeed) { [IO.File]::WriteAllText((Join-Path $r 'Scripts\need.lua'), 'STALE') }
        if ($WithTool) {
            $null = New-Item -ItemType Directory -Force (Join-Path $Root 'tools\release')
            # A stand-in for the workspace's generator: writes a marker so the test sees it ran, with the -Repo it was given.
            [IO.File]::WriteAllText((Join-Path $Root 'tools\release\need.ps1'), 'param([string] $Repo) [IO.File]::WriteAllText((Join-Path $Repo "Scripts\need.lua"), "GENERATED"); exit 0')
        }
        $r
    }
    $r1 = New-NeedRepo (Join-Path $nuTmp 'a') 'x' $true $true
    Update-NeedLua $r1
    Eq ([IO.File]::ReadAllText((Join-Path $r1 'Scripts\need.lua'))) 'GENERATED' 'Update-NeedLua: tool found -> a stale need.lua is regenerated'
    $r2 = New-NeedRepo (Join-Path $nuTmp 'b') 'x' $false $true
    Update-NeedLua $r2
    Eq ([IO.File]::ReadAllText((Join-Path $r2 'Scripts\need.lua'))) 'STALE' 'Update-NeedLua: tool absent -> files untouched'
    $r3 = New-NeedRepo (Join-Path $nuTmp 'c') 'x' $false $false
    Throws { Update-NeedLua $r3 } 'Scripts/need.lua is missing' 'Update-NeedLua: core dependsOn and no need.lua -> throws'
    Ok (-not (Test-Path (Join-Path $r3 'Scripts\need.lua'))) 'Update-NeedLua: tool absent -> nothing written'
    $r4 = New-NeedRepo (Join-Path $nuTmp 'd') 'x' $false $false $false
    Update-NeedLua $r4
    Ok $true 'Update-NeedLua: no core dependsOn and no need.lua -> fine'
    $r5 = New-NeedRepo (Join-Path $nuTmp 'e') 'x' $true $false
    Update-NeedLua $r5
    Ok (Test-Path (Join-Path $r5 'Scripts\need.lua')) 'Update-NeedLua: tool found -> a missing need.lua is written'
    # A repo whose workspace folder is not named mods gets no tool.
    $r6 = Join-Path $nuTmp 'f\other\x'
    $null = New-Item -ItemType Directory -Force (Join-Path $r6 'Scripts'); git -C $r6 init -q 2>$null
    $null = New-Item -ItemType Directory -Force (Join-Path $nuTmp 'f\tools\release')
    [IO.File]::WriteAllText((Join-Path $nuTmp 'f\tools\release\need.ps1'), 'param([string] $Repo) throw "must not run"')
    [IO.File]::WriteAllText((Join-Path $r6 'mod.json'), '{ "dependsOn": [] }')
    Update-NeedLua $r6
    Ok $true 'Update-NeedLua: repo not under a mods folder -> tool not used'
} finally { Remove-Item -LiteralPath $nuTmp -Recurse -Force -ErrorAction SilentlyContinue }

# ---------------------------------------------------------------- Mod Manager v2 story 3: the apply scenario's plans
$fa = Get-ApplyFixtures 'ModManager'
Eq ($fa -join ',') 'ModManagerApplyA,ModManagerApplyB,ModManagerApplyC' 'apply: the fixtures A, B, C'
foreach ($x in $fa) {
    $mj = Get-Content (Join-Path $repo "test\$x\mod.json") -Raw | ConvertFrom-Json
    $ml = Get-Content (Join-Path $repo "test\$x\Scripts\main.lua") -Raw
    Ok ($mj.name -ceq $x -and $mj.id -ceq "nuclearnightmare-community.mod-manager-apply-$($x.Substring(15).ToLowerInvariant())" -and $mj.version -eq '1.0.0' -and $mj.scope -eq 'client' -and @($mj.dependsOn).Count -eq 0) "fixture ${x}: mod.json"
    Ok ($ml.Contains("print(`"[$x] loaded\n`")") -and $ml.Contains("ModRef:SetSharedVariable(`"$($x.ToLowerInvariant()).loaded`", true)")) "fixture ${x}: logs [$x] loaded and sets $($x.ToLowerInvariant()).loaded"
}
$lockT = Get-ApplyLockTarget 'ModManager'
Eq $lockT 'NuclearNightmare\Binaries\Win64\ue4ss\Mods\ModManagerApplyA\Scripts\main.lua' 'apply: the locked file is A''s Scripts\main.lua'
$oa = @(Get-ApplyPlanOps -Repo $repo -Name 'ModManager' -Plan A)
Eq (($oa | ForEach-Object { "$($_.Op):$($_.Owner)$($_.Name):$($_.Target)$($_.Value)" }) -join '|') ('put:ModManagerApplyA:NuclearNightmare\Binaries\Win64\ue4ss\Mods\ModManagerApplyA\mod.json|' +
    'put:ModManagerApplyA:NuclearNightmare\Binaries\Win64\ue4ss\Mods\ModManagerApplyA\Scripts\main.lua|modstxt:ModManagerApplyA:on') 'apply: plan A''s operations'
Ok ((Test-Path $oa[0].Source) -and (Test-Path $oa[1].Source)) 'apply: plan A puts the fixture''s own files'
$oc = @(Get-ApplyPlanOps -Repo $repo -Name 'ModManager' -Plan C)
Ok ($oc.Count -eq 4 -and $oc[0].Target -like '*\ModManagerApplyC\mod.json' -and $oc[1].Target -like '*\ModManagerApplyC\Scripts\main.lua' -and $oc[2].Target -ceq $lockT -and
    $oc[3].Op -eq 'modstxt' -and $oc[3].Name -ceq 'ModManagerApplyC') 'apply: plan C puts C''s files, then over A''s locked file, then turns C on'
Ok ($oc[2].Text -and $oc[2].Text -cne (Get-Content (Join-Path $repo 'test\ModManagerApplyA\Scripts\main.lua') -Raw)) 'apply: plan C''s file for A differs from A''s'
Throws { Get-ApplyPlanOps -Repo $repo -Name 'ModManager' -Plan D } 'does not belong to the set' 'apply: no plan D'
$ptmp = Join-Path ([IO.Path]::GetTempPath()) ("mod-manager-plan-test-" + [guid]::NewGuid().ToString('N').Substring(0, 8) + '.txt')
function Ours([string] $text) { [IO.File]::WriteAllText($ptmp, $text); Test-ApplyPlanOurs -Plan $ptmp -Name 'ModManager' }
$h = "nucleus-plan`t1`ntxn`t$('0' * 32)`n"; $pre = 'NuclearNightmare\Binaries\Win64\ue4ss\Mods'
Ok (Ours ($h + "put`tModManagerApplyC`t$('a' * 64)`t5`t$pre\ModManagerApplyA\Scripts\main.lua`nmodstxt`tModManagerApplyC`ton`n")) 'apply: a plan of the fixtures is ours'
Ok (Ours ($h + "delete`tModManagerApplyB`t-`t$pre\ModManagerApplyB\x.lua`n")) 'apply: a delete in a fixture is ours'
Ok (-not (Ours ($h + "put`tOther`t$('a' * 64)`t5`t$pre\ModManagerApplyA\x.lua`n"))) 'apply: another owner is not ours'
Ok (-not (Ours ($h + "put`tModManagerApplyA`t$('a' * 64)`t5`t$pre\Other\x.lua`n"))) 'apply: a target outside the fixtures is not ours'
Ok (-not (Ours ($h + "put`tModManagerApplyA`t$('a' * 64)`t5`t$pre\ModManagerApplyAX\x.lua`n"))) 'apply: a folder that only starts like a fixture is not ours'
Ok (-not (Ours ($h + "modstxt`tOther`ton`n"))) 'apply: another mods.txt name is not ours'
Ok (-not (Ours ($h + "rename`tModManagerApplyA`n"))) 'apply: an unknown operation is not ours'
Ok (-not (Ours $h)) 'apply: a plan without operations is not ours'
Remove-Item $ptmp -ErrorAction SilentlyContinue
Ok (-not (Test-ApplyPlanOurs -Plan $ptmp -Name 'ModManager')) 'apply: no plan is not ours'
# Core's plan writer (Nucleus 0.24.0's native/test/New-StagedPlan.ps1), for the apply deploy cases: from NN_NUCLEUS (the
# ci workflow's Nucleus checkout), else the Nucleus checkout beside this repo's main checkout.
$nucleusRepo = if ($env:NN_NUCLEUS) { $env:NN_NUCLEUS } elseif ($common) { Join-Path (Split-Path (Split-Path $common)) 'Nucleus' }
$writerSrc = if ($nucleusRepo -and (Test-Path (Join-Path $nucleusRepo 'native\test\New-StagedPlan.ps1'))) { Join-Path $nucleusRepo 'native\test\New-StagedPlan.ps1' }

$tmp = Join-Path ([IO.Path]::GetTempPath()) ("mod-manager-deploy-test-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory $tmp | Out-Null
try {
    # ------------------------------------------------------------ build.ps1: the package holds mod.json and Scripts only
    $out = & pwsh -NoProfile -NonInteractive -File (Join-Path $repo 'build.ps1') 2>&1 | Out-String
    Ok ($LASTEXITCODE -eq 0) 'build: exit 0' $out
    $pkg = Join-Path $repo 'build\package'
    $files = @(Get-ChildItem $pkg -Recurse -File | ForEach-Object { $_.FullName.Substring($pkg.Length + 1).Replace('\', '/') } | Sort-Object)
    $wantFiles = @('Mods/ModManager/mod.json') + @($ModScripts | ForEach-Object { "Mods/ModManager/Scripts/$_" }) + @($ModImages | ForEach-Object { "Mods/ModManager/img/$_" }) + @("Mods/ModManager/$ModIconsDir/$ModIconsFile") | Sort-Object
    Eq ($files -join ',') ($wantFiles -join ',') 'build: Mods/ModManager/{mod.json, Scripts/*.lua, img/*.png, catalog-icons/readme.txt} only'

    # ------------------------------------------------------------ deploy.ps1 end to end, fake instance
    $inst = Join-Path $tmp 'game-instances\fake'
    $win64 = Join-Path $inst 'NuclearNightmare\Binaries\Win64'
    $mods = Join-Path $win64 'ue4ss\Mods'
    $paks = Join-Path $inst 'NuclearNightmare\Content\Paks'
    New-Item -ItemType Directory -Force (Join-Path $mods 'Nucleus\Scripts'), (Join-Path $mods 'Keybinds'), (Join-Path $paks 'LogicMods') | Out-Null
    Set-Content (Join-Path $win64 'NuclearNightmare-Win64-Shipping.exe') 'fake'
    Set-Content (Join-Path $win64 'ue4ss\UE4SS.dll') 'fake'
    Set-Content (Join-Path $paks 'NuclearNightmare-Windows.pak') 'fake'
    $stockTxt = "CheatManagerEnablerMod : 1`r`nBPModLoaderMod : 1`r`nKeybinds : 1`r`n"
    $coreTxt = "Nucleus : 1`r`n" + $stockTxt
    $modsTxt = Join-Path $mods 'mods.txt'
    $coreJson = Join-Path $mods 'Nucleus\mod.json'
    function Set-Core([string] $version, [string] $floor, [string] $id = 'nuclearnightmare-community.nucleus') {
        $compat = if ($floor) { ", `"compat`": { `"floor`": `"$floor`" }" } else { '' }
        Set-Content $coreJson "{ `"id`": `"$id`", `"name`": `"Nucleus`", `"version`": `"$version`"$compat }"
    }
    function Deploy([string[]] $a) {
        $cmd = "function Get-Process { }; & '$(Join-Path $repo 'deploy.ps1')' -Instance '$inst' $($a -join ' '); exit `$LASTEXITCODE"
        $out = & pwsh -NoProfile -NonInteractive -Command $cmd 2>&1 | Out-String
        return @{ Code = $LASTEXITCODE; Out = $out }
    }
    function Txt { [IO.File]::ReadAllText($modsTxt) }
    function Names([string] $d) { (@(Get-ChildItem $d -File | ForEach-Object Name | Sort-Object)) -join ',' }

    # Core missing.
    [IO.File]::WriteAllText($modsTxt, $stockTxt)
    Remove-Item (Join-Path $mods 'Nucleus') -Recurse -Force
    $d = Deploy @()
    Ok ($d.Code -eq 1 -and $d.Out -match 'ModManager not deployed: Nucleus is not installed') 'deploy: core missing -> refused' $d.Out
    Ok (($d.Out.Trim() -split "`r?`n").Count -eq 1) 'deploy: refusal is one line' $d.Out
    Ok (-not (Test-Path (Join-Path $mods 'ModManager'))) 'deploy: refused -> nothing installed'
    Eq (Txt) $stockTxt 'deploy: refused -> mods.txt untouched'

    # Core too old, floor, not core's manifest, disabled.
    New-Item -ItemType Directory -Force (Join-Path $mods 'Nucleus\Scripts') | Out-Null
    [IO.File]::WriteAllText($modsTxt, $coreTxt)
    Set-Core '0.52.0'
    $d = Deploy @()
    Ok ($d.Code -eq 1 -and $d.Out -match 'Nucleus 0.52.0 is installed, but ModManager needs >=0.58.0; update Nucleus\.') 'deploy: core 0.52.0 -> refused, naming both versions' $d.Out
    Set-Core '0.59.0' '0.59.0'
    $d = Deploy @()
    Ok ($d.Code -eq 1 -and $d.Out -match 'ModManager was made for Nucleus >=0.58.0, which this Nucleus 0.59.0 no longer supports') 'deploy: floor above the need -> refused' $d.Out
    Set-Core '0.58.0' $null 'other.nucleus'
    $d = Deploy @()
    Ok ($d.Code -eq 1 -and $d.Out -match "is not Nucleus's manifest") 'deploy: a manifest with another id -> refused' $d.Out
    Set-Core '0.58.0' $null 'nucleus'
    $d = Deploy @()
    Ok ($d.Code -eq 1 -and $d.Out -match "is not Nucleus's manifest") 'deploy: the old bare id nucleus -> refused (no legacy alias)' $d.Out
    Set-Core '0.58.0' $null 'nuclearnightmare-community.nucleus'
    [IO.File]::WriteAllText($modsTxt, "Nucleus : 0`r`n" + $stockTxt)
    $d = Deploy @()
    Ok ($d.Code -eq 1 -and $d.Out -match 'Nucleus is installed but disabled in mods\.txt') 'deploy: core disabled -> refused' $d.Out

    # Good core: installed below Nucleus, above Keybinds.
    Set-Core '0.58.0'
    [IO.File]::WriteAllText($modsTxt, "ModManager : 1`r`n" + $coreTxt)
    $d = Deploy @()
    Ok ($d.Code -eq 0) 'deploy: core 0.58.0 -> installed' $d.Out
    Eq (Txt) ("Nucleus : 1`r`nModManager : 1`r`n" + $stockTxt) 'deploy: ModManager below Nucleus, above Keybinds'
    $files = @(Get-ChildItem (Join-Path $mods 'ModManager') -Recurse -File | ForEach-Object { $_.FullName.Substring((Join-Path $mods 'ModManager').Length + 1) } | Sort-Object)
    Eq ($files -join ',') ((@('mod.json') + @($ModScripts | ForEach-Object { "Scripts\$_" }) + @($ModImages | ForEach-Object { "img\$_" }) + @("$ModIconsDir\$ModIconsFile") | Sort-Object) -join ',') 'deploy: exactly the Mod Manager files (v2 story 13: and img/)'
    Ok (-not (Test-Path (Join-Path $mods 'ModManagerDriver')) -and -not (Test-Path (Join-Path $mods 'ModManagerFixture'))) 'deploy: no driver or fixture without -Test'
    Eq (Names $paks) 'NuclearNightmare-Windows.pak' 'deploy: no fixture pak without -Test'
    Ok (-not (Test-Path (Join-Path $mods 'ModManager\state.json'))) 'deploy: no state.json shipped'

    # -Test builds the fixture paks with build.ps1 -Fixtures, which needs the workspace's repak: CI (NN_CI=1) skips it.
    if ($env:NN_CI -eq '1') { Write-Host "SKIP (CI): deploy -Test needs the workspace's tools/repak (build.ps1 -Fixtures)" } else {
        # -Test: the driver, the fixtures, the paks, mods.txt.
        $d = Deploy @('-Test', '-Scenario', 'screen')
        Ok ($d.Code -eq 0) 'deploy -Test: installed' $d.Out
        Eq (Txt) ("Nucleus : 1`r`nModManagerDriver : 1`r`nModManager : 1`r`nModManagerBase : 1`r`nModManagerDep : 1`r`nModManagerFixture : 0`r`n" + $stockTxt) 'deploy -Test: Nucleus, the driver, ModManager, Base and Dep on, the fixture off'
        Ok ((Test-Path (Join-Path $mods 'ModManagerBase\mod.json')) -and (Test-Path (Join-Path $mods 'ModManagerDep\mod.json')) -and @(Get-ChildItem (Join-Path $mods 'ModManagerDep') -Recurse).Count -eq 1) 'deploy -Test: Base and Dep hold mod.json only'
        Eq ([IO.File]::ReadAllText((Join-Path $mods 'ModManagerDriver\Scripts\scenario.txt'))) 'screen' 'deploy -Test: scenario.txt'
        Ok ((Test-Path (Join-Path $mods 'ModManagerFixture\mod.json')) -and @(Get-ChildItem (Join-Path $mods 'ModManagerFixture') -Recurse).Count -eq 1) 'deploy -Test: ModManagerFixture holds mod.json only'
        Ok ((Test-Path (Join-Path $mods 'ModManagerBare\Scripts')) -and @(Get-ChildItem (Join-Path $mods 'ModManagerBare') -Recurse -File).Count -eq 0) 'deploy -Test: ModManagerBare has an empty Scripts/'
        Ok ((Get-Content (Join-Path $mods 'ModManagerLong\mod.json') -Raw) -match 'ModManagerLong W') 'deploy -Test: ModManagerLong'
        Eq (Names $paks) 'ModManagerPak_P.pak,ModManagerPakOff_P.pak.disabled,NuclearNightmare-Windows.pak' 'deploy -Test: the fixture paks in Content/Paks'
        Eq (Names (Join-Path $paks 'LogicMods')) '' 'deploy -Test: nothing in LogicMods'
        Ok (-not (Test-Path (Join-Path $mods 'ModManagerRestart'))) 'deploy -Test -Scenario screen: no ModManagerRestart (story 8: restart only)'
        # v2 story 4: -Scenario browse: the driver and the screen fixtures, its scenario.txt
        $d = Deploy @('-Test', '-Scenario', 'browse')
        Ok ($d.Code -eq 0) 'deploy -Test -Scenario browse: installed' $d.Out
        Eq ([IO.File]::ReadAllText((Join-Path $mods 'ModManagerDriver\Scripts\scenario.txt'))) 'browse' 'deploy -Test -Scenario browse: scenario.txt'
        Ok (-not (Test-Path (Join-Path $mods 'ModManagerRestart'))) 'deploy -Test -Scenario browse: no ModManagerRestart'
        # Story 8: -Scenario restart adds ModManagerRestart (mod.json and Scripts/main.lua), on; a leftover facts file goes.
        [IO.File]::WriteAllText((Join-Path $mods 'ModManagerDriver\Scripts\restart-facts.txt'), 'mode=direct')
        $d = Deploy @('-Test', '-Scenario', 'restart')
        Ok ($d.Code -eq 0) 'deploy -Test -Scenario restart: installed' $d.Out
        Eq (Txt) ("Nucleus : 1`r`nModManagerDriver : 1`r`nModManager : 1`r`nModManagerBase : 1`r`nModManagerDep : 1`r`nModManagerRestart : 1`r`nModManagerFixture : 0`r`n" + $stockTxt) 'deploy -Test -Scenario restart: ModManagerRestart on'
        Eq ((@(Get-ChildItem (Join-Path $mods 'ModManagerRestart') -Recurse -File | ForEach-Object Name) | Sort-Object) -join ',') 'main.lua,mod.json' 'deploy -Test -Scenario restart: ModManagerRestart holds mod.json and Scripts/main.lua'
        Ok (-not (Test-Path (Join-Path $mods 'ModManagerDriver\Scripts\restart-facts.txt'))) 'deploy -Test: no leftover restart-facts.txt'
        Eq ([IO.File]::ReadAllText((Join-Path $mods 'ModManagerDriver\Scripts\scenario.txt'))) 'restart' 'deploy -Test -Scenario restart: scenario.txt'
        # Mod Manager v2 story 3: -Scenario apply stages plan A with core's plan writer (from the instance's workspace,
        # here $tmp) and installs none of the apply fixtures itself.
        $staged = Join-Path $win64 'ue4ss\NucleusData\staged'
        $d = Deploy @('-Test', '-Scenario', 'apply')
        Ok ($d.Code -eq 1 -and $d.Out -match "the apply scenario needs core's plan writer" -and -not (Test-Path $staged)) 'deploy -Scenario apply: no plan writer -> refused, nothing staged' $d.Out
        if ($writerSrc) {
            $wdir = Join-Path $tmp 'mods\Nucleus\native\test'
            New-Item -ItemType Directory -Force $wdir | Out-Null
            Copy-Item $writerSrc $wdir
            [IO.File]::WriteAllText((Join-Path $mods 'ModManagerDriver\Scripts\apply-session.txt'), '3')
            $d = Deploy @('-Test', '-Scenario', 'apply')
            Ok ($d.Code -eq 0 -and $d.Out -match 'Staged plan A \(txn [0-9a-f]{32}\)') 'deploy -Test -Scenario apply: installed, plan A staged' $d.Out
            $planTxt = Join-Path $staged 'plan.txt'
            Ok ((Test-Path $planTxt) -and -not (Test-Path "$planTxt.tmp") -and (Test-ApplyPlanOurs -Plan $planTxt -Name 'ModManager')) 'deploy -Scenario apply: staged\plan.txt is the scenario''s own'
            $pl = @([IO.File]::ReadAllLines($planTxt))
            Ok ($pl[0] -ceq "nucleus-plan`t1" -and $pl[1] -cmatch "^txn`t[0-9a-f]{32}$" -and $pl.Count -eq 5 -and $pl[2] -cmatch "^put`tModManagerApplyA`t[0-9a-f]{64}`t\d+`tNuclearNightmare\\Binaries\\Win64\\ue4ss\\Mods\\ModManagerApplyA\\mod\.json$" -and
                $pl[3] -cmatch "^put`tModManagerApplyA`t[0-9a-f]{64}`t\d+`tNuclearNightmare\\Binaries\\Win64\\ue4ss\\Mods\\ModManagerApplyA\\Scripts\\main\.lua$" -and $pl[4] -ceq "modstxt`tModManagerApplyA`ton") 'deploy -Scenario apply: plan A puts mod.json and Scripts\main.lua, then turns A on' ($pl -join ' | ')
            $srcMain = Join-Path $repo 'test\ModManagerApplyA\Scripts\main.lua'
            $sha = (Get-FileHash $srcMain -Algorithm SHA256).Hash.ToLowerInvariant()
            Ok ((Test-Path (Join-Path $staged "files\$sha")) -and ($pl[3] -split "`t")[2] -eq $sha) 'deploy -Scenario apply: A''s main.lua staged under its SHA-256'
            Ok (-not (Test-Path (Join-Path $mods 'ModManagerApplyA')) -and -not (Test-Path (Join-Path $mods 'ModManagerApplyB')) -and -not (Test-Path (Join-Path $mods 'ModManagerApplyC')) -and (Txt) -notmatch 'ModManagerApply') 'deploy -Scenario apply: no apply fixture installed or in mods.txt (core''s helper installs them)'
            $exp = Join-Path $mods 'ModManagerDriver\Scripts\apply-expect\ModManagerApplyA'
            Ok ([IO.File]::ReadAllText((Join-Path $exp 'Scripts\main.lua')) -ceq [IO.File]::ReadAllText($srcMain) -and (Test-Path (Join-Path $exp 'mod.json'))) 'deploy -Scenario apply: the driver''s expected copy of A'
            Ok (-not (Test-Path (Join-Path $mods 'ModManagerDriver\Scripts\apply-session.txt'))) 'deploy -Test: no leftover apply-session.txt'
            Ok (-not (Test-Path (Join-Path $mods 'ModManagerRestart'))) 'deploy -Scenario apply: no ModManagerRestart'
            # A leftover A installed by the helper (and its mods.txt line) goes with the next deploy, like the other fixtures.
            New-Item -ItemType Directory -Force (Join-Path $mods 'ModManagerApplyA') | Out-Null
            [IO.File]::WriteAllText($modsTxt, ((Txt) -replace 'Keybinds : 1', "ModManagerApplyA : 1`r`nKeybinds : 1"))
            # A staged change that isn't the scenario's: refused, left alone.
            $foreign = "nucleus-plan`t1`ntxn`t$('a' * 32)`nmodstxt`tSomeoneElse`ton`n"
            [IO.File]::WriteAllText($planTxt, $foreign)
            $d = Deploy @('-Test', '-Scenario', 'apply')
            Ok ($d.Code -eq 1 -and $d.Out -match 'a change is already staged' -and [IO.File]::ReadAllText($planTxt) -ceq $foreign) 'deploy -Scenario apply: another staged change -> refused, left alone' $d.Out
            $d = Deploy @('-Test', '-Scenario', 'restart')
            Ok ($d.Code -eq 0 -and [IO.File]::ReadAllText($planTxt) -ceq $foreign) 'deploy: another staged change is never removed' $d.Out
            Ok (-not (Test-Path (Join-Path $mods 'ModManagerApplyA')) -and (Txt) -notmatch 'ModManagerApplyA') 'deploy: a helper-installed apply fixture and its mods.txt line removed'
            Remove-Item $staged -Recurse -Force
            $d = Deploy @('-Test', '-Scenario', 'apply')
            Ok ($d.Code -eq 0 -and (Test-Path $planTxt)) 'deploy -Scenario apply: staged again' $d.Out
            Remove-Item $wdir -Recurse -Force
        } else { Write-Host "NOTE Nucleus's native/test/New-StagedPlan.ps1 not found (Nucleus 0.24.0; NN_NUCLEUS or the main checkout's mods/Nucleus): the apply deploy cases are skipped" }
        # Mod Manager v2 story 6: -Scenario update runs only in a VM stage, needs core's test main.dll, and installs the
        # fixture catalog in the driver's folder plus HudClock 0.3.0 and WhistleMute in the installer's layout.
        $d = Deploy @('-Test', '-Scenario', 'update')
        Ok ($d.Code -eq 1 -and $d.Out -match 'the update scenario runs only in the VM') 'deploy -Scenario update without -Staged: refused' $d.Out
        $d = Deploy @('-Test', '-Scenario', 'update', '-Staged')
        Ok ($d.Code -eq 1 -and $d.Out -match "the update scenario needs core's test main\.dll") 'deploy -Scenario update: no test main.dll -> refused' $d.Out
        $wsMods = if ($common) { Join-Path (Split-Path (Split-Path $common)) '' }
        $minisign = Get-Command minisign -CommandType Application -ErrorAction SilentlyContinue
        if ($env:NN_CI -ne '1' -and $wsMods -and (Test-Path (Join-Path $wsMods 'hud-clock\mod.json')) -and (Test-Path (Join-Path $wsMods 'whistle-mute\mod.json')) -and (Test-Path (Join-Path $wsMods 'waypoints\mod.json')) -and $minisign) {
            foreach ($m in 'hud-clock', 'whistle-mute', 'waypoints') {
                $dst = Join-Path $tmp "mods\$m"
                New-Item -ItemType Directory -Force (Join-Path $dst 'Scripts') | Out-Null
                Copy-Item (Join-Path $wsMods "$m\mod.json"), (Join-Path $wsMods "$m\deploy-lib.ps1") $dst
                Copy-Item (Join-Path $wsMods "$m\Scripts\*.lua") (Join-Path $dst 'Scripts')
            }
            $fakePkg = Join-Path $tmp 'mods\Nucleus\build\package\Mods\Nucleus'
            New-Item -ItemType Directory -Force (Join-Path $fakePkg 'dlls') | Out-Null
            Set-Content (Join-Path $fakePkg 'mod.json') '{ "id": "nuclearnightmare-community.nucleus", "name": "Nucleus", "version": "0.34.0", "description": "Core.", "categories": ["library"], "scope": "client", "game": { "version": "V8.2.3", "build": "26601774" }, "ue4ss": "v3.0.1-1181-g83330635", "dependsOn": [] }'
            Set-Content (Join-Path $fakePkg 'dlls\main.dll') 'normal'
            $testDllDir = Join-Path $tmp 'mods\Nucleus\native\build-test'
            New-Item -ItemType Directory -Force $testDllDir | Out-Null
            Set-Content (Join-Path $testDllDir 'main.dll') 'not the test flavour'
            $d = Deploy @('-Test', '-Scenario', 'update', '-Staged')
            Ok ($d.Code -eq 1 -and $d.Out -match 'is not core''s test flavour') 'deploy -Scenario update: a main.dll without the marker -> refused' $d.Out
            Set-Content (Join-Path $testDllDir 'main.dll') 'MZ NN-CORE-CATALOG-TEST-BUILD-NEVER-PACKAGE'
            New-Item -ItemType Directory -Force (Join-Path $mods 'Nucleus\dlls') | Out-Null
            $d = Deploy @('-Test', '-Scenario', 'update', '-Staged', '-GameCopy', 'v8.3.8-build27470737')
            Ok ($d.Code -eq 0 -and $d.Out -match 'core 0\.34\.1 offered') 'deploy -Test -Scenario update -Staged: installed' $d.Out
            Ok ([IO.File]::ReadAllText((Join-Path $mods 'Nucleus\dlls\main.dll')).Contains('NN-CORE-CATALOG-TEST-BUILD-NEVER-PACKAGE')) 'deploy -Scenario update: core''s test main.dll in place'
            $fx = Join-Path $mods 'ModManagerDriver\fixture'
            Eq (Names $fx) 'catalog-test.template.json,index.json,index.json.minisig,map.json,revoked.json,revoked.json.minisig,unv-allow.txt,whistle-old.txt' 'deploy -Scenario update: the fixture catalog''s files (v2 story 13: whistle-old.txt; V8.3.6 story 4: unv-allow.txt)'
            $wmv = (Get-Content (Join-Path $wsMods 'whistle-mute\mod.json') -Raw | ConvertFrom-Json).version
            $wmn = $wmv -replace '\d+$', ([string]([int]($wmv -replace '^.*\.', '') + 1))
            Eq ([IO.File]::ReadAllText((Join-Path $fx 'whistle-old.txt')).Trim()) $wmv 'deploy -Scenario update: whistle-old.txt names the installed WhistleMute'
            $wpv = (Get-Content (Join-Path $wsMods 'waypoints\mod.json') -Raw | ConvertFrom-Json).version
            Eq (Names (Join-Path $fx 'site')) ("hud-clock-0.3.0.zip,hud-clock-0.3.1.zip,nucleus-0.34.1.zip,panel-ahead-0.8.0.zip,panel-even-0.9.0.zip,panel-held-1.0.0.zip,unv-allow-0.1.0.zip,waypoints-$wpv.zip,whistle-mute-$wmv.zip,whistle-mute-$wmn.zip") 'deploy -Scenario update: the release zips (v2 story 9: Waypoints too; v2 story 13: WhistleMute one patch newer)'
            Ok (-not (Test-Path (Join-Path $mods 'Waypoints'))) 'deploy -Scenario update: Waypoints only in the catalog, not installed'
            $ua = @((Get-Content (Join-Path $fx 'index.json') -Raw | ConvertFrom-Json).packages | Where-Object { $_.id -eq 'nuclearnightmare-community.unv-allow' })
            Ok ($ua.Count -eq 1 -and $ua[0].versions[0].game.unverified -eq 'allow' -and $ua[0].versions[0].game.build -eq '27253792') 'deploy -Scenario update: Unverified Allow is in the index for another build with game.unverified allow'
            # the fixture follows the copy under test (-GameCopy), not HUD Clock's mod.json: game_builds, every package, the installed mod.json
            $ixg = Get-Content (Join-Path $fx 'index.json') -Raw | ConvertFrom-Json
            Ok (@($ixg.game_builds).Count -eq 1 -and $ixg.game_builds[0].version -eq 'V8.3.8' -and $ixg.game_builds[0].build -eq '27470737') 'deploy -Scenario update -GameCopy: game_builds names the copy under test'
            $others = @($ixg.packages | Where-Object { $_.id -ne 'nuclearnightmare-community.unv-allow' -and $_.id -notlike '*.panel-*' } | ForEach-Object { $_.versions } | Where-Object { $_.game.build -ne '27470737' -or $_.game.version -ne 'V8.3.8' })
            Ok ($others.Count -eq 0) 'deploy -Scenario update -GameCopy: every other package version is made for the copy''s game'
            $hcj = Get-Content (Join-Path $mods 'HudClock\mod.json') -Raw | ConvertFrom-Json
            Ok ($hcj.game.version -eq 'V8.3.8' -and $hcj.game.build -eq '27470737' -and $hcj.game.unverified -eq (Get-Content (Join-Path $wsMods 'hud-clock\mod.json') -Raw | ConvertFrom-Json).game.unverified) 'deploy -Scenario update -GameCopy: the installed HudClock mod.json names the copy''s game (the rest of game kept)'
            $ix = Get-Content (Join-Path $fx 'index.json') -Raw | ConvertFrom-Json
            $hc = @($ix.packages | Where-Object id -eq 'nuclearnightmare-community.hud-clock')[0]
            $rv = (Get-Content (Join-Path $fx 'revoked.json') -Raw | ConvertFrom-Json).revoked
            $zipSha = (Get-FileHash (Join-Path $fx 'site\hud-clock-0.3.0.zip')).Hash.ToLowerInvariant()
            Ok ($hc.versions[0].version -eq '0.3.1' -and $hc.versions[1].version -eq '0.3.0' -and $hc.versions[1].sha256 -eq $zipSha -and $rv.Count -eq 1 -and $rv[0].sha256 -eq $zipSha -and $rv[0].version -eq '0.3.0') 'deploy -Scenario update: 0.3.1 offered, 0.3.0 revoked with its index sha256'
            $map = Get-Content (Join-Path $fx 'map.json') -Raw | ConvertFrom-Json -AsHashtable
            Ok ($map['https://nuclearnightmare-community.github.io/catalog/keys.json'].status -eq 404 -and $map['https://github.com/NuclearNightmare-Community/hud-clock/releases/download/v0.3.1/hud-clock-0.3.1.zip'].file -eq 'site/hud-clock-0.3.1.zip') 'deploy -Scenario update: the transport map'
            $tpl = Get-Content (Join-Path $fx 'catalog-test.template.json') -Raw | ConvertFrom-Json
            Ok ((@($tpl.keys.role) -join ',') -eq 'release,backup,revoke' -and -not ($tpl.PSObject.Properties.Name -contains 'proxy')) 'deploy -Scenario update: the template has the three keys, no proxy'
            Ok (@(Get-ChildItem $fx -Recurse -File | Where-Object { $_.Extension -eq '.key' }).Count -eq 0) 'deploy -Scenario update: no secret key left in the stage'
            Ok ((Test-Path (Join-Path $mods 'HudClock\Scripts\old-0.3.0.txt')) -and (Get-Content (Join-Path $mods 'HudClock\mod.json') -Raw) -match '"version": "0\.3\.0"' -and (Test-Path (Join-Path $mods 'WhistleMute\Scripts\main.lua'))) 'deploy -Scenario update: HudClock 0.3.0 (with its old-only file) and WhistleMute installed'
            Ok ((Txt) -match "HudClock : 1`r`n" -and (Txt) -match "WhistleMute : 0`r`n" -and (Txt).IndexOf('WhistleMute : 0') -lt (Txt).IndexOf('Keybinds : 1') -and (Txt).IndexOf('HudClock : 1') -lt (Txt).IndexOf('Keybinds : 1') -and -not (Txt).Contains('ModManagerOrphan')) 'deploy -Scenario update: their mods.txt lines above Keybinds (v2 story 13: WhistleMute off), the orphan fixture not in mods.txt' (Txt)
            # v2 story 19: ModManagerOrphan is laid out and recorded alone in installed.txt (header, one record per file with its SHA-256)
            $it = Join-Path $win64 'ue4ss\NucleusData\installed.txt'
            $orphJson = Join-Path $mods 'ModManagerOrphan\mod.json'
            $itLines = if (Test-Path $it) { @(Get-Content $it) } else { @() }
            Ok ((Test-Path $orphJson) -and $itLines.Count -eq 2 -and $itLines[0] -eq "nucleus-installed`t1" -and $itLines[1] -eq ("ModManagerOrphan`t" + (Get-FileHash $orphJson -Algorithm SHA256).Hash.ToLowerInvariant() + "`tNuclearNightmare\Binaries\Win64\ue4ss\Mods\ModManagerOrphan\mod.json")) 'deploy -Scenario update: ModManagerOrphan recorded in installed.txt' ($itLines -join '|')
            # v2 story 28: the panel cases: installed 0.9.0 for the copy's game; the catalog's one version for another build
            $pn = foreach ($c in @(@('Ahead', '0.8.0'), @('Even', '0.9.0'), @('Held', '1.0.0'))) {
                $j = Get-Content (Join-Path $mods "Panel$($c[0])\mod.json") -Raw | ConvertFrom-Json
                $p = @($ixg.packages | Where-Object id -eq "nuclearnightmare-community.panel-$($c[0].ToLowerInvariant())")[0]
                $j.version -eq '0.9.0' -and $j.game.build -eq '27470737' -and $j.dependsOn[0].version -eq '>=0.34.0' -and $p.versions[0].version -eq $c[1] -and $p.versions[0].game.build -ne '27470737' -and -not $p.versions[0].game.unverified -and $p.versions[0].dependsOn[0].version -eq '>=0.1.0' -and (Txt) -match "Panel$($c[0]) : 1`r`n"
            }
            Ok (@($pn).Count -eq 3 -and $pn -notcontains $false) 'deploy -Scenario update: the panel cases (installed values differ from the catalog''s)'
            # v2 story 9: -Scenario layout deploys the same (the update fixture), with its own scenario.txt
            Remove-Item (Join-Path $mods 'HudClock'), (Join-Path $mods 'WhistleMute') -Recurse -Force
            [IO.File]::WriteAllText($modsTxt, ((Txt) -replace "(HudClock|WhistleMute|PanelAhead|PanelEven|PanelHeld) : [01]`r`n", ''))
            $d = Deploy @('-Test', '-Scenario', 'layout')
            Ok ($d.Code -eq 1 -and $d.Out -match 'the layout scenario runs only in the VM') 'deploy -Scenario layout without -Staged: refused' $d.Out
            $d = Deploy @('-Test', '-Scenario', 'layout', '-Staged')
            Ok ($d.Code -eq 0 -and $d.Out -match 'core 0\.34\.1 offered') 'deploy -Test -Scenario layout -Staged: installed' $d.Out
            Eq ([IO.File]::ReadAllText((Join-Path $mods 'ModManagerDriver\Scripts\scenario.txt'))) 'layout' 'deploy -Scenario layout: scenario.txt'
            Ok ((Test-Path (Join-Path $mods 'ModManagerDriver\fixture\index.json')) -and (Test-Path (Join-Path $mods 'HudClock\Scripts\old-0.3.0.txt')) -and (Test-Path (Join-Path $mods 'WhistleMute\Scripts\main.lua'))) 'deploy -Scenario layout: the update fixture'
            Ok (-not (Test-Path (Join-Path $mods 'ModManagerDriver\fixture\site\icon-hud-clock.png'))) 'deploy -Scenario layout: no icons in its fixture'
            # v2 story 12: -Scenario icons: the same fixture with icons drawn at deploy time, IconMismatch, the hold file
            Remove-Item (Join-Path $mods 'HudClock'), (Join-Path $mods 'WhistleMute') -Recurse -Force
            [IO.File]::WriteAllText($modsTxt, ((Txt) -replace "HudClock : 1`r`nWhistleMute : 1`r`n", ''))
            $d = Deploy @('-Test', '-Scenario', 'icons')
            Ok ($d.Code -eq 1 -and $d.Out -match 'the icons scenario runs only in the VM') 'deploy -Scenario icons without -Staged: refused' $d.Out
            $d = Deploy @('-Test', '-Scenario', 'icons', '-Staged')
            Ok ($d.Code -eq 0 -and $d.Out -match 'core 0\.34\.1 offered') 'deploy -Test -Scenario icons -Staged: installed' $d.Out
            Eq ([IO.File]::ReadAllText((Join-Path $mods 'ModManagerDriver\Scripts\scenario.txt'))) 'icons' 'deploy -Scenario icons: scenario.txt'
            $fx = Join-Path $mods 'ModManagerDriver\fixture'
            Eq (Names (Join-Path $fx 'site')) ("hud-clock-0.3.0.zip,hud-clock-0.3.1.zip,icon-hud-clock.png,icon-mismatch-0.1.0.zip,icon-mismatch.png,icon-waypoints.png,icon-whistle-mute.png,nucleus-0.34.1.zip,waypoints-$wpv.zip,whistle-mute-$wmv.zip") 'deploy -Scenario icons: the zips and the drawn icons'
            Ok (Test-Path (Join-Path $fx 'hold-hud-clock.txt')) 'deploy -Scenario icons: the hold file for HUD Clock''s icon'
            $ix = Get-Content (Join-Path $fx 'index.json') -Raw | ConvertFrom-Json
            $map = Get-Content (Join-Path $fx 'map.json') -Raw | ConvertFrom-Json -AsHashtable
            function IconOf($id) { $p = @($ix.packages | Where-Object id -eq $id)[0]; if ($p) { $p.versions[0].icon } }
            $sha = { param($f) (Get-FileHash (Join-Path $fx "site\$f")).Hash.ToLowerInvariant() }
            $hcI, $wpI, $wmI, $imI = (IconOf 'nuclearnightmare-community.hud-clock'), (IconOf 'nuclearnightmare-community.waypoints'), (IconOf 'nuclearnightmare-community.whistle-mute'), (IconOf 'nuclearnightmare-community.icon-mismatch')
            Ok ($hcI.sha256 -eq (& $sha 'icon-hud-clock.png') -and $wpI.sha256 -eq (& $sha 'icon-waypoints.png') -and $wmI.sha256 -eq (& $sha 'icon-whistle-mute.png')) 'deploy -Scenario icons: HUD Clock 0.3.1, Waypoints and WhistleMute name their served PNGs'
            Ok ($imI.sha256 -ne $wpI.sha256 -and $imI.sha256 -ne $hcI.sha256 -and $imI.size -eq (Get-Item (Join-Path $fx 'site\icon-mismatch.png')).Length -and (& $sha 'icon-mismatch.png') -ne $imI.sha256) 'deploy -Scenario icons: IconMismatch is served other bytes of the same size'
            Ok ($null -eq (IconOf 'nuclearnightmare-community.nucleus') -and $null -eq @(@($ix.packages | Where-Object id -eq 'nuclearnightmare-community.hud-clock')[0].versions)[1].icon) 'deploy -Scenario icons: core and HUD Clock 0.3.0 have no icon'
            Ok ($map[$hcI.url].holdFile -eq 'hold-hud-clock.txt' -and $map[$hcI.url].file -eq 'site/icon-hud-clock.png' -and $map[$imI.url].file -eq 'site/icon-mismatch.png') 'deploy -Scenario icons: the transport map holds HUD Clock''s icon'
            $png = [IO.File]::ReadAllBytes((Join-Path $fx 'site\icon-hud-clock.png'))
            Ok ($png[0] -eq 137 -and $png[1] -eq 80 -and [BitConverter]::ToInt32([byte[]]($png[19], $png[18], $png[17], $png[16]), 0) -eq 128) 'deploy -Scenario icons: a 128x128 PNG drawn for HUD Clock'
            # A later deploy (another scenario) leaves the real mods' folders alone; the driver's fixture goes with the driver.
            Remove-Item (Join-Path $mods 'HudClock'), (Join-Path $mods 'WhistleMute') -Recurse -Force
            [IO.File]::WriteAllText($modsTxt, ((Txt) -replace "HudClock : 1`r`nWhistleMute : 1`r`n", ''))
            # v2 story 11: -Scenario pause: HudClock (with HudClock_P.pak), WhistleMute and Waypoints from the mod repos, on;
            # Base and Dep off; only the .disabled fixture pak; pause-keep.txt names the driver.
            $d = Deploy @('-Test', '-Scenario', 'alert')
            Ok ($d.Code -eq 1 -and $d.Out -match 'the alert scenario runs only in the VM') 'deploy -Scenario alert without -Staged: refused' $d.Out
            $d = Deploy @('-Test', '-Scenario', 'pause')
            Ok ($d.Code -eq 1 -and $d.Out -match 'the pause scenario runs only in the VM') 'deploy -Scenario pause without -Staged: refused' $d.Out
            $d = Deploy @('-Test', '-Scenario', 'pause', '-Staged')
            Ok ($d.Code -eq 0 -and $d.Out -match 'pause scenario: HudClock, WhistleMute, Waypoints installed and on') 'deploy -Test -Scenario pause -Staged: installed' $d.Out
            Eq ([IO.File]::ReadAllText((Join-Path $mods 'ModManagerDriver\Scripts\scenario.txt'))) 'pause' 'deploy -Scenario pause: scenario.txt'
            Ok ((Test-Path (Join-Path $mods 'HudClock\Scripts\main.lua')) -and (Test-Path (Join-Path $mods 'WhistleMute\Scripts\main.lua')) -and (Test-Path (Join-Path $mods 'Waypoints\mod.json')) -and
                -not (Test-Path (Join-Path $mods 'HudClock\Scripts\old-0.3.0.txt'))) 'deploy -Scenario pause: the three mods at their own versions'
            Eq (Names $paks) 'HudClock_P.pak,ModManagerPakOff_P.pak.disabled,NuclearNightmare-Windows.pak' 'deploy -Scenario pause: HudClock''s pak and only the .disabled fixture pak'
            $t = Txt
            Ok ($t -match "HudClock : 1`r`n" -and $t -match "WhistleMute : 1`r`n" -and $t -match "Waypoints : 1`r`n" -and $t -match "ModManagerBase : 0`r`n" -and $t -match "ModManagerDep : 0`r`n" -and
                $t.IndexOf('Waypoints : 1') -lt $t.IndexOf('Keybinds : 1')) 'deploy -Scenario pause: the three on, Base and Dep off, above Keybinds' $t
            Eq ([IO.File]::ReadAllText((Join-Path $mods 'ModManager\pause-keep.txt'))) "ModManagerDriver`r`n" 'deploy -Test: pause-keep.txt names the driver'
            Remove-Item (Join-Path $mods 'HudClock'), (Join-Path $mods 'WhistleMute'), (Join-Path $mods 'Waypoints'), (Join-Path $paks 'HudClock_P.pak') -Recurse -Force
            [IO.File]::WriteAllText($modsTxt, ((Txt) -replace "HudClock : 1`r`nWhistleMute : 1`r`nWaypoints : 1`r`n", ''))
            Remove-Item (Join-Path $tmp 'mods\hud-clock'), (Join-Path $tmp 'mods\whistle-mute'), (Join-Path $tmp 'mods\waypoints'), (Join-Path $tmp 'mods\Nucleus\build'), $testDllDir -Recurse -Force
        } else { Write-Host 'NOTE the update deploy cases need the workspace''s mods/hud-clock, mods/whistle-mute and mods/waypoints and minisign: skipped' }
        # Redeploy without -Test: the driver and the fixtures go.
        $d = Deploy @()
        Ok (-not (Test-Path (Join-Path $mods 'ModManager\pause-keep.txt'))) 'deploy without -Test: no pause-keep.txt (v2 story 11)'
        Ok ($d.Code -eq 0 -and -not (Test-Path (Join-Path $mods 'ModManagerDriver')) -and -not (Test-Path (Join-Path $mods 'ModManagerBare')) -and -not (Test-Path (Join-Path $mods 'ModManagerBase')) -and -not (Test-Path (Join-Path $mods 'ModManagerDep')) -and -not (Test-Path (Join-Path $mods 'ModManagerRestart'))) 'deploy without -Test removes the driver and fixtures' $d.Out
        if ($writerSrc) { Ok (-not (Test-Path (Join-Path $win64 'ue4ss\NucleusData\staged'))) 'deploy without -Test removes the apply scenario''s staged change' }
        Eq (Names $paks) 'NuclearNightmare-Windows.pak' 'deploy without -Test removes the fixture paks'
        Eq (Txt) ("Nucleus : 1`r`nModManager : 1`r`n" + $stockTxt) 'deploy without -Test: mods.txt back to one line'
    }

    # -Force without core.
    Remove-Item (Join-Path $mods 'Nucleus') -Recurse -Force
    [IO.File]::WriteAllText($modsTxt, $stockTxt)
    if ($env:NN_CI -eq '1') { Write-Host "SKIP (CI): deploy -Force -Test needs the workspace's tools/repak (build.ps1 -Fixtures)" } else {
        $d = Deploy @('-Force', '-Test', '-Scenario', 'no-core')
        Ok ($d.Code -eq 0 -and $d.Out -match 'forced: Nucleus is not installed') 'deploy -Force: warns and installs' $d.Out
    }

    # -Remove: back to exactly the stock files.
    $d = Deploy @('-Remove')
    Ok ($d.Code -eq 0 -and -not (Test-Path (Join-Path $mods 'ModManager'))) 'deploy -Remove: no Mod Manager files' $d.Out
    Eq (Txt) $stockTxt 'deploy -Remove: mods.txt byte-identical to stock'
    Ok ((Get-ChildItem $mods -Directory | ForEach-Object Name | Sort-Object) -join ',' -eq 'Keybinds') 'deploy -Remove: Mods/ holds only what was there'
    Eq (Names $paks) 'NuclearNightmare-Windows.pak' 'deploy -Remove: the fixture paks gone'
    $before = Txt
    Deploy @('-Remove') | Out-Null
    Eq (Txt) $before 'deploy -Remove twice: nothing changes'

    # ------------------------------------------------------------ run.ps1's FILES check (Get-FileState, Get-FilesLine)
    $s0 = Get-FileState $inst
    Eq (Get-FilesLine $s0 (Get-FileState $inst)) '[run.ps1] FILES unchanged' 'files: nothing changed -> unchanged'
    Ok ($s0.Paks -eq 'NuclearNightmare-Windows.pak' -and $s0.LogicMods -eq '' -and $s0.ModsTxt -match '^[0-9A-F]{64}$') 'files: the state (sha256, Paks, LogicMods)' "$($s0.ModsTxt) $($s0.Paks) $($s0.LogicMods)"
    [IO.File]::WriteAllText($modsTxt, (Txt) + ' ')
    Ok ((Get-FilesLine $s0 (Get-FileState $inst)) -match '^\[run\.ps1\] FILES changed: mods\.txt sha256 [0-9A-F]{64} -> [0-9A-F]{64}$') 'files: a mods.txt byte -> changed: mods.txt'
    [IO.File]::WriteAllText($modsTxt, $before)
    Set-Content (Join-Path $paks 'New_P.pak') 'x'
    Eq (Get-FilesLine $s0 (Get-FileState $inst)) '[run.ps1] FILES changed: Paks added New_P.pak' 'files: a pak added in Paks -> changed'
    Move-Item (Join-Path $paks 'New_P.pak') (Join-Path $paks 'LogicMods\New.pak')
    Eq (Get-FilesLine $s0 (Get-FileState $inst)) '[run.ps1] FILES changed: LogicMods added New.pak' 'files: a pak added in LogicMods -> changed'
    $s1 = Get-FileState $inst
    Remove-Item (Join-Path $paks 'LogicMods\New.pak')
    Eq (Get-FilesLine $s1 (Get-FileState $inst)) '[run.ps1] FILES changed: LogicMods removed New.pak' 'files: a pak removed in LogicMods -> changed'
    Rename-Item (Join-Path $paks 'NuclearNightmare-Windows.pak') 'NuclearNightmare-Windows.pak.disabled'
    Eq (Get-FilesLine $s0 (Get-FileState $inst)) '[run.ps1] FILES changed: Paks removed NuclearNightmare-Windows.pak added NuclearNightmare-Windows.pak.disabled' 'files: a rename in Paks -> changed'
    Eq (Get-FilesLine $null $s0) '[run.ps1] FILES not recorded' 'files: no state before -> not recorded'
    Eq (Get-FilesLine $s0 $null) '[run.ps1] FILES not recorded' 'files: no state after -> not recorded'
} finally {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ("deploy_test: {0} passed, {1} failed" -f $script:passed, $script:failed)
exit $(if ($script:failed) { 1 } else { 0 })
