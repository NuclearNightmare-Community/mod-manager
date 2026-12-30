<#
.SYNOPSIS
  Judges one run of the Mod Manager from UE4SS.log.
.DESCRIPTION
  Prints the Mod Manager's, the driver's and UE4SS's relevant lines, then checks the patterns the scenario needs.
  A pattern must match somewhere; "!pattern" must match nowhere; "#N|pattern" must match exactly N lines;
  "?pattern" is a soft check (reported as "warn:", never failing); "?!pattern" is a soft check that it matches nowhere.
  Then the scenario's computed checks (screen):
    - the ROW lines: Nucleus, Mod Manager, Mod Manager Base, Mod Manager Dep, ModManagerBare, ModManagerDriver,
      ModManagerFixture, ModManagerLong..., ModManagerPak and ModManagerPakOff each exactly once, in that relative order
      (other installed mods may sit between them), with the values of the stories' I/O matrices; Nucleus's and the Mod
      Manager's expected values (their scope too) come from their deployed mod.json (-CoreManifest; this repo's mod.json). Per row: the
      toggle (lock | on | off), its box (none | live | fixed), the gear (what the row's Configure offers: dim for a disabled CONFIGURE (no
      settings), lit for a settings list; not its look), the status icons (the fixture: build and dependency;
      every other row none), story 12's scope (from the icon's texture: Nucleus and the Mod Manager client, Base host,
      Dep both, Long host-plus, the fixture's retired 'all' and every row without a mod.json unknown), its tooltip
      (stip, that scope's words) and Configure's RUNS ON line (runs, 'RUNS ON: ' and the same words). No row for a
      UE4SS built-in, shared or NuclearNightmare-Windows.
    v2 story 9 (layout D): the toggle and box come from each row's details panel (TURN OFF / ON: lock when absent,
      fixed when disabled), the scope and its words from the panel's WHO NEEDS IT line, the gear from CONFIGURE's
      Configure window; a row has one warning image (status 0 or 1: the fixture's build problem).
    - STATUS (story 6): the Mod Manager's first STATUS line for Nucleus, ModManagerBase, ModManagerDep and ModManagerBare
      is "none"; the fixture's names both games and both dependency problems.
    - MEASURE: the long name's desired width over its allotted width (cut), its right edge, then its version, inside the row
      and the list; ROWHEIGHT: every row 38 units high (story 16).
    - TGFIRST (story 11): the first toggle of the session, before any Configure and with no restart icon shown
      (TGFIRSTCOLD: core's restart texture still cold): ENTER on Dep's focused checkbox
      (TGFIRSTFOCUS) turns it off within 10 s with the restart icon (TGFIRST); core story 42: core's CommonInput calls
      work (CIPROBE: the class, the subsystem, a number input type, a boolean simulated-click flag), the focus chip stays on
      the checkbox, over core's dark IconBack with the icon not in the chip's ink, after that ENTER (CHIP enter1, box
      off) and after a second ENTER (CHIP enter2, box on), a third ENTER turns it off again; a mouse click turns it back
      on within 10 s (TGFIRSTCLICK) and the IconBack is collapsed after it (CHIP backoff); ROWA and ROWAB (story 16: A on Base's selected row moves focus into the panel's first button, TURN OFF, and B returns to the row) ROWTILE, ROWVER and ROWEMPTY (story 17: a real click on a row's tile, version or empty part selects it and the panel follows), ROWGAP (the selection bar clears the row's checkbox by 8 units), MORE_SHOWN and MORE (the ...more button under Nucleus's cut description opens the whole text in core's confirm); MOREONE, MORECLOSE and MOREESC (story 20: that box has one button, CLOSE; CLOSE and Escape close it and focus is back on ...more), each again with a PN suffix in Polar Night, and the shot sp-mm-more-polar-night, THLABELS (Configure's Theme options read Auto, Nightmare, Polar Night; VM: the screenshots sp-mm-row-empty, sp-mm-row-gap, sp-mm-cfg-theme and sp-mm-more exist too), and ROWCB (a mouse click on Dep's row checkbox toggles it and selects its row), CBHOVER and CBAWAY (UI design system story 29: the tick that click draws reaches 3:1 on the hover face with the pointer still on it, and on the normal face once it leaves; VM: the screenshots sp-mm-cb-tick-hover and sp-mm-cb-tick-away exist in -ShotDir, not older than the log by more than two hours), NEEDMET and NEEDUNMET (v2 story 24: Dep's met need in the panel has no icon, its unmet one the warning; VM: the screenshots sp-mm-need-met and sp-mm-need-unmet), CFGDIMINERT and CFGDIMDRAW polar-night / nightmare (v2 story 27: CONFIGURE of a mod without settings is a disabled button that a click and the keys can't use, with its border and the same drawing at rest and hover; VM: the screenshots sp-mm-cfg-off-rest-<theme> and sp-mm-cfg-off-hover-<theme>); TGCONF* and CONFIRMFOCUS (v2 story 23: the TURN OFF confirm is core's: CANCEL left of TURN OFF, focus on CANCEL, the key hints; CANCEL puts focus back on TURN OFF; the other scenarios' confirms have the same three checks, except icons' INSTALL and layout's HUD Clock UPDATE); so Dep is toggled off and on
      three times in the run, nine TOGGLE lines in all.
    - FIXED: no [ModManager] line between the driver's FIXED begin and FIXED end (the lock and a pak's box log nothing).
    - QUIT: the game closed itself ("[run.ps1] RUN game exited") with the driver's "CLICK QUIT at" (a real click on the
      game menu's QUIT; v2 story 26) after its "END result=PASS".
    - FILES (run.ps1 appends it): screen: the pak folders as they were after the deploy (mods.txt may change: the
      scenario turns Base off); no-core and old-core: unchanged.
  restart (story 8; the VM runner's log holds both sessions, split at "[run.ps1] SESSION 2"): the whole log has no
  crash or driver FAIL, "[run.ps1] RELAUNCH ... cmdline=same userdir=yes", "[run.ps1] MOTW ...Restart.exe ZoneId=3",
  Defender's real-time and behaviour monitoring on with no detection, no event 1006/1015/1116/1117 and no Code
  Integrity block since the launch, and build.ps1's scans of main.dll and the helper "no threats found" for the
  packaged files (BUILDSCAN ... package=same); session 1: ModManagerRestart loaded, the driver's RS* checks, core's
  "helper started (mode=direct" once, "[ModManager] RESTART mode=direct pending=1" once, no END line; session 2: the
  Mod Manager running once more, no ModManagerRestart line, no helper started, the driver's facts and RS* checks, END
  result=PASS, then "CLICK QUIT at" (the game menu's QUIT) and the game closing itself. A failed check here is the story's
  evidence: a Defender, SmartScreen or Smart App Control line means stop and report, never work around it.
  apply (Mod Manager v2 story 3; the VM runner's log holds five sessions, split at its "[run.ps1] SESSION <n>" lines,
  which must read 2 relaunched by the game, 3 relaunched by the runner after kill, 4 after close, 5 after exit): the whole log has no
  crash or driver FAIL, "[ModManagerApplyC] loaded" only in session 5, one "RELAUNCH ... cmdline=same userdir=yes", "RUN finished",
  the MOTW and BUILDSCAN lines as restart, Defender's real-time and behaviour monitoring on, detections=0, events=0,
  cfa-events=0 (Controlled Folder Access 1123/1124), codeintegrity-blocks=0. Session 1: the Mod Manager's "APPLY
  status staged=pending result=none" and "APPLY start ok", the driver's AP*1 checks (the helper waiting, RESTART NOW
  shown), "CLICK RESTART NOW", "RESTART mode=direct"; session 2: "[ModManagerApplyA] loaded", "APPLY result applied",
  "APPLY ack ok", the driver's AP*2 checks (stage B pending, start() true, waiting); session 3: A and B loaded, the
  AP*3 checks (stage C, A's file locked, waiting); session 4: "APPLY start ok", "APPLY result failed reason=locked
  path=<A's Scripts\main.lua> attempts=1", "APPLY ack ok", the AP*4 checks (A byte-identical, none of C's files, C
  still pending, RESTART NOW shown; "unlock", a helper waiting), "CLICK QUIT at" (the game menu's QUIT), no END line;
  session 5: "APPLY status staged=none result=applied", "[ModManagerApplyC] loaded", "[ModManagerApplyA] overwritten by
  plan C", the AP*5 checks, END result=PASS. Any detection, event or block fails the run with a line saying
  the story stops blocked with that evidence.
  install (Mod Manager v2 story 5; VM, the live catalog, two sessions split at "[run.ps1] SESSION 2 (relaunched by the
  game)"): the whole log has no crash or driver FAIL, one RELAUNCH line with the same command line and the userdir,
  "RUN finished", no ERROR line anywhere. Session 1: CATALOG done ok from the network, "INSTALL ask
  nuclearnightmare-community.hud-clock set=nuclearnightmare-community.hud-clock@<the offered version>", "INSTALL stage job=<n>",
  "INSTALL done outcome=ok ... owners=1", "APPLY start ok" (or already started), core's stage job lines, the driver's
  IN* checks (the confirm, PENDING RESTART, RESTART NOW), "RESTART mode=direct", no END line. Session 2: "APPLY status
  staged=none result=applied", "APPLY result applied" and "APPLY ack ok", a "[HudClock]" line, "BROWSE pkg
  nuclearnightmare-community.hud-clock v=<version> ... state=installed", the driver's IN*2 checks, END result=PASS.
  browse (Mod Manager v2 story 4; VM, the live catalog): two refreshes (startup and REFRESH), each "CATALOG done
  outcome=ok source=network", "BUILD <this repo's mod.json game.build> from=index|manifest", BROWSE open with at least five
  packages and state=ok, no base or installer package, Nucleus and the Mod Manager installed with their Nucleus need met,
  the CATEGORY audio and SHOW installed filter lines, the "clock" search leaving only HUD Clock, one DETAILS line, the
  driver's BW* checks, FILES unchanged; computed: every BROWSE filter line's ids recomputed from the run's own BROWSE
  pkg lines (equal without a search, a subset with one), the five mods of this build present, each package's state
  agreeing with the driver's ROW lines (named through -CatalogIndex: installed or update when a ROW line has its display
  name, else available), the second CATALOG done after DETAILS.
  update (Mod Manager v2 story 6; VM, a fixture catalog served in the VM, two sessions split at "[run.ps1] SESSION 2"):
  the whole log has no crash or driver FAIL, one RELAUNCH line (same command line, userdir), "RUN finished", the
  "[run.ps1] FIXTURE server" line, no ERROR line anywhere. Session 1: core's test main.dll read catalog-test.json,
  CATALOG done ok from the network (the fixture server), "REVOKED nuclearnightmare-community.hud-clock v=0.3.0
  action=disable fix=0.3.1", "NOTICE shown n=1" then "NOTICE removed", "REVIEW open n=1", v2 story 28's panel checks
  (UPAHEAD, UPEVEN, UPHELD), v2 story 13's UPDATE ALL:
  "UPDATEALL n=2 skipped=nuclearnightmare-community.whistle-mute" (the off one), one "UPDATE ask all n=2" naming HUD
  Clock 0.3.1 and core (never WhistleMute), one "UPDATE stage job=<n>" and one "UPDATE done outcome=ok ... owners=2", no
  UNINSTALL, core's stage job
  lines, the driver's UP* checks, game update V8.3.6 story 4's Unverified Allow install ("INSTALL ask
  nuclearnightmare-community.unv-allow", "INSTALL done outcome=ok"; the UNV* checks: BROWSE row Not verified here with
  INSTALL, the confirm's note, staged), "RESTART mode=direct", no END line. Session 2: "APPLY status staged=none
  result=applied", "APPLY result applied", "APPLY ack ok", core's READY (the driver's UPCORE: its mod.json at the fixture version), no test main.dll, a
  "[HudClock]" line, CATALOG done ok from the network (the live catalog: the fixture's serials are 1, no higher than
  its), no NOTICE shown, no UPDATE or INSTALL, the helper's renamed copy bin\<Core>Restart.<txn>.old still
  there (UPOLDBEFORE), WhistleMute at its old version and off (UPWMKEPT, UPWMLINE, UPWMROW2, no [WhistleMute] line),
  then (v2 story 19) "UNINSTALL ask" ModManagerOrphan (no catalog row; recorded in installed.txt) and its "UNINSTALL done
  outcome=ok ... files=1 kept=0" (never not-in-catalog; UPORPHROWS, UPHAND, UPORPHNOLINE, UPORPHTITLE, UPORPHDONE,
  UPORPHNOTCAT), then "UNINSTALL ask" HUD Clock, "UNINSTALL done outcome=ok ... kept=0" (its files from
  installed.txt) and "APPLY start ok" (a helper starts: only one in apply mode deletes the .old), the driver's UP*
  checks (UPOLD: the .old gone), END result=PASS.
  layout (Mod Manager v2 story 9, reworked by v2 story 13; VM, the update scenario's fixture catalog, two sessions split
  at "[run.ps1] SESSION 2"): the whole log as update. Session 1: the test main.dll's catalog, CATALOG done ok, TAB
  installed and browse with at least 4 rows, Waypoints' "MROW browse ... state=available flag=none act=install", the
  INSTALLED rows' state column (core and the Mod Manager always, HUD Clock on with the revoked flag, an off row, the
  fixture onAfter, WhistleMute offAfter; no other state), SHOW all / on / off / problems lines and "SHOW updates shown=2",
  NEEDTEXT for HUD Clock in words ("OR LATER", "YOU HAVE"; never ^, >= or MET), PANEL lines with visible=1 only (story 16: the panel is never hidden), the
  Waypoints install, the HUD Clock and core updates, TOGGLE ModManagerFixture on and off (UNDO), TOGGLE WhistleMute off,
  its uninstall, CONFIGURE HudClock, one ACTION line per action, the driver's LY* checks (five LYSHOW, the LYFIXSIZE
  steps), RESTART NOW; computed: every TAB line followed by one MROW line per row, and every FIXSIZE line (at least 8)
  naming one card rectangle. Session 2: core's READY, [HudClock] and [Waypoints] lines, the apply result, the LY*
  checks (v2 story 25: LYNOMATCH and LYCLEARED on each tab), END result=PASS. The screenshots sp-p13-installed, -panel,
  -browse, -updates, -session2, sp-nomatch-installed and -browse exist in -ShotDir (default <copy>\vm).
  icons (Mod Manager v2 story 12; VM, the layout deploy with the fixture catalog's icons, one session): the test
  main.dll's catalog, CATALOG done ok, one ICON fetch each for HUD Clock 0.3.1, Waypoints, WhistleMute and IconMismatch
  (none for core), ICON done ok (cached=0) for the first three and hash-mismatch for IconMismatch, ICON busy-wait install
  between HUD Clock's ICON fetch and its ICON done and the INSTALL stage job after that done (never CATALOG refresh
  busy), the Waypoints install ok, ICON failed for WhistleMute only, ICON show lines (rows: HUD Clock and Waypoints
  as=icon, WhistleMute, IconMismatch and core as=letter; the panel: HUD Clock as=icon, core as=letter), the driver's
  IC* checks, END result=PASS. Core's one WARN for WhistleMute's image (image '...': cache '...' can't be shown) is the
  only WARN allowed. Every TAB line is followed by one MROW line per row; the screenshots sp-ic-installed, -browse,
  -panel-icon and -panel-letter exist in -ShotDir and are not older than the log by more than two hours.
  pause (Mod Manager v2 story 11; VM, three sessions split at "[run.ps1] SESSION <n> (relaunched by the game)"): the
  whole log has two RELAUNCH lines (same command line, userdir), "RUN finished", "FILES unchanged" (mods.txt's hash and
  the pak names as after the deploy), no ERROR line. Each session: core, the Mod Manager and the driver start, "PAUSE
  keep=ModManagerDriver". Session 1: HudClock, WhistleMute and Waypoints start, "PAUSE state paused=false n=0
  staged=none", "PAUSE stage n=3 asked=3", core's "pause: staged n=3" and its per-mod lines (HudClock with one pak),
  the helper started, the driver's PZ*1 checks, RESTART NOW. Session 2: none of the three starts or logs, the apply
  result applied and acked, "PAUSE state paused=true n=3", "NOTICE paused shown n=3", "ENABLE stage n=3 missing=0" and
  core's "pause: enable staged n=3 missing=0", the PZ*2 checks (pak, lines, record, settings, notice, the notice slot
  with its one RESUME MODS and no PAUSE MODS, PAUSED rows, the off fixtures OFF, core ALWAYS ON; v2 story 13), MROW
  lines with state=paused, core's state=always and an off one, RESTART NOW. Session 3: the three start again, the status result applied (session 3 opens no window, so nothing acks it), "PAUSE state paused=false n=0
  staged=none", no NOTICE paused, the PZ*3 checks (mods.txt byte-identical, the pak back, no record, settings), END
  result=PASS. The screenshots sp-pz-staged, sp-pz-notice, sp-p13-paused and sp-pz-session3 exist in -ShotDir.
  Exit code 1 when any check fails; otherwise prints "All checks passed."
  Scenarios: screen, no-core, old-core, alert, restart, apply, browse, keys, hints, install, update, layout, icons, pause (run.ps1 drives them); unit needs no log: it runs test.ps1.
  -Target vm: a log from run.ps1 -Target vm. The VM's game shares the CPU with the host, so core's "hud slow tick"
  WARN under the Mod Manager's tag is soft there.
.EXAMPLE
  ./check.ps1 -Log C:\...\nuclear-nightmare\dumps\v8.3-build26967657\mod-manager\screen.vm.log -Scenario screen -Target vm
#>
param(
    [string] $Instance,
    [string] $Log,
    [ValidateSet('screen', 'no-core', 'old-core', 'restart', 'apply', 'browse', 'keys', 'hints', 'install', 'update', 'layout', 'icons', 'pause', 'alert', 'catalogs', 'unit')]
    [string] $Scenario = 'screen',
    [ValidateSet('host', 'vm')] [string] $Target = 'host',
    [string] $CoreManifest, # Nucleus's deployed mod.json; default: -Instance's, else the workspace's mods/Nucleus/build/package
    [string] $CatalogIndex, # browse: the catalog's index.json to name packages by (default: the workspace's catalog/index.json)
    [string] $ShotDir       # layout, icons, pause, screen (story 29), browse: the VM run's screenshots (default: <copy>\vm beside the log's mod-manager folder)
)
if ($Scenario -eq 'unit') { & pwsh -NoProfile -NonInteractive -File (Join-Path $PSScriptRoot 'test.ps1'); exit $LASTEXITCODE }
. (Join-Path $PSScriptRoot 'deploy-lib.ps1')
$CoreName = 'Nucleus'
$manifest = Get-Content (Join-Path $PSScriptRoot 'mod.json') -Raw | ConvertFrom-Json
$name = $manifest.name
$M = [regex]::Escape($name); $D = [regex]::Escape("${name}Driver"); $K = [regex]::Escape($CoreName)
# The runtime need main.lua passes to connect (READY need=..., old-core's refusal): Scripts/need.lua, generated from
# mod.json's dependsOn (tools/release/need.ps1); mod.json's own entry when the file is missing.
$needSrc = if (Test-Path (Join-Path $PSScriptRoot 'Scripts\need.lua')) { Get-Content (Join-Path $PSScriptRoot 'Scripts\need.lua') -Raw } else { '' }
if ($needSrc -match 'need\s*=\s*"([^"]+)"') { $needVer = $Matches[1] }
else { $needVer = (@($manifest.dependsOn | Where-Object { Test-CoreId $_.id })[0]).version }
$NeedRx = [regex]::Escape($needVer)
if (-not $Log) {
    if (-not $Instance) { Write-Host 'FAIL: pass -Log <file> or -Instance <copy>'; exit 1 }
    $Log = Join-Path (Resolve-Path $Instance) 'NuclearNightmare\Binaries\Win64\ue4ss\UE4SS.log'
}
if (-not (Test-Path $Log)) { Write-Host "FAIL: no log at $Log"; exit 1 }
if (-not $CoreManifest) {
    if ($Instance) { $CoreManifest = Join-Path (Resolve-Path $Instance) "NuclearNightmare\Binaries\Win64\ue4ss\Mods\$CoreName\mod.json" }
    else {
        # (Variable names are case-insensitive in PowerShell: nothing here may be called $M, $D or $K.)
        $up = $PSScriptRoot
        while ($up -and -not (Test-Path (Join-Path $up "mods\$CoreName\build\package\Mods\$CoreName\mod.json"))) { $up = Split-Path $up }
        if ($up) { $CoreManifest = Join-Path $up "mods\$CoreName\build\package\Mods\$CoreName\mod.json" }
    }
}

$lines = @(Get-Content $Log)
Write-Host "--- $name lines ($Scenario) ---"
$lines | Where-Object {
    $_ -match "\[$M\]|\[$D\]|^\[run\.ps1\]|\[${M}Restart\]|\[${M}Apply[ABC]\]|\[$K\] native: (restart|apply|catalog: stage)|\[HudClock\]" -or
    $_ -match 'Error executing script|threw an exception|removing hook|Unhandled Exception|stack traceback|\[script_hook\]'
} | ForEach-Object { $_ -replace '^\[[^\]]+\]\s*', '' -replace '^\[Lua\]\s*', '' }

$always = @(
    '!Unhandled Exception'
    '!Error executing script'
    '!removing hook'
    '!stack traceback'
    '!\[script_hook\]'
    '!A function requiring userdata as param #1 was called without userdata'
    "!\[$D\] FAIL "
    "!\[$D\] .*STEP '.*' threw"
    # Story 6: the Mod Manager never renames, adds or removes a pak.
    '!^\[run\.ps1\] FILES changed: .*(Paks|LogicMods)'
)
$running = @(
    "\[$M\] CONNECT ok $K \d+\.\d+\.\d+ "
    "#1|\[$M\] READY entry=manage need=$NeedRx\s*$"
    "!\[$M\] ERROR"
    # Core's UI helpers log with the Mod Manager's tag; a slow tick of core's poller is core's to judge. In the VM every
    # slow tick is soft: the VM's game shares the CPU with the host.
    $(if ($Target -eq 'vm') { "!\[$M\] WARN (?!hud slow tick )" } else { "!\[$M\] WARN (?!hud slow tick .*(HUD event|steady state, a Lua GC step ran inside it))" })
    "?!\[$M\] WARN hud slow tick "
    # Core's card (0.12.0): a window whose content is larger than the viewport allows. Named so a failure says so.
    "!\[$M\] WARN window '.*': its content .* the card is clamped"
    # Story 6: Nucleus was made for this game: no alert.
    "!\[$M\] ALERT"
)
$expect = @{
    'screen' = $running + @(
        "\[$D\] SCENARIO screen\s*$"
        "\[$D\] END result=PASS"
        "\[$D\] ENTRY menu1 text=MANAGE MODS above=OPTIONS below=QUIT\s*$"
        "\[$D\] OK ENTRYPOS menu1 ", "\[$D\] OK ENTRYLOOK menu1 ", "\[$D\] OK ENTRYPOS menu2 ", "\[$D\] OK ENTRYLOOK menu2 "
        "\[$D\] OK OPEN first ", "\[$D\] OK TITLE first "
        "\[$D\] OK MEASURECUT ", "\[$D\] OK MEASUREEDGE ", "\[$D\] OK ROWHEIGHT "
        "\[$D\] OK CARDFIT "
        # story 6: on/off, the confirm, the icons, the banner and RESTART NOW, state.json, the fixed rows
        "\[$D\] OK TGROWS ", "\[$D\] OK TXT0 ", "\[$D\] OK TGLIVE ", "\[$D\] OK TGSTART ", "\[$D\] OK TGDEPOFF ", "\[$D\] OK TGNOCONFIRM "
        "\[$D\] OK TGDEPICON ", "\[$D\] OK PENDINGUI ", "\[$D\] OK STATEOFF ", "\[$D\] OK CARDFIT2 ", "\[$D\] OK TGDEPON ", "\[$D\] OK TGDEPON2 "
        "\[$D\] OK PENDINGOFF ", "\[$D\] OK STATEON ", "\[$D\] OK CONFIRMTEXT ", "\[$D\] OK CONFIRMWAIT ", "\[$D\] OK CONFIRMBACK "
        "\[$D\] OK CONFIRMCLOSED ", "\[$D\] OK CONFIRMOFF ", "\[$D\] OK TGBASEICON ", "\[$D\] OK DEPICON ", "\[$D\] OK PENDINGUI2 "
        "\[$D\] OK CONFIRMFOCUS ", "\[$D\] OK TGCONFBTNS ", "\[$D\] OK TGCONFFOCUS ", "\[$D\] OK TGCONFHINTS "
        "\[$D\] OK STATEBASE ", "\[$D\] OK PAKFIXED ", "\[$D\] OK LOCKPANEL ", "\[$D\] OK FIXEDINERT "
        # v2 story 24: a met need is words only, one not met has the warning icon
        "\[$D\] OK NEEDMET ", "\[$D\] OK NEEDUNMET "
        # story 11: the first toggle before any Configure (cold T_Restart): ENTER on Dep's focused checkbox, then a mouse click
        "\[$D\] OK TGFIRSTCOLD ", "\[$D\] OK TGFIRSTFOCUS ", "\[$D\] OK TGFIRST ", "\[$D\] OK TGFIRSTCLICK ", "\[$D\] OK ROWA ", "\[$D\] OK ROWAB ", "\[$D\] OK ROWLEFT ", "\[$D\] OK ROWTILE ", "\[$D\] OK ROWVER ", "\[$D\] OK ROWEMPTY ", "\[$D\] OK ROWGAP ", "\[$D\] OK MORE_SHOWN ", "\[$D\] OK MORE ", "\[$D\] OK MOREONE ", "\[$D\] OK MORECLOSE ", "\[$D\] OK MOREESC ", "\[$D\] OK MORE_SHOWNPN ", "\[$D\] OK MOREPN ", "\[$D\] OK MOREONEPN ", "\[$D\] OK MORECLOSEPN ", "\[$D\] OK MOREESCPN ", "\[$D\] OK THLABELS ", "\[$D\] OK ROWCB ", "\[$D\] OK ROWCBFOCUS "
        # UI design system story 29: the tick drawn by that click reads on the hover face under the pointer, and on the normal face after it leaves
        "\[$D\] OK CBHOVER ", "\[$D\] OK CBAWAY "
        # core story 39 (0.15.4): no focus chip after the mouse open; the chip on Base's row button, then (RIGHT) on the details panel's CONFIGURE; no chip WARN
        # (UI design system story 4: Mod Manager's windows are nucleus, so "the chip" is nucleus's flat chip in the accent)
        "\[$D\] OK CHIP open ", "\[$D\] OK CHIP tg ", "\[$D\] OK CHIP cfg "
        # core story 42 (0.17.1): the chip stays on the panel's focused TURN OFF / ON after ENTER, Dep off then on
        "\[$D\] OK CHIP enter1 ", "\[$D\] OK CHIP enter2 ", "\[$D\] OK CIPROBE "
        "!\[$M\] WARN .*(focus chip|list row)"
        "#4|\[$M\] TOGGLE ModManagerDep off\s*$", "#4|\[$M\] TOGGLE ModManagerDep on\s*$", "#1|\[$M\] TOGGLE ModManagerBase off\s*$"
        "#9|\[$M\] TOGGLE "
        "#1|\[$M\] CONFIRM ModManagerBase cancelled\s*$"
        # story 6: Configure's settings (UI design system story 4: no problem lines; the panel titled with the mod's name,
        # MOD MANAGER's title hidden under it, its hints, 900 x 660; the custom markers; Y resets Mode to its default)
        "\[$D\] OK SETKINDS ", "\[$D\] OK SETBY ", "\[$D\] OK SETRO ", "\[$D\] OK SETMARK ", "\[$D\] OK SETFILE "
        "\[$D\] OK RESTARTICON ", "\[$D\] OK SETNOMSG "
        "\[$D\] OK CFGTITLE ", "\[$D\] OK CFGTITLE2 ", "\[$D\] OK CFGHINTS ", "\[$D\] OK CFGSIZE ", "\[$D\] OK CFGMARK ", "\[$D\] OK CFGRESET "
        "#1|\[$M\] SET ModManagerFixture flag=true\s*$", "#1|\[$M\] SET ModManagerFixture mode=two\s*$", "#1|\[$M\] SET ModManagerFixture mode=one\s*$"
        "#1|\[$M\] SET ModManagerFixture example=7\s*$", "#1|\[$M\] SET ModManagerFixture later=true\s*$"
        "\[$M\] STATUS ModManagerFixture build,dep \| Made for game V0\.0\.0 \(build 1\)\. This game: V\d[^ ]* \(build [-\d]+\)\. / Needs nuclearnightmare-community\.mod-manager-missing 1\.0\.0 or later \u00B7 not installed / Needs Mod Manager Base 2\.0\.0 or later \u00B7 you have 1\.0\.0\s*$"
        "\[$M\] STATUS ModManagerDep dep \| Needs Mod Manager Base \u00B7 turned off\s*$"
        # v2 story 26: no QUIT GAME button while pending; the end: the game menu's QUIT after END
        "\[$D\] OK NOQUIT ", "\[$D\] OK QUITPOINT "
        "#1|\[$D\] CLICK QUIT at \(\d+,\d+\)\s*$"
        '^\[run\.ps1\] RUN game exited'
        '^\[run\.ps1\] FILES (unchanged|changed: mods\.txt sha256 [0-9A-F]{64} -> [0-9A-F]{64})$'
        "\[$D\] OK CFGTOP ", "\[$D\] OK CFGCLOSE ", "\[$D\] OK CFGDIM ", "\[$D\] OK CFGDIMINERT ", "\[$D\] OK CFGDIMDRAW polar-night ", "\[$D\] OK CFGDIMDRAW nightmare "
        "!\[$D\] FAIL CFGDATA ", "\[$D\] OK CFGDATA fixture: "
        "\[$D\] OK THINPUT_OPEN ", "\[$D\] OK THINPUT_THEME ", "\[$D\] OK THINPUT_LIST ", "\[$D\] OK THINPUT_POINT ", "\[$D\] OK THINPUT_HOVER ", "\[$D\] OK THINPUT_CLICK ", "\[$D\] OK THINPUT_RESTORE ", "\[$D\] OK THINPUT_CLOSED ", "\[$D\] OK THINPUT_CONTROL ", "\[$D\] OK THINPUT_RESTORED "
        "!\[$D\] FAIL THINPUT"
        "\[$D\] OK PANELBOUND_KEEP ", "\[$D\] OK PANELBOUND_OPEN ", "!\[$D\] FAIL PANELBOUND"
        "\[$D\] OK BLOCKEDGEAR ", "\[$D\] OK BLOCKED ", "\[$D\] OK CFGCLOSE2 ", "\[$D\] OK CLOSEMAIN ", "\[$D\] OK MENUBACK "
        "\[$D\] OK ENTRYUP2 ", "\[$D\] OK OPEN after the match ", "\[$D\] OK SAME "
        # v2 story 18: SAVE PROBLEM REPORT (run.ps1 plants a newest crash folder, an older one that is newer on disk and a backup log in the VM copy's _userdir\Saved)
        "\[$D\] OK REPORTBTN ", "\[$D\] OK REPORTMSG ", "\[$D\] OK REPORTFILE ", "\[$D\] OK REPORTSECT ", "\[$D\] OK REPORTCRASH ", "\[$D\] OK REPORTCRASHPICK "
        "\[$D\] OK REPORTPREV ", "\[$D\] OK REPORTPRIVACY ", "\[$D\] OK REPORTPROFILE ", "\[$D\] OK REPORTMASK ", "\[$D\] OK REPORTNAMES ", "!\[$D\] FAIL REPORT"
        "#1|\[$M\] REPORT saved NN-problem-report-\d{8}-\d{6}\.txt where=desktop bytes=\d+\s*$"
        # core story 35: no menu-entry pop-in on the first menu and three returns from a match (a per-frame sampler)
        "\[$D\] OK NOPOPIN menu1 ", "\[$D\] OK NOPOPIN menu2 ", "\[$D\] OK NOPOPIN menu3 ", "\[$D\] OK NOPOPIN menu4 "
        "\[$D\] OK HIDDENFIRST menu2 ", "\[$D\] OK HIDDENFIRST menu3 ", "\[$D\] OK HIDDENFIRST menu4 "
        "\[$D\] OK ENTRYUP3 ", "\[$D\] OK ENTRYUP4 ", "\[$D\] OK ENTRYPOS menu3 ", "\[$D\] OK ENTRYPOS menu4 "
        "\[$D\] OK ENTRYLOOK menu3 ", "\[$D\] OK ENTRYLOOK menu4 "
        "!\[$M\] WARN .*column.*still hidden"
        "\[$M\] CONFIGURE \d+ "
    )
    # UI design system story 38: one keyboard map on the real window (VM): F1, Ctrl+F, Q / E in and out (F2 does nothing: story 16) of the search
    # box, Delete and Shift+Delete in Configure; the printable X, Y and R act as nothing.
    'keys' = $running + @(
        "\[$D\] SCENARIO keys\s*$"
        "\[$D\] END result=PASS"
        "\[$D\] OK KEYROWS ", "\[$D\] OK KEYNOF2 ", "\[$D\] OK KEYPRINTABLE ", "\[$D\] OK KEYE ", "\[$D\] OK KEYQ "
        "\[$D\] OK KEYCTRLF ", "\[$D\] OK KEYTYPING ", "\[$D\] OK KEYF1 ", "\[$D\] OK KEYCFGROWS ", "\[$D\] OK KEYMARKS "
        "\[$D\] OK KEYDELETE ", "\[$D\] OK KEYSHIFTDEL "
        "\[$M\] FULLTEXT "
    )
    # UI design system story 39: the clickable hint bars on the real windows (VM): the chips with the keyboard current, a click on each
    # enabled hint, a click on a greyed one, the pad's bar (no chips, no FULL TEXT), Configure's RESET ROW and RESET ALL.
    'hints' = $running + @(
        "\[$D\] SCENARIO hints\s*$"
        "\[$D\] END result=PASS"
        "\[$D\] OK HINTROWS ", "\[$D\] OK HINTKB ", "\[$D\] OK HINTENABLED ", "\[$D\] OK HINTNODET "
        "\[$D\] OK HINTCLICKSEARCH ", "\[$D\] OK HINTCLICKFULL ", "\[$D\] OK HINTGREY ", "\[$D\] OK HINTGREYCLICK ", "\[$D\] OK HINTGREYSHOWN ", "\[$D\] OK HINTCLEAR "
        "\[$D\] OK HINTPAD ", "\[$D\] OK HINTBACKKB ", "\[$D\] OK HINTCFGROWS ", "\[$D\] OK HINTCFGKB ", "\[$D\] OK HINTCFGGREY ", "\[$D\] OK HINTCFGON "
        "\[$D\] OK S16HOVER nightmare", "\[$D\] OK S16PAD nightmare", "\[$D\] OK S16HOVER polar-night", "\[$D\] OK S16PAD polar-night"
        "\[$D\] OK HINTCLICKROW ","\[$D\] OK HINTCLICKALL ", "\[$D\] OK HINTCFGGREY2 ", "\[$D\] OK HINTCFGGREYCLICK ", "\[$D\] OK HINTCFGPAD "
        "\[$M\] FULLTEXT "
    )
    # Story 26 (F12-3) and v2 story 29: core made for another game build (the driver sets the installed mod.json's game): the alert
    # (heading, table of old and new versions, message, OKAY; no BACK) on the first OPEN and on five later ones, each with a
    # new installed version: the catalog not loaded, a newer Nucleus offered, none out yet; at 1280x720 and 1920x1080;
    # closed with OKAY, ESC and a mouse click on the B BACK hint (no gamepad input in the VM), the ask window following; the same version again shows none. ALERTHOLDS:
    # OKAY holds the keyboard focus while open (user decision 2026-12-06, game update story 45).
    'alert' = @($running | Where-Object { $_ -notmatch '] ALERT$' }) + @(
        "\[$D\] SCENARIO alert\s*$"
        "\[$D\] ALERTSETUP set "
        "\[$D\] END result=PASS"
        "#6|\[$M\] ALERT nucleus-build\s*$"
        "\[$D\] OK ALERTSHOWN ", "\[$D\] OK ALERTCLOSED ", "\[$D\] OK ALERTMAIN ", "\[$D\] OK ALERTBACKFOCUS ", "\[$D\] OK ALERTKEYS ", "\[$D\] OK ALERTCHIP "
        "\[$D\] ALERTFOCUS "
        foreach ($c in 'unknown-720', 'unknown-1080', 'offered-1080', 'none-1080', 'offered-720', 'none-720') {
            foreach ($id in 'ALERTTEXT', 'ALERTTABLE', 'ALERTINSIDE', 'ALERTNARROW', 'ALERTCOLUMNS', 'ALERTNOBACK', 'ALERTHOLDS') { "\[$D\] OK $id $($c): " }
        }
        "\[$D\] OK ALERTCLOSE unknown-1080: ESC ", "\[$D\] OK ALERTCLOSE offered-1080: a click on the B BACK hint ", "\[$D\] OK ALERTCLOSE none-1080: OKAY "
        "\[$D\] OK ALERTCLOSE offered-720: ESC ", "\[$D\] OK ALERTCLOSE none-720: a click on the B BACK hint "
        "\[$D\] OK ALERTASK unknown-1080: ", "\[$D\] OK ALERTASK offered-1080: ", "\[$D\] OK ALERTASK offered-720: ", "\[$D\] OK ALERTASK none-720: "
        "\[$D\] OK ALERTONCE ", "\[$D\] OK ALERTINDEX ", "\[$D\] RES requested=1920x1080 .* ok=true ", "\[$D\] RES requested=1280x720 .* ok=true "
        "\[$M\] CATALOG done outcome=(?!ok)", "\[$M\] CATALOG done outcome=ok "
        # game update story 45: ModManagerBase (on, made for V8.2.3 / 1000001) is asked of core once; its STATUS adds the policy line
        "#1|\[$M\] POLICY ModManagerBase unverified ask ask\s*$"
        "\[$M\] STATUS ModManagerBase build \| Made for game V8\.2\.3 \(build 1000001\)\. This game: .* / Waiting for your answer: Nucleus asks on the title menu\.\s*$"
        # game update story 49: ModManagerDep (made for the same other game, but its dependsOn doesn't name core) is never asked of core
        # game update story 57: Mod Manager applies the setting (Ask, the default) to it itself: waits for the answer, asks after the alert, RUN IT
        "\[$M\] STATUS ModManagerDep build \| Made for game V8\.2\.3 \(build 1000001\)\. This game: .* / Waiting for your answer: Mod Manager asks when it opens\.\s*$"
        "!\[$M\] POLICY ModManagerDep "
        "\[$M\] ASK ModManagerDep\s*$"
        "#1|\[$M\] ASK ModManagerDep answered run\s*$"
        "!\[$M\] UNVERIFIED ModManagerDep turned off"
        "\[$D\] OK ASKSHOWN ", "\[$D\] OK ASKBUTTONS ", "\[$D\] OK ASKANSWER ", "\[$D\] OK FORGETSHOWN ", "\[$D\] OK FORGETTEXT ", "\[$D\] OK FORGETCONFBTNS ", "\[$D\] OK FORGETCONFFOCUS ", "\[$D\] OK FORGETCONFHINTS ", "\[$D\] OK FORGETDONE ", "\[$D\] OK FORGETGONE ", "#1|\[$M\] FORGET ModManagerDep core forgot \d+\s*$", "\[$D\] ALERTANSWERS unverified.txt put back "
    )
    # Mod Manager v2 story 4: Browse against the live catalog (VM).
    'browse' = $running + @(
        "\[$D\] SCENARIO browse\s*$"
        "\[$D\] END result=PASS"
        "#2|\[$M\] CATALOG refresh job=\d+\s*$"
        "!\[$M\] CATALOG refresh (busy|error)"
        "\[$M\] CATALOG done outcome=ok source=network packages=\d+ index_issued=\S+\s*$"
        "#2|\[$M\] CATALOG done outcome=ok source=network "
        "\[$M\] BUILD $([regex]::Escape($manifest.game.build)) from=(index|manifest)\s*$"
        "\[$M\] BROWSE open shown=([5-9]|\d\d+) total=\d+ state=ok\s*$"
        "!\[$M\] BROWSE open .* state=(?!ok)"
        "!\[$M\] BROWSE pkg nuclearnightmare-community\.base(-installer)? "
        "\[$M\] BROWSE pkg nuclearnightmare-community\.nucleus v=\S+ cat=\S+ scope=\S+ state=installed core=ok\s*$"
        "\[$M\] BROWSE pkg nuclearnightmare-community\.mod-manager v=\S+ cat=\S+ scope=\S+ state=installed core=ok\s*$"
        "\[$M\] BROWSE filter cat=audio show=all "
        "\[$M\] BROWSE filter cat=audio show=all scope=client "
        "\[$M\] BROWSE filter cat=all show=all scope=all for=game q=clock shown=1 ids=nuclearnightmare-community\.hud-clock\s*$"
        # v2 story 9: the details panel follows the pointer onto HUD Clock's row (no Details window)
        "\[$M\] PANEL nuclearnightmare-community\.hud-clock visible=1\s*$"
        "\[$D\] OK BWDONE startup ", "\[$D\] OK BWROWS ", "\[$D\] OK BWOPEN ", "\[$D\] OK BWLIST ", "\[$D\] OK BWCAT ", "\[$D\] OK BWSCOPE "
        "\[$D\] OK BWRESET ", "\[$D\] OK BWSEARCH ", "\[$D\] OK BWDETAILS ", "\[$D\] OK BWDONE after REFRESH "
        # v2 story 14: the drop-downs (each list judged: options, counts, the tick, dimmed empties, nothing clipped), the
        # counts against the rows, the filter line, the row on one line; the Mod Manager's FILTERS and COUNTS lines
        "\[$D\] OK BWLINE0 ", "\[$D\] OK BWFIT ", "\[$D\] OK BWDDCAT ", "\[$D\] OK BWDDSCOPE ", "\[$D\] OK BWDDFOR ", "\[$D\] OK BWCOUNTCAT "
        "\[$D\] OK BWCOUNTSCOPE ", "\[$D\] OK BWLINE ", "\[$D\] OK BWFOR ", "#3|\[$D\] OK DDFIT ", "#3|\[$D\] OK DDCLIP "
        "\[$M\] FILTERS tab=browse shown=\d+ total=\d+ active=-\s*$"
        "\[$M\] FILTERS tab=browse shown=\d+ total=\d+ active=Category: Audio \| Scope: Just You\s*$"
        "\[$M\] COUNTS cat \d+(,\d+){14}\s*$", "\[$M\] COUNTS scope \d+(,\d+){4}\s*$", "\[$M\] COUNTS for \d+,\d+,\d+\s*$"
        '^\[run\.ps1\] FILES unchanged$'
    )
    # Mod Manager v2 story 5: the patterns of the whole log (each session below is checked on its own part).
    'install' = @(
        '^\[run\.ps1\] SESSION 2 \(relaunched by the game\)\s*$'
        '#1|^\[run\.ps1\] SESSION '
        '#1|^\[run\.ps1\] RELAUNCH old=\d+ new=\d+ cmdline=same userdir=yes\s*$'
        '^\[run\.ps1\] RUN finished\s*$'
        '^\[run\.ps1\] FILES (unchanged|changed: mods\.txt sha256 [0-9A-F]{64} -> [0-9A-F]{64})$'
        # no ERROR line from any mod (the Mod Manager, core, HUD Clock, the driver)
        '!\[[A-Za-z]+\] ERROR '
        "#1|\[$D\] END result="
    )
    # Mod Manager v2 story 6: the patterns of the whole log (each session below is checked on its own part).
    'update' = @(
        '^\[run\.ps1\] SESSION 2 \(relaunched by the game\)\s*$'
        '#1|^\[run\.ps1\] SESSION '
        '#1|^\[run\.ps1\] RELAUNCH old=\d+ new=\d+ cmdline=same userdir=yes\s*$'
        '^\[run\.ps1\] RUN finished\s*$'
        '^\[run\.ps1\] FIXTURE server pid=\d+ port=\d+ cert=[0-9a-f]{64} config=\S+/catalog-test\.json\s*$'
        '!\[[A-Za-z]+\] ERROR '
        "#1|\[$D\] END result="
    )
    # Catalogs by URL (story 5): the patterns of the whole log (each session below is checked on its own part).
    'catalogs' = @(
        '^\[run\.ps1\] SESSION 2 \(relaunched by the game\)\s*$'
        '#1|^\[run\.ps1\] SESSION '
        '#1|^\[run\.ps1\] RELAUNCH old=\d+ new=\d+ cmdline=same userdir=yes\s*$'
        '^\[run\.ps1\] RUN finished\s*$'
        '^\[run\.ps1\] FIXTURE server pid=\d+ port=\d+ cert=[0-9a-f]{64} config=\S+/catalog-test\.json\s*$'
        '!\[[A-Za-z]+\] ERROR '
        "#1|\[$D\] END result="
    )
    # Mod Manager v2 story 9: the patterns of the whole log (each session below is checked on its own part).
    'layout' = @(
        '^\[run\.ps1\] SESSION 2 \(relaunched by the game\)\s*$'
        '#1|^\[run\.ps1\] SESSION '
        '#1|^\[run\.ps1\] RELAUNCH old=\d+ new=\d+ cmdline=same userdir=yes\s*$'
        '^\[run\.ps1\] RUN finished\s*$'
        '^\[run\.ps1\] FIXTURE server pid=\d+ port=\d+ cert=[0-9a-f]{64} config=\S+/catalog-test\.json\s*$'
        '!\[[A-Za-z]+\] ERROR '
        "#1|\[$D\] END result="
    )
    # Mod Manager v2 story 11: three sessions (each checked on its own part below), two relaunches by the game.
    'pause' = @(
        '^\[run\.ps1\] SESSION 2 \(relaunched by the game\)\s*$'
        '^\[run\.ps1\] SESSION 3 \(relaunched by the game\)\s*$'
        '#2|^\[run\.ps1\] SESSION '
        '#2|^\[run\.ps1\] RELAUNCH old=\d+ new=\d+ cmdline=same userdir=yes\s*$'
        '^\[run\.ps1\] RUN finished\s*$'
        # the first session's set again: mods.txt byte-identical, the same pak names (run.ps1's before/after)
        '^\[run\.ps1\] FILES unchanged$'
        '!\[[A-Za-z]+\] ERROR '
        "#1|\[$D\] END result="
    )
    # Mod Manager v2 story 12: one session; the rest below.
    'icons' = @(
        '!^\[run\.ps1\] SESSION 2 '
        '^\[run\.ps1\] RUN finished\s*$'
        '^\[run\.ps1\] FIXTURE server pid=\d+ port=\d+ cert=[0-9a-f]{64} config=\S+/catalog-test\.json\s*$'
        '!\[[A-Za-z]+\] ERROR '
        "#1|\[$D\] END result="
    )
    'no-core' = @(
        '^\[run\.ps1\] FILES unchanged$'
        "#1|\[$M\] "
        "\[$M\] $K is not installed\. $M will not run\.\s*$"
        "\[$D\] OK NOENTRY "
        "\[$D\] END result=PASS"
    )
    # Story 8: the patterns of the whole log (session 1 and session 2 below are checked on their own part).
    'restart' = @(
        '^\[run\.ps1\] SESSION 2 \(relaunched by the game\)'
        '^\[run\.ps1\] RELAUNCH old=\d+ new=\d+ cmdline=same userdir=yes\s*$'
        "^\[run\.ps1\] MOTW .*/$K/bin/${K}Restart\.exe ZoneId=3\s*$"
        '^\[run\.ps1\] DEFENDER status realtime=True behavior=True '
        '^\[run\.ps1\] DEFENDER detections=0\s*$'
        '^\[run\.ps1\] DEFENDER events=0\s*$'
        '^\[run\.ps1\] DEFENDER codeintegrity-blocks=0\s*$'
        '!^\[run\.ps1\] DEFENDER (detection|event|codeintegrity|error) '
        '^\[run\.ps1\] BUILDSCAN main\.dll no threats found.* package=same\s*$'
        "^\[run\.ps1\] BUILDSCAN bin/${K}Restart\.exe no threats found.* package=same\s*$"
        '!^\[run\.ps1\] BUILDSCAN (missing|unreadable)'
        '^\[run\.ps1\] RUN game exited'
        '^\[run\.ps1\] FILES (unchanged|changed: mods\.txt sha256 [0-9A-F]{64} -> [0-9A-F]{64})$'
    )
    # Mod Manager v2 story 3: the patterns of the whole log (each session below is checked on its own part).
    'apply' = @(
        '^\[run\.ps1\] SESSION 2 \(relaunched by the game\)\s*$'
        '^\[run\.ps1\] SESSION 3 \(relaunched by the runner after kill\)\s*$'
        '^\[run\.ps1\] SESSION 4 \(relaunched by the runner after close\)\s*$'
        '^\[run\.ps1\] SESSION 5 \(relaunched by the runner after exit\)\s*$'
        '#4|^\[run\.ps1\] SESSION '
        '#1|^\[run\.ps1\] RELAUNCH old=\d+ new=\d+ cmdline=same userdir=yes\s*$'
        '!^\[run\.ps1\] RELAUNCH (old|new) cmdline'
        "^\[run\.ps1\] MOTW .*/$K/bin/${K}Restart\.exe ZoneId=3\s*$"
        '^\[run\.ps1\] DEFENDER status realtime=True behavior=True '
        '^\[run\.ps1\] DEFENDER detections=0\s*$'
        '^\[run\.ps1\] DEFENDER events=0\s*$'
        '^\[run\.ps1\] DEFENDER cfa=\S+'
        '^\[run\.ps1\] DEFENDER cfa-events=0\s*$'
        '^\[run\.ps1\] DEFENDER codeintegrity-blocks=0\s*$'
        '!^\[run\.ps1\] DEFENDER (detection|event|cfa-event|codeintegrity|error) '
        '^\[run\.ps1\] BUILDSCAN main\.dll no threats found.* package=same\s*$'
        "^\[run\.ps1\] BUILDSCAN bin/${K}Restart\.exe no threats found.* package=same\s*$"
        '!^\[run\.ps1\] BUILDSCAN (missing|unreadable)'
        '^\[run\.ps1\] RUN finished\s*$'
        '^\[run\.ps1\] FILES (unchanged|changed: mods\.txt sha256 [0-9A-F]{64} -> [0-9A-F]{64})$'
        "!\[$M\] APPLY none"
        "#1|\[$D\] END result="
    )
    'old-core' = @(
        '^\[run\.ps1\] FILES unchanged$'
        "#1|\[$M\] "
        "\[$D\] OLDCORE published $($K.ToLowerInvariant())\.version=0\.1\.0 "
        "\[$M\] ERROR $K 0\.1\.0 is older than $M needs \($NeedRx\)\. Update $K\. $M will not run\.\s*$"
        "\[$D\] OK NOENTRY "
        "\[$D\] END result=PASS"
    )
}

$failed = 0
$warned = 0
function Fail([string] $label) { Write-Host "FAIL: $label"; $script:failed++ }
function Pass([string] $label) { Write-Host "ok:   $label" }
# Each pattern against $set (the whole log, or one session of the restart scenario); $tag names the part in the output.
function Test-Patterns([string[]] $patterns, [string[]] $set, [string] $tag = '') {
    foreach ($pattern in $patterns) {
        if ($pattern.StartsWith('#')) {
            $count, $p = $pattern.Substring(1) -split '\|', 2
            $hits = @($set | Where-Object { $_ -match $p }).Count
            if ($hits -eq [int]$count) { Pass "$tag$pattern (found $hits)" } else { Fail "$tag$pattern (found $hits)" }
        } elseif ($pattern.StartsWith('?!')) {
            if ($set | Where-Object { $_ -match $pattern.Substring(2) }) { Write-Host "warn: $tag$pattern"; $script:warned++ } else { Pass "$tag$pattern" }
        } elseif ($pattern.StartsWith('?')) {
            if ($set | Where-Object { $_ -match $pattern.Substring(1) }) { Pass "$tag$pattern" } else { Write-Host "warn: $tag$pattern"; $script:warned++ }
        } elseif ($pattern.StartsWith('!')) {
            if ($set | Where-Object { $_ -match $pattern.Substring(1) }) { Fail "$tag$pattern" } else { Pass "$tag$pattern" }
        } else {
            if ($set | Where-Object { $_ -match $pattern }) { Pass "$tag$pattern" } else { Fail "$tag$pattern" }
        }
    }
}
Write-Host "--- checks ($Scenario) ---"
Test-Patterns ($always + $expect[$Scenario]) $lines

if ($Scenario -eq 'restart') {
    # Story 8: session 1 runs until the RESTART NOW click, session 2 is the relaunched game.
    $cut = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\[run\.ps1\] SESSION 2 ') { $cut = $i; break } }
    $s1 = if ($cut -gt 0) { @($lines[0..($cut - 1)]) } elseif ($cut -lt 0) { $lines } else { @() }
    $s2 = if ($cut -ge 0 -and $cut + 1 -lt $lines.Count) { @($lines[($cut + 1)..($lines.Count - 1)]) } else { @() }
    $R = [regex]::Escape("${name}Restart")
    Test-Patterns ($running + @(
        "\[$D\] SCENARIO restart\s*$"
        "\[$D\] RESTART session 1\s*$"
        "#1|\[$R\] loaded\s*$"
        "\[$D\] OK RSLOADED1 ", "\[$D\] OK RSROW1 ", "\[$D\] OK RSHIDDEN ", "\[$D\] OK RSTXT0 ", "\[$D\] OK RSOFF ", "\[$D\] OK RSSHOWN "
        "\[$D\] OK RSNOQUIT ", "\[$D\] OK RSMODULE ", "\[$D\] OK RSMODE ", "\[$D\] OK RSSTART1 ", "\[$D\] OK RSSTART2 ", "\[$D\] OK RSFACTS "
        "\[$D\] CLICK RESTART NOW at "
        "#1|\[$M\] TOGGLE ${R} off\s*$"
        "#1|\[$M\] RESTARTMODE direct\s*$"
        "#1|\[$K\] native: restart: helper started \(mode=direct, pid=\d+\)"
        "!\[$K\] native: restart: not started"
        "#1|\[$M\] RESTART mode=direct pending=1\s*$"
        "!\[$M\] WARN RESTART NOW"
        "!\[$D\] END result="
        "!\[$D\] CLICK QUIT at "
    )) $s1 'session 1: '
    Test-Patterns ($running + @(
        "\[$D\] SCENARIO restart\s*$"
        "\[$D\] RESTART session 2\s*$"
        "!\[$R\] loaded"
        "\[$D\] FACTS mode=direct start1=true start2=nil already started checks=\d+ failures=0\s*$"
        "\[$D\] OK RSFACTS2 ", "\[$D\] OK RSNOTLOADED ", "\[$D\] OK RSROW2 ", "\[$D\] OK RSNOPENDING ", "\[$D\] OK RSTXT2 ", "\[$D\] OK RSSHOWN2 "
        "\[$D\] OK QUITPOINT "
        "#1|\[$M\] TOGGLE ${R} on\s*$"
        "!\[$K\] native: restart: helper started"
        "!\[$M\] RESTART mode="
        "\[$D\] END result=PASS"
        "#1|\[$D\] CLICK QUIT at \(\d+,\d+\)\s*$"
    )) $s2 'session 2: '
    $iend, $iquit = -1, -1
    for ($i = 0; $i -lt $s2.Count; $i++) {
        if ($iend -lt 0 -and $s2[$i] -match "\[$D\] END result=PASS") { $iend = $i }
        if ($iquit -lt 0 -and $s2[$i] -match "\[$D\] CLICK QUIT at ") { $iquit = $i }
    }
    if ($iend -ge 0 -and $iquit -gt $iend) { Pass 'session 2: the game menu''s QUIT clicked after END result=PASS' } else { Fail "session 2: the game menu's QUIT clicked after END result=PASS (END at line $iend, CLICK at line $iquit)" }
}

if ($Scenario -eq 'apply') {
    # Mod Manager v2 story 3: five sessions, split at the runner's SESSION lines (the whole-log patterns above check
    # that there are four, saying how each later session started).
    $cuts = @(for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\[run\.ps1\] SESSION [2-9] ') { $i } })
    $bounds = @(-1) + $cuts + @($lines.Count)
    $part = @(for ($k = 0; $k -lt 5; $k++) {
        $a = if ($k -lt $bounds.Count - 1) { $bounds[$k] + 1 } else { $lines.Count }
        $b = if ($k + 1 -lt $bounds.Count) { $bounds[$k + 1] - 1 } else { -1 }
        , $(if ($b -ge $a) { @($lines[$a..$b]) } else { @() })
    })
    $MA = [regex]::Escape("${name}ApplyA"); $MB = [regex]::Escape("${name}ApplyB"); $MC = [regex]::Escape("${name}ApplyC")
    $lockRx = [regex]::Escape((Get-ApplyLockTarget $name))
    $each = $running + @("\[$D\] SCENARIO apply\s*$")
    $notC = "!\[$MC\] loaded" # plan C is applied only by the game menu's QUIT in session 4
    Test-Patterns ($each + @(
        $notC
        "#1|\[$D\] APPLY session 1\s*$"
        "!\[$MA\] loaded", "!\[$MB\] loaded"
        "#1|\[$M\] APPLY status staged=pending result=none "
        "#1|\[$M\] APPLY start ok\s*$"
        "\[$D\] OK APWAIT1 ", "\[$D\] OK APRESULT1 ", "\[$D\] OK APNOTLOADED1 ", "\[$D\] OK APSHOWN1 "
        "\[$D\] CLICK RESTART NOW at "
        "#1|\[$M\] RESTART mode=direct pending=[1-9]\d*\s*$"
        "!\[$M\] WARN RESTART NOW"
        "!\[$D\] END result="
    )) $part[0] 'session 1: '
    Test-Patterns ($each + @(
        $notC
        "#1|\[$D\] APPLY session 2\s*$"
        "#1|\[$MA\] loaded\s*$", "!\[$MB\] loaded"
        "#1|\[$M\] APPLY status staged=none result=applied "
        "!\[$M\] APPLY start "
        "#1|\[$M\] APPLY result applied "
        "#1|\[$M\] APPLY ack ok\s*$"
        "\[$D\] OK APLOADED2 ", "\[$D\] OK APRESULT2 ", "\[$D\] OK APACKED2 ", "\[$D\] OK APSTAGED2 ", "\[$D\] OK APSTART2 ", "\[$D\] OK APWAIT2 "
        "\[$D\] KILL "
        "!\[$M\] RESTART mode="
        "!\[$D\] END result="
    )) $part[1] 'session 2: '
    Test-Patterns ($each + @(
        $notC
        "#1|\[$D\] APPLY session 3\s*$"
        "#1|\[$MA\] loaded\s*$", "#1|\[$MB\] loaded\s*$"
        "#1|\[$M\] APPLY status staged=none result=applied "
        "!\[$M\] APPLY start "
        "\[$D\] OK APLOADED3 ", "\[$D\] OK APRESULT3 ", "\[$D\] OK APSTAGED3 ", "\[$D\] OK APLOCK3 ", "\[$D\] OK APSTART3 ", "\[$D\] OK APWAIT3 "
        "\[$D\] CLOSE "
        "!\[$M\] RESTART mode="
        "!\[$D\] END result="
    )) $part[2] 'session 3: '
    Test-Patterns ($each + @(
        $notC
        "#1|\[$D\] APPLY session 4\s*$"
        "#1|\[$MA\] loaded\s*$", "#1|\[$MB\] loaded\s*$"
        "#1|\[$M\] APPLY status staged=pending result=failed "
        "#1|\[$M\] APPLY start ok\s*$"
        "#1|\[$M\] APPLY result failed reason=locked path=$lockRx attempts=1\s*$"
        "#1|\[$M\] APPLY ack ok\s*$"
        "\[$D\] OK APRESULT4 ", "\[$D\] OK APSAME4 ", "\[$D\] OK APNOC4 ", "\[$D\] OK APNOTLOADED4 ", "\[$D\] OK APPENDING4 ", "\[$D\] OK APSHOWN4 "
        "\[$D\] OK APUNLOCK4 ", "\[$D\] OK APWAIT4 "
        "#1|\[$D\] CLICK QUIT at \(\d+,\d+\)\s*$"
        "!\[$D\] END result="
        "!\[$M\] RESTART mode="
    )) $part[3] 'session 4: '
    Test-Patterns ($each + @(
        "#1|\[$D\] APPLY session 5\s*$"
        "#1|\[$MC\] loaded\s*$", "#1|\[$MB\] loaded\s*$", "#1|\[$MA\] overwritten by plan C\s*$"
        "#1|\[$M\] APPLY status staged=none result=applied "
        "!\[$M\] APPLY start "
        "\[$D\] OK APRESULT5 ", "\[$D\] OK APC5 ", "\[$D\] OK APTXT5 ", "\[$D\] OK APLOADED5 "
        "\[$D\] END result=PASS"
        "!\[$M\] RESTART mode="
    )) $part[4] 'session 5: '
    # The story's gate: a Defender detection or event, a Controlled Folder Access event or a Code Integrity block is
    # evidence, never something to work around.
    $gate = @($lines | Where-Object { $_ -match '^\[run\.ps1\] DEFENDER (detection|event|cfa-event|codeintegrity) ' -or $_ -match '^\[run\.ps1\] DEFENDER (detections|events|cfa-events|codeintegrity-blocks)=[1-9]' })
    if ($gate) {
        Fail "Windows Defender, Controlled Folder Access or Code Integrity reported something: stop the story as blocked with this evidence (never add an exclusion or change the helper to avoid it): $($gate -join ' / ')"
    } else { Pass 'no Defender detection or event, no Controlled Folder Access event, no Code Integrity block' }
}

if ($Scenario -eq 'install') {
    # Mod Manager v2 story 5: session 1 installs HUD Clock and ends with RESTART NOW; session 2 is the relaunched game.
    $cut = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\[run\.ps1\] SESSION 2 ') { $cut = $i; break } }
    $s1 = if ($cut -gt 0) { @($lines[0..($cut - 1)]) } elseif ($cut -lt 0) { $lines } else { @() }
    $s2 = if ($cut -ge 0 -and $cut + 1 -lt $lines.Count) { @($lines[($cut + 1)..($lines.Count - 1)]) } else { @() }
    $HC = 'nuclearnightmare-community\.hud-clock'
    $each = $running + @("\[$D\] SCENARIO install\s*$", "\[$M\] CATALOG done outcome=ok source=network ")
    Test-Patterns ($each + @(
        "#1|\[$D\] INSTALL session 1\s*$"
        "!\[HudClock\] "
        "\[$M\] BROWSE pkg $HC v=\d+\.\d+\.\d+ \S+ \S+ state=available core=ok\s*$"
        "#1|\[$M\] INSTALL ask $HC set=$HC@\d+\.\d+\.\d+\s*$"
        "#1|\[$M\] INSTALL stage job=\d+\s*$"
        "#1|\[$M\] INSTALL done outcome=ok txn=[0-9a-f]{32} owners=1 ops=\d+\s*$"
        "!\[$M\] INSTALL (refuse|cancel) "
        "#1|\[$M\] APPLY start (ok|already started)\s*$"
        "\[$K\] native: catalog: stage job \d+ started \($HC \d+\.\d+\.\d+\)"
        "\[$K\] native: catalog: stage job \d+ done: ok: "
        "\[$K\] native: apply: helper started \(mode=direct"
        "\[$D\] OK INROW ", "\[$D\] OK INSTATE ", "\[$D\] OK INBUTTON ", "\[$D\] OK INTITLE ", "\[$D\] OK INNOALSO ", "\[$D\] OK INSIZE ", "\[$D\] OK INOK "
        "\[$D\] OK INCONFBTNS ", "\[$D\] OK INCONFFOCUS ", "\[$D\] OK INCONFHINTS "
        "\[$D\] OK INDONE ", "\[$D\] OK INWAIT ", "\[$D\] OK INPENDING ", "\[$D\] OK INNOBUTTON ", "\[$D\] OK INMSG ", "\[$D\] OK INRESTART "
        "\[$D\] CLICK RESTART NOW at "
        "#1|\[$M\] RESTART mode=direct pending=[1-9]\d*\s*$"
        "!\[$M\] WARN RESTART NOW"
        "!\[$D\] END result="
    )) $s1 'session 1: '
    Test-Patterns ($each + @(
        "#1|\[$D\] INSTALL session 2\s*$"
        "\[HudClock\] "
        "#1|\[$M\] APPLY status staged=none result=applied "
        "#1|\[$M\] APPLY result applied "
        "#1|\[$M\] APPLY ack ok\s*$"
        "!\[$M\] APPLY start "
        "\[$M\] BROWSE pkg $HC v=\d+\.\d+\.\d+ \S+ \S+ state=installed core=ok\s*$"
        "!\[$M\] INSTALL "
        "\[$D\] OK INAPPLIED ", "\[$D\] OK INLOADED ", "\[$D\] OK INMODSTXT ", "\[$D\] OK INJSON ", "\[$D\] OK INROW2 ", "\[$D\] OK ININSTALLED ", "\[$D\] OK INNOBUTTON2 "
        "\[$D\] END result=PASS"
        "!\[$M\] RESTART mode="
    )) $s2 'session 2: '
}

if ($Scenario -eq 'update') {
    # Mod Manager v2 story 6, reworked by v2 story 13: session 1 looks at the revoked HUD Clock, then UPDATE ALL stages HUD
    # Clock's fix and core in one job (the off WhistleMute skipped), then RESTART NOW; session 2 is the relaunched game
    # after core's helper applied it.
    $cut = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\[run\.ps1\] SESSION 2 ') { $cut = $i; break } }
    $s1 = if ($cut -gt 0) { @($lines[0..($cut - 1)]) } elseif ($cut -lt 0) { $lines } else { @() }
    $s2 = if ($cut -ge 0 -and $cut + 1 -lt $lines.Count) { @($lines[($cut + 1)..($lines.Count - 1)]) } else { @() }
    $HC = 'nuclearnightmare-community\.hud-clock'; $WM = 'nuclearnightmare-community\.whistle-mute'; $CI = 'nuclearnightmare-community\.' + $K.ToLowerInvariant()
    $marker = 'NN-CORE-CATALOG-TEST-BUILD-NEVER-PACKAGE: catalog-test\.json read'
    $each = $running + @("\[$D\] SCENARIO update\s*$")
    Test-Patterns ($each + @(
        "#1|\[$D\] UPDATE session 1\s*$"
        "\[$K\] native: catalog: $marker"
        "\[$M\] CATALOG done outcome=ok source=network "
        "\[$M\] REVOKED $HC v=0\.3\.0 action=disable fix=0\.3\.1\s*$"
        "#1|\[$M\] NOTICE shown n=1\s*$"
        "#1|\[$M\] NOTICE removed\s*$"
        "\[$M\] REVIEW open n=1\s*$"
        # v2 story 13: UPDATE ALL: HUD Clock (its fix) and core, the off WhistleMute skipped; one confirm, one stage job
        "#1|\[$M\] UPDATEALL n=2 skipped=$WM\s*$"
        "!\[$M\] UPDATEALL refuse "
        "#1|\[$M\] UPDATE ask all n=2 set=(?=\S*$HC@0\.3\.1)(?=\S*$CI@)\S+\s*$"
        "!\[$M\] UPDATE ask all n=2 set=\S*$WM@"
        "!\[$M\] UPDATE ask (?!all )"
        "#1|\[$M\] UPDATE stage job=\d+\s*$"
        "#1|\[$M\] UPDATE done outcome=ok txn=[0-9a-f]{32} owners=2 ops=\d+\s*$"
        "!\[$M\] (UPDATE|UNINSTALL) (refuse|cancel) "
        "!\[$M\] UNINSTALL "
        "\[$M\] APPLY start (ok|already started)\s*$"
        "#2|\[$K\] native: catalog: stage job \d+ started " # story 4: UPDATE ALL stages one job, the unverified install a second
        "\[$K\] native: catalog: stage job \d+ done: ok: "
        "\[$D\] OK UPNOTICE ", "\[$D\] OK UPREVIEWBTN ", "\[$D\] OK UPRVNAME ", "\[$D\] OK UPRVBUTTONS ", "\[$D\] OK UPLINE "
        "\[$D\] OK UPAHEAD ", "\[$D\] OK UPEVEN ", "\[$D\] OK UPHELD " # v2 story 28: the panel reads the installed mod.json
        "\[$D\] OK UPALLCONFBTNS ", "\[$D\] OK UPALLCONFFOCUS ", "\[$D\] OK UPALLCONFHINTS "
        "\[$D\] OK UPALLBTN ", "\[$D\] OK UPWMOFF ", "\[$D\] OK UPFLAGS ", "\[$D\] OK UPALLTITLE ", "\[$D\] OK UPALLALSO ", "\[$D\] OK UPOK "
        "\[$D\] OK UPDONEALL ", "\[$D\] OK UPREMOVED ", "\[$D\] OK UPNONOTICE ", "\[$D\] OK UPPENDING ", "\[$D\] OK UPWAIT ", "\[$D\] OK UPRESTART "
        # game update V8.3.6 story 4: BROWSE offers Unverified Allow (made for another build, game.unverified allow)
        "\[$D\] OK UNVCONFBTNS ", "\[$D\] OK UNVCONFFOCUS ", "\[$D\] OK UNVCONFHINTS "
        "\[$D\] OK UNVROW ", "\[$D\] OK UNVSTATE ", "\[$D\] OK UNVBUTTON ", "\[$D\] OK UNVTITLE ", "\[$D\] OK UNVNOTE ", "\[$D\] OK UNVOK "
        "\[$D\] OK UNVDONE ", "\[$D\] OK UNVNOBUTTON "
        "#1|\[$M\] INSTALL ask nuclearnightmare-community\.unv-allow set=nuclearnightmare-community\.unv-allow@0\.1\.0\s*$"
        "#1|\[$M\] INSTALL done outcome=ok "
        "\[$D\] CLICK RESTART NOW at "
        "#1|\[$M\] RESTART mode=direct pending=[1-9]\d*\s*$"
        "!\[$M\] WARN RESTART NOW"
        "!\[$D\] END result="
    )) $s1 'session 1: '
    Test-Patterns ($each + @(
        "#1|\[$D\] UPDATE session 2\s*$"
        "\[$M\] CATALOG done outcome=ok source=network " # the live catalog: the fixture's serials are no higher than its
        "!\[$K\] native: catalog: $marker"
        "\[$K\] READY version=\d+\.\d+\.\d+ "
        "\[HudClock\] "
        "#1|\[$M\] APPLY status staged=none result=applied "
        "#1|\[$M\] APPLY result applied "
        "#1|\[$M\] APPLY ack ok\s*$"
        "!\[$M\] NOTICE shown "
        "!\[$M\] (UPDATE|INSTALL) "
        "\[$D\] OK UPAPPLIED ", "\[$D\] OK UPCORE ", "\[$D\] OK UPLOADED ", "\[$D\] OK UPJSON ", "\[$D\] OK UPOLDFILE ", "\[$D\] OK UPWMKEPT "
        "\[$D\] OK UPWMLINE ", "\[$D\] OK UPMODSTXT ", "\[$D\] OK UPNONOTICE2 ", "\[$D\] OK UPROW2 ", "\[$D\] OK UPWMROW2 ", "\[$D\] OK UPOLDBEFORE "
        "!\[WhistleMute\] "
        # v2 story 19 (core story 73): ModManagerOrphan, which no catalog lists, uninstalled from its installed.txt record (never
        # not-in-catalog); ModManagerBase, with no record, has no UNINSTALL and says why
        "\[$D\] OK UPORPHROWS ", "\[$D\] OK UPHAND ", "\[$D\] OK UPORPHNOLINE ", "\[$D\] OK UPORPHTITLE "
        "#1|\[$M\] UNINSTALL ask nuclearnightmare-community\.mod-manager-orphan\s*$"
        "#1|\[$M\] UNINSTALL done outcome=ok txn=[0-9a-f]{32} files=1 kept=0\s*$"
        "!\[$M\] UNINSTALL done outcome=not-in-catalog"
        "\[$D\] OK UPORPHCONFBTNS ", "\[$D\] OK UPORPHCONFFOCUS ", "\[$D\] OK UPORPHCONFHINTS "
        "\[$D\] OK UPORPHDONE ", "\[$D\] OK UPORPHNOTCAT "
        # the HUD Clock uninstall that starts core's helper (from installed.txt: kept=0), then the .old gone
        "#1|\[$M\] UNINSTALL ask $HC\s*$"
        "#2|\[$M\] UNINSTALL done outcome=ok txn=[0-9a-f]{32} files=[1-9]\d* kept=0\s*$"
        "!\[$M\] UNINSTALL refuse "
        "\[$M\] APPLY start ok\s*$"
        "\[$D\] OK UPUNCONFBTNS ", "\[$D\] OK UPUNCONFFOCUS ", "\[$D\] OK UPUNCONFHINTS "
        "\[$D\] OK UPUNTITLE2 ", "\[$D\] OK UPUNDONE2 ", "\[$D\] OK UPWAIT2 ", "\[$D\] OK UPOLD "
        "\[$D\] END result=PASS"
        "!\[$M\] RESTART mode="
    )) $s2 'session 2: '
}

if ($Scenario -eq 'layout') {
    # Mod Manager v2 story 9: session 1 drives the one window (install, two updates, a toggle, an uninstall, Configure,
    # RESTART NOW); session 2 is the relaunched game after core's helper applied it all.
    $cut = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\[run\.ps1\] SESSION 2 ') { $cut = $i; break } }
    $s1 = if ($cut -gt 0) { @($lines[0..($cut - 1)]) } elseif ($cut -lt 0) { $lines } else { @() }
    $s2 = if ($cut -ge 0 -and $cut + 1 -lt $lines.Count) { @($lines[($cut + 1)..($lines.Count - 1)]) } else { @() }
    $HC = 'nuclearnightmare-community\.hud-clock'; $WM = 'nuclearnightmare-community\.whistle-mute'; $WP = 'nuclearnightmare-community\.waypoints'
    $CI = 'nuclearnightmare-community\.' + $K.ToLowerInvariant()
    $marker = 'NN-CORE-CATALOG-TEST-BUILD-NEVER-PACKAGE: catalog-test\.json read'
    $each = $running + @("\[$D\] SCENARIO layout\s*$")
    Test-Patterns ($each + @(
        "#1|\[$D\] LAYOUT session 1\s*$"
        "\[$K\] native: catalog: $marker"
        "\[$M\] CATALOG done outcome=ok source=network "
        # one row per mod on each tab: INSTALLED at least 4, BROWSE at least 4 with Waypoints NOT INSTALLED
        "\[$M\] TAB installed shown=([4-9]|\d\d+) total=\d+\s*$"
        "\[$M\] TAB browse shown=([4-9]|\d\d+) total=\d+\s*$"
        "\[$M\] MROW browse $WP state=available flag=none act=install\s*$"
        # v2 story 13: the state column (always for core and the Mod Manager; on, off, onAfter, offAfter for the fixtures),
        # the flags, SHOW (UPDATES: HUD Clock and core), the needs in words
        "\[$M\] MROW installed $CI state=always flag=update act=update\s*$"
        "\[$M\] MROW installed nuclearnightmare-community\.mod-manager state=always flag=\S+ act=\S+\s*$"
        "\[$M\] MROW installed $HC state=on flag=revoked act=update\s*$"
        "\[$M\] MROW installed \S+ state=off flag=\S+ act=\S+\s*$"
        "\[$M\] MROW installed \S+ state=onAfter flag=\S+ act=\S+\s*$"
        "\[$M\] MROW installed $WM state=offAfter flag=\S+ act=\S+\s*$"
        "!\[$M\] MROW installed \S+ state=(?!(always|on|off|paused|onAfter|offAfter) )"
        "\[$M\] SHOW all shown=([4-9]|\d\d+) total=\d+\s*$"
        "\[$M\] SHOW on shown=\d+ total=\d+\s*$", "\[$M\] SHOW off shown=\d+ total=\d+\s*$", "\[$M\] SHOW problems shown=\d+ total=\d+\s*$"
        "\[$M\] SHOW updates shown=2 total=\d+\s*$"
        "\[$M\] NEEDTEXT $HC \d+ .+ or later \u00B7 you have \S+\s*$"
        "!\[$M\] NEEDTEXT .*(\^|>=|\bMET\b)"
        "#1|\[$M\] TOGGLE ${name}Fixture on\s*$", "#1|\[$M\] TOGGLE ${name}Fixture off\s*$"
        "!\[$M\] PANEL \S+ visible=0\s*$"
        "\[$M\] PANEL \S+ visible=1\s*$"
        "#1|\[$M\] INSTALL ask $WP set=$WP@\S+\s*$"
        "#1|\[$M\] INSTALL done outcome=ok txn=[0-9a-f]{32} owners=1 ops=\d+\s*$"
        "#1|\[$M\] UPDATE ask $HC set=$HC@0\.3\.1\s*$"
        "#1|\[$M\] UPDATE ask $CI set=$CI@\S+\s*$"
        "#2|\[$M\] UPDATE done outcome=ok txn=[0-9a-f]{32} owners=1 ops=\d+\s*$"
        "#1|\[$M\] TOGGLE WhistleMute off\s*$"
        "#1|\[$M\] UNINSTALL ask $WM\s*$"
        "#1|\[$M\] UNINSTALL done outcome=ok txn=[0-9a-f]{32} files=\d+ kept=0\s*$"
        "!\[$M\] (INSTALL|UPDATE|UNINSTALL) (refuse|cancel) "
        "\[$M\] CONFIGURE \d+ HudClock\s*$"
        "\[$M\] ACTION install $WP\s*$", "\[$M\] ACTION update $HC\s*$", "\[$M\] ACTION update $CI\s*$"
        "\[$M\] ACTION toggle $WM\s*$", "\[$M\] ACTION uninstall $WM\s*$", "\[$M\] ACTION configure $HC\s*$"
        "!\[$M\] ACTION stale "
        "\[$M\] APPLY start (ok|already started)\s*$"
        "\[$D\] OK LYINSTALLED ", "\[$D\] OK LYUPDCOUNT ", "\[$D\] OK LYPANEL ", "\[$D\] OK LYPANELDOWN ", "\[$D\] OK LYPANELHOVER ", "\[$D\] OK LYPANELCLICK "
        "\[$D\] OK LYTABS ", "\[$D\] OK LYSTATECOL ", "\[$D\] OK LYNODESC ", "\[$D\] OK LYALWAYS ", "\[$D\] OK LYFLAGS ", "\[$D\] OK LYREVFIRST "
        "\[$D\] OK LYCOUNT ", "\[$D\] OK LYHINTS ", "\[$D\] OK LYBACKRIGHT ", "\[$D\] OK LYNOBACK ", "\[$D\] OK LYNEEDS ", "\[$D\] OK LYVERLINE "
        "#5|\[$D\] OK LYSHOW ", "#5|\[$D\] OK LYCOUNTSHOW ", "#5|\[$D\] OK LYDDSHOW ", "\[$D\] OK LYDDSHOW2 ", "#6|\[$D\] OK DDFIT ", "#6|\[$D\] OK DDCLIP "
        # v2 story 14: the row on one line, CATEGORY's list, the line with two plates, R: cleared, focus kept, nothing else
        "\[$D\] OK LYFIT ", "\[$D\] OK LYDDCAT ", "\[$D\] OK LYLINE ", "\[$D\] OK LYCLEAR ", "\[$D\] OK LYRNOKEY ", "\[$D\] OK LYRFOCUS ", "\[$D\] OK LYRNOOP "
        "#1|\[$M\] CLEAR tab=installed\s*$"
        "\[$M\] FILTERS tab=installed shown=\d+ total=\d+ active=Show: On \| Category: [A-Za-z][A-Za-z &]+\s*$"
        "\[$M\] COUNTS show \d+,\d+,\d+,\d+,\d+\s*$", "\[$M\] COUNTS cat \d+(,\d+){14}\s*$"
        "\[$D\] OK LYFIXSIZE open ", "\[$D\] OK LYFIXSIZE focus ", "\[$D\] OK LYFIXSIZE f2 ", "\[$D\] OK LYFIXSIZE show all "
        "\[$D\] OK LYLOCKLINE ", "\[$D\] OK LYFXON ", "\[$D\] OK LYONAFTER ", "\[$D\] OK LYUNDOFOCUS ", "\[$D\] OK LYUNDO ", "\[$D\] OK LYOFFAFTER "
        "\[$D\] OK LYNOMATCH_I ", "\[$D\] OK LYCLEARED_I ", "\[$D\] OK LYNOMATCH_B ", "\[$D\] OK LYCLEARED_B "
        # core story 53: a focused row name (keys and pad, a revoked row and a normal one, both tabs) draws no chip and no frame
        "#2|\[$D\] OK NAMEMARK installed \w+ keys ", "#2|\[$D\] OK NAMEMARK installed \w+ pad "
        "#2|\[$D\] OK NAMEMARK browse \w+ keys ", "#2|\[$D\] OK NAMEMARK browse \w+ pad "
        # v2 story 31: the revoked BROWSE row, focused and not, in both themes, has no background behind its state line
        "#2|\[$D\] OK REVLOOK polar-night ", "#2|\[$D\] OK REVLOOK nightmare "
        "\[$D\] OK LYNOF2 ", "\[$D\] OK LYBROWSE ", "\[$D\] OK ROWHEIGHTBROWSE ", "\[$D\] OK LYSEARCH ", "\[$D\] OK LYWPINSTALL ", "\[$D\] OK LYENTRY ", "\[$D\] OK LYINTITLE "
        "\[$D\] OK LYINCONFBTNS ", "\[$D\] OK LYINCONFFOCUS ", "\[$D\] OK LYINCONFHINTS ", "\[$D\] OK LYUPCONFBTNS ", "\[$D\] OK LYUPCONFFOCUS ", "\[$D\] OK LYUPCONFHINTS ", "\[$D\] OK LYUPKEY ", "\[$D\] OK LYUNCONFBTNS ", "\[$D\] OK LYUNCONFFOCUS ", "\[$D\] OK LYUNCONFHINTS ", "\[$D\] OK LYUNKEY "
        "\[$D\] OK LYINDONE ", "\[$D\] OK LYUPDROWS ", "\[$D\] OK LYHCUPDATE ", "\[$D\] OK LYUPD1 ", "\[$D\] OK LYCOREFOCUS ", "\[$D\] OK LYCORETITLE "
        "\[$D\] OK LYUPD2 ", "\[$D\] OK LYQQ ", "\[$D\] OK LYRIGHT ", "\[$D\] OK LYTOGFOCUS ", "\[$D\] OK LYTOGGLE ", "\[$D\] OK LYUNFOCUS "
        "\[$D\] OK LYUNTITLE ", "\[$D\] OK LYUNDONE ", "\[$D\] OK LYWAIT ", "\[$D\] OK LYCFG ", "\[$D\] OK LYRESTART "
        "\[$D\] CLICK RESTART NOW at "
        "#1|\[$M\] RESTART mode=direct pending=[1-9]\d*\s*$"
        "!\[$M\] WARN RESTART NOW"
        "!\[$D\] END result="
    )) $s1 'session 1: '
    Test-Patterns ($each + @(
        "#1|\[$D\] LAYOUT session 2\s*$"
        "!\[$K\] native: catalog: $marker"
        "\[$K\] READY version=\d+\.\d+\.\d+ "
        "\[HudClock\] ", "\[Waypoints\] "
        "#1|\[$M\] APPLY status staged=none result=applied "
        "#1|\[$M\] APPLY result applied "
        "#1|\[$M\] APPLY ack ok\s*$"
        "!\[$M\] NOTICE shown "
        "\[$D\] OK LYAPPLIED ", "\[$D\] OK LYCORE ", "\[$D\] OK LYHC ", "\[$D\] OK LYWP ", "\[$D\] OK LYWMGONE ", "\[$D\] OK LYMODSTXT "
        "\[$D\] OK LYROW2 ", "\[$D\] OK LYROWS2 "
        "\[$D\] END result=PASS"
        "!\[$M\] RESTART mode="
    )) $s2 'session 2: '
    # ---- one MROW line per mod: every TAB line is followed by exactly min(shown, 250) MROW lines of that tab
    $tabs = 0
    for ($i = 0; $i -lt $s1.Count; $i++) {
        if ($s1[$i] -notmatch "\[$M\] TAB (\S+) shown=(\d+) total=(\d+)\s*$") { continue }
        $tabs++
        $tab, $shown = $Matches[1], [int]$Matches[2]
        $n = 0
        for ($j = $i + 1; $j -lt $s1.Count -and $s1[$j] -match "\[$M\] (MROW (\S+) \S+ state=|SHOW )"; $j++) { if ($Matches[2] -eq $tab) { $n++ } }
        $want = [math]::Min($shown, 250)
        if ($n -ne $want) { Fail "TAB line $($i + 1) ($tab shown=$shown) is followed by $n MROW line(s), want $want" }
    }
    if ($tabs -ge 3) { Pass "every one of the $tabs TAB lines is followed by one MROW line per row" } else { Fail "TAB lines: $tabs (at least 3)" }
    # ---- v2 story 13: the fixed card: every FIXSIZE line names the same rectangle (the driver's LYFIXSIZE checks each)
    $rects = @($s1 | ForEach-Object { if ($_ -match "\[$D\] FIXSIZE .+ card=(\(\S+\)-\(\S+\))\s*$") { $Matches[1] } })
    $distinct = @($rects | Sort-Object -Unique)
    if ($rects.Count -ge 8 -and $distinct.Count -eq 1) { Pass "the $($rects.Count) FIXSIZE lines name one card rectangle $($distinct[0])" }
    else { Fail "FIXSIZE: $($rects.Count) line(s), $($distinct.Count) rectangle(s) ($($distinct -join ', ')); want at least 8 lines, one rectangle" }
    # ---- v2 story 14: R (story 38: no key any more) and the CLEAR click reached nothing else: from the driver's KEY R to its
    # LYCLEAR check, only the Mod Manager's clear and refill lines (no ERROR, no WARN, no other mod's or the game's line)
    $ir = -1
    for ($i = 0; $i -lt $s1.Count; $i++) { if ($s1[$i] -match "\[$D\] KEY R\s*$") { $ir = $i; break } }
    $ic = -1
    if ($ir -ge 0) { for ($i = $ir + 1; $i -lt $s1.Count; $i++) { if ($s1[$i] -match "\[$D\] (OK|FAIL) LYCLEAR ") { $ic = $i; break } } }
    if ($ir -ge 0 -and $ic -gt $ir) {
        $ok = "\[$M\] (CLEAR|FILTERS|COUNTS|TAB|SHOW|MROW|PANEL|NEEDTEXT|ICON) |\[$D\] |\[$M\] WARN hud slow tick "
        $other = @($s1[($ir + 1)..($ic - 1)] | Where-Object { $_ -notmatch $ok -and $_ -match '\S' })
        if (-not $other) { Pass 'R: only the Mod Manager''s clear and refill lines between KEY R and LYCLEAR' } else { Fail "R reached something else: $($other -join ' / ')" }
    } else { Fail "R: KEY R and its LYCLEAR check (lines $ir, $ic)" }
    # ---- the screenshots (VM): sp-p13-installed, -panel, -browse, -updates, -session2; v2 story 14's
    # sp-f14-show-open, -cat-open, -line-installed, -cleared; story 25's sp-nomatch-installed, -browse
    if (-not $ShotDir) { $ShotDir = Join-Path (Split-Path (Split-Path (Resolve-Path $Log))) 'vm' }
    $shots = 'p13-installed', 'p13-panel', 'p13-browse', 'p13-updates', 'p13-session2', 'f14-show-open', 'f14-cat-open', 'f14-line-installed', 'f14-cleared', 's16-browse-install', 'nomatch-installed', 'nomatch-browse'
    $shots += foreach ($t in 'installed', 'browse') { foreach ($r in 'revoked', 'normal') { foreach ($dv in 'keys', 'pad') { "c53-$t-$r-$dv" } } }
    $shots += foreach ($th in 'polar-night', 'nightmare') { foreach ($f in 'focused', 'unfocused') { "c31-browse-revoked-$f-$th" } }
    # A screenshot from an earlier run fails like a missing one: older than two hours before the kept log was written
    # (the end of the run; a layout run takes about 15 minutes). The log's own timestamps are the VM's wall clock in
    # its time zone (VM layout run 2: Europe/Bucharest), so they can't be compared with the host's file times.
    $logStart = (Get-Item -LiteralPath $Log).LastWriteTime.AddHours(-2)
    if (Test-Path -LiteralPath $ShotDir) {
        foreach ($sh in $shots) {
            $f = Join-Path $ShotDir "sp-$sh.png"
            $it = if (Test-Path -LiteralPath $f) { Get-Item -LiteralPath $f } else { $null }
            if (-not $it -or $it.Length -le 0) { Fail "screenshot sp-$sh.png in $ShotDir" }
            elseif ($logStart -and $it.LastWriteTime -lt $logStart) { Fail "screenshot sp-$sh.png is older than the log ($($it.LastWriteTime.ToString('s')), more than 2 hours before the log was written): an earlier run's" }
            else { Pass "screenshot sp-$sh.png" }
        }
    } else { Fail "no screenshot folder at $ShotDir ($(($shots | ForEach-Object { "sp-$_" }) -join ', '))" }
}

if ($Scenario -eq 'catalogs') {
    # Catalogs by URL (story 5): session 1 adds two catalogs, checks BROWSE and installs Fixture Alpha, then RESTART NOW;
    # session 2 runs it, re-keys and removes its catalog. Then the screenshots (VM).
    $cut = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\[run\.ps1\] SESSION 2 ') { $cut = $i; break } }
    $s1 = if ($cut -gt 0) { @($lines[0..($cut - 1)]) } elseif ($cut -lt 0) { $lines } else { @() }
    $s2 = if ($cut -ge 0 -and $cut + 1 -lt $lines.Count) { @($lines[($cut + 1)..($lines.Count - 1)]) } else { @() }
    # ticket 10: the look-alike declares the official picture: one WARN a session, the only WARN allowed
    $tickWarn = "catalog [0-9A-F]{16}: its icon is the official catalog's picture; not drawn"
    $each = @($running | Where-Object { $_ -notmatch [regex]::Escape('WARN (?!hud slow tick') }) + @(
        "!\[$M\] WARN (?!hud slow tick |$tickWarn)", "#1|\[$M\] WARN $tickWarn\s*$",
        "\[$D\] SCENARIO catalogs\s*$", "\[$M\] CATALOG done outcome=ok source=network ")
    function OkLines([string[]] $names) { @($names | ForEach-Object { "\[$D\] OK $_ " }) }
    Test-Patterns ($each + @(
        "#1|\[$D\] CATALOGS session 1\s*$"
        "#2|\[$M\] CATALOG accept ok "
        "#4|\[$M\] CATALOG accept cancelled\s*$"
        "#1|\[$M\] INSTALL done outcome=ok "
        "\[$D\] CLICK RESTART NOW at "
        "!\[FixtureAlpha\] "
        "!\[$D\] END result="
    ) + (OkLines @('CATTAB', 'CATEMPTY', 'CATOFFICIAL', 'CATOFFICIALBADGE', 'CATHTTP', 'CATPROMPT', 'CATKEY', 'CATURL', 'CATCOUNT', 'CATWARN',
                'CATNOTOFFICIAL', 'CATLOOK4CHECK', 'CATLOOK4ADDCATALOG', 'CATMOUSELOOK', 'CATKEYSLOOK', 'CATKEYSLOOKFACE', 'CATENTERATONCE',
                'CATKEYSMOVED', 'CATKEYSMOVEDFACE', 'CATNIGHTMARE', 'CATNIGHTMAREFACE', 'CATNIGHTMAREMOVED', 'CATNIGHTMAREMOVEDFACE', 'CATKEYSDECLINED',
                'CATPADLOOK', 'CATPADLOOKFACE', 'CATPADMOVED', 'CATPADMOVEDFACE', 'CATPADDECLINED', 'CATDECLINEFOCUS', 'CATDECLINED', 'CATDECLINEDLOG', 'CATLIST', 'CATLISTNOEMPTY', 'CATSTATES', 'CATLOOKALIKE',
                'CATDETAIL', 'CATDETAILNOBADGE', 'CATDETAILURL', 'CATDETAILMODS', 'CATTWOROWS', 'CATTWOMARKS', 'CATALPHA', 'CATOFFICIALMARK',
                'CATLOOKMARK', 'CATBANNER', 'CATFROMBUTTON', 'CATFILTER', 'CATFILTERED', 'CATINCONFBTNS', 'CATINCONFFOCUS', 'CATINCONFHINTS', 'CATSTAGED', 'CATPENDING', 'CATNOTICK', 'CATLOOKDETAIL', 'CATINFROM'))) $s1 'session 1: '
    Test-Patterns ($each + @(
        "#1|\[$D\] CATALOGS session 2\s*$"
        "\[FixtureAlpha\] loaded"
        "\[$M\] CATALOG added [0-9A-F]{16} outcome=re-keyed state=re-keyed "
        "#1|\[$M\] CATALOG remove ok "
        "#1|\[$M\] UNINSTALL done outcome=ok "
        "#1|\[$M\] CATALOG accept ok "
        "\[$D\] END result=PASS"
    ) + (OkLines @('CATBOTHKEYS', 'CATHOSTILEPROMPT', 'CATHOSTILE', 'CATHOSTILEFITS', 'CATHOSTILEMARK', 'CATLONGNAME', 'CATINSTALLED', 'CATREKEYFILES', 'CATREKEYED', 'CATREKEYBANNER', 'CATREFRESHOFF', 'CATBADGE', 'CATNOTOFFERED', 'CATNOTOFFERED2',
                'CATUNREACHABLE', 'CATREMOVETEXT', 'CATKEEPFOCUS', 'CATGONE', 'CATREMOVED', 'CATUNINSTALL', 'CATUNCONFBTNS', 'CATUNCONFFOCUS', 'CATUNCONFHINTS', 'CATUNDONE'))) $s2 'session 2: '
    if ($Target -eq 'vm') {
        if (-not $ShotDir) { $ShotDir = Join-Path (Split-Path (Split-Path (Resolve-Path $Log))) 'vm' }
        $logStart = (Get-Item -LiteralPath $Log).LastWriteTime.AddHours(-2)
        foreach ($sh in 'cat-only-official', 'cat-add', 'cat-add-error', 'cat-accept', 'cat-accept-keys', 'cat-accept-keys-moved', 'cat-accept-nightmare',
            'cat-accept-pad', 'cat-accept-pad-moved', 'cat-list', 'cat-detail', 'cat-browse', 'cat-filter', 'cat-install-confirm',
            'cat-installed', 'cat-detail-bad', 'cat-installed-unreachable', 'cat-remove', 'cat-removed', 'cat-detail-lookalike', 'cat-hostile-accept',
            'cat-hostile-list', 'cat-hostile-browse', 'cat-long-refused') {
            $f = Join-Path $ShotDir "sp-$sh.png"
            $it = if (Test-Path -LiteralPath $f) { Get-Item -LiteralPath $f } else { $null }
            if (-not $it -or $it.Length -le 0) { Fail "screenshot sp-$sh.png in $ShotDir" }
            elseif ($it.LastWriteTime -lt $logStart) { Fail "screenshot sp-$sh.png is older than the log (more than 2 hours before it was written): an earlier run's" }
            else { Pass "screenshot sp-$sh.png" }
        }
    }
}

function IndexOf([string] $p) { for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match $p) { return $i } } return -1 }

# UI design system story 4 (CAP-4, CAP-5): the UI audit is judged. Every "[ModManager] AUDIT <label> done elements=<n>
# faults=<f>" line whose label matches one of $want (anchored regexes: mm-main, mm-configure/<window>, mm-paused) must
# have elements above 0 and faults=0 (a fault's own FAULT lines are named in the failure), and each of $want must have
# at least one such line.
function Test-Audits($ls, [string[]] $want) {
    $rx = "\[$M\] AUDIT (mm-\S+) done elements=(\d+) faults=(\d+)"
    $done = @($ls | ForEach-Object { if ($_ -match $rx) { [pscustomobject]@{ Label = $Matches[1]; N = [int]$Matches[2]; F = [int]$Matches[3] } } })
    foreach ($w in $want) {
        $hits = @($done | Where-Object { $_.Label -match "^$w$" })
        if (-not $hits) { Fail "AUDIT $w done ... faults=0 (no AUDIT $w done line)"; continue }
        foreach ($h in $hits) {
            if ($h.F -eq 0 -and $h.N -gt 0) { Pass "AUDIT $($h.Label) done elements=$($h.N) faults=0" }
            else {
                $faults = @($ls | Where-Object { $_ -match "\[$M\] AUDIT $([regex]::Escape($h.Label)) FAULT " } | ForEach-Object { ($_ -replace '^.*? AUDIT ', '').Trim() })
                Fail "AUDIT $($h.Label) done elements=$($h.N) faults=$($h.F) (want faults=0): $($faults -join ' / ')"
            }
        }
    }
}

if ($Scenario -eq 'pause') {
    # Mod Manager v2 story 11: session 1 stages DISABLE MODS and restarts; session 2 runs paused and stages ENABLE MODS;
    # session 3 runs the first set again. Split at the runner's SESSION lines.
    $cuts = @(for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\[run\.ps1\] SESSION [2-9] ') { $i } })
    $bounds = @(-1) + $cuts + @($lines.Count)
    $part = @(for ($j = 0; $j -lt 3; $j++) {
        $a = if ($j -lt $bounds.Count - 1) { $bounds[$j] + 1 } else { $lines.Count }
        $b = if ($j + 1 -lt $bounds.Count) { $bounds[$j + 1] - 1 } else { -1 }
        , $(if ($b -ge $a) { @($lines[$a..$b]) } else { @() })
    })
    $three = 'HudClock', 'WhistleMute', 'Waypoints'
    $loadedRx = @($three | ForEach-Object { "#1|Starting Lua mod '$_'" })
    $notLoadedRx = @($three | ForEach-Object { "!Starting Lua mod '$_'" })
    $coreRx = @($CoreName, $name, "${name}Driver" | ForEach-Object { "Starting Lua mod '$([regex]::Escape($_))'" })
    $each = $running + $coreRx + @("\[$D\] SCENARIO pause\s*$", "\[$M\] PAUSE keep=${D}\s*$")
    Test-Patterns ($each + $loadedRx + @(
        "#1|\[$D\] PAUSE session 1\s*$"
        "#1|\[$M\] PAUSE state paused=false n=0 staged=none\s*$"
        "#1|\[$M\] PAUSE stage n=3 asked=3\s*$"
        "!\[$M\] (PAUSE|ENABLE) (refuse|stage refused) "
        "#1|\[$K\] native: pause: staged n=3 txn=[0-9a-f]{32}\s*$"
        "\[$K\] native: pause: pause: HudClock modstxt=on enabledtxt=no paks=1\s*$"
        "\[$K\] native: pause: pause: WhistleMute modstxt=on enabledtxt=no paks=0\s*$"
        "\[$K\] native: pause: pause: Waypoints modstxt=on enabledtxt=no paks=0\s*$"
        "\[$M\] APPLY start (ok|already started)\s*$"
        "\[$D\] OK PZLOADED1 ", "\[$D\] OK PZPAK1 ", "\[$D\] OK PZNOREC1 ", "\[$D\] OK PZKEEP ", "\[$D\] OK PZSAVED ", "\[$D\] OK PZBUTTON ", "\[$D\] OK PZNOSLOT1 "
        "\[$D\] OK PZSTAGE ", "\[$D\] OK PZWAIT ", "\[$D\] OK PZNOTYET ", "\[$D\] OK PZRESTART1 "
        "\[$D\] CLICK RESTART NOW at "
        "#1|\[$M\] RESTART mode=direct pending=[1-9]\d*\s*$"
        "!\[$M\] NOTICE paused "
        "!\[$D\] END result="
    )) $part[0] 'session 1: '
    Test-Patterns ($each + $notLoadedRx + @(
        "#1|\[$D\] PAUSE session 2\s*$"
        "#1|\[$M\] APPLY status staged=none result=applied "
        "#1|\[$M\] APPLY result applied "
        "#1|\[$M\] APPLY ack ok\s*$"
        "\[$M\] PAUSE state paused=true n=3 staged=none\s*$"
        "#1|\[$M\] NOTICE paused shown n=3\s*$"
        "#1|\[$M\] ENABLE stage n=3 missing=0\s*$"
        "!\[$M\] (PAUSE|ENABLE) (refuse|stage refused) "
        "#1|\[$K\] native: pause: enable staged n=3 missing=0 txn=[0-9a-f]{32}\s*$"
        "!\[HudClock\] ", "!\[WhistleMute\] ", "!\[Waypoints\] "
        "\[$D\] OK PZOFF2 ", "\[$D\] OK PZCORE2 ", "\[$D\] OK PZPAK2 ", "\[$D\] OK PZOFFPAK ", "\[$D\] OK PZLINE2 ", "\[$D\] OK PZKEEPON2 "
        "\[$D\] OK PZREC ", "\[$D\] OK PZRECOFF ", "\[$D\] OK PZSETTINGS2 ", "\[$D\] OK PZNOTICE ", "\[$D\] OK PZNOTICELOG ", "\[$D\] OK PZSTATE2 "
        "\[$D\] OK PZROW ", "\[$D\] OK PZBANNER ", "\[$D\] OK PZBUTTON2 ", "\[$D\] OK PZENABLE ", "\[$D\] OK PZWAIT2 ", "\[$D\] OK PZRESTART2 "
        "\[$D\] OK PZROWOFF ", "\[$D\] OK PZROWCORE ", "\[$D\] OK PZONERESUME "
        # v2 story 13: the rows' state column while paused: the three PAUSED, the two off fixtures OFF, core ALWAYS ON
        "\[$M\] MROW installed \S+ state=paused "
        "\[$M\] MROW installed nuclearnightmare-community\.$($CoreName.ToLowerInvariant()) state=always "
        "\[$M\] MROW installed \S+ state=off "
        "\[$D\] CLICK RESTART NOW at "
        "#1|\[$M\] RESTART mode=direct pending=[1-9]\d*\s*$"
        "!\[$D\] END result="
    )) $part[1] 'session 2: '
    # UI design system story 4: the paused window's UI audit (the notice spanning the card in its banner area)
    Test-Audits $part[1] @('mm-paused')
    Test-Patterns ($each + $loadedRx + @(
        "#1|\[$D\] PAUSE session 3\s*$"
        # the enable's result (shown and acked at the window's first open, which session 3 doesn't make)
        "#1|\[$M\] APPLY status staged=none result=applied "
        "\[$M\] PAUSE state paused=false n=0 staged=none\s*$"
        "!\[$M\] NOTICE paused "
        "!\[$M\] (PAUSE|ENABLE) stage "
        "\[$D\] OK PZLOADED3 ", "\[$D\] OK PZPAK3 ", "\[$D\] OK PZMODSTXT ", "\[$D\] OK PZNOREC3 ", "\[$D\] OK PZSTATE3 ", "\[$D\] OK PZAPPLIED3 "
        "\[$D\] OK PZSETTINGS3 ", "\[$D\] OK PZNONOTICE "
        "\[$D\] END result=PASS"
        "!\[$M\] RESTART mode="
    )) $part[2] 'session 3: '
    # ---- the screenshots (VM): sp-pz-staged, sp-pz-notice, sp-p13-paused (v2 story 13), sp-pz-session3
    if (-not $ShotDir) { $ShotDir = Join-Path (Split-Path (Split-Path (Resolve-Path $Log))) 'vm' }
    $logStart = (Get-Item -LiteralPath $Log).LastWriteTime.AddHours(-2)
    foreach ($sh in 'pz-staged', 'pz-notice', 'p13-paused', 'pz-session3') {
        $f = Join-Path $ShotDir "sp-$sh.png"
        $it = if (Test-Path -LiteralPath $f) { Get-Item -LiteralPath $f } else { $null }
        if (-not $it -or $it.Length -le 0) { Fail "screenshot sp-$sh.png in $ShotDir" }
        elseif ($it.LastWriteTime -lt $logStart) { Fail "screenshot sp-$sh.png is older than the log (more than 2 hours before it was written): an earlier run's" }
        else { Pass "screenshot sp-$sh.png" }
    }
}

# Mod Manager v2 story 12: the icons scenario (one session).
if ($Scenario -eq 'icons') {
    $NNx = 'nuclearnightmare-community\.'
    $HC = "${NNx}hud-clock"; $WM = "${NNx}whistle-mute"; $WP = "${NNx}waypoints"; $IM = "${NNx}icon-mismatch"; $CI = $NNx + $K.ToLowerInvariant()
    $marker = 'NN-CORE-CATALOG-TEST-BUILD-NEVER-PACKAGE: catalog-test\.json read'
    # core's one WARN for the image it refuses (WhistleMute's 600x600 icon) is expected: no other WARN
    $runIcons = @($running | Where-Object { $_ -notmatch [regex]::Escape('WARN (?!hud slow tick') }) + @("!\[$M\] WARN (?!hud slow tick |image '[^']+': cache '[0-9a-f]{64}' can't be shown )")
    Test-Patterns ($runIcons + @(
        "\[$D\] SCENARIO icons\s*$"
        "\[$K\] native: catalog: $marker"
        "\[$M\] CATALOG done outcome=ok source=network "
        "#1|\[$M\] ICON fetch $HC v=0\.3\.1 job=\d+\s*$", "#1|\[$M\] ICON fetch $WP v=\S+ job=\d+\s*$"
        "#1|\[$M\] ICON fetch $WM v=\S+ job=\d+\s*$", "#1|\[$M\] ICON fetch $IM v=0\.1\.0 job=\d+\s*$"
        "#4|\[$M\] ICON fetch ", "!\[$M\] ICON fetch $CI "
        "#1|\[$M\] ICON done $HC outcome=ok cached=0\s*$", "#1|\[$M\] ICON done $WP outcome=ok cached=0\s*$"
        "#1|\[$M\] ICON done $WM outcome=ok cached=0\s*$", "#1|\[$M\] ICON done $IM outcome=hash-mismatch cached=0\s*$"
        "#1|\[$M\] ICON busy-wait install\s*$"
        "!\[$M\] CATALOG refresh busy"
        "#1|\[$M\] INSTALL ask $WP set=$WP@\S+\s*$"
        "#1|\[$M\] INSTALL stage job=\d+\s*$"
        "#1|\[$M\] INSTALL done outcome=ok txn=[0-9a-f]{32} owners=1 ops=\d+\s*$"
        "#1|\[$M\] ICON failed $WM \S+\s*$", "!\[$M\] ICON failed (?!$WM )"
        "\[$M\] ICON show row $HC as=icon\s*$", "\[$M\] ICON show row $WP as=icon\s*$", "\[$M\] ICON show panel $HC as=icon\s*$"
        "\[$M\] ICON show row $WM as=letter\s*$", "\[$M\] ICON show row $IM as=letter\s*$", "\[$M\] ICON show row $CI as=letter\s*$"
        "\[$M\] ICON show panel $CI as=letter\s*$"
        "!\[$M\] ICON show \S+ ($IM|$CI) as=icon"
        "\[$D\] OK ICHELD ", "\[$D\] OK ICWPROW ", "\[$D\] OK ICBUSYWAIT ", "\[$D\] OK ICNOTBUSY ", "\[$D\] OK ICRELEASE ", "\[$D\] OK ICINSTALL "
        "\[$D\] OK ICSLOT installed $([regex]::Escape('HUD Clock')) ", "\[$D\] OK ICSLOT browse Map Waypoints\+ ", "\[$D\] OK ICSLOT browse Whistle Emote Mute "
        "\[$D\] OK ICSLOT browse Icon Mismatch ", "\[$D\] OK ICPANELICON ", "\[$D\] OK ICPANELLETTER ", "\[$D\] OK ICLOG ", "\[$D\] OK ICMISMATCH ", "\[$D\] OK ICNOCORE "
        "\[$D\] END result=PASS"
    )) $lines
    # the order: HUD Clock's ICON fetch, then busy-wait, then its ICON done, then the INSTALL stage job
    $iF, $iW = (IndexOf "\[$M\] ICON fetch $HC "), (IndexOf "\[$M\] ICON busy-wait install")
    $iD, $iS = (IndexOf "\[$M\] ICON done $HC "), (IndexOf "\[$M\] INSTALL stage job=")
    if ($iF -ge 0 -and $iW -gt $iF -and $iD -gt $iW -and $iS -gt $iD) { Pass 'the INSTALL waited: ICON fetch (HUD Clock), ICON busy-wait install, ICON done, INSTALL stage job, in that order' }
    else { Fail "the INSTALL waited for the icon job: fetch $iF, busy-wait $iW, done $iD, stage $iS (want increasing)" }
    # the last ICON show line of each (where, id) is the one that stands
    $last = @{}
    foreach ($l in $lines) { if ($l -match "\[$M\] ICON show (row|panel) (\S+) as=(icon|letter)\s*$") { $last["$($Matches[1]) $($Matches[2])"] = $Matches[3] } }
    foreach ($w in @(@('row', 'hud-clock', 'icon'), @('row', 'waypoints', 'icon'), @('row', 'whistle-mute', 'letter'), @('row', 'icon-mismatch', 'letter'), @('row', $K.ToLowerInvariant(), 'letter'))) {
        $k = "$($w[0]) nuclearnightmare-community.$($w[1])"
        if ($last[$k] -eq $w[2]) { Pass "ICON show $k ends as=$($w[2])" } else { Fail "ICON show $k ends as=$($w[2]) (got $($last[$k]))" }
    }
    # one MROW line per row after every TAB line
    $tabs = 0
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -notmatch "\[$M\] TAB (\S+) shown=(\d+) total=(\d+)\s*$") { continue }
        $tabs++
        $tab, $shown = $Matches[1], [int]$Matches[2]
        $n = 0
        for ($j = $i + 1; $j -lt $lines.Count -and $lines[$j] -match "\[$M\] MROW (\S+) (\d+) "; $j++) { if ($Matches[1] -eq $tab) { $n++ } }
        $want = [math]::Min($shown, 250)
        if ($n -ne $want) { Fail "TAB line $($i + 1) ($tab shown=$shown) is followed by $n MROW line(s), want $want" }
    }
    if ($tabs -ge 2) { Pass "every one of the $tabs TAB lines is followed by one MROW line per row" } else { Fail "TAB lines: $tabs (at least 2: INSTALLED, BROWSE)" }
    if (-not $ShotDir) { $ShotDir = Join-Path (Split-Path (Split-Path (Resolve-Path $Log))) 'vm' }
    $shots = 'ic-installed', 'ic-browse', 'ic-panel-icon', 'ic-panel-letter'
    $logStart = (Get-Item -LiteralPath $Log).LastWriteTime.AddHours(-2)
    if (Test-Path -LiteralPath $ShotDir) {
        foreach ($sh in $shots) {
            $f = Join-Path $ShotDir "sp-$sh.png"
            $it = if (Test-Path -LiteralPath $f) { Get-Item -LiteralPath $f } else { $null }
            if (-not $it -or $it.Length -le 0) { Fail "screenshot sp-$sh.png in $ShotDir" }
            elseif ($it.LastWriteTime -lt $logStart) { Fail "screenshot sp-$sh.png is older than the log ($($it.LastWriteTime.ToString('s')), more than 2 hours before the log was written): an earlier run's" }
            else { Pass "screenshot sp-$sh.png" }
        }
    } else { Fail "no screenshot folder at $ShotDir (sp-ic-installed, sp-ic-browse, sp-ic-panel-icon, sp-ic-panel-letter)" }
}

if ($Scenario -eq 'screen') {
    $ic, $ir = (IndexOf "\[$M\] CONNECT ok "), (IndexOf "\[$M\] READY ")
    if ($ic -ge 0 -and $ir -gt $ic) { Pass 'READY comes after CONNECT ok' } else { Fail "READY comes after CONNECT ok (CONNECT at line $ic, READY at line $ir)" }
    $opens = @($lines | Where-Object { $_ -match "\[$M\] OPEN rows=\d+ total=\d+ lang=" }).Count
    if ($opens -ge 2) { Pass "the window opened twice or more ($opens OPEN lines)" } else { Fail "the window opened twice or more ($opens OPEN lines)" }

    # ---- ROW lines against the matrix (UI design system story 4: Configure shows only the settings, so a row's need,
    # build and RUNS ON line are no longer read from it; the scope and its words come from the details panel)
    $rows = @($lines | Where-Object { $_ -match "\[$D\] ROW " } | ForEach-Object {
        if ($_ -match "\[$D\] ROW (.*) \| (.*) \| toggle=(\S+) \| box=(\S+) \| gear=(\S+) \| status=(-?\d+) \| icons=(\S+) \| scope=(\S+) \| stip=(.*?)\s*$") {
            [pscustomobject]@{ Name = $Matches[1]; Ver = $Matches[2]; Toggle = $Matches[3]; Box = $Matches[4]; Gear = $Matches[5]; Status = [int]$Matches[6]; Icons = $Matches[7]
                Scope = $Matches[8]; Stip = $Matches[9] }
        } else { [pscustomobject]@{ Name = "(unparsed) $_"; Status = -1 } }
    })
    function BuildOf($mj) { $parts = @($mj.game.version, $mj.game.build | Where-Object { $_ }); if ($parts) { $parts -join ' ' } else { '-' } }
    function NeedOf($mj) { $dep = @($mj.dependsOn | Where-Object { Test-CoreId $_.id })[0]; if ($dep -and $dep.version) { $dep.version } else { '-' } }
    # Story 12: a manifest's scope as the row shows it (one of the four, else unknown; unknown without a manifest).
    function ScopeOf($mj) { $s = if ($mj) { $mj.scope } else { $null }; if ($s -is [string] -and $s -cin 'host', 'client', 'host-plus', 'both') { $s } else { 'unknown' } }
    function GearOf($mj) { if ($mj.settings -and @($mj.settings.PSObject.Properties).Count -gt 0) { 'lit' } else { 'dim' } }
    $core = $null
    try { $core = Get-Content $CoreManifest -Raw | ConvertFrom-Json } catch { Fail "Nucleus's deployed mod.json can't be read ($CoreManifest)" }
    $long = (Get-Content (Join-Path $PSScriptRoot "test\${name}Long\mod.json") -Raw | ConvertFrom-Json)
    $fixture = (Get-Content (Join-Path $PSScriptRoot "test\${name}Fixture\mod.json") -Raw | ConvertFrom-Json)
    $baseMj = (Get-Content (Join-Path $PSScriptRoot "test\${name}Base\mod.json") -Raw | ConvertFrom-Json)
    $depMj = (Get-Content (Join-Path $PSScriptRoot "test\${name}Dep\mod.json") -Raw | ConvertFrom-Json)
    # Story 12: each scope's words (Scripts/strings.lua, en), as the scope icon's tooltip; Configure's line is 'Runs On: ' and the same.
    $scopeWords = @{
        'host'      = "Host Only - Only the host needs it; players who join don't"
        'client'    = 'Just You - Works on its own, whether you host or join'
        'host-plus' = 'Host, Players Optional - The host needs it; players who have it get more'
        'both'      = 'Host and Players - The host and every player need it'
        'unknown'   = "Unknown - This mod doesn't say where it runs"
    }
    function W($n, $ver, $tog, $box, $gear, $need, $build, $status = 0, $icons = '-', $scope = 'unknown') {
        # (need and build stay in the matrix for reading; story 4's ROW line no longer carries them)
        [pscustomobject]@{ Name = $n; Ver = $ver; Toggle = $tog; Box = $box; Gear = $gear; Need = $need; Build = $build; Status = $status; Icons = $icons
            Scope = $scope; Stip = $scopeWords[$scope] }
    }
    # story 4: a row's name is cut with an ellipsis past 32 characters (Manager.ROW_NAME_CHARS)
    function RowName([string] $n) { if ($n.Length -le 32) { $n } else { $n.Substring(0, 31) + [char]0x2026 } }
    $want = @(
        (W $(if ($core -and $core.displayName) { $core.displayName } else { $CoreName }) "$($core.version)" 'lock' 'none' $(if ($core) { GearOf $core } else { 'dim' }) $(if ($core) { NeedOf $core } else { '-' }) $(if ($core) { BuildOf $core } else { '-' }) 0 '-' (ScopeOf $core))
        (W $manifest.displayName $manifest.version 'lock' 'none' (GearOf $manifest) (NeedOf $manifest) (BuildOf $manifest) 0 '-' (ScopeOf $manifest))
        (W $baseMj.displayName $baseMj.version 'on' 'live' 'dim' (NeedOf $baseMj) (BuildOf $baseMj) 0 '-' 'host')
        (W $depMj.displayName $depMj.version 'on' 'live' 'dim' '-' (BuildOf $depMj) 0 '-' 'both')
        (W "${name}Bare" '-' 'off' 'live' 'dim' '-' '-')
        (W "${name}Driver" '-' 'on' 'live' 'dim' '-' '-')
        (W "${name}Fixture" $fixture.version 'off' 'live' 'lit' '>=0.1.0' 'V0.0.0 1' 1 'warning' 'unknown')
        (W $long.displayName $long.version 'off' 'live' 'dim' '>=0.2.0' (BuildOf $long) 0 '-' 'host-plus')
        (W "${name}Pak" 'Unmanaged' 'on' 'fixed' 'dim' '-' '-')
        (W "${name}PakOff" 'Unmanaged' 'off' 'fixed' 'dim' '-' '-')
    )
    $last = -1
    foreach ($w in $want) {
        $wn = RowName $w.Name
        $hits = @(for ($i = 0; $i -lt $rows.Count; $i++) { if ($rows[$i].Name -ceq $wn) { $i } })
        $label = "ROW $wn | $($w.Ver) | toggle=$($w.Toggle) | box=$($w.Box) | gear=$($w.Gear) | status=$($w.Status) | icons=$($w.Icons) | scope=$($w.Scope) | stip=$($w.Stip)"
        if ($hits.Count -ne 1) { Fail "$label (found $($hits.Count) rows named so)"; continue }
        $r = $rows[$hits[0]]
        $same = $r.Ver -ceq $w.Ver -and $r.Toggle -ceq $w.Toggle -and $r.Box -ceq $w.Box -and $r.Gear -ceq $w.Gear -and $r.Status -eq $w.Status -and $r.Icons -ceq $w.Icons
        $same = $same -and $r.Scope -ceq $w.Scope -and $r.Stip -ceq $w.Stip
        if (-not $same) { Fail "$label (got $($r.Ver) | toggle=$($r.Toggle) | box=$($r.Box) | gear=$($r.Gear) | status=$($r.Status) | icons=$($r.Icons) | scope=$($r.Scope) | stip=$($r.Stip))" }
        elseif ($hits[0] -le $last) { Fail "$label (out of order: row $($hits[0] + 1))" }
        else { Pass $label }
        $last = [math]::Max($last, $hits[0])
    }
    # ---- STATUS (story 6): the first STATUS line of these rows says none
    foreach ($f in $CoreName, "${name}Base", "${name}Dep", "${name}Bare") {
        $first = @($lines | Where-Object { $_ -match "\[$M\] STATUS $([regex]::Escape($f)) " })[0]
        if ($first -and $first -match "\[$M\] STATUS $([regex]::Escape($f)) none \| \s*$") { Pass "STATUS $f none (first)" } else { Fail "STATUS $f none (first): $first" }
    }
    $absent = @('BPML_GenericFunctions', 'BPModLoaderMod', 'CheatManagerEnablerMod', 'ConsoleCommandsMod', 'ConsoleEnablerMod', 'Keybinds', 'LineTraceMod', 'SplitScreenMod', 'shared', 'NuclearNightmare-Windows')
    $present = @($rows | Where-Object { $_.Name -in $absent })
    if (-not $present) { Pass 'no row for a UE4SS built-in, shared or NuclearNightmare-Windows' } else { Fail "rows that must be absent: $(($present | ForEach-Object Name) -join ', ')" }

    # ---- MEASURE: cut, edges (layout units; UI design system story 4: the name cut with an ellipsis, its version right
    # after it, both left of the row's button)
    $measure = @($lines | Where-Object { $_ -match "\[$D\] MEASURE name width=" })[0]
    if ($measure -and $measure -match 'width=(-?[\d.]+) cut=(\w+) right=(-?[\d.]+) verLeft=(-?[\d.]+) verRight=(-?[\d.]+) rowRight=(-?[\d.]+) listRight=(-?[\d.]+) rowH=(-?[\d.]+)') {
        $width, $cutName, $right, $verLeft, $verRight, $rowRight, $listRight, $rowH = [double]$Matches[1], $Matches[2], [double]$Matches[3], [double]$Matches[4], [double]$Matches[5], [double]$Matches[6], [double]$Matches[7], [double]$Matches[8]
        if ($width -gt 0 -and $cutName -eq 'true') { Pass "MEASURE the long name is cut with an ellipsis ($width wide)" } else { Fail "MEASURE the long name is cut with an ellipsis (cut=$cutName, $width wide)" }
        if ($right -gt 0 -and $right -le $verLeft + 0.5 -and $verRight -le $rowRight + 0.5 -and $rowRight -le $listRight + 0.5) { Pass "MEASURE its right edge $right, then the version $verLeft-$verRight, inside the row (right $rowRight) and the list (right $listRight)" }
        else { Fail "MEASURE its right edge $right, then the version $verLeft-$verRight, inside the row (right $rowRight) and the list (right $listRight)" }
        if ($rowH -ge 36.5 -and $rowH -le 39.5) { Pass "MEASURE the long row is $rowH units high (38)" } else { Fail "MEASURE the long row is $rowH units high (want 38)" }
    } else { Fail 'MEASURE line' }

    # ---- the UI audit (UI design system story 4): the list and the Configure panel (with the main window under it)
    Test-Audits $lines @('mm-main', 'mm-configure/main', 'mm-configure/configure')

    # ---- FIXED: nothing from the Mod Manager while the lock and a pak's disabled box are clicked
    $ib, $ie = (IndexOf "\[$D\] FIXED begin"), (IndexOf "\[$D\] FIXED end")
    if ($ib -ge 0 -and $ie -gt $ib) {
        # (the pointer moving over the rows moves the details panel: its PANEL and NEEDTEXT lines change nothing)
        $between = @($lines[($ib + 1)..($ie - 1)] | Where-Object { $_ -match "\[$M\] " -and $_ -notmatch "\[$M\] WARN hud slow tick " -and $_ -notmatch "\[$M\] (PANEL|NEEDTEXT) " })
        if (-not $between) { Pass 'FIXED the lock and the pak box logged no [ModManager] line' } else { Fail "FIXED the lock and the pak box logged: $($between -join ' / ')" }
    } else { Fail 'FIXED begin/end lines' }

    # ---- TGFIRST before any Configure (story 11): a Configure first may warm core's restart texture and hide the freeze
    $itf, $icf = (IndexOf "\[$D\] OK TGFIRST "), (IndexOf "\[$M\] CONFIGURE ")
    if ($itf -ge 0 -and $icf -gt $itf) { Pass 'TGFIRST came before the first CONFIGURE' } else { Fail "TGFIRST came before the first CONFIGURE (TGFIRST at line $itf, CONFIGURE at line $icf)" }

    # ---- UI design system story 29 (VM): the screenshots of the tick under the pointer and after it left
    if ($Target -eq 'vm') {
        if (-not $ShotDir) { $ShotDir = Join-Path (Split-Path (Split-Path (Resolve-Path $Log))) 'vm' }
        $logStart = (Get-Item -LiteralPath $Log).LastWriteTime.AddHours(-2)
        foreach ($sh in 'mm-need-met', 'mm-need-unmet', 'mm-pending', 'mm-cb-tick-hover', 'mm-cb-tick-away', 'mm-row-empty', 'mm-row-gap', 'mm-cfg-theme', 'mm-more', 'mm-more-polar-night', 'mm-cfg-off-rest-polar-night', 'mm-cfg-off-hover-polar-night', 'mm-cfg-off-rest-nightmare', 'mm-cfg-off-hover-nightmare') {
            $f = Join-Path $ShotDir "sp-$sh.png"
            $it = if (Test-Path -LiteralPath $f) { Get-Item -LiteralPath $f } else { $null }
            if (-not $it -or $it.Length -le 0) { Fail "screenshot sp-$sh.png in $ShotDir" }
            elseif ($it.LastWriteTime -lt $logStart) { Fail "screenshot sp-$sh.png is older than the log (more than 2 hours before it was written): an earlier run's" }
            else { Pass "screenshot sp-$sh.png" }
        }
    }

    # ---- QUIT: the game menu's QUIT after END result=PASS, then the game closed itself (no crash: the $always patterns)
    $iend, $iquit = (IndexOf "\[$D\] END result=PASS"), (IndexOf "\[$D\] CLICK QUIT at ")
    if ($iend -ge 0 -and $iquit -gt $iend) { Pass 'the game menu''s QUIT clicked after END result=PASS' } else { Fail "the game menu's QUIT clicked after END result=PASS (END at line $iend, CLICK at line $iquit)" }
}

if ($Scenario -eq 'browse') {
    # ---- v2 story 14: the screenshots (VM): sp-f14-bcat-open, -scope-open, -for-open, -line-browse, not older than two
    # hours before the kept log was written (an earlier run's fail like missing ones)
    if (-not $ShotDir) { $ShotDir = Join-Path (Split-Path (Split-Path (Resolve-Path $Log))) 'vm' }
    $logStart = (Get-Item -LiteralPath $Log).LastWriteTime.AddHours(-2)
    foreach ($sh in 'f14-bcat-open', 'f14-scope-open', 'f14-for-open', 'f14-line-browse') {
        $f = Join-Path $ShotDir "sp-$sh.png"
        $it = if (Test-Path -LiteralPath $f) { Get-Item -LiteralPath $f } else { $null }
        if (-not $it -or $it.Length -le 0) { Fail "screenshot sp-$sh.png in $ShotDir" }
        elseif ($it.LastWriteTime -lt $logStart) { Fail "screenshot sp-$sh.png is older than the log ($($it.LastWriteTime.ToString('s'))): an earlier run's" }
        else { Pass "screenshot sp-$sh.png" }
    }
    # ---- BROWSE pkg lines: the run's own model (the last line per id before each point of the log)
    $pkgRx = "\[$M\] BROWSE pkg (\S+) v=(\S+) cat=(\S+) scope=(\S+) state=(\S+) core=(ok|needs)\s*$"
    $filterRx = "\[$M\] BROWSE filter cat=(\S+) show=(\S+) scope=(\S+) for=(\S+) q=(.*) shown=(\d+) ids=(\S+)\s*$"
    $pkgs = @{}
    $nFilters = 0
    $anyPkg = $false
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $l = $lines[$i]
        if ($l -match $pkgRx) {
            $anyPkg = $true
            $pkgs[$Matches[1]] = [pscustomobject]@{ Id = $Matches[1]; Cats = @($Matches[3] -split ','); Scope = $Matches[4]; State = $Matches[5]; Core = $Matches[6] }
            continue
        }
        if ($l -notmatch $filterRx) { continue }
        $nFilters++
        $f = [pscustomobject]@{ Cat = $Matches[1]; Show = $Matches[2]; Scope = $Matches[3]; For = $Matches[4]; Q = $Matches[5]; Shown = [int]$Matches[6]; Ids = $Matches[7] }
        # The filters recomputed from the pkg lines (the search can't be: names and descriptions aren't logged, so a
        # query's ids must be a subset of the recomputed ones).
        $want = @($pkgs.Values | Where-Object {
            $p = $_
            $keep = switch ($f.Show) { 'all' { $true } 'installed' { $p.State -in 'installed', 'update' } 'not-installed' { $p.State -in 'available', 'conflict' } 'update' { $p.State -eq 'update' } default { $false } }
            if ($keep -and $f.Cat -ne 'all') { $keep = $p.Cats -contains $f.Cat }
            if ($keep -and $f.Scope -ne 'all') { $keep = $p.Scope -eq $f.Scope }
            if ($keep -and $f.For -ne 'all') { $keep = $p.State -ne 'other-build' -and ($f.For -ne 'ready' -or $p.Core -eq 'ok') }
            $keep
        } | ForEach-Object Id | Sort-Object)
        $got = if ($f.Ids -eq '-') { @() } else { @($f.Ids -split ',' | Sort-Object) }
        $label = "BROWSE filter line $($i + 1) (cat=$($f.Cat) show=$($f.Show) scope=$($f.Scope) for=$($f.For) q=$($f.Q))"
        if ($got -contains '...') { Write-Host "warn: $label ids were cut; not recomputed"; $warned++; continue }
        if ($f.Shown -ne $got.Count) { Fail "$label shown=$($f.Shown) but $($got.Count) ids"; continue }
        if ($f.Q -eq '') {
            if (($want -join ',') -ceq ($got -join ',')) { Pass "$label ids equal the recomputation ($($got.Count))" }
            else { Fail "$label ids $($got -join ',') differ from the recomputation $($want -join ',')" }
        } else {
            $extra = @($got | Where-Object { $_ -notin $want })
            if (-not $extra) { Pass "$label ids are within the recomputation (a search narrows it)" } else { Fail "$label ids outside the recomputation: $($extra -join ',')" }
        }
    }
    if ($nFilters -ge 3) { Pass "BROWSE filter lines: $nFilters" } else { Fail "BROWSE filter lines: $nFilters (at least 3: open, CATEGORY, SHOW)" }
    if (-not $anyPkg) { Fail 'no BROWSE pkg line' }
    # ---- the five mods of this build, base and installer absent, each state agreeing with the run's own ROW lines
    $five = 'nucleus', 'mod-manager', 'hud-clock', 'waypoints', 'whistle-mute' | ForEach-Object { "nuclearnightmare-community.$_" }
    $missing = @($five | Where-Object { -not $pkgs.ContainsKey($_) })
    if (-not $missing) { Pass 'BROWSE pkg lines for the five mods of this build' } else { Fail "BROWSE pkg lines missing: $($missing -join ', ')" }
    $rowNames = @($lines | Where-Object { $_ -match "\[$D\] ROW (.*) \| (\S*)\s*$" } | ForEach-Object { if ($_ -match "\[$D\] ROW (.*) \| (\S*)\s*$") { $Matches[1] } })
    if (-not $CatalogIndex) {
        $up = $PSScriptRoot
        while ($up -and -not (Test-Path (Join-Path $up 'catalog\index.json'))) { $up = Split-Path $up }
        if ($up) { $CatalogIndex = Join-Path $up 'catalog\index.json' }
    }
    $display = @{}
    if ($CatalogIndex -and (Test-Path $CatalogIndex)) {
        # a main-window row shows a mod's display name, or its folder name (Nucleus's row): either counts
        foreach ($p in @((Get-Content $CatalogIndex -Raw | ConvertFrom-Json).packages)) { $display[([string]$p.id).ToLowerInvariant()] = @(@($p.displayName, $p.name) | Where-Object { $_ }) }
    }
    if (-not $rowNames) { Fail 'no driver ROW line (the installed mods)' }
    elseif (-not $display.Count) { Write-Host "warn: no catalog index to map ids to names ($CatalogIndex); states not compared with the ROW lines"; $warned++ }
    else {
        foreach ($p in $pkgs.Values) {
            $dname = $display[$p.Id]
            if (-not $dname) { Write-Host "warn: $($p.Id) is not in $CatalogIndex"; $warned++; continue }
            $inst = [bool](@($dname | Where-Object { $rowNames -ccontains $_ }).Count)
            $okState = if ($inst) { $p.State -in 'installed', 'update' } else { $p.State -eq 'available' }
            $label = "STATE $($p.Id) $($p.State): '$($dname -join "' or '")' $(if ($inst) { 'has' } else { 'has no' }) ROW line"
            if ($okState) { Pass $label } else { Fail $label }
        }
    }
    # ---- the clock search: only HUD Clock
    $clock = @($lines | Where-Object { $_ -match "\[$M\] BROWSE filter cat=all show=all scope=all for=game q=clock shown=" })
    if ($clock -and $clock[-1] -match 'shown=1 ids=nuclearnightmare-community\.hud-clock\s*$') { Pass "'clock' leaves only nuclearnightmare-community.hud-clock" }
    else { Fail "'clock' leaves only nuclearnightmare-community.hud-clock: $($clock | Select-Object -Last 1)" }
    # ---- REFRESH reached a second done after the details panel showed HUD Clock (v2 story 9)
    $idet, $idone2 = (IndexOf "\[$M\] PANEL nuclearnightmare-community\.hud-clock visible=1"), -1
    $dones = @(for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match "\[$M\] CATALOG done ") { $i } })
    if ($dones.Count -ge 2) { $idone2 = $dones[1] }
    if ($idet -ge 0 -and $idone2 -gt $idet) { Pass 'REFRESH: the second CATALOG done after the panel showed HUD Clock' } else { Fail "REFRESH: the second CATALOG done after the panel showed HUD Clock (PANEL at line $idet, second done at line $idone2)" }
}

if ($failed) { Write-Host "$failed check(s) failed."; exit 1 }
Write-Host ("All checks passed{0}." -f $(if ($warned) { " ($warned soft check(s) not met)" } else { '' }))
