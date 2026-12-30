<#
.SYNOPSIS
  Unit tests for check.ps1: synthetic UE4SS.log files, in the format the pinned UE4SS writes, for every scenario, each
  passing as written and failing after one targeted change. Proves the patterns, not the game.
.EXAMPLE
  pwsh -NoProfile -File test/unit/check_test.ps1
#>
$ErrorActionPreference = 'Stop'
$repo = Split-Path (Split-Path $PSScriptRoot)
# Scripts/need.lua's runtime need (connect's need, the READY line); generated from mod.json's dependsOn
$NEEDV = [regex]::Match((Get-Content (Join-Path $repo 'Scripts\need.lua') -Raw), 'need\s*=\s*"([^"]+)"').Groups[1].Value
$check = Join-Path $repo 'check.ps1'
$script:passed = 0; $script:failed = 0
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("mod-manager-check-test-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory $tmp | Out-Null
$coreManifest = Join-Path $tmp 'nucleus-mod.json'
Set-Content $coreManifest '{ "id": "nuclearnightmare-community.nucleus", "name": "Nucleus", "version": "0.8.0", "scope": "client", "game": { "version": "V8.2.3", "build": "26601774" }, "dependsOn": [] }'

# v2 story 4: a made-up catalog index naming the browse scenario's packages (check.ps1 -CatalogIndex)
$catalogIndex = Join-Path $tmp 'index.json'
Set-Content $catalogIndex ('{ "packages": [ ' + ((@('nucleus|Nucleus (Mod Core)|Nucleus', 'mod-manager|Mod Manager|ModManager', 'hud-clock|HUD Clock|HudClock', 'waypoints|Map Waypoints+|Waypoints', 'whistle-mute|Whistle Emote Mute|WhistleMute') |
    ForEach-Object { $i, $n, $f = $_ -split '\|'; '{ "id": "nuclearnightmare-community.' + $i + '", "name": "' + $f + '", "displayName": "' + $n + '" }' }) -join ', ') + ' ] }')

# UI design system story 29: the VM screen run's two screenshots (check.ps1 -ShotDir)
$script:screenShots = Join-Path $tmp 'sshots'
New-Item -ItemType Directory -Force $script:screenShots | Out-Null
foreach ($sh in 'mm-need-met', 'mm-need-unmet', 'mm-cb-tick-hover', 'mm-cb-tick-away', 'mm-row-empty', 'mm-row-gap', 'mm-cfg-theme', 'mm-more', 'mm-more-polar-night', 'mm-pending', 'mm-cfg-off-rest-polar-night', 'mm-cfg-off-hover-polar-night', 'mm-cfg-off-rest-nightmare', 'mm-cfg-off-hover-nightmare') { Set-Content (Join-Path $script:screenShots "sp-$sh.png") 'png' }

$script:t = 0
function L([string] $tag, [string] $msg) { $script:t++; "[2026-11-14 01:00:{0:D2}.{1:D7}] [Lua] [$tag] $msg" -f [int]($script:t / 1000 % 60), $script:t }
function U([string] $msg) { $script:t++; "[2026-11-14 01:00:00.{0:D7}] $msg" -f $script:t }

function Run([string[]] $log, [string] $scenario, [string] $target = 'host') {
    $p = Join-Path $tmp "$scenario-$([guid]::NewGuid().ToString('N').Substring(0, 6)).log"
    Set-Content $p $log
    # v2 story 14: browse judges its screenshots too ($script:browseShots, set before the browse cases)
    $extra = if ($scenario -eq 'browse' -and $script:browseShots) { @('-ShotDir', $script:browseShots) } else { @() }
    # UI design system story 29: a VM screen run judges its two screenshots ($script:screenShots)
    if ($scenario -eq 'screen') { $extra = @('-ShotDir', $script:screenShots) }
    $out = & pwsh -NoProfile -NonInteractive -File $check -Log $p -Scenario $scenario -Target $target -CoreManifest $coreManifest -CatalogIndex $catalogIndex @extra 2>&1 | Out-String
    return @{ Code = $LASTEXITCODE; Out = $out }
}
function Expect([string[]] $log, [string] $scenario, [int] $code, [string] $name, [string] $mustSay, [string] $target = 'host') {
    $r = Run $log $scenario $target
    $ok = $r.Code -eq $code -and (-not $mustSay -or $r.Out -match $mustSay)
    if ($ok) { $script:passed++ } else { $script:failed++; Write-Host "FAIL $name (exit $($r.Code), want $code)"; Write-Host ($r.Out -split "`n" | Where-Object { $_ -match 'FAIL|warn' } | Out-String) }
}

$D = 'ModManagerDriver'; $M = 'ModManager'
$LONG = 'ModManagerLong ' + ('W' * 49)
function Start-Log { @(
    (U "Starting Lua mod 'Nucleus'"), (L 'Nucleus' 'READY version=0.8.0 native=0.8.0 ue4ss=v3.0.1-1181-g83330635 boot=1'),
    (U "Starting Lua mod '$D'"), (U "Starting Lua mod '$M'")) }
$MV = (Get-Content (Join-Path $repo 'mod.json') -Raw | ConvertFrom-Json).version # check.ps1 expects the Mod Manager's own version
# Story 12: each ROW ends with the scope (from the icon's texture) and its tooltip (UI design system story 4: no
# Configure RUNS ON line, need or build any more: Configure shows only the settings).
$SW = @{
    'host'      = "Host Only - Only the host needs it; players who join don't"
    'client'    = 'Just You - Works on its own, whether you host or join'
    'host-plus' = 'Host, Players Optional - The host needs it; players who have it get more'
    'both'      = 'Host and Players - The host and every player need it'
    'unknown'   = "Unknown - This mod doesn't say where it runs"
}
function Sc([string] $s) { " | scope=$s | stip=$($SW[$s])" }
# story 4: a row's name is cut with an ellipsis past 32 characters
$LONGROW = $LONG.Substring(0, 31) + [char]0x2026
$rowLines = @(
    ("ROW Nucleus | 0.8.0 | toggle=lock | box=none | gear=dim | status=0 | icons=-" + (Sc 'client'))
    ("ROW Mod Manager | $MV | toggle=lock | box=none | gear=dim | status=0 | icons=-" + (Sc 'client'))
    ("ROW Mod Manager Base | 1.0.0 | toggle=on | box=live | gear=dim | status=0 | icons=-" + (Sc 'host'))
    ("ROW Mod Manager Dep | 1.0.0 | toggle=on | box=live | gear=dim | status=0 | icons=-" + (Sc 'both'))
    ("ROW ModManagerBare | - | toggle=off | box=live | gear=dim | status=0 | icons=-" + (Sc 'unknown'))
    ("ROW ModManagerDriver | - | toggle=on | box=live | gear=dim | status=0 | icons=-" + (Sc 'unknown'))
    ("ROW ModManagerFixture | 9.9.9 | toggle=off | box=live | gear=lit | status=1 | icons=warning" + (Sc 'unknown'))
    ("ROW $LONGROW | 1.0.0 | toggle=off | box=live | gear=dim | status=0 | icons=-" + (Sc 'host-plus'))
    ("ROW ModManagerPak | Unmanaged | toggle=on | box=fixed | gear=dim | status=0 | icons=-" + (Sc 'unknown'))
    ("ROW ModManagerPakOff | Unmanaged | toggle=off | box=fixed | gear=dim | status=0 | icons=-" + (Sc 'unknown'))
)
$DOT = [char]0xB7
$statusLines = @(
    'STATUS Nucleus none | ', 'STATUS ModManager none | ', 'STATUS ModManagerBase none | ', 'STATUS ModManagerDep none | ', 'STATUS ModManagerBare none | ',
    "STATUS ModManagerFixture build,dep | Made for game V0.0.0 (build 1). This game: V8.2.3 (build -). / Needs nuclearnightmare-community.mod-manager-missing 1.0.0 or later $DOT not installed / Needs Mod Manager Base 2.0.0 or later $DOT you have 1.0.0"
)
# UI design system story 4: the audits the screen scenario asks for, each with faults=0
$auditLines = @('AUDIT mm-main done elements=96 faults=0', 'AUDIT mm-configure/main done elements=96 faults=0', 'AUDIT mm-configure/configure done elements=40 faults=0')
$toggleOks = @('TGROWS x', 'TXT0 x', 'TGLIVE x', 'TGSTART x', 'TGDEPOFF x', 'TGNOCONFIRM x', 'TGDEPICON x', 'PENDINGUI x', 'STATEOFF x', 'CARDFIT2 x', 'TGDEPON x',
    'TGDEPON2 x', 'PENDINGOFF x', 'STATEON x', 'CONFIRMTEXT x', 'CONFIRMWAIT x', 'CONFIRMBACK x', 'CONFIRMCLOSED x', 'CONFIRMOFF x', 'TGBASEICON x', 'DEPICON x', 'NEEDMET x', 'NEEDUNMET x',
    'PENDINGUI2 x', 'CONFIRMFOCUS x', 'TGCONFBTNS x', 'TGCONFFOCUS x', 'TGCONFHINTS x', 'STATEBASE x', 'PAKFIXED x', 'LOCKPANEL x')
$settingOks = @('SETKINDS x', 'SETBY x', 'SETRO x', 'SETMARK x', 'SETFILE x', 'RESTARTICON x', 'SETNOMSG x', 'CFGTITLE x', 'CFGTITLE2 x', 'CFGHINTS x', 'CFGSIZE x',
    'CFGMARK x', 'CFGRESET x')
function Screen-Log([string[]] $rows = $rowLines, [string] $measure = 'MEASURE name width=300.0 cut=true right=700.0 verLeft=712.0 verRight=760.0 rowRight=1100.0 listRight=1200.0 rowH=38.0 ver=1.0.0',
    [string[]] $audits = $auditLines,
    [string[]] $fixed = @(), [string] $files = '[run.ps1] FILES changed: mods.txt sha256 AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA -> BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB', [string] $cardfit = 'OK CARDFIT the title, header and list are inside the card (true) and the list ends 72.0 units above BACK''s top',
    [string] $run = '[run.ps1] RUN game exited (crash?)', [switch] $quitBeforeEnd,
    [string] $gearlook = 'OK GEARLOOK 1 Nucleus looks dim (offers dim)', [int[]] $popin = @(1, 2, 3, 4), [int[]] $hiddenFirst = @(2, 3, 4)) {
    $l = (Start-Log) + @(
        (L $D 'SCENARIO screen'), (L $D 'LOADED 7 steps'),
        (L $M 'CONNECT ok Nucleus 0.8.0 (pong 0.8.0 boot=1)'), (L $M "READY entry=manage need=$NEEDV"),
        (L $D 'ENTRY menu1 text=MANAGE MODS above=OPTIONS below=QUIT'),
        (L $D 'OK ENTRYPOS menu1 between OPTIONS (UI_Button_Master_2) and QUIT (UI_Button_Master_3)'), (L $D 'OK ENTRYLOOK menu1 style x / x font y / y (the options style)'),
        (L $M 'MOD 1 Nucleus | Nucleus | 0.8.0 | locked | settings=no | need=- | build=V8.2.3 26601774'))
    foreach ($s in $statusLines) { $l += L $M $s }
    $l += @((L $M 'OPEN rows=10 total=10 lang=en game=V8.2.3 build=- us=4000'),
        (L $D 'OK OPEN first the MOD MANAGER window opened from the entry'), (L $D 'OK TITLE first the window''s title reads MOD MANAGER (MOD MANAGER)'))
    # core story 39: no focus chip after the mouse open, then the chip on Base's checkbox, then its gear
    $l += L $D 'OK CHIP open after a mouse click on the entry: focus on r1.cfg, no focus chip (nil)'
    $l += L $D 'OK CHIP tg Base''s row 3: the focused tg shows the focus chip (MaterialInstanceDynamic parent M_NN_CinematicSelection base 0.1529,0.6654,0.8469 scale 1.29 content 0.78), the cfg doesn''t (? parent ? base nil,nil,nil scale 1.0 content 1.0)'
    $l += L $D 'OK CHIP cfg Base''s row 3: the focused cfg shows the focus chip (MaterialInstanceDynamic parent M_NN_CinematicSelection base 0.1529,0.6654,0.8469 scale 1.29 content 0.78), the tg doesn''t (? parent ? base nil,nil,nil scale 1.0 content 1.0)'
    # story 11: the first toggle, before any Configure
    $l += L $D 'OK TGFIRSTCOLD x'
    $l += L $D 'OK TGFIRSTFOCUS Dep''s checkbox (row 4) holds the keyboard focus (focus on row 4)'
    $l += L $M 'TOGGLE ModManagerDep off'
    $l += L $M 'STATUS ModManagerDep restart | TURNS OFF AFTER A RESTART'
    $l += L $D 'OK TGFIRST ENTER on Dep''s checkbox: '': 0'', box off, icons restart, banner and RESTART NOW true, 1.2 s after the key (at most 10)'
    # core story 42: the chip stays on Dep's checkbox after ENTER (box off), a second ENTER (box on), a third (off again)
    $l += L $D 'OK CIPROBE class true subsystem true type 0 (number) simulated false'
    $l += L $D 'OK CHIP enter1 Dep''s checkbox (row 4): focus true, the focus chip (MaterialInstanceDynamic parent M_NN_CinematicSelection base 0.1529,0.6654,0.8469 scale 1.29 content 0.78), dark inside (IconBack true visibility 3 colour 0.0052,0.007,0.0091,1.0; icon 0.96,0.97,0.94,1.0), box off (want off)'
    $l += L $M 'TOGGLE ModManagerDep on'
    $l += L $M 'STATUS ModManagerDep none | '
    $l += L $D 'OK CHIP enter2 Dep''s checkbox (row 4): focus true, the focus chip (MaterialInstanceDynamic parent M_NN_CinematicSelection base 0.1529,0.6654,0.8469 scale 1.29 content 0.78), dark inside (IconBack true visibility 3 colour 0.0052,0.007,0.0091,1.0; icon 0.96,0.97,0.94,1.0), box on (want on)'
    $l += L $M 'TOGGLE ModManagerDep off'
    $l += L $M 'STATUS ModManagerDep restart | TURNS OFF AFTER A RESTART'
    $l += L $M 'TOGGLE ModManagerDep on'
    $l += L $M 'STATUS ModManagerDep none | '
    $l += L $D 'OK TGFIRSTCLICK a mouse click turns Dep back on: mods.txt as at the start, box on, icons -, banner hidden true, 2.0 s after the click (at most 10)'
    $l += L $D 'OK ROWA A on Base''s selected row moved focus to the panel''s first button (TURN OFF), the panel shows Mod Manager Base, nothing ran'
    $l += L $D 'OK ROWAB B (Escape) in the panel returned focus to Base''s row'
    $l += L $D 'OK ROWLEFT Left from Base''s name reached the row''s box'
    $l += L $D 'OK ROWTILE a click on Mod Manager Dep''s tile selected its row: the panel followed from Mod Manager Base to Mod Manager Dep'
    $l += L $D 'OK ROWVER a click on Mod Manager Base''s version selected its row: the panel followed from Mod Manager Dep to Mod Manager Base'
    $l += L $D 'OK ROWEMPTY a click on Mod Manager Dep''s empty part selected its row: the panel followed from Mod Manager Base to Mod Manager Dep'
    $l += L $D 'OK ROWGAP the selection bar (drawn) clears the row''s checkbox by 10.0 units (more than 0, core LSGAP)'
    $l += L $D 'OK MORE_SHOWN Nucleus''s panel (Nucleus (Mod Core)) shows the ...more button under its cut description (2 lines)'
    $l += L $D 'OK MORE ...more opened the confirm with the whole description (400 characters, the panel shows 120)'
    $l += L $D 'OK MOREONE the box has one button, CLOSE (buttons shown 1, cancel hidden)'
    $l += L $D 'OK MORECLOSE CLOSE closed the box and focus is back on ...more (focus true)'
    $l += L $D 'OK MOREESC Escape closed the box and focus is back on ...more (focus true)'
    $l += L $D 'OK MORE_SHOWNPN Nucleus''s panel (Nucleus (Mod Core)) shows the ...more button under its cut description (2 lines)'
    $l += L $D 'OK MOREPN ...more opened the confirm with the whole description (400 characters, the panel shows 120)'
    $l += L $D 'OK MOREONEPN the box has one button, CLOSE (buttons shown 1, cancel hidden)'
    $l += L $D 'OK MORECLOSEPN CLOSE closed the box and focus is back on ...more (focus true)'
    $l += L $D 'OK MOREESCPN Escape closed the box and focus is back on ...more (focus true)'
    $l += L $D 'OK THLABELS to the other the Theme options read: Auto, Nightmare, Polar Night (Auto, Nightmare, Polar Night)'
    $l += L $D 'OK ROWCB a mouse click on Dep''s row checkbox turned Dep off (state Off after restart, icons restart); the click selected Dep''s row (the panel shows Mod Manager Dep)'
    $l += L $D 'OK ROWCBFOCUS after the refresh the keyboard focus is on row 5 (Dep is row 5), the panel shows Mod Manager Dep'
    $l += L $M 'TOGGLE ModManagerDep off'
    $l += L $M 'TOGGLE ModManagerDep on'
    $l += L $D 'OK CBHOVER the tick under the pointer (hovered true) reads on the hover face: 4.61:1 (icon 1.000,1.000,1.000,1.00 on Hovered face 0.631,0.058,0.042,1.00)'
    $l += L $D 'OK CBAWAY the tick with the pointer gone (hovered false) reads on the normal face: 3.69:1 (icon 0.631,0.058,0.042,1.00 on Normal face 0.012,0.014,0.017,1.00)'
    $l += L $D 'OK THINPUT_OPEN story 24 check'
    $l += L $D 'OK THINPUT_THEME story 24 check'
    $l += L $D 'OK THINPUT_LIST story 24 check'
    $l += L $D 'OK THINPUT_POINT story 24 check'
    $l += L $D 'OK THINPUT_HOVER story 24 check'
    $l += L $D 'OK THINPUT_CLICK story 24 check'
    $l += L $D 'OK THINPUT_RESTORE story 24 check'
    $l += L $D 'OK THINPUT_CLOSED story 24 check'
    $l += L $D 'OK THINPUT_CONTROL story 24 check'
    $l += L $D 'OK THINPUT_RESTORED story 24 check'
    $l += L $D 'OK PANELBOUND_KEEP story 26 check'
    $l += L $D 'OK PANELBOUND_OPEN story 26 check'
    $l += L $D 'OK CHIP backoff Dep''s checkbox after the mouse click: IconBack true visibility 1 (want 1, Collapsed)'
    $l += L $M 'CONFIGURE 1 Nucleus'
    foreach ($r in $rows) { $l += L $D $r }
    $l += L $D 'GEARLOOK 2 skipped (focused)'
    $l += L $D 'OK GEARLOOK 7 ModManagerFixture looks lit (offers lit)'
    if ($gearlook) { $l += L $D $gearlook }
    $l += L $D $measure
    $l += L $D 'OK MEASURECUT the long name''s desired width 820.5 is over its column''s 680.0'
    $l += L $D 'OK MEASUREEDGE x'
    $l += L $D 'OK ROWHEIGHT x'
    $l += L $D 'OK MEASUREALIGN x'
    if ($cardfit) { $l += L $D $cardfit }
    $l += L $D 'TOGGLE begin'
    $l += L $M 'TOGGLE ModManagerDep off'
    $l += L $M 'STATUS ModManagerDep restart | TURNS OFF AFTER A RESTART'
    $l += L $M 'TOGGLE ModManagerDep on'
    $l += L $M 'STATUS ModManagerDep none | '
    $l += L $M 'CONFIRM ModManagerBase needed by 1'
    $l += L $M 'CONFIRM ModManagerBase cancelled'
    $l += L $M 'CONFIRM ModManagerBase needed by 1'
    $l += L $M 'TOGGLE ModManagerBase off'
    $l += L $M 'STATUS ModManagerBase restart | TURNS OFF AFTER A RESTART'
    $l += L $M "STATUS ModManagerDep dep | Needs Mod Manager Base $DOT turned off"
    foreach ($ok in $toggleOks) { $l += L $D "OK $ok" }
    $l += L $D 'FIXED begin'
    foreach ($i in $fixed) { $l += $i }
    $l += L $D 'FIXED end'
    $l += L $D 'OK FIXEDINERT the lock and the pak''s box changed nothing (rows the same: true, mods.txt the same, main window on top)'
    $l += L $M 'CONFIGURE 7 ModManagerFixture'
    foreach ($ok in 'CFGTOP x', 'CFGDATA fixture: no version, need, build, RUNS ON or problem lines; the note line CHANGES APPLY AT ONCE.') { $l += L $D "OK $ok" }
    foreach ($s in 'flag=true', 'mode=two', 'example=7', 'later=true', 'mode=one') { $l += L $M "SET ModManagerFixture $s" }
    foreach ($ok in $settingOks) { $l += L $D "OK $ok" }
    foreach ($a in $audits) { $l += L $M $a }
    # core story 35: the pop-in sampler's checks and the two extra round trips
    foreach ($k in $popin) { $l += L $D "OK NOPOPIN menu$k no frame drew the column without the MANAGE MODS entry (0 of 40 visible frames did, 0 unreadable; entry in a drawn column: true)" }
    foreach ($k in $hiddenFirst) { $l += L $D "OK HIDDENFIRST menu$k the column was hidden (frame 2) on or before Overlay_0 was first drawn (frame 15)" }
    foreach ($ok in 'ENTRYUP3 x', 'ENTRYPOS menu3 x', 'ENTRYLOOK menu3 x', 'ENTRYUP4 x', 'ENTRYPOS menu4 x', 'ENTRYLOOK menu4 x') { $l += L $D "OK $ok" }
    foreach ($ok in 'CFGCLOSE x', 'CFGDIM x', 'CFGDIMINERT x', 'CFGDIMDRAW polar-night x', 'CFGDIMDRAW nightmare x', 'BLOCKEDGEAR x', 'BLOCKED x', 'CFGCLOSE2 x', 'CLOSEMAIN x', 'MENUBACK x', 'ENTRYUP2 x', 'ENTRYPOS menu2 x',
            'ENTRYLOOK menu2 x', 'OPEN after the match x', 'SAME x', 'NOQUIT x', 'QUITPOINT x') {
        $l += L $D "OK $ok"
    }
    # v2 story 18: SAVE PROBLEM REPORT
    foreach ($ok in 'REPORTBTN x', 'REPORTMSG x', 'REPORTFILE x', 'REPORTSECT x', 'REPORTCRASH x', 'REPORTCRASHPICK x', 'REPORTPREV x', 'REPORTPRIVACY x', 'REPORTPROFILE x', 'REPORTMASK x', 'REPORTNAMES x') {
        $l += L $D "OK $ok"
    }
    $l += L $M 'REPORT saved NN-problem-report-20261219-120000.txt where=desktop bytes=24680'
    $l += L $M 'OPEN rows=10 total=10 lang=en game=V8.2.3 build=- us=3000'
    if ($quitBeforeEnd) { $l += L $D 'CLICK QUIT at (1000,600)' }
    $l += L $D 'END result=PASS checks=120 failures=0'
    if (-not $quitBeforeEnd) { $l += L $D 'CLICK QUIT at (1000,600)' }
    if ($run) { $l += $run }
    if ($files) { $l += $files }
    return $l
}

# ---------------------------------------------------------------- screen
$good = Screen-Log
Expect $good 'screen' 0 'screen: passes' 'All checks passed'
Expect $good 'screen' 0 'vm screen: passes' 'All checks passed' 'vm'
# UI design system story 29: a VM screen run without the tick screenshots (or with an earlier run's) fails; a host run
# doesn't judge them
$keepShots = $script:screenShots
$script:screenShots = Join-Path $tmp 'sshots-none'
New-Item -ItemType Directory -Force $script:screenShots | Out-Null
Set-Content (Join-Path $script:screenShots 'sp-mm-cb-tick-hover.png') 'png'
Set-Content (Join-Path $script:screenShots 'sp-mm-pending.png') 'png'
Expect $good 'screen' 1 'vm screen: no sp-mm-cb-tick-away screenshot fails (story 29)' 'FAIL: screenshot sp-mm-cb-tick-away.png' 'vm'
Expect $good 'screen' 0 'host screen: the tick screenshots are not judged (story 29)' 'All checks passed'
Set-Content (Join-Path $script:screenShots 'sp-mm-cb-tick-away.png') 'png'
(Get-Item (Join-Path $script:screenShots 'sp-mm-cb-tick-away.png')).LastWriteTime = (Get-Date).AddDays(-1)
Expect $good 'screen' 1 'vm screen: an earlier run''s tick screenshot fails (story 29)' 'sp-mm-cb-tick-away.png is older than the log' 'vm'
$script:screenShots = $keepShots
Expect (Screen-Log -files '[run.ps1] FILES unchanged') 'screen' 0 'screen: mods.txt unchanged passes too'
# 0.1.1: core's card WARN fails by name; CARDFIT is required.
$cardWarn = L $M "WARN window 'main': its content (2219 x 1031) is larger than the viewport allows; the card is clamped to 2267 x 1016"
Expect ($good + $cardWarn) 'screen' 1 'screen: the card clamp WARN fails' 'FAIL: .*the card is clamped'
Expect ($good + $cardWarn) 'screen' 1 'vm screen: the card clamp WARN fails' 'FAIL: .*the card is clamped' 'vm'
Expect ($good + (L $M "WARN window 'configure': its content (900 x 1100) is larger than the viewport allows; the card is clamped to 948 x 1016")) 'screen' 1 'screen: the Configure card WARN fails' 'FAIL: .*the card is clamped'
Expect (Screen-Log -cardfit '') 'screen' 1 'screen: no CARDFIT fails' 'FAIL: .*OK CARDFIT'
# core story 35: every menu judged for pop-in; a pop-in or core's column cap WARN fails.
Expect (Screen-Log -popin 1, 2, 4) 'screen' 1 'screen: no NOPOPIN menu3 fails' 'FAIL: .*OK NOPOPIN menu3'
Expect (Screen-Log -hiddenFirst 2, 4) 'screen' 1 'screen: no HIDDENFIRST menu3 fails' 'FAIL: .*OK HIDDENFIRST menu3'
Expect ($good + (L $D 'FAIL NOPOPIN menu2 no frame drew the column without the MANAGE MODS entry (12 of 40 visible frames did)')) 'screen' 1 'screen: a pop-in fails' 'FAIL: !.*FAIL '
$capWarn = L $M 'WARN ui menu entry: the menu column of MainMenu_C_2147466039 was still hidden 2.0 s after the menu appeared, waiting for Other; shown anyway'
Expect ($good + $capWarn) 'screen' 1 'screen: the column cap WARN fails by name' 'FAIL: .*column.*still hidden'
Expect ($good + $capWarn) 'screen' 1 'vm screen: the column cap WARN fails by name' 'FAIL: .*column.*still hidden' 'vm'
# story 10: at least one gear's look judged; a failed look fails.
Expect ($good + (L $D 'FAIL GEARLOOK 1 Nucleus looks lit (offers dim)')) 'screen' 1 'screen: a failed GEARLOOK fails' 'FAIL: !.*FAIL '
Expect (Screen-Log -cardfit 'FAIL CARDFIT the title, header and list are inside the card (false) and the list ends -20.0 units above BACK''s top') 'screen' 1 'screen: a failed CARDFIT fails' 'FAIL: .*OK CARDFIT'
# Other installed mods may sit between the expected rows.
Expect (Screen-Log -rows (@($rowLines[0], $rowLines[1], ('ROW Clock | 0.1.0 | toggle=on | box=live | gear=lit | status=0 | icons=-' + (Sc 'client'))) + $rowLines[2..9])) 'screen' 0 'screen: another mod between them is fine' 'All checks passed'
Expect (Screen-Log -rows $rowLines[0..8]) 'screen' 1 'screen: a missing row (PakOff) fails' 'ModManagerPakOff .*found 0'
Expect (Screen-Log -rows ($rowLines + $rowLines[4])) 'screen' 1 'screen: a row twice fails' 'found 2'
Expect (Screen-Log -rows (@($rowLines[1], $rowLines[0]) + $rowLines[2..9])) 'screen' 1 'screen: Nucleus after Mod Manager fails' 'out of order'
function Swap([int] $i, [string] $from, [string] $to) { $r = @($rowLines); $r[$i] = $r[$i] -replace $from, $to; return , $r }
Expect (Screen-Log -rows (Swap 6 'toggle=off' 'toggle=on')) 'screen' 1 'screen: the fixture on fails' 'got 9.9.9 \| toggle=on'
Expect (Screen-Log -rows (Swap 6 'gear=lit' 'gear=dim')) 'screen' 1 'screen: the fixture gear dimmed fails'
Expect (Screen-Log -rows (Swap 1 'gear=dim' 'gear=?')) 'screen' 1 'screen: an unknown gear (Configure showed neither line) fails' 'FAIL: ROW Mod Manager \| .*got .*gear=\?'
Expect (Screen-Log -rows (Swap 7 ([regex]::Escape($LONGROW)) $LONG)) 'screen' 1 'screen: the Long name not cut fails (story 4)' 'found 0'
Expect (Screen-Log -rows (Swap 8 'status=0 \| icons=-' 'status=1 | icons=warning')) 'screen' 1 'screen: a status icon on the pak fails' 'ModManagerPak \|'
Expect (Screen-Log -rows (Swap 6 'status=1 \| icons=warning' 'status=0 | icons=-')) 'screen' 1 'screen: the fixture without its icons fails' 'ModManagerFixture'
Expect (Screen-Log -rows (Swap 2 'status=0 \| icons=-' 'status=1 | icons=warning')) 'screen' 1 'screen: an icon on Base fails' 'Mod Manager Base'
Expect (Screen-Log -rows (Swap 3 'box=live' 'box=fixed')) 'screen' 1 'screen: Dep with a fixed box fails' 'Mod Manager Dep'
Expect (Screen-Log -rows (Swap 8 'box=fixed' 'box=live')) 'screen' 1 'screen: a pak with a live box fails' 'ModManagerPak \|'
Expect (Screen-Log -rows (Swap 0 'toggle=lock \| box=none' 'toggle=on | box=live')) 'screen' 1 'screen: Nucleus without the lock fails' 'ROW Nucleus'
# Story 12: the scope, its tooltip and the RUNS ON line per row.
Expect (Screen-Log -rows (Swap 2 'scope=host \|' 'scope=client |')) 'screen' 1 'screen: Base with the client icon fails' 'Mod Manager Base .*got .*scope=client'
Expect (Screen-Log -rows (Swap 6 'scope=unknown' 'scope=client')) 'screen' 1 "screen: the fixture's retired all read as a real scope fails" 'ModManagerFixture'
# Nucleus's expected scope comes from its deployed mod.json: host there expects host, and a manifest without one expects unknown.
$keepCore = $coreManifest
$coreManifest = Join-Path $tmp 'nucleus-host.json'
Set-Content $coreManifest ((Get-Content $keepCore -Raw) -replace '"scope": "client"', '"scope": "host"')
Expect (Screen-Log) 'screen' 1 "screen: Nucleus's row client while its mod.json says host fails" 'ROW Nucleus .*scope=host .*got .*scope=client'
Expect (Screen-Log -rows (Swap 0 ([regex]::Escape((Sc 'client'))) (Sc 'host'))) 'screen' 0 "screen: Nucleus's row host as its mod.json says passes" 'All checks passed'
$coreManifest = Join-Path $tmp 'nucleus-noscope.json'
Set-Content $coreManifest ((Get-Content $keepCore -Raw) -replace '"scope": "client", ', '')
Expect (Screen-Log -rows (Swap 0 ([regex]::Escape((Sc 'client'))) (Sc 'unknown'))) 'screen' 0 "screen: no scope in Nucleus's mod.json expects unknown" 'All checks passed'
$coreManifest = $keepCore
Expect (Screen-Log -rows (Swap 7 'scope=host-plus' 'scope=host')) 'screen' 1 'screen: Long as host fails' 'ModManagerLong'
Expect (Screen-Log -rows (Swap 3 'stip=Host and Players' 'stip=Host Only')) 'screen' 1 "screen: Dep's tooltip wrong fails" 'Mod Manager Dep'
Expect (Screen-Log -rows (Swap 4 'stip=Unknown - .*$' 'stip=?')) 'screen' 1 "screen: Bare's WHO NEEDS IT words wrong fails" 'ModManagerBare'
Expect (Screen-Log -rows (Swap 0 ' \| scope=.*$' '')) 'screen' 1 'screen: a ROW without the scope fields fails' 'ROW Nucleus .*found 0'
Expect (Screen-Log -rows ($rowLines + ('ROW Keybinds | - | toggle=on | box=live | gear=dim | status=0 | icons=-' + (Sc 'unknown')))) 'screen' 1 'screen: a built-in row fails' 'must be absent: Keybinds'
Expect (Screen-Log -rows ($rowLines + ('ROW NuclearNightmare-Windows | Unmanaged | toggle=on | box=fixed | gear=dim | status=0 | icons=-' + (Sc 'unknown')))) 'screen' 1 'screen: the base pak row fails' 'must be absent'
Expect (Screen-Log -rows (Swap 1 ([regex]::Escape("| $MV |")) '| 9.8.7 |')) 'screen' 1 "screen: Mod Manager's version from its mod.json"
Expect (Screen-Log -measure 'MEASURE name width=300.0 cut=false right=700.0 verLeft=712.0 verRight=760.0 rowRight=1100.0 listRight=1200.0 rowH=38.0 ver=1.0.0') 'screen' 1 'screen: a long name not cut fails' 'is cut'
Expect (Screen-Log -measure 'MEASURE name width=300.0 cut=true right=720.0 verLeft=712.0 verRight=760.0 rowRight=1100.0 listRight=1200.0 rowH=38.0 ver=1.0.0') 'screen' 1 'screen: the version over the name fails' 'right edge'
Expect (Screen-Log -measure 'MEASURE name width=300.0 cut=true right=700.0 verLeft=712.0 verRight=1110.0 rowRight=1100.0 listRight=1200.0 rowH=38.0 ver=1.0.0') 'screen' 1 'screen: the version under the button fails' 'right edge'
Expect (Screen-Log -measure 'MEASURE name width=300.0 cut=true right=712.3 verLeft=712.0 verRight=760.0 rowRight=1100.0 listRight=1200.0 rowH=38.0 ver=1.0.0') 'screen' 0 'screen: within half a unit passes'
# UI design system story 4: the audits judged: a fault fails (its FAULT line named), a missing audit fails
Expect (Screen-Log -audits @('AUDIT mm-main done elements=96 faults=1', 'AUDIT mm-configure/main done elements=96 faults=0', 'AUDIT mm-configure/configure done elements=40 faults=0')) 'screen' 1 'screen: an audit fault fails' 'AUDIT mm-main done elements=96 faults=1'
Expect ((Screen-Log -audits @('AUDIT mm-main done elements=96 faults=1', 'AUDIT mm-configure/main done elements=96 faults=0', 'AUDIT mm-configure/configure done elements=40 faults=0')) + (L $M 'AUDIT mm-main FAULT R2 el=m1.vr detail=meta 16 smaller vs rowTitle 22 not dimmer')) 'screen' 1 'screen: an audit fault names its FAULT line' 'R2 el=m1\.vr'
Expect (Screen-Log -audits @('AUDIT mm-main done elements=96 faults=0', 'AUDIT mm-configure/main done elements=96 faults=0')) 'screen' 1 'screen: no configure audit fails' 'mm-configure/configure'
Expect (Screen-Log -audits @('AUDIT mm-main done elements=0 faults=0', 'AUDIT mm-configure/main done elements=96 faults=0', 'AUDIT mm-configure/configure done elements=40 faults=0')) 'screen' 1 'screen: an empty audit fails' 'mm-main'
# Story 6: the fixed rows log nothing; the status lines; the toggle, set and quit lines.
Expect (Screen-Log -fixed @((L $M 'TOGGLE ModManagerPak on'))) 'screen' 1 'screen: a [ModManager] line during the fixed clicks fails' 'FIXED the lock and the pak box logged'
Expect (Screen-Log -fixed @((L $M 'WARN hud slow tick 1.4 ms (steady state)'))) 'screen' 0 'vm screen: a slow tick during the fixed clicks is soft' 'soft check' 'vm'
Expect ($good | Where-Object { $_ -notmatch 'OK CFGDATA fixture: ' }) 'screen' 1 'screen: no CFGDATA fixture line fails (story 4)' 'OK CFGDATA fixture'
Expect (Screen-Log -fixed @((L $M 'PANEL nuclearnightmare-community.nucleus visible=1'))) 'screen' 0 'screen: the panel following the pointer during the fixed clicks is fine (story 4)' 'All checks passed'
Expect (Screen-Log -fixed @((L $M 'NEEDTEXT x.dep 1 MOD MANAGER BASE'))) 'screen' 0 'screen: the panel''s need text during the fixed clicks is fine (story 4)' 'All checks passed'
Expect ($good -replace 'STATUS ModManagerBase none \| ', 'STATUS ModManagerBase dep | NEEDS x') 'screen' 1 'screen: Base not none at first fails' 'STATUS ModManagerBase none'
Expect ($good | Where-Object { $_ -notmatch 'STATUS ModManagerFixture build,dep' }) 'screen' 1 'screen: no fixture STATUS fails' 'STATUS ModManagerFixture'
Expect ($good -replace 'YOU HAVE 1\.0\.0', 'YOU HAVE 2.0.0') 'screen' 1 'screen: the wrong fixture tooltip fails' 'STATUS ModManagerFixture'
Expect ($good | Where-Object { $_ -notmatch 'STATUS ModManagerDep dep \|' }) 'screen' 1 'screen: no Dep dependency icon after Base off fails' 'STATUS ModManagerDep dep'
Expect ($good | Where-Object { $_ -notmatch 'TOGGLE ModManagerDep on' }) 'screen' 1 'screen: no TOGGLE Dep on fails' 'TOGGLE ModManagerDep on'
Expect ($good + (L $M 'TOGGLE ModManagerFixture on')) 'screen' 1 'screen: an extra TOGGLE fails' '#9'
# story 11: the first toggle's checks are required; without its two toggles the counts fail.
foreach ($k in 'TGFIRSTCOLD', 'TGFIRSTFOCUS', 'TGFIRST ', 'TGFIRSTCLICK', 'ROWA', 'ROWAB', 'ROWLEFT', 'ROWTILE', 'ROWVER', 'ROWEMPTY', 'ROWGAP', 'MORE_SHOWN ', 'MORE ', 'MOREONE ', 'MORECLOSE ', 'MOREESC ', 'MORE_SHOWNPN', 'MOREPN', 'MOREONEPN', 'MORECLOSEPN', 'MOREESCPN', 'THLABELS', 'ROWCB', 'CBHOVER', 'CBAWAY', 'THINPUT_OPEN', 'THINPUT_CLICK', 'THINPUT_RESTORED', 'PANELBOUND_KEEP', 'PANELBOUND_OPEN') {
    Expect ($good | Where-Object { $_ -notmatch "OK $k" }) 'screen' 1 "screen: no $($k.Trim()) fails" "OK $($k.Trim())"
}
Expect ($good + (L $D 'FAIL PANELBOUND_KEEP the details panel moved')) 'screen' 1 'screen: a failed PANELBOUND check fails' 'FAIL PANELBOUND'
# core story 39: the three chip checks are required, and a focus chip or list row WARN fails.
foreach ($k in 'CHIP open', 'CHIP tg', 'CHIP cfg', 'CHIP enter1', 'CHIP enter2', 'CIPROBE') {
    Expect ($good | Where-Object { $_ -notmatch "OK $k " }) 'screen' 1 "screen: no $k fails" "OK $k"
}
Expect ($good + (L $M 'WARN ''r3.tg'': the focus chip failed (is Nucleus''s pak current?): boom')) 'screen' 1 'screen: a focus chip WARN fails' 'focus chip'
Expect ($good + (L $M 'WARN row ''r3'': the list row''s padding was not applied (is Nucleus''s pak current?): boom')) 'screen' 1 'screen: a list row WARN fails' 'list row'
# story 11: a CONFIGURE above the first toggle (it may warm the restart texture) fails.
$cfgFirst = @($good | Where-Object { $_ -notmatch '\] CONFIGURE 1 Nucleus' })
$iCold = [array]::IndexOf($cfgFirst, ($cfgFirst | Where-Object { $_ -match 'OK TGFIRSTCOLD' } | Select-Object -First 1))
Expect ($cfgFirst[0..($iCold - 1)] + (L $M 'CONFIGURE 1 Nucleus') + $cfgFirst[$iCold..($cfgFirst.Count - 1)]) 'screen' 1 'screen: a Configure before the first toggle fails' 'FAIL: TGFIRST came before the first CONFIGURE'
$noFirst = @($good | Where-Object { $_ -notmatch 'TGFIRST|CHIP enter|CIPROBE' })
$i1 = [array]::IndexOf($noFirst, ($noFirst | Where-Object { $_ -match '\] TOGGLE ModManagerDep off' } | Select-Object -First 1))
Expect ($noFirst[0..($i1 - 1)] + $noFirst[($i1 + 8)..($noFirst.Count - 1)]) 'screen' 1 'screen: only one Dep off/on (no first toggle) fails' '#4'
Expect ($good | Where-Object { $_ -notmatch 'cancelled\s*$' }) 'screen' 1 'screen: no CANCEL fails' 'cancelled'
Expect ($good | Where-Object { $_ -notmatch 'SET ModManagerFixture later=true' }) 'screen' 1 'screen: no restart setting SET fails' 'later=true'
foreach ($k in 'TGDEPOFF', 'TGDEPON ', 'CONFIRMBACK', 'CONFIRMOFF', 'DEPICON', 'STATEBASE', 'FIXEDINERT', 'SETKINDS', 'SETFILE', 'RESTARTICON', 'NOQUIT', 'QUITPOINT') {
    Expect ($good | Where-Object { $_ -notmatch "OK $k" }) 'screen' 1 "screen: no $k fails"
}
Expect ($good + (L $M 'ALERT nucleus-build')) 'screen' 1 'screen: an ALERT fails' 'ALERT'
# The run ends with the game menu's QUIT after END: the game exited by itself, the click after END result=PASS.
Expect (Screen-Log -run '[run.ps1] RUN finished') 'screen' 1 'screen: a run that did not end with the game closing fails' 'RUN game exited'
Expect (Screen-Log -run '[run.ps1] RUN timeout (hang?)') 'screen' 1 'screen: a timeout fails' 'RUN game exited'
Expect (Screen-Log -quitBeforeEnd) 'screen' 1 'screen: QUIT clicked before END fails' 'after END result=PASS'
Expect ($good | Where-Object { $_ -notmatch 'CLICK QUIT at' }) 'screen' 1 'screen: no QUIT click fails' 'CLICK QUIT at'
Expect ($good + (U 'Unhandled Exception: EXCEPTION_ACCESS_VIOLATION')) 'screen' 1 'screen: a crash at the exit fails' 'Unhandled Exception'
# FILES: mods.txt may change, a pak may not.
Expect (Screen-Log -files '[run.ps1] FILES changed: Paks removed ModManagerPak_P.pak added ModManagerPak_P.pak.disabled') 'screen' 1 'screen: a renamed pak fails' 'Paks\|LogicMods'
Expect (Screen-Log -files '[run.ps1] FILES changed: mods.txt sha256 AB -> CD; LogicMods added X.pak') 'screen' 1 'screen: a pak added with mods.txt fails' 'Paks\|LogicMods'
Expect (Screen-Log -files '') 'screen' 1 'screen: no FILES line fails' 'FILES'
Expect ($good + (L $M 'WARN ModManagerX/mod.json is not valid JSON')) 'screen' 1 'screen: a Mod Manager WARN fails'
Expect ($good + (L $M 'WARN hud slow tick 1.4 ms (steady state)')) 'screen' 0 'vm screen: a slow tick is soft' 'warn: ' 'vm'
Expect ($good + (L $M 'ERROR boom')) 'screen' 1 'screen: an ERROR fails'
Expect ($good + (U 'stack traceback:')) 'screen' 1 'screen: a traceback fails'
Expect ($good + (L $D "FAIL SAME x")) 'screen' 1 'screen: a driver FAIL fails'
Expect ($good | Where-Object { $_ -notmatch 'OK BLOCKED ' }) 'screen' 1 'screen: no BLOCKED fails'
Expect ($good | Where-Object { $_ -notmatch 'OK BLOCKEDGEAR' }) 'screen' 1 'screen: no BLOCKEDGEAR fails'
Expect ($good | Where-Object { $_ -notmatch 'OK CFGDIMINERT' }) 'screen' 1 'screen: no inert disabled CONFIGURE fails'
foreach ($th in 'polar-night', 'nightmare') { Expect ($good | Where-Object { $_ -notmatch "OK CFGDIMDRAW $th" }) 'screen' 1 "screen: no disabled CONFIGURE drawing in $th fails" }
Expect ($good | Where-Object { $_ -notmatch 'OK SAME' }) 'screen' 1 'screen: no SAME (DW-59) fails'
# v2 story 18: SAVE PROBLEM REPORT
foreach ($k in 'REPORTBTN', 'REPORTMSG', 'REPORTFILE', 'REPORTSECT', 'REPORTCRASH', 'REPORTCRASHPICK', 'REPORTPREV', 'REPORTPRIVACY', 'REPORTPROFILE', 'REPORTMASK', 'REPORTNAMES') {
    $kk = $k
    Expect ($good | Where-Object { $_ -notmatch "OK $kk " }) 'screen' 1 "screen: no $k fails"
}
Expect ($good | Where-Object { $_ -notmatch 'REPORT saved' }) 'screen' 1 'screen: no REPORT saved line fails'
Expect ($good + (L $D 'FAIL REPORTPRIVACY x')) 'screen' 1 'screen: a failed REPORTPRIVACY fails'
Expect ($good | ForEach-Object { $_ -replace 'where=desktop', 'where=reports' }) 'screen' 1 'screen: a report that did not reach the Desktop fails'
Expect ($good | Where-Object { $_ -notmatch 'ENTRY menu1 text=' }) 'screen' 1 'screen: no entry text fails'
Expect ($good + (L $M "READY entry=manage need=$NEEDV")) 'screen' 1 'screen: two READY lines fail'
Expect (($good | Where-Object { $_ -notmatch "\[$M\] OPEN rows" }) + (L $M 'OPEN rows=8 total=8 lang=en')) 'screen' 1 'screen: one OPEN fails' 'opened twice'
$swapped = [Collections.Generic.List[string]]::new([string[]]$good)
$ic = $swapped.FindIndex({ param($l) $l -match '\[ModManager\] CONNECT ok' }); $ir = $swapped.FindIndex({ param($l) $l -match '\[ModManager\] READY ' })
$tmpL = $swapped[$ic]; $swapped[$ic] = $swapped[$ir]; $swapped[$ir] = $tmpL
Expect $swapped.ToArray() 'screen' 1 'screen: READY before CONNECT ok fails' 'READY comes after CONNECT ok'

# ---------------------------------------------------------------- no-core and old-core
$noCore = @((U "Starting Lua mod '$D'"), (L $D 'SCENARIO no-core'), (U "Starting Lua mod '$M'"),
    (L $M 'Nucleus is not installed. ModManager will not run.'), (L $D 'OK NOENTRY no MANAGE MODS entry in the menu for 15 s'),
    (L $D 'END result=PASS checks=2 failures=0'), '[run.ps1] FILES unchanged')
Expect $noCore 'no-core' 0 'no-core: passes' 'All checks passed'
Expect ($noCore + (L $M "READY entry=manage need=$NEEDV")) 'no-core' 1 'no-core: a second [ModManager] line fails'
Expect ($noCore | Where-Object { $_ -notmatch 'NOENTRY' }) 'no-core' 1 'no-core: no NOENTRY fails'
$oldCore = (Start-Log) + @((L $D "OLDCORE published nucleus.version=0.1.0 (from Nucleus's installed mod.json)"),
    (L $M "ERROR Nucleus 0.1.0 is older than ModManager needs ($NEEDV). Update Nucleus. ModManager will not run."),
    (L $D 'OK NOENTRY no MANAGE MODS entry in the menu for 15 s'), (L $D 'END result=PASS checks=2 failures=0'), '[run.ps1] FILES unchanged')
Expect $oldCore 'old-core' 0 'old-core: passes' 'All checks passed'
Expect ($oldCore + (L $M 'ERROR start failed: x')) 'old-core' 1 'old-core: a second [ModManager] line fails'
Expect ($oldCore -replace ('needs '+[regex]::Escape('('+$NEEDV+')')), 'needs (>=0.7.0)') 'old-core' 1 'old-core: the wrong need fails'

# ---------------------------------------------------------------- restart (story 8): two sessions in one log
$R = 'ModManagerRestart'
function Session([int] $n) {
    (Start-Log) + @((L $R 'loaded') | Where-Object { $n -eq 1 }) + @(
        (L $D 'SCENARIO restart'), (L $D "RESTART session $n"), (L $D 'LOADED 20 steps'),
        (L $M 'CONNECT ok Nucleus 0.21.0 (pong 0.21.0 boot=1)'), (L $M "READY entry=manage need=$NEEDV"),
        (L $M 'OPEN rows=10 total=10 lang=en game=V8.2.3 build=- us=4000'), (L $M 'RESTARTMODE direct'))
}
$s1 = (Session 1) + @(
    (L $D 'OK RSLOADED1 x'), (L $D 'OK RSROW1 x'), (L $D 'OK RSHIDDEN x'), (L $D 'OK RSTXT0 x'), (L $M "TOGGLE $R off"), (L $M "STATUS $R restart | TURNS OFF AFTER A RESTART"),
    (L $D 'OK RSOFF x'), (L $D 'OK RSSHOWN x'), (L $D 'OK RSNOQUIT x'), (L 'Nucleus' 'native: restart: helper started (mode=direct, pid=4242)'),
    (L $D 'OK RSMODULE x'), (L $D 'OK RSMODE x'), (L $D 'OK RSSTART1 x'), (L $D 'OK RSSTART2 x'), (L $D 'OK RSFACTS x'), (L $D 'CLICK RESTART NOW at (900,700)'),
    (L $M 'RESTART mode=direct pending=1'))
$s2 = (Session 2) + @(
    (L $D 'FACTS mode=direct start1=true start2=nil already started checks=14 failures=0'), (L $D 'OK RSFACTS2 x'), (L $D 'OK RSNOTLOADED x'),
    (L $D 'OK RSROW2 x'), (L $D 'OK RSNOPENDING x'), (L $D 'OK RSTXT2 x'), (L $M "TOGGLE $R on"), (L $D 'OK RSSHOWN2 x'), (L $D 'OK QUITPOINT x'),
    (L $D 'END result=PASS checks=9 failures=0'), (L $D 'CLICK QUIT at (900,740)'))
$tail = @('[run.ps1] RELAUNCH old=100 new=200 cmdline=same userdir=yes',
    '[run.ps1] MOTW NuclearNightmare/Binaries/Win64/ue4ss/Mods/Nucleus/bin/NucleusRestart.exe ZoneId=3',
    '[run.ps1] DEFENDER status realtime=True behavior=True smartappcontrol=Off signatures=1.463.380.0 since=2026-11-20T01:00:00',
    '[run.ps1] DEFENDER detections=0', '[run.ps1] DEFENDER events=0', '[run.ps1] DEFENDER codeintegrity-blocks=0',
    '[run.ps1] RUN game exited (crash?)', '[run.ps1] FILES unchanged',
    "[run.ps1] BUILDSCAN main.dll no threats found signatures=1.463.380.0 package=same",
    "[run.ps1] BUILDSCAN bin/NucleusRestart.exe no threats found signatures=1.463.380.0 package=same")
$rgood = $s1 + @('[run.ps1] SESSION 2 (relaunched by the game)') + $s2 + $tail
Expect $rgood 'restart' 0 'restart: passes' 'All checks passed'
Expect ($rgood -replace 'cmdline=same', 'cmdline=differs') 'restart' 1 'restart: a different command line fails'
Expect ($rgood -replace 'userdir=yes', 'userdir=no') 'restart' 1 'restart: no -userdir fails'
Expect ($rgood | Where-Object { $_ -notmatch 'SESSION 2' }) 'restart' 1 'restart: no second session fails'
Expect ($rgood -replace 'DEFENDER detections=0', 'DEFENDER detections=1') 'restart' 1 'restart: a Defender detection fails'
Expect ($rgood + '[run.ps1] DEFENDER event id=1116 at=x Microsoft Defender Antivirus has detected malware') 'restart' 1 'restart: a Defender event line fails'
Expect ($rgood -replace 'realtime=True', 'realtime=False') 'restart' 1 'restart: real-time protection off fails'
Expect ($rgood -replace 'codeintegrity-blocks=0', 'codeintegrity-blocks=1') 'restart' 1 'restart: a Code Integrity block fails'
Expect ($rgood -replace 'ZoneId=3', 'not set (read back: )') 'restart' 1 'restart: no Mark of the Web fails'
Expect ($rgood -replace 'NucleusRestart\.exe no threats found(.*)package=same', 'NucleusRestart.exe no threats found$1package=differs') 'restart' 1 'restart: a scan of another helper fails'
Expect ($s1 + @('[run.ps1] SESSION 2 (relaunched by the game)') + $s2 + (L $R 'loaded') + $tail) 'restart' 1 'restart: the fixture loading in session 2 fails' 'session 2: '
Expect ($s1 + @('[run.ps1] SESSION 2 (relaunched by the game)') + (($s2 | Where-Object { $_ -notmatch 'CLICK QUIT at' })) + $tail) 'restart' 1 'restart: no QUIT click in session 2 fails'
Expect (($s1 | Where-Object { $_ -notmatch 'RESTART mode=' }) + @('[run.ps1] SESSION 2 (relaunched by the game)') + $s2 + $tail) 'restart' 1 'restart: no RESTART line in session 1 fails' 'session 1: '
Expect ($s1 + (L $D 'END result=FAIL checks=3 failures=1') + @('[run.ps1] SESSION 2 (relaunched by the game)') + $s2 + $tail) 'restart' 1 'restart: an END line in session 1 fails'
Expect ($s1 + @('[run.ps1] SESSION 2 (relaunched by the game)') + $s2 + (L 'Nucleus' 'native: restart: helper started (mode=direct, pid=5)') + $tail) 'restart' 1 'restart: a helper started in session 2 fails'

# ---------------------------------------------------------------- apply (Mod Manager v2 story 3): four sessions in one log
$AA = 'ModManagerApplyA'; $AB = 'ModManagerApplyB'; $AC = 'ModManagerApplyC'
$lockRel = "NuclearNightmare\Binaries\Win64\ue4ss\Mods\$AA\Scripts\main.lua"
function ApplySession([int] $n, [string] $status, [string[]] $loaded) {
    (Start-Log) + @($loaded | ForEach-Object { L $_ 'loaded' }) + @(
        (L $D 'SCENARIO apply'), (L $D "APPLY session $n"), (L $D 'LOADED 20 steps'),
        (L $M 'CONNECT ok Nucleus 0.24.0 (pong 0.24.0 boot=1)'), (L $M "READY entry=manage need=$NEEDV"), (L $M "APPLY status $status"))
}
$a1 = (ApplySession 1 'staged=pending result=none changes=3 attempts=0' @()) + @(
    (L $M 'APPLY start ok'), (L $D 'OK APWAIT1 x'), (L $D 'OK APRESULT1 x'), (L $D 'OK APNOTLOADED1 x'),
    (L $M 'OPEN rows=10 total=10 lang=en game=V8.2.3 build=- us=4000'), (L $M 'RESTARTMODE direct'), (L $D 'OK APSHOWN1 x'),
    (L $D 'CLICK RESTART NOW at (900,700)'), (L $M 'RESTART mode=direct pending=1'))
$a2 = (ApplySession 2 'staged=none result=applied changes=0 attempts=0' @($AA)) + @(
    (L $D 'OK APLOADED2 x'), (L $D 'OK APRESULT2 x'), (L $M 'OPEN rows=11 total=11 lang=en game=V8.2.3 build=- us=4000'),
    (L $M 'APPLY result applied reason=- path=- attempts=0'), (L $M 'APPLY ack ok'), (L $D 'OK APACKED2 x'),
    (L $D 'OK APSTAGED2 x'), (L $D 'OK APSTART2 x'), (L $D 'OK APWAIT2 x'), (L $D 'KILL requested'))
$a3 = (ApplySession 3 'staged=none result=applied changes=0 attempts=0' @($AA, $AB)) + @(
    (L $D 'OK APLOADED3 x'), (L $D 'OK APRESULT3 x'), (L $D 'OK APSTAGED3 x'), (L $D 'OK APLOCK3 x'), (L $D 'OK APSTART3 x'), (L $D 'OK APWAIT3 x'),
    (L $D 'CLOSE requested'))
$a4 = (ApplySession 4 'staged=pending result=failed changes=4 attempts=1' @($AA, $AB)) + @(
    (L $M 'APPLY start ok'), (L $D 'OK APRESULT4 x'), (L $D 'OK APPENDING4 x'), (L $D 'OK APSAME4 x'), (L $D 'OK APNOC4 x'), (L $D 'OK APNOTLOADED4 x'),
    (L $M 'OPEN rows=12 total=12 lang=en game=V8.2.3 build=- us=4000'), (L $M "APPLY result failed reason=locked path=$lockRel attempts=1"),
    (L $M 'APPLY ack ok'), (L $D 'OK APSHOWN4 x'), (L $D 'OK APUNLOCK4 x'), (L $D 'OK APWAIT4 x'), (L $D 'CLICK QUIT at (900,740)'))
$a5 = (ApplySession 5 'staged=none result=applied changes=0 attempts=0' @($AB, $AC)) + @(
    (L "${AA}" 'overwritten by plan C'), (L $D 'OK APRESULT5 x'), (L $D 'OK APC5 x'), (L $D 'OK APTXT5 x'), (L $D 'OK APLOADED5 x'),
    (L $D 'END result=PASS checks=34 failures=0'))
$atail = @('[run.ps1] RELAUNCH old=100 new=200 cmdline=same userdir=yes',
    '[run.ps1] MOTW NuclearNightmare/Binaries/Win64/ue4ss/Mods/Nucleus/bin/NucleusRestart.exe ZoneId=3',
    '[run.ps1] DEFENDER status realtime=True behavior=True smartappcontrol=Off signatures=1.463.380.0 since=2026-11-20T01:00:00',
    '[run.ps1] DEFENDER detections=0', '[run.ps1] DEFENDER events=0', '[run.ps1] DEFENDER cfa=off', '[run.ps1] DEFENDER cfa-events=0',
    '[run.ps1] DEFENDER codeintegrity-blocks=0', '[run.ps1] DEFENDER samples-submitted=0',
    '[run.ps1] RUN finished', '[run.ps1] FILES changed: mods.txt sha256 AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA -> BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB',
    "[run.ps1] BUILDSCAN main.dll no threats found signatures=1.463.380.0 package=same",
    "[run.ps1] BUILDSCAN bin/NucleusRestart.exe no threats found signatures=1.463.380.0 package=same")
$S2 = '[run.ps1] SESSION 2 (relaunched by the game)'; $S3 = '[run.ps1] SESSION 3 (relaunched by the runner after kill)'; $S4 = '[run.ps1] SESSION 4 (relaunched by the runner after close)'; $S5 = '[run.ps1] SESSION 5 (relaunched by the runner after exit)'
function ApplyLog($p1 = $a1, $p2 = $a2, $p3 = $a3, $p4 = $a4, $tl = $atail, $p5 = $a5) { @($p1) + $S2 + @($p2) + $S3 + @($p3) + $S4 + @($p4) + $S5 + @($p5) + @($tl) }
$agood = ApplyLog
Expect $agood 'apply' 0 'apply: passes' 'All checks passed'
Expect ($agood | Where-Object { $_ -ne $S3 }) 'apply' 1 'apply: a missing session fails'
Expect ($agood -replace 'SESSION 2 \(relaunched by the game\)', 'SESSION 2 (relaunched by the runner after exit)') 'apply' 1 'apply: RESTART NOW not relaunched by the game fails'
Expect ($agood -replace 'after kill\)', 'after exit)') 'apply' 1 'apply: session 3 not after a kill fails'
Expect ($agood -replace 'after close\)', 'after exit)') 'apply' 1 'apply: session 4 not after a close fails'
Expect (ApplyLog -p1 ($a1 | Where-Object { $_ -notmatch 'APPLY start ok' })) 'apply' 1 'apply: no helper started at launch in session 1 fails' 'session 1: '
Expect (ApplyLog -p1 ($a1 | Where-Object { $_ -notmatch 'OK APWAIT1' })) 'apply' 1 'apply: the helper not waiting in session 1 fails' 'session 1: '
Expect (ApplyLog -p1 ($a1 | Where-Object { $_ -notmatch 'RESTART mode=' })) 'apply' 1 'apply: no RESTART NOW in session 1 fails' 'session 1: '
Expect (ApplyLog -p2 ($a2 | Where-Object { $_ -notmatch "\[$AA\] loaded" })) 'apply' 1 'apply: A not loaded after the restart fails' 'session 2: '
Expect (ApplyLog -p2 ($a2 | Where-Object { $_ -notmatch 'APPLY result applied' })) 'apply' 1 'apply: no applied result in session 2 fails' 'session 2: '
Expect (ApplyLog -p2 ($a2 | Where-Object { $_ -notmatch 'APPLY ack ok' })) 'apply' 1 'apply: no ack in session 2 fails' 'session 2: '
Expect (ApplyLog -p2 ($a2 -replace 'OK APWAIT2', 'FAIL APWAIT2')) 'apply' 1 'apply: a driver FAIL fails'
Expect (ApplyLog -p3 ($a3 | Where-Object { $_ -notmatch "\[$AB\] loaded" })) 'apply' 1 'apply: B not loaded after the kill fails' 'session 3: '
Expect (ApplyLog -p3 ($a3 | Where-Object { $_ -notmatch 'OK APLOCK3' })) 'apply' 1 'apply: no lock check in session 3 fails' 'session 3: '
Expect (ApplyLog -p4 ($a4 -replace 'reason=locked', 'reason=io-error')) 'apply' 1 'apply: another failure reason fails' 'session 4: '
Expect (ApplyLog -p4 ($a4 -replace 'attempts=1$', 'attempts=2')) 'apply' 1 'apply: a second attempt fails' 'session 4: '
Expect (ApplyLog -p4 ($a4 -replace [regex]::Escape("$AA\Scripts\main.lua"), "$AA\mod.json")) 'apply' 1 'apply: another path fails' 'session 4: '
Expect (ApplyLog -p4 ($a4 | Where-Object { $_ -notmatch 'OK APSAME4' })) 'apply' 1 'apply: A not checked byte-identical fails' 'session 4: '
Expect (ApplyLog -p4 ($a4 + (L $AC 'loaded'))) 'apply' 1 'apply: C loading before the QUIT fails' 'session 4: '
Expect (ApplyLog -p5 ($a5 -replace 'END result=PASS', 'END result=FAIL')) 'apply' 1 'apply: END result=FAIL fails'
Expect (ApplyLog -p4 ($a4 | Where-Object { $_ -notmatch 'CLICK QUIT at' })) 'apply' 1 'apply: no QUIT click in session 4 fails' 'session 4: '
Expect (ApplyLog -p4 ($a4 + (L $D 'END result=PASS checks=30 failures=0'))) 'apply' 1 'apply: an END line in session 4 fails' 'session 4: '
Expect ($agood -replace 'after exit\)', 'after close)') 'apply' 1 'apply: session 5 not after the game''s own exit fails'
Expect (ApplyLog -p5 ($a5 | Where-Object { $_ -notmatch "\[$AC\] loaded" })) 'apply' 1 'apply: C not loaded after the QUIT fails' 'session 5: '
Expect (ApplyLog -p5 ($a5 -replace 'result=applied', 'result=failed')) 'apply' 1 'apply: C not applied after the QUIT fails' 'session 5: '
foreach ($k in 'APRESULT5', 'APC5', 'APTXT5', 'APLOADED5') { Expect (ApplyLog -p5 ($a5 | Where-Object { $_ -notmatch "OK $k " })) 'apply' 1 "apply: no $k fails" 'session 5: ' }
Expect ($agood -replace 'RUN finished', 'RUN timeout (hang?)') 'apply' 1 'apply: a run that did not reach END fails'
Expect ($agood -replace 'cmdline=same', 'cmdline=differs') 'apply' 1 'apply: a different command line fails'
Expect ($agood -replace 'ZoneId=3', 'not set (read back: )') 'apply' 1 'apply: no Mark of the Web fails'
Expect ($agood -replace 'DEFENDER detections=0', 'DEFENDER detections=1') 'apply' 1 'apply: a Defender detection fails, saying blocked' 'stop the story as blocked'
Expect ($agood + '[run.ps1] DEFENDER event id=1116 at=x Microsoft Defender Antivirus has detected malware') 'apply' 1 'apply: a Defender event fails, saying blocked' 'stop the story as blocked'
Expect ($agood -replace 'cfa-events=0', 'cfa-events=1') 'apply' 1 'apply: a Controlled Folder Access event fails, saying blocked' 'stop the story as blocked'
Expect ($agood + '[run.ps1] DEFENDER cfa-event id=1123 at=x Controlled Folder Access blocked NucleusRestart.exe') 'apply' 1 'apply: a CFA event line fails' 'stop the story as blocked'
Expect ($agood | Where-Object { $_ -notmatch 'DEFENDER cfa=' }) 'apply' 1 'apply: no CFA state fails'
Expect ($agood -replace 'codeintegrity-blocks=0', 'codeintegrity-blocks=1') 'apply' 1 'apply: a Code Integrity block fails, saying blocked' 'stop the story as blocked'
Expect ($agood -replace 'behavior=True', 'behavior=False') 'apply' 1 'apply: behaviour monitoring off fails'
Expect ($agood -replace 'NucleusRestart\.exe no threats found(.*)package=same', 'NucleusRestart.exe no threats found$1package=differs') 'apply' 1 'apply: a scan of another helper fails'
Expect ($agood -replace 'FILES changed: mods\.txt.*', 'FILES changed: Paks added x_P.pak') 'apply' 1 'apply: a pak change fails'

# ---------------------------------------------------------------- browse (Mod Manager v2 story 4)
$NN = 'nuclearnightmare-community'
function BrowseLog([string[]] $pkgs, [string[]] $filters, [string[]] $rows = @('ROW Nucleus | 0.25.0', 'ROW Mod Manager | 0.6.0', 'ROW ModManagerDriver | -'), [int] $dones = 2) {
    $l = (Start-Log) + @((L $D 'SCENARIO browse'), (L $D 'LOADED 60 steps'),
        (L $M 'CONNECT ok Nucleus 0.25.0 (pong 0.25.0 boot=1)'), (L $M 'CATALOG refresh job=1'), (L $M "READY entry=manage need=$NEEDV"),
        (L $M "BUILD $((Get-Content (Join-Path $repo 'mod.json') -Raw | ConvertFrom-Json).game.build) from=index"))
    foreach ($p in $pkgs) { $l += L $M "BROWSE pkg $p" }
    $l += L $M "CATALOG done outcome=ok source=network packages=$($pkgs.Count) index_issued=2026-11-21T00:59:08Z"
    $l += L $D 'OK BWDONE startup 1 CATALOG done line(s) (want 1)'
    $l += L $M 'OPEN rows=3 total=3 lang=en game=V8.2.3 build=- us=4000'
    foreach ($r in $rows) { $l += L $D $r }
    $l += L $D 'OK BWROWS 3 installed rows'
    foreach ($f in $filters) { $l += L $M "BROWSE filter $f" }
    $l += L $M "BROWSE open shown=5 total=5 state=ok"
    foreach ($ok in 'BWOPEN x', 'BWLIST x', 'BWCAT x', 'BWSCOPE x', 'BWRESET x', 'BWSEARCH x', 'BWDETAILS x') { $l += L $D "OK $ok" }
    # v2 story 14: the drop-downs, the counts against the rows, the filter line; FILTERS and COUNTS
    foreach ($ok in 'BWLINE0 x', 'BWFIT x', 'BWDDCAT x', 'BWDDSCOPE x', 'BWDDFOR x', 'BWCOUNTCAT x', 'BWCOUNTSCOPE x', 'BWLINE x', 'BWFOR x') { $l += L $D "OK $ok" }
    foreach ($k in 'CATEGORY', 'SCOPE', 'FOR') { $l += L $D "OK DDFIT $k x"; $l += L $D "OK DDCLIP $k x" }
    $l += L $M 'COUNTS cat 5,0,0,0,1,2,3,1,1,0,0,0,0,0,0'
    $l += L $M 'COUNTS scope 5,5,0,0,0'
    $l += L $M 'COUNTS for 5,4,5'
    $l += L $M 'FILTERS tab=browse shown=5 total=5 active=-'
    $l += L $M 'FILTERS tab=browse shown=1 total=5 active=Category: Audio | Scope: Just You'
    $l += L $M "PANEL $NN.hud-clock visible=1"
    if ($dones -ge 2) {
        $l += L $M 'CATALOG refresh job=2'
        $l += L $M "CATALOG done outcome=ok source=network packages=$($pkgs.Count) index_issued=2026-11-21T00:59:08Z"
        $l += L $D 'OK BWDONE after REFRESH 2 CATALOG done line(s) (want 2)'
    }
    $l += L $D 'END result=PASS checks=12 failures=0'
    $l += '[run.ps1] RUN finished'
    $l += '[run.ps1] FILES unchanged'
    return $l
}
$bPkgs = @("$NN.nucleus v=0.22.0 cat=library scope=client state=installed core=ok", "$NN.mod-manager v=0.4.0 cat=tools,ui scope=client state=installed core=ok",
    "$NN.hud-clock v=0.3.0 cat=ui,qol scope=client state=available core=ok", "$NN.waypoints v=0.3.1 cat=qol,ui scope=client state=available core=ok",
    "$NN.whistle-mute v=0.2.1 cat=audio,qol scope=client state=available core=ok")
$all5 = "$NN.hud-clock,$NN.waypoints,$NN.mod-manager,$NN.nucleus,$NN.whistle-mute"
$bFilters = @("cat=all show=all scope=all for=game q= shown=5 ids=$all5", "cat=audio show=all scope=all for=game q= shown=1 ids=$NN.whistle-mute",
    "cat=audio show=all scope=client for=game q= shown=1 ids=$NN.whistle-mute", "cat=all show=all scope=all for=game q= shown=5 ids=$all5",
    "cat=all show=all scope=all for=game q=c shown=1 ids=$NN.hud-clock", "cat=all show=all scope=all for=game q=clock shown=1 ids=$NN.hud-clock")
$script:browseShots = Join-Path $tmp 'bshots'
New-Item -ItemType Directory -Force $script:browseShots | Out-Null
foreach ($sh in 'f14-bcat-open', 'f14-scope-open', 'f14-for-open', 'f14-line-browse') { [IO.File]::WriteAllBytes((Join-Path $script:browseShots "sp-$sh.png"), [byte[]](137, 80, 78, 71)) }
$bgood = BrowseLog $bPkgs $bFilters
Expect $bgood 'browse' 0 'browse: passes' 'All checks passed' 'vm'
# v2 story 14
Expect ($bgood | Where-Object { $_ -notmatch 'active=Category: Audio' }) 'browse' 1 'browse: no FILTERS line with both plates fails' 'AUDIO' 'vm'
Expect ($bgood | Where-Object { $_ -notmatch 'OK DDFIT SCOPE' }) 'browse' 1 'browse: a drop-down not judged fits fails' 'DDFIT' 'vm'
Expect ($bgood | Where-Object { $_ -notmatch 'COUNTS scope' }) 'browse' 1 'browse: no COUNTS scope line fails' 'COUNTS scope' 'vm'
Remove-Item (Join-Path $script:browseShots 'sp-f14-for-open.png')
Expect $bgood 'browse' 1 'browse: a missing screenshot fails' 'sp-f14-for-open' 'vm'
[IO.File]::WriteAllBytes((Join-Path $script:browseShots 'sp-f14-for-open.png'), [byte[]](137, 80, 78, 71))
Expect (BrowseLog $bPkgs ($bFilters[0..2] + "cat=all show=installed scope=all for=game q= shown=1 ids=$NN.nucleus" + $bFilters[3..5])) 'browse' 1 'browse: a filter line that differs from the pkg lines fails' 'differ from the recomputation' 'vm'
Expect (BrowseLog $bPkgs ($bFilters[0..4] + "cat=all show=all scope=all for=game q=clock shown=1 ids=$NN.base")) 'browse' 1 'browse: a search id outside the pkg lines fails' 'outside the recomputation' 'vm'
Expect (BrowseLog $bPkgs ($bFilters[0..4] + "cat=all show=all scope=all for=game q=clock shown=2 ids=$NN.hud-clock,$NN.waypoints")) 'browse' 1 'browse: clock with two ids fails' 'clock' 'vm'
Expect (BrowseLog ($bPkgs + "$NN.base v=0.6.0 cat=- scope=unknown state=available core=ok") $bFilters) 'browse' 1 'browse: a base package listed fails' 'base' 'vm'
Expect (BrowseLog ($bPkgs -replace 'hud-clock v=0.3.0 cat=ui,qol scope=client state=available', 'hud-clock v=0.3.0 cat=ui,qol scope=client state=installed') ($bFilters -replace "show=installed scope=all for=game q= shown=0 ids=-", "show=installed scope=all for=game q= shown=0 ids=-")) 'browse' 1 'browse: a state that disagrees with the ROW lines fails' 'STATE .*hud-clock' 'vm'
Expect (BrowseLog $bPkgs $bFilters -rows @('ROW Mod Manager | 0.6.0')) 'browse' 1 'browse: Nucleus installed without its ROW line fails' 'STATE .*nucleus' 'vm'
Expect (BrowseLog $bPkgs $bFilters -dones 1) 'browse' 1 'browse: no second done fails' 'CATALOG done' 'vm'
Expect (BrowseLog ($bPkgs | Where-Object { $_ -notmatch 'waypoints' }) ($bFilters -replace ",$NN.waypoints", '' -replace 'shown=5', 'shown=4')) 'browse' 1 'browse: one of the five missing fails' 'missing' 'vm'
Expect ($bgood + (L $M 'WARN catalog package 3 skipped: no name')) 'browse' 1 'browse: a WARN fails' '' 'vm'

# ---------------------------------------------------------------- install (Mod Manager v2 story 5): two sessions in one log
$HCID = 'nuclearnightmare-community.hud-clock'
function InstallSession([int] $n) {
    $l = (Start-Log) + @(
        (L $D 'SCENARIO install'), (L $D "INSTALL session $n"), (L $D 'LOADED 30 steps'),
        (L $M 'CONNECT ok Nucleus 0.8.0 (pong 0.8.0 boot=1)'), (L $M 'CATALOG refresh job=1'), (L $M "READY entry=manage need=$NEEDV"),
        (L $M "APPLY status staged=none result=$(if ($n -eq 1) { 'none' } else { 'applied' }) changes=0 attempts=0"),
        (L $M 'CATALOG done outcome=ok source=network packages=5 index_issued=2026-11-21T00:59:08Z'))
    if ($n -eq 1) {
        $l += L $M "BROWSE pkg $HCID v=0.3.0 cat=ui,qol scope=client state=available core=ok"
        foreach ($k in 'INROW', 'INSTATE', 'INBUTTON', 'INTITLE', 'INNOALSO', 'INSIZE', 'INOK', 'INCONFBTNS', 'INCONFFOCUS', 'INCONFHINTS') { $l += L $D "OK $k x" }
        $l += L $M "INSTALL ask $HCID set=$HCID@0.3.0"
        $l += L $M 'INSTALL stage job=2'
        $l += L 'Nucleus' "native: catalog: stage job 2 started ($HCID 0.3.0)"
        $l += L 'Nucleus' 'native: catalog: stage job 2 done: ok: 1 mod staged; the plan has 4 operations, txn 0123456789abcdef0123456789abcdef'
        $l += L $M 'INSTALL done outcome=ok txn=0123456789abcdef0123456789abcdef owners=1 ops=4'
        $l += L 'Nucleus' 'native: apply: helper started (mode=direct, pid=42)'
        $l += L $M 'APPLY start ok'
        foreach ($k in 'INDONE', 'INWAIT', 'INPENDING', 'INNOBUTTON', 'INMSG', 'INRESTART') { $l += L $D "OK $k x" }
        $l += L $D 'CLICK RESTART NOW at (10,10)'
        $l += L $M 'RESTART mode=direct pending=1'
    } else {
        $l += L 'HudClock' 'CONNECT ok Nucleus 0.8.0 (pong 0.8.0 boot=1)'
        $l += L $M 'APPLY result applied reason=- path=- attempts=0'
        $l += L $M 'APPLY ack ok'
        $l += L $M "BROWSE pkg $HCID v=0.3.0 cat=ui,qol scope=client state=installed core=ok"
        foreach ($k in 'INAPPLIED', 'INLOADED', 'INMODSTXT', 'INJSON', 'INROW2', 'ININSTALLED', 'INNOBUTTON2') { $l += L $D "OK $k x" }
        $l += L $D 'END result=PASS checks=24 failures=0'
    }
    return $l
}
$i1 = InstallSession 1; $i2 = InstallSession 2
$iS2 = '[run.ps1] SESSION 2 (relaunched by the game)'
$itail = @('[run.ps1] RELAUNCH old=1 new=2 cmdline=same userdir=yes', '[run.ps1] RUN finished', ('[run.ps1] FILES changed: mods.txt sha256 ' + ('A' * 64) + ' -> ' + ('B' * 64)))
function InstallLog($p1 = $i1, $p2 = $i2, $tl = $itail) { @($p1) + $iS2 + @($p2) + @($tl) }
$igood = InstallLog
Expect $igood 'install' 0 'install: passes' 'All checks passed' 'vm'
Expect ($igood | Where-Object { $_ -ne $iS2 }) 'install' 1 'install: no second session fails' '' 'vm'
Expect (InstallLog -p1 ($i1 | Where-Object { $_ -notmatch 'INSTALL done' })) 'install' 1 'install: no INSTALL done fails' 'session 1: ' 'vm'
Expect (InstallLog -p1 ($i1 -replace 'INSTALL done outcome=ok', 'INSTALL done outcome=hash-mismatch')) 'install' 1 'install: a refused stage fails' 'session 1: ' 'vm'
Expect (InstallLog -p1 ($i1 | Where-Object { $_ -notmatch 'APPLY start ok' })) 'install' 1 'install: no helper started fails' 'session 1: ' 'vm'
Expect (InstallLog -p1 ($i1 -replace 'set=.*$', "set=x.y@1.0.0,$HCID@0.3.0")) 'install' 1 'install: an unexpected dependency fails' 'session 1: ' 'vm'
Expect (InstallLog -p1 ($i1 | Where-Object { $_ -notmatch 'RESTART mode=' })) 'install' 1 'install: no RESTART NOW fails' 'session 1: ' 'vm'
Expect (InstallLog -p2 ($i2 | Where-Object { $_ -notmatch '\[HudClock\]' })) 'install' 1 'install: HUD Clock not running fails' 'session 2: ' 'vm'
Expect (InstallLog -p2 ($i2 -replace 'state=installed', 'state=available')) 'install' 1 'install: HUD Clock not listed installed fails' 'session 2: ' 'vm'
Expect (InstallLog -p2 ($i2 -replace 'result=applied', 'result=failed')) 'install' 1 'install: a failed apply fails' 'session 2: ' 'vm'
Expect (InstallLog -p2 ($i2 + (L 'HudClock' 'ERROR boom'))) 'install' 1 'install: an ERROR line fails' '' 'vm'
Expect ($igood -replace 'RUN finished', 'RUN timeout (hang?)') 'install' 1 'install: a run that did not reach END fails' '' 'vm'

# ---------------------------------------------------------------- update (Mod Manager v2 story 6): two sessions in one log
$WMID = 'nuclearnightmare-community.whistle-mute'; $NUID = 'nuclearnightmare-community.nucleus'
$TX = '0123456789abcdef0123456789abcdef'
function UpdateSession([int] $n) {
    $l = (Start-Log) + @(
        (L $D 'SCENARIO update'), (L $D "UPDATE session $n"), (L $D 'LOADED 90 steps'),
        (L $M 'CONNECT ok Nucleus 0.8.0 (pong 0.8.0 boot=1)'), (L $M 'CATALOG refresh job=1'), (L $M "READY entry=manage need=$NEEDV"),
        (L $M "APPLY status staged=none result=$(if ($n -eq 1) { 'none' } else { 'applied' }) changes=0 attempts=0"))
    if ($n -eq 1) {
        $l += L 'Nucleus' 'native: catalog: NN-CORE-CATALOG-TEST-BUILD-NEVER-PACKAGE: catalog-test.json read (keys 3, proxy 127.0.0.1:5, pinned certificate yes)'
        $l += L $M 'CATALOG done outcome=ok source=network packages=3 index_issued=2026-11-21T00:59:08Z'
        $l += L $M "REVOKED $HCID v=0.3.0 action=disable fix=0.3.1"
        $l += L $M 'NOTICE shown n=1'
        $l += L $M 'REVIEW open n=1'
        # v2 story 13: UPDATE ALL (HUD Clock and core; the off WhistleMute skipped), one stage job
        $l += L $M "UPDATEALL n=2 skipped=$WMID"
        $l += L $M "UPDATE ask all n=2 set=$NUID@0.27.1,$HCID@0.3.1"
        $l += L $M 'UPDATE stage job=2'
        $l += L 'Nucleus' "native: catalog: stage job 2 started ($NUID 0.27.1, $HCID 0.3.1)"
        $l += L 'Nucleus' "native: catalog: stage job 2 done: ok: 2 mods staged; txn $TX"
        $l += L $M "UPDATE done outcome=ok txn=$TX owners=2 ops=65"
        $l += L $M 'APPLY start ok'
        $l += L $M 'NOTICE removed'
        foreach ($k in 'UPNOTICE', 'UPREVIEWBTN', 'UPRVNAME', 'UPRVBUTTONS', 'UPAHEAD', 'UPEVEN', 'UPHELD', 'UPLINE', 'UPALLBTN', 'UPWMOFF', 'UPFLAGS', 'UPALLTITLE', 'UPALLALSO', 'UPOK', 'UPALLCONFBTNS', 'UPALLCONFFOCUS', 'UPALLCONFHINTS', 'UNVCONFBTNS', 'UNVCONFFOCUS', 'UNVCONFHINTS', 'UPDONEALL', 'UPREMOVED', 'UPNONOTICE', 'UPPENDING', 'UPWAIT', 'UPRESTART', 'UNVROW', 'UNVSTATE', 'UNVBUTTON', 'UNVTITLE', 'UNVNOTE', 'UNVOK', 'UNVDONE', 'UNVNOBUTTON') { $l += L $D "OK $k x" }
        # game update V8.3.6 story 4: Unverified Allow installed from BROWSE
        $l += L $M 'INSTALL ask nuclearnightmare-community.unv-allow set=nuclearnightmare-community.unv-allow@0.1.0'
        $l += L $M "INSTALL done outcome=ok txn=$TX owners=1 ops=4"
        $l += L 'Nucleus' "native: catalog: stage job 3 started (nuclearnightmare-community.unv-allow 0.1.0)"
        $l += L 'Nucleus' "native: catalog: stage job 3 done: ok: 1 mod staged; txn $TX"
        $l += L $D 'CLICK RESTART NOW at (10,10)'
        $l += L $M 'RESTART mode=direct pending=1'
    } else {
        $l += L $M 'CATALOG done outcome=ok source=network packages=5 index_issued=2026-10-30T23:11:49Z'
        $l += L 'HudClock' 'CONNECT ok Nucleus 0.27.1 (pong 0.27.1 boot=1)'
        $l += L $M 'APPLY result applied reason=- path=- attempts=0'
        $l += L $M 'APPLY ack ok'
        foreach ($k in 'UPAPPLIED', 'UPCORE', 'UPLOADED', 'UPJSON', 'UPOLDFILE', 'UPWMKEPT', 'UPWMLINE', 'UPMODSTXT', 'UPNONOTICE2', 'UPOLDBEFORE', 'UPROW2', 'UPWMROW2') { $l += L $D "OK $k x" }
        foreach ($k in 'UPORPHROWS', 'UPHAND', 'UPORPHNOLINE', 'UPORPHTITLE', 'UPORPHDONE', 'UPORPHNOTCAT', 'UPORPHCONFBTNS', 'UPORPHCONFFOCUS', 'UPORPHCONFHINTS') { $l += L $D "OK $k x" }
        $l += L $M 'UNINSTALL ask nuclearnightmare-community.mod-manager-orphan'
        $l += L $M 'UNINSTALL stage job=3'
        $l += L $M "UNINSTALL done outcome=ok txn=$TX files=1 kept=0"
        $l += L $M "UNINSTALL ask $HCID"
        $l += L $M 'UNINSTALL stage job=2'
        $l += L 'Nucleus' "native: catalog: unstage job 2 started ($HCID 0.3.1)"
        $l += L $M "UNINSTALL done outcome=ok txn=$TX files=4 kept=0"
        $l += L $M 'APPLY start ok'
        foreach ($k in 'UPUNTITLE2', 'UPUNCONFBTNS', 'UPUNCONFFOCUS', 'UPUNCONFHINTS', 'UPUNDONE2', 'UPWAIT2', 'UPOLD') { $l += L $D "OK $k x" }
        $l += L $D 'END result=PASS checks=60 failures=0'
    }
    return $l
}
$u1 = UpdateSession 1; $u2 = UpdateSession 2
$utail = @("[run.ps1] FIXTURE server pid=7 port=50123 cert=$('ab' * 32) config=NuclearNightmare/Binaries/Win64/ue4ss/NucleusData/catalog-test.json") + $itail
function UpdateLog($p1 = $u1, $p2 = $u2, $tl = $utail) { @($p1) + $iS2 + @($p2) + @($tl) }
$ugood = UpdateLog
Expect $ugood 'update' 0 'update: passes' 'All checks passed' 'vm'
Expect (UpdateLog -p2 ($u2 -replace 'OK UPOLD x', 'FAIL UPOLD x')) 'update' 1 'update: the helper''s .old still there fails' 'session 2: .*OK UPOLD ' 'vm'
Expect (UpdateLog -p2 ($u2 -replace 'kept=0', 'kept=1')) 'update' 1 'update: session 2''s uninstall keeping a file fails' 'session 2: ' 'vm'
Expect (UpdateLog -p2 ($u2 | Where-Object { $_ -notmatch 'mod-manager-orphan' })) 'update' 1 'update: no orphan uninstall in session 2 fails' 'session 2: ' 'vm'
Expect (UpdateLog -p2 ($u2 -replace 'UNINSTALL done outcome=ok txn=(\w+) files=1 ', 'UNINSTALL done outcome=not-in-catalog txn=$1 files=1 ')) 'update' 1 'update: the orphan refused as not-in-catalog fails' 'session 2: ' 'vm'
Expect (UpdateLog -p2 ($u2 | Where-Object { $_ -notmatch 'APPLY start ok' })) 'update' 1 'update: no helper started in session 2 fails' 'session 2: ' 'vm'
Expect (UpdateLog -tl $itail) 'update' 1 'update: no fixture server fails' 'FIXTURE server' 'vm'
Expect (UpdateLog -p1 ($u1 | Where-Object { $_ -notmatch 'OK UPHELD' })) 'update' 1 'update: no held-back panel check fails' 'session 1: .*OK UPHELD ' 'vm'
Expect (UpdateLog -p1 ($u1 | Where-Object { $_ -notmatch 'NOTICE shown' })) 'update' 1 'update: no title notice fails' 'session 1: ' 'vm'
Expect (UpdateLog -p1 ($u1 -replace "skipped=$WMID", 'skipped=-')) 'update' 1 'update: UPDATE ALL not skipping the off mod fails' 'UPDATEALL' 'vm'
Expect (UpdateLog -p1 ($u1 -replace "set=$NUID@0\.27\.1,", 'set=')) 'update' 1 'update: no Nucleus in UPDATE ALL fails' 'session 1: ' 'vm'
Expect (UpdateLog -p1 ($u1 -replace "set=$NUID@0\.27\.1,$HCID@0\.3\.1", "set=$NUID@0.27.1,$HCID@0.3.1,$WMID@0.2.2")) 'update' 1 'update: the off mod in the set fails' 'session 1: ' 'vm'
Expect (UpdateLog -p1 ($u1 + (L $M 'UPDATE stage job=3'))) 'update' 1 'update: a second stage job fails' 'session 1: ' 'vm'
Expect (UpdateLog -p1 ($u1 + (L $M "UNINSTALL ask $WMID"))) 'update' 1 'update: an uninstall in session 1 fails' 'session 1: ' 'vm'
Expect (UpdateLog -p1 ($u1 | Where-Object { $_ -notmatch 'catalog-test\.json read' })) 'update' 1 'update: no test main.dll in session 1 fails' 'session 1: ' 'vm'
Expect (UpdateLog -p2 ($u2 + (L 'Nucleus' 'native: catalog: NN-CORE-CATALOG-TEST-BUILD-NEVER-PACKAGE: catalog-test.json read (x)'))) 'update' 1 'update: the test main.dll still in session 2 fails' 'session 2: ' 'vm'
Expect (UpdateLog -p2 ($u2 + (L $M 'NOTICE shown n=1'))) 'update' 1 'update: a notice in session 2 fails' 'session 2: ' 'vm'
Expect (UpdateLog -p2 ($u2 | Where-Object { $_ -notmatch 'OK UPWMKEPT' })) 'update' 1 'update: WhistleMute not kept at its version fails' 'session 2: ' 'vm'
Expect (UpdateLog -p2 ($u2 + (L 'WhistleMute' 'CONNECT ok Nucleus 0.27.1 (pong 0.27.1 boot=1)'))) 'update' 1 'update: the off WhistleMute running fails' 'session 2: ' 'vm'
Expect (UpdateLog -p2 ($u2 + (L 'Nucleus' 'ERROR boom'))) 'update' 1 'update: an ERROR line fails' '' 'vm'

# ---------------------------------------------------------------- layout (Mod Manager v2 story 9): two sessions in one log
$WPID = 'nuclearnightmare-community.waypoints'
function LayoutSession([int] $n) {
    $l = (Start-Log) + @(
        (L $D 'SCENARIO layout'), (L $D "LAYOUT session $n"), (L $D 'LOADED 120 steps'),
        (L $M 'CONNECT ok Nucleus 0.8.0 (pong 0.8.0 boot=1)'), (L $M 'CATALOG refresh job=1'), (L $M "READY entry=manage need=$NEEDV"),
        (L $M "APPLY status staged=none result=$(if ($n -eq 1) { 'none' } else { 'applied' }) changes=0 attempts=0"))
    if ($n -eq 1) {
        $l += L 'Nucleus' 'native: catalog: NN-CORE-CATALOG-TEST-BUILD-NEVER-PACKAGE: catalog-test.json read (keys 3, proxy 127.0.0.1:5, pinned certificate yes)'
        $l += L $M 'CATALOG done outcome=ok source=network packages=5 index_issued=2026-11-21T00:59:08Z'
        $l += L $M 'TAB installed shown=6 total=6'
        $l += L $M 'SHOW all shown=6 total=6'
        foreach ($mr in "$HCID state=on flag=revoked act=update", "$NUID state=always flag=update act=update", "nuclearnightmare-community.mod-manager state=always flag=none act=configure",
            "$WMID state=on flag=none act=configure", "ModManagerFixture state=off flag=needs act=configure", "ModManagerBase state=on flag=none act=configure") { $l += L $M "MROW installed $mr" }
        $l += L $M "PANEL $HCID visible=1"
        $l += L $M "NEEDTEXT $HCID 1 Nucleus (Mod Core) 0.28.0 or later $([char]0xB7) you have 0.36.0"
        $l += L $M "PANEL nuclearnightmare-community.mod-manager visible=1"
        foreach ($sv in @(@('on', 4), @('off', 1), @('updates', 2), @('problems', 2), @('all', 6))) { $l += L $M "SHOW $($sv[0]) shown=$($sv[1]) total=6" }
        $l += L $M 'BROWSE open shown=5 total=5 state=ok'
        $l += L $M 'TAB browse shown=5 total=5'
        foreach ($mr in "$HCID state=revoked flag=none act=update", "$WPID state=available flag=none act=install", "nuclearnightmare-community.mod-manager state=installed flag=none act=configure", "$NUID state=update flag=none act=update", "$WMID state=installed flag=none act=configure") { $l += L $M "MROW browse $mr" }
        $l += L $M "ACTION install $WPID"
        $l += L $M "INSTALL ask $WPID set=$WPID@0.3.1"
        $l += L $M "INSTALL done outcome=ok txn=$TX owners=1 ops=9"
        $l += L $M 'APPLY start ok'
        $l += L $M "ACTION update $HCID"
        $l += L $M "UPDATE ask $HCID set=$HCID@0.3.1"
        $l += L $M "UPDATE done outcome=ok txn=$TX owners=1 ops=5"
        $l += L $M "ACTION update $NUID"
        $l += L $M "UPDATE ask $NUID set=$NUID@0.28.1"
        $l += L $M "UPDATE done outcome=ok txn=$TX owners=1 ops=60"
        $l += L $M 'ACTION toggle ModManagerFixture'
        $l += L $M 'TOGGLE ModManagerFixture on'
        $l += L $M 'TAB installed shown=6 total=6'
        $l += L $M 'SHOW all shown=6 total=6'
        foreach ($mr in "$HCID state=on flag=staged act=configure", "$NUID state=always flag=staged act=configure", "nuclearnightmare-community.mod-manager state=always flag=none act=configure",
            "$WMID state=on flag=none act=configure", "ModManagerFixture state=onAfter flag=needs act=configure", "ModManagerBase state=on flag=none act=configure") { $l += L $M "MROW installed $mr" }
        $l += L $M 'ACTION toggle ModManagerFixture'
        $l += L $M 'TOGGLE ModManagerFixture off'
        $l += L $M "ACTION toggle $WMID"
        $l += L $M 'TOGGLE WhistleMute off'
        $l += L $M 'TAB installed shown=6 total=6'
        $l += L $M 'SHOW all shown=6 total=6'
        foreach ($mr in "$HCID state=on flag=staged act=configure", "$NUID state=always flag=staged act=configure", "nuclearnightmare-community.mod-manager state=always flag=none act=configure",
            "$WMID state=offAfter flag=none act=configure", "ModManagerFixture state=off flag=needs act=configure", "ModManagerBase state=on flag=none act=configure") { $l += L $M "MROW installed $mr" }
        $l += L $M "ACTION uninstall $WMID"
        $l += L $M "UNINSTALL ask $WMID"
        $l += L $M "UNINSTALL done outcome=ok txn=$TX files=3 kept=0"
        $l += L $M "ACTION configure $HCID"
        $l += L $M 'CONFIGURE 3 HudClock'
        foreach ($k in 'open', 'focus', 'show on', 'show off', 'show updates', 'show problems', 'show all', 'f2', 'browse', 'toggle') {
            $l += L $D "FIXSIZE $k card=(100,50)-(766,450)"
            $l += L $D "OK LYFIXSIZE $k the card keeps its rectangle"
        }
        foreach ($k in 'on', 'off', 'updates', 'problems', 'all') { $l += L $D "OK LYSHOW $k x"; $l += L $D "OK LYCOUNTSHOW $k x"; $l += L $D "OK LYDDSHOW SHOW x" }
        # v2 story 14: the drop-downs' lists, the line, R (only the clear and its refill between KEY R and LYCLEAR)
        foreach ($k in 1..6) { $l += L $D "OK DDFIT SHOW x"; $l += L $D "OK DDCLIP SHOW x" }
        foreach ($k in 'LYDDSHOW2', 'LYFIT', 'LYDDCAT', 'LYLINE', 'LYRNOKEY', 'LYRFOCUS', 'LYRNOOP') { $l += L $D "OK $k x" }
        $l += L $M 'COUNTS show 6,4,1,2,2'
        $l += L $M 'COUNTS cat 6,0,0,0,1,3,2,1,1,0,0,0,0,0,0'
        $l += L $M 'FILTERS tab=installed shown=2 total=6 active=Show: On | Category: Quality of Life'
        $l += L $D 'KEY R'
        $l += L $M 'CLEAR tab=installed'
        $l += L $M 'COUNTS show 6,4,1,2,2'
        $l += L $M 'TAB installed shown=6 total=6'
        $l += L $M 'SHOW all shown=6 total=6'
        foreach ($mr in "$HCID state=on flag=revoked act=update", "$NUID state=always flag=update act=update", "nuclearnightmare-community.mod-manager state=always flag=none act=configure",
            "$WMID state=on flag=none act=configure", "ModManagerFixture state=off flag=needs act=configure", "ModManagerBase state=on flag=none act=configure") { $l += L $M "MROW installed $mr" }
        $l += L $M 'FILTERS tab=installed shown=6 total=6 active=-'
        $l += L $D 'OK LYCLEAR CLEAR reset every filter'
        foreach ($k in 'LYINSTALLED', 'LYUPDCOUNT', 'LYPANEL', 'LYPANELDOWN', 'LYPANELHOVER', 'LYPANELCLICK', 'LYNOF2', 'LYBROWSE', 'ROWHEIGHTBROWSE', 'LYSEARCH', 'LYWPINSTALL', 'LYENTRY', 'LYINTITLE', 'LYINCONFBTNS', 'LYINCONFFOCUS', 'LYINCONFHINTS', 'LYUPCONFBTNS', 'LYUPCONFFOCUS', 'LYUPCONFHINTS', 'LYUPKEY', 'LYUNCONFBTNS', 'LYUNCONFFOCUS', 'LYUNCONFHINTS', 'LYUNKEY',
            'LYINDONE', 'LYUPDROWS', 'LYHCUPDATE', 'LYUPD1', 'LYCOREFOCUS', 'LYCORETITLE', 'LYUPD2', 'LYQQ', 'LYRIGHT', 'LYTOGFOCUS', 'LYTOGGLE', 'LYUNFOCUS',
            'LYUNTITLE', 'LYUNDONE', 'LYWAIT', 'LYCFG', 'LYRESTART', 'LYTABS', 'LYSTATECOL', 'LYNODESC', 'LYALWAYS', 'LYFLAGS', 'LYREVFIRST', 'LYCOUNT', 'LYHINTS',
            'LYBACKRIGHT', 'LYNOBACK', 'LYNEEDS', 'LYVERLINE', 'LYLOCKLINE', 'LYFXON', 'LYONAFTER', 'LYUNDOFOCUS', 'LYUNDO', 'LYOFFAFTER',
            'LYNOMATCH_I', 'LYCLEARED_I', 'LYNOMATCH_B', 'LYCLEARED_B') { $l += L $D "OK $k x" }
        foreach ($t in 'installed', 'browse') { foreach ($dv in 'keys', 'pad') { foreach ($r in 'normal', 'revoked') { $l += L $D "OK NAMEMARK $t $r $dv x" } } }
        foreach ($th in 'polar-night', 'nightmare') { foreach ($f in 'focused', 'unfocused') { $l += L $D "OK REVLOOK $th $f x" } }
        $l += L $D 'CLICK RESTART NOW at (10,10)'
        $l += L $M 'RESTART mode=direct pending=4'
    } else {
        $l += L 'Nucleus' 'READY version=0.28.1 native=0.28.1 ue4ss=v3.0.1-1181-g83330635 boot=1'
        $l += L 'HudClock' 'CONNECT ok Nucleus 0.28.1 (pong 0.28.1 boot=1)'
        $l += L 'Waypoints' 'CONNECT ok Nucleus 0.28.1 (pong 0.28.1 boot=1)'
        $l += L $M 'APPLY result applied reason=- path=- attempts=0'
        $l += L $M 'APPLY ack ok'
        foreach ($k in 'LYAPPLIED', 'LYCORE', 'LYHC', 'LYWP', 'LYWMGONE', 'LYMODSTXT', 'LYROW2', 'LYROWS2') { $l += L $D "OK $k x" }
        $l += L $D 'END result=PASS checks=40 failures=0'
    }
    return $l
}
$l1 = LayoutSession 1; $l2 = LayoutSession 2
$shotDir = Join-Path $tmp 'shots'
New-Item -ItemType Directory -Force $shotDir | Out-Null
foreach ($sh in 'p13-installed', 'p13-panel', 'p13-browse', 'p13-updates', 'p13-session2', 'pz-staged', 'pz-notice', 'p13-paused', 'pz-session3',
    'f14-show-open', 'f14-cat-open', 'f14-line-installed', 'f14-cleared', 's16-browse-install', 'nomatch-installed', 'nomatch-browse',
    'c53-installed-revoked-keys', 'c53-installed-revoked-pad', 'c53-installed-normal-keys', 'c53-installed-normal-pad', 'c53-browse-revoked-keys', 'c53-browse-revoked-pad', 'c53-browse-normal-keys', 'c53-browse-normal-pad',
    'c31-browse-revoked-focused-polar-night', 'c31-browse-revoked-unfocused-polar-night', 'c31-browse-revoked-focused-nightmare', 'c31-browse-revoked-unfocused-nightmare') { [IO.File]::WriteAllBytes((Join-Path $shotDir "sp-$sh.png"), [byte[]](137, 80, 78, 71)) }
function LayoutLog($p1 = $l1, $p2 = $l2, $tl = $utail) { @($p1) + $iS2 + @($p2) + @($tl) }
function RunLayout([string[]] $log, [string] $shots = $shotDir) {
    $p = Join-Path $tmp "layout-$([guid]::NewGuid().ToString('N').Substring(0, 6)).log"
    Set-Content $p $log
    $out = & pwsh -NoProfile -NonInteractive -File $check -Log $p -Scenario layout -Target vm -CoreManifest $coreManifest -ShotDir $shots 2>&1 | Out-String
    return @{ Code = $LASTEXITCODE; Out = $out }
}
function ExpectLayout([string[]] $log, [int] $code, [string] $name, [string] $mustSay, [string] $shots = $shotDir) {
    $r = RunLayout $log $shots
    $ok = $r.Code -eq $code -and (-not $mustSay -or $r.Out -match $mustSay)
    if ($ok) { $script:passed++ } else { $script:failed++; Write-Host "FAIL $name (exit $($r.Code), want $code)"; Write-Host ($r.Out -split "`n" | Where-Object { $_ -match 'FAIL|warn' } | Out-String) }
}
ExpectLayout (LayoutLog) 0 'layout: passes' 'All checks passed'
ExpectLayout (LayoutLog -p1 ($l1 | Where-Object { $_ -notmatch 'MROW installed ModManagerBase ' })) 1 'layout: a TAB line without one MROW per row fails' 'followed by 5 MROW'
ExpectLayout (LayoutLog -p1 ($l1 -replace 'SHOW updates shown=2 total=6', 'SHOW updates shown=3 total=6')) 1 'layout: SHOW UPDATES not 2 fails' 'SHOW updates shown=2'
ExpectLayout (LayoutLog -p1 ($l1 | Where-Object { $_ -notmatch "MROW browse $WPID " })) 1 'layout: Waypoints not on BROWSE fails' 'waypoints'
ExpectLayout (LayoutLog -p1 ($l1 -replace "MROW installed $NUID state=always", "MROW installed $NUID state=on")) 1 'layout: core not ALWAYS ON fails' 'state=always'
ExpectLayout (LayoutLog -p1 ($l1 -replace 'state=onAfter', 'state=on')) 1 'layout: no ON AFTER RESTART fails' 'onAfter'
ExpectLayout (LayoutLog -p1 ($l1 -replace 'state=offAfter', 'state=off')) 1 'layout: no OFF AFTER RESTART fails' 'offAfter'
ExpectLayout (LayoutLog -p1 ($l1 + (L $M 'MROW installed x.y state=installed flag=none act=configure'))) 1 'layout: an old state key fails' 'state='
ExpectLayout (LayoutLog -p1 ($l1 -replace 'or later', '>=')) 1 'layout: a raw need in NEEDTEXT fails' 'NEEDTEXT'
ExpectLayout (LayoutLog -p1 ($l1 -replace 'FIXSIZE f2 card=\(100,50\)-\(766,450\)', 'FIXSIZE f2 card=(100,50)-(766,460)')) 1 'layout: a card that moved fails' 'FIXSIZE'
ExpectLayout (LayoutLog -p1 ($l1 | Where-Object { $_ -notmatch 'OK LYSHOW problems' })) 1 'layout: a missing LYSHOW fails' 'LYSHOW'
# v2 story 14: R reaching anything else, no CLEAR line, no FILTERS line with two plates, a missing f14 screenshot
$iR = [array]::IndexOf($l1, ($l1 | Where-Object { $_ -match 'KEY R$' } | Select-Object -First 1))
ExpectLayout (LayoutLog -p1 ($l1[0..$iR] + (L 'HudClock' 'reload pressed') + $l1[($iR + 1)..($l1.Count - 1)])) 1 'layout: R reaching another line fails' 'R reached something else'
ExpectLayout (LayoutLog -p1 ($l1[0..$iR] + (L $M 'WARN something') + $l1[($iR + 1)..($l1.Count - 1)])) 1 'layout: a WARN after R fails' 'R reached something else'
ExpectLayout (LayoutLog -p1 ($l1 | Where-Object { $_ -notmatch 'CLEAR tab=installed' })) 1 'layout: no CLEAR line fails' 'CLEAR tab=installed'
ExpectLayout (LayoutLog -p1 ($l1 | Where-Object { $_ -notmatch 'active=Show: On' })) 1 'layout: no line with two plates fails' 'Show: On'
ExpectLayout (LayoutLog -p1 ($l1 | Where-Object { $_ -notmatch 'OK LYRFOCUS' })) 1 'layout: focus not kept after R fails' 'LYRFOCUS'
Remove-Item (Join-Path $shotDir 'sp-f14-cleared.png')
ExpectLayout (LayoutLog) 1 'layout: a missing f14 screenshot fails' 'sp-f14-cleared'
[IO.File]::WriteAllBytes((Join-Path $shotDir 'sp-f14-cleared.png'), [byte[]](137, 80, 78, 71))
ExpectLayout (LayoutLog -p1 ($l1 | Where-Object { $_ -notmatch 'TOGGLE ModManagerFixture off' })) 1 'layout: no UNDO fails' 'TOGGLE'
ExpectLayout (LayoutLog) 1 'layout: a missing screenshot fails' 'sp-p13-panel' (Join-Path $tmp 'noshots')
ExpectLayout (LayoutLog -p1 ($l1 + (L $M "PANEL $HCID visible=0"))) 1 'layout: a hidden panel fails (story 16)' 'visible=0'
ExpectLayout (LayoutLog -p1 ($l1 | Where-Object { $_ -notmatch 'TOGGLE WhistleMute off' })) 1 'layout: no TOGGLE fails' 'TOGGLE'
ExpectLayout (LayoutLog -p1 ($l1 -replace "UNINSTALL done outcome=ok", 'UNINSTALL done outcome=changed')) 1 'layout: a refused uninstall fails' 'session 1: '
ExpectLayout (LayoutLog -p1 ($l1 + (L $M 'ACTION stale m3'))) 1 'layout: a stale click fails' 'ACTION stale'
ExpectLayout (LayoutLog -p1 ($l1 | Where-Object { $_ -notmatch 'OK LYNOMATCH_B' })) 1 'layout: a missing no-match check fails (story 25)' 'LYNOMATCH_B'
ExpectLayout (LayoutLog -p1 ($l1 | Where-Object { $_ -notmatch 'OK LYPANELHOVER' })) 1 'layout: no hover PANEL check fails' 'LYPANELHOVER'
ExpectLayout (LayoutLog -p1 ($l1 | Where-Object { $_ -notmatch 'OK NAMEMARK browse \w+ pad' })) 1 'layout: a mark on a focused row name fails (core story 53)' 'NAMEMARK browse'
ExpectLayout (LayoutLog -p1 ($l1 | Where-Object { $_ -notmatch 'OK REVLOOK nightmare ' })) 1 'layout: no nightmare revoked look fails (v2 story 31)' 'REVLOOK nightmare'
ExpectLayout (LayoutLog -p2 ($l2 | Where-Object { $_ -notmatch '\[Waypoints\]' })) 1 'layout: Waypoints not running in session 2 fails' 'Waypoints'
ExpectLayout (LayoutLog -p2 ($l2 | Where-Object { $_ -notmatch 'OK LYWMGONE' })) 1 'layout: WhistleMute not gone fails' 'LYWMGONE'
ExpectLayout (LayoutLog -p2 ($l2 + (L 'Nucleus' 'ERROR boom'))) 1 'layout: an ERROR line fails' ''
Remove-Item (Join-Path $shotDir 'sp-p13-updates.png')
ExpectLayout (LayoutLog) 1 'layout: a missing screenshot fails' 'sp-p13-updates'
ExpectLayout (LayoutLog) 1 'layout: a missing screenshot folder fails' 'no screenshot folder' (Join-Path $tmp 'no-shots-here')
[IO.File]::WriteAllBytes((Join-Path $shotDir 'sp-p13-updates.png'), [byte[]](137, 80, 78, 71))
(Get-Item (Join-Path $shotDir 'sp-p13-browse.png')).LastWriteTime = [datetime]'2026-11-01T00:00:00'
ExpectLayout (LayoutLog) 1 'layout: a screenshot older than the log fails' 'sp-p13-browse\.png is older than the log'

# ---------------------------------------------------------------- icons (Mod Manager v2 story 12): one session
$IMID = 'nuclearnightmare-community.icon-mismatch'
function IconsLog {
    $l = (Start-Log) + @(
        (L $D 'SCENARIO icons'), (L $D 'LOADED 90 steps'),
        (L $M 'CONNECT ok Nucleus 0.33.0 (pong 0.33.0 boot=1)'), (L $M 'CATALOG refresh job=1'), (L $M "READY entry=manage need=$NEEDV"),
        (L $M 'APPLY status staged=none result=none changes=0 attempts=0'),
        (L 'Nucleus' 'native: catalog: NN-CORE-CATALOG-TEST-BUILD-NEVER-PACKAGE: catalog-test.json read (keys 3, proxy 127.0.0.1:5, pinned certificate yes)'),
        (L $M 'CATALOG done outcome=ok source=network packages=6 index_issued=2026-11-21T00:59:08Z'),
        (L $M "ICON fetch $HCID v=0.3.1 job=2"), (L $D 'OK ICHELD x'),
        (L $M 'TAB installed shown=2 total=2'), (L $M "MROW installed 1 id=$NUID act=update state=update"), (L $M "MROW installed 2 id=$HCID act=update state=revoked"),
        (L $M "ICON show row $WPID as=letter"),
        (L $M 'TAB browse shown=2 total=2'), (L $M "MROW browse 1 id=$HCID act=update state=revoked"), (L $M "MROW browse 2 id=$WPID act=install state=available"),
        (L $D 'OK ICWPROW x'), (L $M "ACTION install $WPID"), (L $M "INSTALL ask $WPID set=$WPID@0.3.1"),
        (L $M 'ICON busy-wait install'), (L $D 'OK ICBUSYWAIT x'), (L $D 'OK ICNOTBUSY x'), (L $D 'OK ICRELEASE x'),
        (L $M "ICON done $HCID outcome=ok cached=0"), (L $M 'INSTALL stage job=3'),
        (L $M "INSTALL done outcome=ok txn=$TX owners=1 ops=9"), (L $M 'APPLY start ok'), (L $D 'OK ICINSTALL x'),
        (L $M "ICON fetch $WMID v=0.2.1 job=4"), (L $M "ICON done $WMID outcome=ok cached=0"),
        (L $M "ICON fetch $WPID v=0.3.1 job=5"), (L $M "ICON done $WPID outcome=ok cached=0"),
        (L $M "ICON fetch $IMID v=0.1.0 job=6"), (L $M "ICON done $IMID outcome=hash-mismatch cached=0"),
        (L $M "WARN image 'm3.im': cache '$('ab' * 32)' can't be shown (600x600 pixels, outside 64 to 512); showing a placeholder"),
        (L $M "ICON failed $WMID 600x600-pixels,-outside-64-to-512"),
        (L $M "ICON show row $HCID as=icon"), (L $M "ICON show row $WPID as=icon"), (L $M "ICON show row $WMID as=letter"),
        (L $M "ICON show row $IMID as=letter"), (L $M "ICON show row $NUID as=letter"), (L $M "ICON show panel $NUID as=letter"), (L $M "ICON show panel $HCID as=icon"),
        (L $D 'OK ICSLOT installed HUD Clock shows icon (icon)'), (L $D 'OK ICSLOT browse Map Waypoints+ shows icon (icon)'),
        (L $D 'OK ICSLOT browse Whistle Emote Mute shows letter (letter)'), (L $D 'OK ICSLOT browse Icon Mismatch shows letter (letter)'),
        (L $D 'OK ICPANELICON x'), (L $D 'OK ICPANELLETTER x'), (L $D 'OK ICLOG x'), (L $D 'OK ICMISMATCH x'), (L $D 'OK ICNOCORE x'),
        (L $D 'END result=PASS checks=30 failures=0'))
    $l + @("[run.ps1] FIXTURE server pid=7 port=50123 cert=$('ab' * 32) config=NuclearNightmare/Binaries/Win64/ue4ss/NucleusData/catalog-test.json", '[run.ps1] RUN finished',
        ('[run.ps1] FILES changed: mods.txt sha256 ' + ('A' * 64) + ' -> ' + ('B' * 64)))
}
$icShots = Join-Path $tmp 'icshots'
New-Item -ItemType Directory -Force $icShots | Out-Null
foreach ($sh in 'ic-installed', 'ic-browse', 'ic-panel-icon', 'ic-panel-letter') { [IO.File]::WriteAllBytes((Join-Path $icShots "sp-$sh.png"), [byte[]](137, 80, 78, 71)) }
function ExpectIcons([string[]] $log, [int] $code, [string] $name, [string] $mustSay, [string] $shots = $icShots) {
    $p = Join-Path $tmp "icons-$([guid]::NewGuid().ToString('N').Substring(0, 6)).log"
    Set-Content $p $log
    $out = & pwsh -NoProfile -NonInteractive -File $check -Log $p -Scenario icons -Target vm -CoreManifest $coreManifest -ShotDir $shots 2>&1 | Out-String
    $ok = $LASTEXITCODE -eq $code -and (-not $mustSay -or $out -match $mustSay)
    if ($ok) { $script:passed++ } else { $script:failed++; Write-Host "FAIL $name (exit $LASTEXITCODE, want $code)"; Write-Host ($out -split "`n" | Where-Object { $_ -match 'FAIL|warn' } | Out-String) }
}
$ic = IconsLog
ExpectIcons $ic 0 'icons: passes' 'All checks passed'
ExpectIcons ($ic | Where-Object { $_ -notmatch 'ICON busy-wait install' }) 1 'icons: no busy-wait fails' 'busy-wait'
ExpectIcons (@($ic | Where-Object { $_ -notmatch 'INSTALL stage job=' }) | ForEach-Object { $_; if ($_ -match 'ICON busy-wait install') { L $M 'INSTALL stage job=3' } }) 1 'icons: the stage before the icon job ended fails' 'want increasing'
ExpectIcons ($ic + (L $M "ICON show row $IMID as=icon")) 1 'icons: IconMismatch shown as an icon fails' 'icon-mismatch'
ExpectIcons ($ic + (L $M "ICON fetch $NUID v=0.33.1 job=9")) 1 'icons: an icon asked for core fails' 'ICON fetch'
ExpectIcons ($ic + (L $M 'WARN something else')) 1 'icons: another WARN fails' 'WARN'
ExpectIcons ($ic + (L $M "ICON failed $HCID not-a-PNG")) 1 'icons: HUD Clock failed fails' 'ICON failed'
ExpectIcons ($ic -replace "ICON done $IMID outcome=hash-mismatch", "ICON done $IMID outcome=ok") 1 'icons: no hash-mismatch fails' 'hash-mismatch'
ExpectIcons ($ic + (L $M 'CATALOG refresh busy')) 1 'icons: CATALOG refresh busy fails' 'refresh busy'
ExpectIcons $ic 1 'icons: a missing screenshot folder fails' 'no screenshot folder' (Join-Path $tmp 'no-icshots')


# ---------------------------------------------------------------- pause (Mod Manager v2 story 11): three sessions in one log
function PauseSession([int] $n) {
    $l = (Start-Log) + @((L $D 'SCENARIO pause'), (L $D "PAUSE session $n"), (L $D 'LOADED 90 steps'))
    if ($n -ne 2) { foreach ($mm in 'HudClock', 'WhistleMute', 'Waypoints') { $l += U "Starting Lua mod '$mm'" } }
    $l += @((L $M 'CONNECT ok Nucleus 0.8.0 (pong 0.8.0 boot=1)'), (L $M 'PAUSE keep=ModManagerDriver'), (L $M "READY entry=manage need=$NEEDV"),
        (L $M "APPLY status staged=none result=$(if ($n -eq 1) { 'none' } else { 'applied' }) changes=0 attempts=0"))
    if ($n -eq 1) {
        $l += L $M 'PAUSE state paused=false n=0 staged=none'
        $l += L $M 'PAUSE keep=ModManagerDriver'
        foreach ($mm in 'HudClock modstxt=on enabledtxt=no paks=1', 'WhistleMute modstxt=on enabledtxt=no paks=0', 'Waypoints modstxt=on enabledtxt=no paks=0') { $l += L 'Nucleus' "native: pause: pause: $mm" }
        $l += L 'Nucleus' "native: pause: staged n=3 txn=$TX"
        $l += L $M 'PAUSE stage n=3 asked=3'
        $l += L $M 'APPLY start ok'
        $l += L $M 'PAUSE state paused=false n=0 staged=pause'
        foreach ($k in 'PZLOADED1', 'PZPAK1', 'PZNOREC1', 'PZKEEP', 'PZSAVED', 'PZBUTTON', 'PZNOSLOT1', 'PZSTAGE', 'PZWAIT', 'PZNOTYET', 'PZRESTART1') { $l += L $D "OK $k x" }
        $l += L $D 'CLICK RESTART NOW at (10,10)'
        $l += L $M 'RESTART mode=direct pending=1'
    } elseif ($n -eq 2) {
        $l += L $M 'PAUSE state paused=true n=3 staged=none'
        $l += L $M 'NOTICE paused shown n=3'
        $l += L $M 'APPLY result applied reason=- path=- attempts=1'
        $l += L $M 'APPLY ack ok'
        # v2 story 13: the rows' state column while paused
        foreach ($mr in "nuclearnightmare-community.nucleus state=always flag=none act=configure", "nuclearnightmare-community.hud-clock state=paused flag=none act=configure",
            "ModManagerBase state=off flag=none act=configure") { $l += L $M "MROW installed $mr" }
        $l += L 'Nucleus' "native: pause: enable staged n=3 missing=0 txn=$TX"
        $l += L $M 'ENABLE stage n=3 missing=0'
        $l += L $M 'APPLY start ok'
        foreach ($k in 'PZOFF2', 'PZCORE2', 'PZPAK2', 'PZOFFPAK', 'PZLINE2', 'PZKEEPON2', 'PZREC', 'PZRECOFF', 'PZSETTINGS2', 'PZNOTICE', 'PZNOTICELOG', 'PZSTATE2',
            'PZROW', 'PZBANNER', 'PZBUTTON2', 'PZENABLE', 'PZWAIT2', 'PZRESTART2', 'PZROWOFF', 'PZROWCORE', 'PZONERESUME') { $l += L $D "OK $k x" }
        $l += L $M 'AUDIT mm-paused done elements=90 faults=0' # UI design system story 4
        $l += L $D 'CLICK RESTART NOW at (10,10)'
        $l += L $M 'RESTART mode=direct pending=1'
    } else {
        $l += L $M 'PAUSE state paused=false n=0 staged=none'
        $l += L 'HudClock' 'CONNECT ok Nucleus 0.8.0 (pong 0.8.0 boot=1)'
        foreach ($k in 'PZLOADED3', 'PZPAK3', 'PZMODSTXT', 'PZNOREC3', 'PZSTATE3', 'PZAPPLIED3', 'PZSETTINGS3', 'PZNONOTICE') { $l += L $D "OK $k x" }
        $l += L $D 'END result=PASS checks=60 failures=0'
    }
    return $l
}
$z1 = PauseSession 1; $z2 = PauseSession 2; $z3 = PauseSession 3
$zS2 = '[run.ps1] SESSION 2 (relaunched by the game)'; $zS3 = '[run.ps1] SESSION 3 (relaunched by the game)'
$ztail = @('[run.ps1] RELAUNCH old=1 new=2 cmdline=same userdir=yes', '[run.ps1] RELAUNCH old=2 new=3 cmdline=same userdir=yes', '[run.ps1] RUN finished', '[run.ps1] FILES unchanged')
$pzShots = Join-Path $tmp 'pz-shots'
New-Item -ItemType Directory -Force $pzShots | Out-Null
foreach ($sh in 'pz-staged', 'pz-notice', 'p13-paused', 'pz-session3') { [IO.File]::WriteAllBytes((Join-Path $pzShots "sp-$sh.png"), [byte[]](137, 80, 78, 71)) }
function PauseLog($p1 = $z1, $p2 = $z2, $p3 = $z3, $tl = $ztail) { @($p1) + $zS2 + @($p2) + $zS3 + @($p3) + @($tl) }
function ExpectPause([string[]] $log, [int] $code, [string] $name, [string] $mustSay, [string] $shots = $pzShots) {
    $p = Join-Path $tmp "pause-$([guid]::NewGuid().ToString('N').Substring(0, 6)).log"
    Set-Content $p $log
    $out = & pwsh -NoProfile -NonInteractive -File $check -Log $p -Scenario pause -Target vm -CoreManifest $coreManifest -ShotDir $shots 2>&1 | Out-String
    $ok = $LASTEXITCODE -eq $code -and (-not $mustSay -or $out -match $mustSay)
    if ($ok) { $script:passed++ } else { $script:failed++; Write-Host "FAIL $name (exit $LASTEXITCODE, want $code)"; Write-Host ($out -split "`n" | Where-Object { $_ -match 'FAIL|warn' } | Out-String) }
}
ExpectPause (PauseLog) 0 'pause: passes' 'All checks passed'
ExpectPause (PauseLog -p2 ($z2 + (U "Starting Lua mod 'WhistleMute'"))) 1 'pause: a paused mod loading in session 2 fails' "session 2: !Starting Lua mod 'WhistleMute'"
ExpectPause (PauseLog -p2 ($z2 + (L 'Waypoints' 'loaded'))) 1 'pause: a paused mod logging in session 2 fails' 'session 2: '
ExpectPause (PauseLog -p3 ($z3 | Where-Object { $_ -notmatch "Starting Lua mod 'Waypoints'" })) 1 'pause: a mod not back in session 3 fails' "session 3: #1\|Starting Lua mod 'Waypoints'"
ExpectPause (PauseLog -p1 ($z1 -replace 'PAUSE stage n=3 asked=3', 'PAUSE stage n=4 asked=4')) 1 'pause: four mods paused fails' 'PAUSE stage n=3'
ExpectPause (PauseLog -p1 ($z1 | Where-Object { $_ -notmatch 'paks=1' })) 1 'pause: HudClock''s pak not renamed fails' 'HudClock modstxt=on'
ExpectPause (PauseLog -p2 ($z2 | Where-Object { $_ -notmatch 'NOTICE paused shown n=3' })) 1 'pause: no paused notice fails' 'NOTICE paused shown'
ExpectPause (PauseLog -p3 ($z3 + (L $M 'NOTICE paused shown n=3'))) 1 'pause: the notice after ENABLE fails' 'session 3: !'
ExpectPause (PauseLog -p3 ($z3 -replace 'APPLY status staged=none result=applied', 'APPLY status staged=none result=failed')) 1 'pause: the enable not applied fails' 'session 3: #1'
ExpectPause (PauseLog -p2 ($z2 -replace 'ENABLE stage n=3 missing=0', 'ENABLE stage n=3 missing=1')) 1 'pause: a missing file at ENABLE fails' 'ENABLE stage n=3 missing=0'
ExpectPause (PauseLog -p2 ($z2 -replace 'OK PZSETTINGS2 x', 'FAIL PZSETTINGS2 x')) 1 'pause: a settings file changed fails' 'PZSETTINGS2'
ExpectPause (PauseLog -p2 ($z2 | Where-Object { $_ -notmatch 'OK PZONERESUME' })) 1 'pause: no single-RESUME check fails' 'PZONERESUME'
ExpectPause (PauseLog -p2 ($z2 -replace 'state=paused', 'state=off')) 1 'pause: no PAUSED row fails' 'state=paused'
ExpectPause (PauseLog -p3 ($z3 -replace 'OK PZMODSTXT x', 'FAIL PZMODSTXT x')) 1 'pause: mods.txt not byte-identical fails' 'PZMODSTXT'
ExpectPause (PauseLog -tl ($ztail -replace 'FILES unchanged', ('FILES changed: mods.txt sha256 ' + ('A' * 64) + ' -> ' + ('B' * 64)))) 1 'pause: FILES changed fails' 'FILES unchanged'
ExpectPause (PauseLog -p1 ($z1 + (L $M 'PAUSE refuse restart-first pending=1 staged=none'))) 1 'pause: a refused switch fails' 'refuse'
ExpectPause (PauseLog -p1 ($z1 + (L 'Nucleus' 'ERROR boom'))) 1 'pause: an ERROR line fails' ''
ExpectPause (PauseLog -tl ($ztail | Select-Object -Skip 1)) 1 'pause: one RELAUNCH only fails' 'RELAUNCH'
ExpectPause (PauseLog -p2 ($z2 -replace 'AUDIT mm-paused done elements=90 faults=0', 'AUDIT mm-paused done elements=90 faults=2')) 1 'pause: an audit fault fails (story 4)' 'AUDIT mm-paused'
ExpectPause (PauseLog -p2 ($z2 | Where-Object { $_ -notmatch 'AUDIT mm-paused' })) 1 'pause: no paused audit fails (story 4)' 'AUDIT mm-paused'
Remove-Item (Join-Path $pzShots 'sp-p13-paused.png')
ExpectPause (PauseLog) 1 'pause: a missing screenshot fails' 'sp-p13-paused'
# ---------------------------------------------------------------- catalogs (catalogs-by-url story 5): two sessions
function CatalogsSession([int] $n) {
    $l = (Start-Log) + @(
        (L $D 'SCENARIO catalogs'), (L $D "CATALOGS session $n"),
        (L $M 'CONNECT ok Nucleus 0.8.0 (pong 0.8.0 boot=1)'), (L $M "READY entry=manage need=$NEEDV"),
        (L $M 'CATALOG done outcome=ok source=network packages=1 index_issued=2026-12-29T00:00:00Z'),
        (L $M "WARN catalog 402C82053E784A14: its icon is the official catalog's picture; not drawn"))
    if ($n -eq 1) {
        foreach ($k in 'CATTAB', 'CATEMPTY', 'CATOFFICIAL', 'CATOFFICIALBADGE', 'CATHTTP', 'CATPROMPT', 'CATKEY', 'CATURL', 'CATCOUNT', 'CATWARN',
            'CATNOTOFFICIAL', 'CATLOOK4CHECK', 'CATLOOK4ADDCATALOG', 'CATMOUSELOOK', 'CATKEYSLOOK', 'CATKEYSLOOKFACE', 'CATENTERATONCE',
            'CATKEYSMOVED', 'CATKEYSMOVEDFACE', 'CATNIGHTMARE', 'CATNIGHTMAREFACE', 'CATNIGHTMAREMOVED', 'CATNIGHTMAREMOVEDFACE', 'CATKEYSDECLINED',
            'CATPADLOOK', 'CATPADLOOKFACE', 'CATPADMOVED', 'CATPADMOVEDFACE', 'CATPADDECLINED', 'CATDECLINEFOCUS', 'CATDECLINED', 'CATDECLINEDLOG', 'CATLIST', 'CATLISTNOEMPTY', 'CATSTATES', 'CATLOOKALIKE',
            'CATDETAIL', 'CATDETAILNOBADGE', 'CATDETAILURL', 'CATDETAILMODS', 'CATTWOROWS', 'CATTWOMARKS', 'CATALPHA', 'CATOFFICIALMARK',
            'CATLOOKMARK', 'CATBANNER', 'CATFROMBUTTON', 'CATFILTER', 'CATFILTERED', 'CATINCONFBTNS', 'CATINCONFFOCUS', 'CATINCONFHINTS', 'CATSTAGED', 'CATPENDING', 'CATNOTICK', 'CATLOOKDETAIL', 'CATINFROM') { $l += L $D "OK $k x" }
        foreach ($i in 1..4) { $l += L $M 'CATALOG accept cancelled' }
        $l += L $M 'CATALOG accept ok 1E2A2358990332CA'
        $l += L $M 'CATALOG accept ok 402C82053E784A14'
        $l += L $M 'INSTALL done outcome=ok txn=0123456789abcdef0123456789abcdef owners=1 ops=4'
        $l += L $D 'CLICK RESTART NOW at (10,10)'
    } else {
        foreach ($k in 'CATBOTHKEYS', 'CATHOSTILEPROMPT', 'CATHOSTILE', 'CATHOSTILEFITS', 'CATHOSTILEMARK', 'CATLONGNAME', 'CATINSTALLED', 'CATREKEYFILES', 'CATREKEYED', 'CATREKEYBANNER', 'CATREFRESHOFF', 'CATBADGE', 'CATNOTOFFERED', 'CATNOTOFFERED2',
            'CATUNREACHABLE', 'CATREMOVETEXT', 'CATKEEPFOCUS', 'CATGONE', 'CATREMOVED', 'CATUNINSTALL', 'CATUNCONFBTNS', 'CATUNCONFFOCUS', 'CATUNCONFHINTS', 'CATUNDONE') { $l += L $D "OK $k x" }
        $l += L 'FixtureAlpha' 'loaded'
        $l += L $M 'CATALOG added 1E2A2358990332CA outcome=re-keyed state=re-keyed packages=0 (x)'
        $l += L $M 'CATALOG remove ok 1E2A2358990332CA'
        $l += L $M 'CATALOG accept ok 5550000000000000'
        $l += L $M 'UNINSTALL done outcome=ok txn=0123456789abcdef0123456789abcdef files=2 '
        $l += L $D 'END result=PASS checks=48 failures=0'
    }
    return $l
}
$c1 = CatalogsSession 1; $c2 = CatalogsSession 2
$ctail = @('[run.ps1] FIXTURE server pid=7 port=50000 cert=' + ('a' * 64) + ' config=x/catalog-test.json') + $itail
function CatalogsLog($p1 = $c1, $p2 = $c2, $tl = $ctail) { @($p1) + $iS2 + @($p2) + @($tl) }
$catShots = Join-Path $tmp 'catalog-shots'
$null = New-Item -ItemType Directory -Force $catShots
foreach ($sh in 'cat-only-official', 'cat-add', 'cat-add-error', 'cat-accept', 'cat-accept-keys', 'cat-accept-keys-moved',
    'cat-accept-nightmare', 'cat-accept-pad', 'cat-accept-pad-moved', 'cat-list', 'cat-detail', 'cat-browse', 'cat-filter', 'cat-install-confirm',
    'cat-installed', 'cat-detail-bad', 'cat-installed-unreachable', 'cat-remove', 'cat-removed', 'cat-detail-lookalike', 'cat-hostile-accept',
    'cat-hostile-list', 'cat-hostile-browse', 'cat-long-refused') { Set-Content (Join-Path $catShots "sp-$sh.png") 'x' }
function ExpectCatalogs([string[]] $log, [int] $code, [string] $name, [string] $mustSay) {
    $p = Join-Path $tmp "catalogs-$([guid]::NewGuid().ToString('N').Substring(0, 6)).log"
    Set-Content $p $log
    $out = & pwsh -NoProfile -NonInteractive -File (Join-Path $repo 'check.ps1') -Log $p -Scenario catalogs -Target vm -ShotDir $catShots 2>&1 | Out-String
    if ($LASTEXITCODE -eq $code -and (-not $mustSay -or $out -match $mustSay)) { $script:passed++ }
    else { $script:failed++; Write-Host "FAIL $name (exit $LASTEXITCODE, want $code)"; Write-Host ($out -split "`n" | Where-Object { $_ -match 'FAIL|warn' } | Out-String) }
}
ExpectCatalogs (CatalogsLog) 0 'catalogs: passes' 'All checks passed'
ExpectCatalogs (CatalogsLog -p1 ($c1 | Where-Object { $_ -notmatch 'OK CATDECLINED ' })) 1 'catalogs: no DECLINE check fails' 'CATDECLINED '
ExpectCatalogs (CatalogsLog -p1 ($c1 | Where-Object { $_ -notmatch 'OK CATMOUSELOOK ' })) 1 'catalogs: no drawn-look check fails' 'CATMOUSELOOK '
ExpectCatalogs (CatalogsLog -p2 ($c2 | Where-Object { $_ -notmatch '\[FixtureAlpha\]' })) 1 'catalogs: the mod not running fails' 'session 2: '
ExpectCatalogs (CatalogsLog -p2 ($c2 -replace 'OK CATREMOVED x', 'FAIL CATREMOVED x')) 1 'catalogs: a failed check fails' 'CATREMOVED'
ExpectCatalogs (CatalogsLog -p2 ($c2 | Where-Object { $_ -notmatch 'official catalog''s picture' })) 1 'catalogs: no official-picture WARN fails' 'session 2: '
ExpectCatalogs (CatalogsLog -p1 ($c1 + (L $M 'WARN something else'))) 1 'catalogs: another WARN fails' 'session 1: '
Remove-Item (Join-Path $catShots 'sp-cat-remove.png')
ExpectCatalogs (CatalogsLog) 1 'catalogs: a missing screenshot fails' 'sp-cat-remove'
Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
Write-Host ("check_test: {0} passed, {1} failed" -f $script:passed, $script:failed)
exit $(if ($script:failed) { 1 } else { 0 })
