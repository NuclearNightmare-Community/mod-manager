# Changelog

All notable changes to the Mod Manager are recorded here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.19.0] - 2026-12-30

### Added

- A CATALOGS tab: add a mod catalog by its `https` address, see what it is (name, owner, signing key, address, mod count)
  and accept it, refresh it, or remove it. BROWSE and INSTALLED mark each mod with its catalog and have a CATALOG filter;
  the same mod id in two catalogs is two rows, marked DIFFERENT FILE when the files differ. Installs, updates and
  revocations use the catalog a mod came from. Needs Nucleus 0.58.0.
  Story: catalogs-by-url-v1 5.
  For players: You can now add other people's mod catalogs by address and install their mods. Adding a catalog means
  trusting its owner: mods are programs that run on your computer.

### Changed

- ACCEPT AND ADD on the "Trust this catalog?" prompt is a standard button, not the bright main one; DECLINE is still first and focused.
  Story: catalogs-by-url-v1 11.
  For players: The "Trust this catalog?" prompt no longer draws ACCEPT AND ADD as the bright main button, so the eye is not pulled to accepting.
- Test driver: a focused row name is expected to draw no chip or frame, only the row's band and bar, with new screenshots of focused normal and revoked rows (keys and pad).
- Mod Manager's confirms (TURN OFF, INSTALL, UPDATE, UPDATE ALL, UNINSTALL, FORGET MY ANSWER) are core's confirm
  (`core.ui.confirm.open`): title, body, CANCEL first with the focus, the action at the right, and the key hints.
  The TURN OFF text names one dependent as "needs it" and several as "need it".
  Story: mod-manager-v2 23.

For players: in Mod Manager, the confirm boxes now look and work like the other confirm boxes: a title and a short
text, Cancel on the left (already selected) and the action on the right.
- The "Nucleus was made for another game version" alert is narrower and easier to read: a heading, a small table of the
  old and new Nucleus and game versions, a short message and an OKAY button, in place of one very long line with BACK.
  Story: mod-manager-v2 29.

For players: the alert about an outdated Nucleus now shows a heading and a small table of the installed and needed versions of Nucleus and the game each was made for.
- The "Nucleus was made for another game version" alert's table reads `Installed` and `Needed`, with the rows `Nucleus`
  and `Made for game`. Story: mod-manager-v2 30.

### Fixed

- An added catalog that declares the official catalog's tick picture as its icon is no longer drawn with it (byte comparison with `img/tick.png`; a redrawn or re-saved tick is still drawn).
- The changed-key panel shows the new key under the accepted one (read from Nucleus's re-keyed message).
- The single INSTALL or UPDATE confirm of a mod from an added catalog names that catalog; UPDATE ALL's confirm does not.
- On the CATALOGS list and panel a long name of an added catalog is cut at 24 characters, and its owner at 16 (list) and 40 (panel).
  Story: catalogs-by-url-v1 10.
  For players: A catalog you add can no longer use the official catalog's tick picture. When a catalog's key changes you now see both keys, and installing or updating one mod from a catalog you added says which one (UPDATE ALL does not). Long names and owners of catalogs you added are shortened on the CATALOGS tab.
- Catalogs review: an added catalog named "Official" or "No catalog" is shown in quotes; a refused catalog refresh is said in words; icons held back by checking a new catalog are fetched; unit tests for the source-catalog rules.
- The details panel no longer draws a ticked box beside a met need: a met need is the words alone, one not met keeps its warning icon.
  Story: mod-manager-v2 24.

For players: in Mod Manager, a requirement you already have is no longer shown as a check box.
- A revoked mod's state line in BROWSE has no red block behind it, so it can be read; the red warning icon marks the row.
  Story: mod-manager-v2 31.

For players: in BROWSE, a revoked mod's status and category are readable again.

## [0.18.1] - 2026-12-27

### Fixed

- CONFIGURE for a mod without settings is now a disabled button: it keeps its border, does not light up on hover, can't be clicked or focused, and no longer opens an empty Configure window.
  For players: CONFIGURE is greyed out for a mod that has nothing to configure.
- The details panel of an installed mod now takes its version, game version and needs from the installed mod.json, not the catalog's release. "Not offered" shows only when a newer catalog version is held back, and names that update.
  For players: the details of an installed mod now describe the version you have, and a "not offered" note appears only about an update you can't get yet.

## [0.18.0] - 2026-12-27

### Added

- SAVE PROBLEM REPORT (Mod Manager v2 story 18, finishing story 15; needs Nucleus 0.57.0's `core.fs`, so `dependsOn` stays `>=0.57.0`): a footer button beside REFRESH (on both tabs), the pad's X and F3 (the hint bar shows `X SAVE REPORT` with the F3 chip; core has no F3 window action, so `main.lua` binds F3 with a UE4SS key bind that acts only while the window is open) write one plain-text file `NN-problem-report-<yyyyMMdd-HHmmss>.txt` and the message line shows "Drag this file into Discord: <path>" (the profile folder written as `%USERPROFILE%`, so the path fits the line at 1280x720). The file holds the game version and build, the UE4SS version, Nucleus's view (core version, dev build, the game it was made for against the running one), every installed mod (id, version, on or off, map or not), the end of the current `UE4SS.log`, the end of the previous session's `NuclearNightmare-backup-*.log` (the newest by modification time, only when that session crashed or ended abnormally: no `LogExit: Exiting.` line, or a crash written within 5 minutes of it) and the newest crash folder's error message and call stack (the greatest `<TimeOfCrash>` in `CrashContext.runtime-xml`, else the newest modification time; never a `.dmp`), and the report time. It goes to the Desktop (`core.fs.path("desktop")`), else `NucleusData/reports/` when that folder exists, else `NucleusData/` (Lua can't create a folder). The crash and previous-session parts read the folders through `core.fs` (every call guarded; an older Nucleus, a failing call or an unreadable file turns that part into "unavailable: <why>", the rest is still written). New `Scripts/report.lua` (pure) builds the file: every line is cut at 1,500 bytes, control characters become spaces, and the Windows account name and profile path become `%USERPROFILE%` / `%USERNAME%`, Steam IDs `[steamid]`, IP addresses `[ip]` and other players' names in lobby and chat lines (best effort by pattern, not guaranteed) `player1`, `player2`...; a statement of this is at the top of the file. Each tail is at most 512 KB, the call stack 64 KB, the mod list 128 KB and the whole file 2 MB (cut with a marker). Nothing read from a file becomes a path: a crash folder is opened only by a name from `core.fs.list` that passes a name check. The report is written through the adapter's `writeFile`. Two saves in the same second keep both files (`-2`, `-3`); a press during a save is ignored; a log tail starts at a whole line; a line is scrubbed before it is cut; the Nucleus view shows its `game.unverified`; crash folders that can't be read are said so.
  For players: press SAVE PROBLEM REPORT (or X, or F3) and drag the file from your Desktop into Discord; read it first, as hiding names is best effort.
- Tests: `report_test` (new: the scrubber for the account name, profile path, Steam IDs, addresses and lobby names, the caps, tails, crash XML and the choice of the newest crash, and the report for each row of the story's matrix), `manager_test` (the button, X, the F3 hint, relabel), `main_test` (the Desktop save with the message and log line, the pad's X, the F3 key bind, the fallbacks to `NucleusData\reports` and `NucleusData`, a failed write, empty listings, a normal exit, a crash at the end of the session, no `core.fs`, a failing `core.fs`, a hostile 2 MB case), `strings_test`. The `screen` scenario saves a report after the match: `run.ps1` plants, in the VM copy's own `_userdir\Saved` (never the real game's), a newest crash, an older one that is newer on disk and a backup log with an account-name path, a Steam ID, an address and a lobby name, and removes exactly those afterwards; the driver reads the file back (REPORT* checks, shot `mm-report`) and `check.ps1` and its test follow.
- UNINSTALL for a mod that left the catalog (Mod Manager v2 story 19; needs Nucleus 0.57.0, core story 73, so `dependsOn` is `>=0.57.0` and `Scripts/need.lua` follows). An installed mod folder with a mod.json id and a version but no row in the verified catalog (a mod the catalog dropped, such as Bunker) used to have no UNINSTALL, because `Catalog.canUninstall` needed a catalog row. It now gets UNINSTALL in the details panel, with the usual confirm, when core's own `NucleusData/installed.txt` has records for its folder (the Mod Manager reads that file once per open, `main.lua` `readRecorded`; core removes only the recorded files whose hash still matches, plus the `mods.txt` line). A mod core did not install (no record: copied in by hand) shows the line "Not installed by Nucleus, so it can't be uninstalled here. Remove its folder yourself." in its panel instead. Nothing is offered while there is no verified catalog (every installed mod would look catalog-less), when `installed.txt` can't be read (no claim either way), for Nucleus, the Mod Manager, a pak-only or id-less row, or on a core without `core.catalog.unstage`. A catalog mod keeps its UNINSTALL as before. For players: a mod that is no longer in the catalog can be uninstalled from the Mod Manager when the Mod Manager's installer put it there; a mod you copied in yourself says to remove its folder.
- Tests: `catalog_test` (`Catalog.orphanRow`), `manager_test` (the panel: UNINSTALL with a record, the line without, the cases that offer neither), `main_test` (the confirm, `core.catalog.unstage(id, installed version)`, `UNINSTALL done outcome=ok`, no `installed.txt`, a record for another owner), `strings_test`. The `update` scenario's session 2 uninstalls the new fixture `test/ModManagerOrphan` (deployed with a record in `installed.txt`; no catalog lists it) and checks ModManagerBase (hand-installed) shows the line with no UNINSTALL; `check.ps1` and its test follow (UPORPH* and UPHAND checks, two `UNINSTALL done outcome=ok` lines, never `not-in-catalog`).
- Tests: the `update` scenario's HUD Clock uninstall in session 2 now goes through its INSTALLED row, not BROWSE: session 2 reads the live catalog, whose HUD Clock (0.5.0) is made for another game build, so BROWSE for the running game no longer lists it (the step timed out on V8.3.8, 2026-12-19). For players: none.

### Changed

- When a search or filter hides every mod, "No mods match" shows in the middle of the empty list instead of the bottom-left corner, and the details panel is blank instead of saying "No mod selected" (INSTALLED and BROWSE; Mod Manager v2 story 25).
  For players: a search that finds nothing now says so in the middle of the list.
- The QUIT GAME button is gone from the Mod Manager footer; RESTART NOW stays. When RESTART NOW can't be offered or fails, the message line says to quit from the game's menu and start the game again (Mod Manager v2 story 26).
  For players: to quit with changes waiting, use the game's own menu; they apply the next time you start the game.

### Fixed

- The ...more box (and F1's full text) has one CLOSE button (Mod Manager v2 story 20; user, 2026-12-19: it showed CANCEL and CONFIRM though nothing is confirmed): `Manager:fullText` opens core's confirm with `cancel = false` (design-language story 42, Nucleus main; `dependsOn` stays `>=0.57.0`, the version `tools/release/next-version.ps1` gives for core, and `Scripts/need.lua` is unchanged) and `confirm = CLOSE` (new string `closeBox`). Core's one-button confirm closes on the button, Enter / A, B, Escape and a click outside (core's own tests cover Enter, A, B and the click outside; this scenario drives CLOSE and Escape), and focus goes back to the ...more button. Tests: manager_test (`cancel = false`, CLOSE, no cancel callback), strings_test. The `screen` scenario's ...more steps now check that the box has one button reading CLOSE, that CLOSE and Escape each close it with focus back on ...more (MOREONE, MORECLOSE, MOREESC), in Nightmare and in Polar Night (the same checks with a PN suffix; shots mm-more, mm-more-polar-night); `check.ps1` and its test follow. For players: the box that shows a mod's whole description has a single CLOSE button instead of CANCEL and CONFIRM.
- Configure shows core's label for a choice (Mod Manager v2 story 17; Nucleus's Theme read Polar-night): the option text is labels[value] from the setting's description when it is a string of 1 to 64 bytes (control characters as spaces), else the value in Title Case as before; the stored value and what the mod gets never change. Tests: screen_test (a label used; none, a non-string, an empty, a 65-byte label and a non-table labels fall back; a control character; 64 bytes used). The screen scenario reads the open Theme drop-down (THLABELS: Auto, Nightmare, Polar Night; shot mm-cfg-theme). For players: Nucleus's Theme choices read Auto, Nightmare and Polar Night.
- A description the details panel cuts now says so (story 17; Nucleus's panel ended at ...in the game's own style, and with nothing to show more): when the panel's line budget removes a description line, or the description is longer than the 4 lines it wraps to, a ...more button (dp.more, string moreText, in its own row dp.mr under the description; not a list entry) shows, and clicking it opens core's confirm with the mod's whole description (Manager:fullText(key), the same as F1). The button's line counts in the panel's budget. Tests: manager_test (cut by the wrap, cut by the budget, not cut, the budget's descCut, the click opening the confirm with the whole text), strings_test. The screen scenario checks Nucleus's panel and the confirm (MORE_SHOWN, MORE; shot mm-more). For players: a long description in the details panel shows ...more, which opens all of it.
- A click on a row's tile, version or empty part selects the row, and the selection bar clears the checkbox (story 17): both are core's row click and bar spacing (design-language story 41, Nucleus main; dependsOn stays >=0.57.0, Scripts/need.lua unchanged). Mod Manager had no click-select workaround for them to remove. The screen scenario now clicks a row's tile (ROWTILE), version (ROWVER) and empty part (ROWEMPTY) for real, each on a row other than the selected one, and measures the bar against the checkbox (ROWGAP, the bar's right edge left of the box, as core's LSGAP; shots mm-row-empty, mm-row-gap); check.ps1 and its test follow. For players: clicking anywhere on a mod's row selects it.

- The details panel of a hand-installed mod (story 19's "Not installed by Nucleus..." line) with several needs lost WHO NEEDS IT, because that line counted in the panel's line budget and was never cut (the `screen` scenario's ModManagerFixture row, `scope=?`). `Manager.panelBudget` now drops the hand-installed line before WHO NEEDS IT; the always-on line is still never dropped. Test: `manager_test` (budget cases). For players: a mod you installed by hand no longer hides its "who needs it" line in the panel when it has many requirements.
- Docs and comments name where the workspace keeps its planning files since 2026-12-22 (BMad v7 migration entry 13). No behaviour change.

## [0.17.1] - 2026-12-18

### Verified

- Re-verified on V8.3.8 (build 27470737, 2026-12-18; game update V8.3.8 story 3): in the VM on Tower Island against Nucleus main b0b85f3 (`alert` 22 checks 0 failures, `screen` 215 checks 0 failures (a first screen run, before the fixtures named V8.3.8, failed 5 checks: the game asked about the fixtures' V8.3.7 build)). `mod.json` `game` names V8.3.8 and 27470737. The test fixtures and `deploy_test.ps1` name V8.3.8 and 27470737 too. For players: none.

## [0.17.0] - 2026-12-17

### Changed

- Direction A (Mod Manager v2 story 16, CAP-10; needs Nucleus 0.55.0's list, `dependsOn` stays `>=0.55.0`): every action is in the details panel and rows are compact. INSTALLED and BROWSE rows are 38 units high (about 16 at 1080p) with no action button; the name is the row's one stop (a button with no face). The panel's buttons are TURN ON / OFF, INSTALL or UPDATE, CONFIGURE, DETAILS (the revoked window, or why a mod can't be installed; formerly the row's button) and FORGET MY ANSWER; UNINSTALL sits apart in its own row at the bottom. For players: a mod's buttons are now in the panel on the right, not in its row.
- Direction A, selection and keys: a click or pad / key focus selects a row and the panel follows; hover only lights a row (the list has the `dark` fill so the light shows) and never moves the panel. **A**, Enter or Right on a row moves focus onto the panel's first usable button (the list's `entry`, created again when it changes; a disabled TURN ON / OFF or a dimmed CONFIGURE is skipped); **B** or Escape returns to the row; with no usable button A does nothing and the hint bar drops A ACTIONS. The INSTALLED on/off box is now a focus stop, reached with **Left** from the name (A or a click toggles it, a click also selects its row). **X on a pad and F2 on a keyboard are gone, with their hints: the panel is always shown, so there is no way to hide it (F2 no longer does anything).** The driver's screen, layout, keys, hints and icons scenarios and `check.ps1` follow (new ids ROWAB, ROWLEFT, LYPANELCLICK, LYNOF2, LYENTRY, KEYNOF2, HINTNODET, ROWHEIGHT, ROWHEIGHTBROWSE). For players: press A or Right on a mod to move onto its buttons and B to come back, Left reaches its on/off box; the panel can no longer be hidden (X and F2 are removed).
- BROWSE rows show one line (state and category) so they stay 38 units; the description is in the panel. For players: BROWSE rows no longer show a description line; select a mod to read it in the panel.
- Design language v1 story 37: every Mod Manager window opens in Nucleus's `polar-night` theme (Nucleus renamed the `nucleus` theme with no alias; its accent is now cyan #6dd5ed, red only for errors). `mod.json` `dependsOn` Nucleus `>=0.55.0` (the release that carries the rename). The driver's flat focus chip check reads the cyan accent. For players: Mod Manager windows open in Nucleus's Polar Night theme.

### Verified

- Direction A (v2 story 16) re-verified on V8.3.7 (build 27332074, 2026-12-17) in the VM against Nucleus main e6515e5 (design language story 38, built into `build/package`): `unit` PASS, `screen` 215 checks 0 failures, `layout` 11/0, `keys` 22/0, `hints` 46/0. The row's name button now has `style.hover = "none"` (core story 38), so a hovered name draws no plate. Contact sheet (shots `sp-s16-hover-*`, `sp-s16-pad-*`, `sp-s16-browse-install` in `dumps/v8.3.7-build27332074/vm/`): the selected row keeps its band while focus is in the panel on TURN OFF (Polar Night and Nightmare, INSTALLED) and on INSTALL (BROWSE); hover is a clearly lighter, different fill than the band in Polar Night (plate vs band) and a grey fill against Nightmare's solid red band; no cyan plate on a hovered name. Rows are 38.0 units at the 1920x1080-unit canvas (ROWHEIGHT, ROWHEIGHTBROWSE; the 1280x720 run stands in for 1080p). For players: none.
- Re-verified on V8.3.7 (build 27332074, 2026-12-13; game update V8.3.7 stories 3 and 4): the screen scenario in the VM against Nucleus main passes every check. Its first run failed CFGHINTS only because the driver read the third hint's label from slot 1; V8.3.7 draws the keyboard glyphs, which moves the label to the item's last slot (Mod Manager itself drew RESET ALL correctly). The driver now reads the nonempty label of slots 1..3. ``mod.json`` ``game`` names V8.3.7 and 27332074. For players: none.

## [0.16.1] - 2026-12-11

### Fixed

- Game update V8.3.6 story 11: after a refill of the list (a data update such as a toggle, a stage or a finished catalog refresh, or a drop-down filter change), keyboard and pad focus goes to the button of the row the details panel shows, so Enter / pad A acts on the mod the panel names (seen on V8.3.6: the panel showed NetLog while the focus box sat on Nucleus's CONFIGURE). When the panel's mod is no longer shown, panel and focus go to the first row as before. Focus is left alone while the search box is being typed in and while it is in the details panel (a panel action's own refresh keeps it there). `Manager:focusPanelRow`; the screen scenario checks it (`ROWCBFOCUS`); VM: screen scenario on V8.3.6, 214 driver checks, 0 failures. For players: after the list updates, the highlighted row is the mod the details panel shows.
- Game update V8.3.6 story 4: BROWSE offers a mod whose versions all name another game build when a version has `game.unverified` `"allow"` (every version in catalog serial 5 names V8.3.5 and allows it, so on V8.3.6 BROWSE offered nothing). `Catalog.model` reads `game.unverified` (only the exact string `allow` counts) and, when no version for this build is offered, offers the newest non-revoked allow version whose `dependsOn` is satisfiable, unless Nucleus's setting *Run mods on unverified game versions* is Block (read from core's `unverified-state` reply as the policy line does; no reply or an older core reads as Ask; dependencies use the same choice). A version for this build always wins. Such a row's state reads `Not verified here`, its install confirm adds the line `<mod> was made for game <version> and is not verified on this game.`, and DETAILS on a row with nothing to install shows why (the setting is Block, a mod it needs can't be installed for this game, its versions for this game are revoked, or it doesn't allow running on this game version). Tests: `catalog_test`, `manager_test`, `browse_test`, `main_test`, `strings_test`. For players: on a game version a mod hasn't been verified on, Browse now lets you install mods their authors marked as fine to run there (unless you chose Block), and tells you why a mod can't be installed.
- Game update V8.3.6 story 4, test side: the update scenario's fixture catalog follows the game copy under test (the VM copy has no appmanifest, so the build comes from the catalog index), `run.ps1 -PreflightBypass` passes a reason to the VM pre-flight (the update fixture stages HUD Clock 0.3.0 on purpose), and the scenario checks BROWSE for an unverified-allow package (UNVROW … UNVNOBUTTON; two stage jobs). The update run's restore now removes the installed UnvAllow, so a rerun starts without it. VM: update scenario 24 driver checks, screen scenario 218 checks, on V8.3.6 against Nucleus main c08cecf.

### Verified

- Re-verified on V8.3.6 (build 27286658, 2026-12-10; game update V8.3.6 story 3): the screen scenario in the VM against Nucleus main (c08cecf); the scenario fixtures and the deploy test name V8.3.6 too. `mod.json` `game` names V8.3.6 and 27286658. For players: none.

## [0.16.0] - 2026-12-10

### Verified

- Game update V8.3.5 story 8: verified on V8.3.5 (build 27253792): `mod.json` `game` now names it, after the `screen` scenario passed on the VM against Nucleus main (core's `mod.json` names V8.3.5, so no `nucleus-build` ask). The scenario's fixtures (`test/ModManagerBase`, `ModManagerDep`, `ModManagerLong`) and `test/unit/deploy_test.ps1` name V8.3.5 too. For players: Mod Manager is verified on game V8.3.5.
- Game update V8.3.4 story 6: verified on V8.3.4 (build 27195472): `mod.json` `game` now names it, after the `screen` scenario passed on the VM. The scenario's fixtures (`test/ModManagerBase`, `ModManagerDep`, `ModManagerLong`) name V8.3.4 too: while they named V8.3.3 the screen scenario failed on V8.3.4 (14 of 217 checks: the open found the RUN IT / KEEP IT OFF ask for Dep above the main window, so the title block was collapsed and the focus was on the ask). The fixtures must follow the game build at every game update. For players: Mod Manager is verified on game V8.3.4.

### Added

- Game update story 58: a FORGET MY ANSWER button in the details panel of a mod that has a remembered RUN IT / KEEP IT OFF answer (any line for its folder in `Mods/Nucleus/unverified.txt`, any game build; never on Nucleus, Mod Manager or a pak-only row; absent on a core without `nucleus.unverified`). A click opens a small FORGET / BACK window; FORGET sends core's `unverified-reset:<folder>` op once (the folder must match `^[A-Za-z0-9_-]+$`, 1 to 64 characters, else nothing is sent), then reads the answers file again and removes any line of that folder core did not know (one Mod Manager wrote this session) with the atomic write, refreshes the row and says `Forgot your answer for <mod>: you are asked again`. Nothing is turned on or off: a mod kept off stays off until you turn it on, and the next open asks again (Ask) or holds it (Block). A core error or an older core (`err:unknown-op`) says `Could not forget the answer` and writes nothing; a failed removal says `Could not save the change` and the button stays. Log lines: `FORGET ask <folder>`, `FORGET <folder> core forgot <n>`, `FORGET <folder> cancelled (...)`. Tests: `strings_test`, `screen_test`, `manager_test`, `main_test`, and the driver's scenario `alert` (`FORGETSHOWN`, `FORGETDONE`, `FORGETGONE`). For players: Mod Manager can now forget your RUN IT / KEEP IT OFF answer for one mod, so you are asked about it again.
- Game update story 57: Mod Manager applies Nucleus's setting *Run mods on unverified game versions* to mods that don't use Nucleus (no `dependsOn` on it), which core cannot reach. At its open, for an on mod made for another game build that isn't opted in (`game.unverified` `allow`): Allow changes nothing; Block turns it off in `mods.txt` (its line flips to 0 where it was; the row says `Turned off: made for <build>, setting Block.`, the details button reads RUN ANYWAY, which turns it back on and remembers the answer RUN; a restart applies it); Ask opens one RUN IT / KEEP IT OFF window per mod (after the Nucleus build alert if both): RUN IT is remembered, KEEP IT OFF is remembered and turns the mod off; BACK records nothing and asks again at the next open. Answers are Nucleus's own `Mods/Nucleus/unverified.txt` lines (read and written with core's `nucleus.unverified`; a mod turned off by the setting is also noted in `state.json` as `policyOff`). Never touched: Nucleus, Mod Manager, pak-only rows, mods without `mod.json`, opted-in mods and mods that use Nucleus (core's job). Inert on a core without `nucleus.unverified` (the row keeps `Runs regardless`). The setting only takes effect at Mod Manager's open, so a Block applies after the restart it asks for. For players: with Block or Ask, a mod made for another game version that doesn't use Nucleus is now turned off (after a restart) or asked about, like the ones that do; RUN ANYWAY or RUN IT lets it run.
- Game update story 45: a mod made for another game build keeps its build icon, and its tip and details lines now say what Nucleus does with it: runs (opted in, Allow, or you chose RUN IT), held back (Block, or you chose KEEP IT OFF) or waiting for your answer on the title menu. Read from core's `unverified-state` op (Nucleus `[Unreleased]` entry "story 44: the unverified-version policy", commit `6ea48ed`); an older core shows today's tip only, so `dependsOn` stays `>=0.56.0`. The setting **Run mods on unverified game versions** is on the Nucleus row's CONFIGURE page in this window. Tests: `status_test`, `main_test`, and the driver's scenario `alert` (ModManagerBase on another build: the `POLICY` and `STATUS` lines; `ALERTHOLDS`). For players: Mod Manager tells you whether a mod made for another game version runs, is held back or waits for your answer.
- Game update story 49: the policy line (runs, held back, waiting for your answer) shows only for a mod whose `dependsOn` names Nucleus, and only those mods are asked of core. Any other mod made for another game version says `Runs regardless: this mod doesn't use Nucleus, so the setting doesn't apply` after its made-for line, because Nucleus can neither hold nor ask it (making Mod Manager enforce the setting for such mods is not part of this). Tests: `status_test`, `main_test`, and the scenario `alert` (ModManagerDep on another build: its `STATUS` line, no `POLICY` line). For players: Mod Manager no longer says a mod that doesn't use Nucleus is held back or waiting for your answer; it says the setting doesn't apply to it.
- The Nucleus build alert keeps the keyboard focus on its BACK while it is open (user decision 2026-12-06; the scenario `alert` now asserts it, `ALERTHOLDS`). The alert itself is unchanged. For players: no change.
- Tests: the driver's scenario `alert` (VM only; `run.ps1 -Scenario alert`): core's `mod.json` names another game build, so the first OPEN shows the nucleus-build alert; it checks the alert's text, that BACK closes it and the main window is then up, records where the keyboard focus is (`ALERTFOCUS`) and checks that the keys reach a mod's TURN OFF (game update story 26, F12-3). It records today's behaviour and changes nothing in the alert. The driver rewrites the installed core's `mod.json` game fields for the run (VM stage only; `deploy.ps1` refuses the scenario without `-Staged`). Nothing for players.

- UI design system story 39 (clickable hints that show the keyboard keys; needs Nucleus 0.56.0, so `dependsOn` is `>=0.56.0`). Every hint item is a button while its action is enabled and greyed (never hidden, nothing runs) while it is not. While the keyboard is the current device the main window's hints show **F2** (HIDE / SHOW DETAILS), **Ctrl+F** (SEARCH), **F1** (FULL TEXT, new: greyed while no mod is shown; a click shows the focused mod's whole description, as F1) and Q / E (TABS), and Configure's show **Del** (RESET ROW, greyed while the focused setting is at its default or none is focused) and **Shift+Del** (RESET ALL, greyed while nothing differs from its default); while the pad is current the pad's glyphs show as before (FULL TEXT is keyboard-only and is not drawn on a pad). The bars redraw when the input device changes, without reopening.
- Tests: `manager_test` and `screen_test` (the chips' keys, enabled and greyed clicks, the follow-the-focus greying), the driver's scenario `hints` (VM only: a click on each enabled hint, a click on a greyed one, screenshots of both bars with the keyboard and the pad current).

For players: Hints can be clicked and show their keyboard key.

- UI design system story 38 (one keyboard map; needs Nucleus 0.54.0, so `dependsOn` is `>=0.54.0`). The keys are the same on every page: **F2** hides or shows the details panel, **Ctrl+F** focuses the search box, **F1** shows the focused mod's whole description (core's confirm dialog), **Q / E** step the tabs (and type while the search box types); in Configure **Delete** resets the focused setting and **Shift+Delete** resets every setting that differs from its default. The printable X, Y and R no longer act (the pad's X, Y and R3 still do). Every key is the search box's while it types. The key hints' chips and clicks are story 39 (the hints show their labels without a key on the keyboard until then).
- Tests: `manager_test` (the window's actions, F1 with and without core's confirm), `screen_test` (Configure's Delete and Shift+Delete), the driver's scenario `keys` (VM only).

For players: The same keyboard shortcuts as the other Nucleus pages.

### Changed

- `mod.json` `game.unverified` is `allow`: the mod keeps running on game builds it hasn't been verified on yet (V8.3.6, build 27286658, came out 2026-12-10) instead of being held back. For players: the mod keeps working right after a game update, before it has been re-checked.

- `mod.json` and the test fixtures (`ModManagerBase`, `ModManagerDep`, `ModManagerLong`) name Nuclear Nightmare V8.3.3 (build 27145386), so core no longer shows the build alert on the current game (game update story 12, F12-1). For players: Mod Manager no longer reports a game-version mismatch on V8.3.3.
- The core version the Mod Manager needs now comes from `mod.json` `dependsOn` through a generated `Scripts/need.lua` (written by the workspace's `tools/release/need.ps1` when `build.ps1` or `deploy.ps1` runs) instead of a literal in `main.lua`.

## [0.15.0] - 2026-12-01

### Added

- Map mods v1 story 1 (`_bmad-output/specs/spec-map-mods-v1/` in the workspace): a mod whose `mod.json` has a `map` block (`level`, `name`, `credits`) is listed as a map. The details panel's category line reads `Map: <shown name>` (then the catalog's categories), and the description's last lines show the credits file's text (`Credits: ...`), read from the mod folder (a `.md` or `.txt` path inside it, at most 64 KiB, shown as one line of at most 400 characters; a missing or unreadable file shows `Credits: not available` and the row stays listed). The map's pak joins its folder's row, so TURN ON / OFF works as for any mod. The block's `level` is never read here and no path is built from the block's text outside the mod folder. Tests: the block, its credits path rules and the credits text in `inventory_test`, the panel in `manager_test`.

## [0.14.1] - 2026-11-30

Game: Nuclear Nightmare V8.3 (build 26967657). UE4SS: v3.0.1-1181-g83330635. Needs Nucleus 0.52.3 or newer. 0.14.0 was not released on its own: everything in its section below ships with 0.14.1.

### Fixed

- UI design system story 26 (the user's test pass 2026-11-29: after a live Theme change in Nucleus's Configure, CONFIGURE opened other mods and a click on a value switched mods; needs Nucleus 0.52.3, so `dependsOn` is `>=0.52.3`; 0.14.0 is already tagged, so this is 0.14.1). The details panel's INSTALL / UPDATE, CONFIGURE, TURN OFF / ON and UNINSTALL are bound to the mod the panel was drawn for (core's `target` = the item key, `check` = the panel still shows it and the list still has it); the click no longer reads `panelKey` at the click. A click on a stale panel is refused by core (one WARN) and shows Mod list changed with one `ACTION stale` line, like a recycled row slot; the buttons are unbound while hidden (NO MOD SELECTED). The list is created with `freezeWhenCovered`: while Configure (or any window) is above the main window, core fires no `onFocus` and `fill()` keeps the panel's mod (it falls back to a mod that exists when that one left the list); when Configure closes, core's catch-up `onFocus` and the next refill move the panel again. Configure's controls act for the mod it was opened for: the checkbox is bound in core (`target` = the mod's key, `check` = Configure still shows it), and the choice and the slider (no target in core) pass the key to `onSetting`, which refuses a change when Configure shows another mod (the control is set back, as before). The `screen` scenario gains PANELBOUND steps after the live Theme change (real mouse: a sweep over Configure's controls and a main row under its card; `PANELBOUND_KEEP`: the panel still shows the same mod; after BACK, `PANELBOUND_OPEN`: a click on the panel's CONFIGURE opens the Configure of the mod the panel shows). Tests: bound targets and checks on the panel's buttons, a refused click (panel moved, mod gone: nothing runs, one message, one `ACTION stale` per click), the freeze in `fill` (kept while covered, falls back when the mod is gone, follows after the thaw), Configure's binding (checkbox target and check, the key passed by choice and slider, a refused click, a raising check, an unbindable key), and the fake `core.ui` gains `list.isFrozen` / `setFrozen`.

- UI design system story 30 (the user's test pass 2026-11-29: MANAGE MODS after the lobby buttons crashed the game; the cause, a member read on a freed UObject, is inferred from the user's minidump: the VM never reproduced the crash). MANAGE MODS's click only schedules the window: it opens on the next game-thread tick, outside the click hook. Inside it, a channel call (the open's first `settings-get`) could come back as the Blueprint default (`call-failed bp-default:...`, one WARN per open in story 30's VM runs): the click arrives in a native hook on `CommonButtonBase:HandleButtonClicked`, which core's own Lua hooks too (its lobby buttons); UE4SS runs all of one mod's hooks on that mod's one hook thread, where a native pre-hook's return value waits until its post-hook, and its script hook takes a Blueprint reply from stack index 1, so core's channel reply was dropped while core's pre-hook value waited there. A `MainMenu_C` from `FindAllOf` is read (its footer, for the running game's version) only once `KismetSystemLibrary:IsValid`, called as a UFunction, proves it alive (UE4SS's `IsValid()` checks only the address); a dead one is skipped untouched and the version is then unknown. Tests: the click opens nothing, calls no `FindAllOf`, no liveness call and no settings read, and the next tick opens the window with the version; a dead menu is never read; a raising liveness call counts as not alive.

## [0.14.0] - not released on its own (ships with 0.14.1)

### Changed

- UI design system story 27 (bound actions, CAP-3; needs Nucleus 0.52.0, so `dependsOn` is `>=0.52.0`): the main list's row button and INSTALLED checkbox are bound to the mod their slot was filled for (core's `target` = the item key, `check` = the slot still shows it): a click on a recycled slot is refused by core with one WARN and shows MOD LIST CHANGED as before (one `ACTION stale` line); the deferred run still finds the item by the key again. The install, update, uninstall and turn-off confirms' buttons are bound to the number of the ask they were opened for, so the OK of a replaced or cancelled ask is refused (the existing cancel path stays). The revoked window's UPDATE TO and UNINSTALL are bound to the mod id of their row. The details panel's actions and the Configure window are story 26's. A key or id that is not a string of 1 to 128 bytes leaves its control unbound, and a click on it does nothing.

- UI design system story 23 (DW-230, DW-231): the INSTALLED row checkbox is mouse-only (`focusable = false`, Nucleus 0.51.1): a click turns the mod on or off, keys and the pad skip it, so focus lands on the row as before story 16 and A does the row's action (X details, Y search); TURN OFF / TURN ON stay in the details panel. Needs Nucleus `>=0.51.1` (was `>=0.45.1`: the checkbox look needs 0.48.0, the `focusable` key 0.51.1). Still 0.14.0 (never released).

- UI design system story 18 (one capitalization rule, `docs/ui-style.md` in the workspace; user 2026-11-28, item 10): every English string follows the rule. Buttons, key hints, tab names, the title-screen entry and the eyebrow stay CAPS (`MANAGE MODS`, `TURN OFF`, `INSTALL`, `UPDATE ALL (n)`, `INSTALLED`, `BROWSE`, `RESET ROW`, the eyebrows `FIELD TERMINAL MODIFICATIONS` and `CONFIGURE`). Window titles, field labels and the choices of a drop-down are Title Case (`Mod Manager`, `Revoked Mods`, `Install %s %s?`, `Category`, `Scope`, `For`, `Show`, `Runs On`, `Who Needs It`, `Needs`, `User Interface`, `Host Only`, `This Game`, `All Builds`). Descriptions, tooltips, banners, notices, messages and status words are sentence case (`Changes apply after a restart.`, `Mods paused: only Nucleus and Mod Manager run.`, `Catalog updated 3 hours ago`, `On after restart`, `Not installed`). A mod's name inside a sentence is no longer upper-cased (`Turn off Mod Manager Base? Mod Manager Dep need it.`, `HUD Clock 0.3.0 was revoked`), and a mod's own enum values are shown in Title Case in Configure (the stored value is unchanged). The filter plates read `Category: User Interface`, `Search: clock`, `Show: On` (new key `searchLabel`; the key hint `SEARCH` stays CAPS). The list of every changed string is in the story's Auto Run Result (`_bmad-output/specs/spec-ui-design-system-v1/stories/18-*.md`). Needs Nucleus with story 18's theme tokens (windowTitle and caption no longer upper-cased in `nucleus`) to show titles and captions as written.

- UI design system story 16 (user test pass 2026-11-28, item 9): an INSTALLED row's mark is a real `core.ui.checkbox` for a mod that can be switched; a click runs the panel's TURN OFF / ON path (`runToggle`, the key at the click, deferred, stale: MOD LIST CHANGED), and the box shows the real state again afterwards (a refused or confirm-waiting toggle reverts). The lock, pak-fixed and paused rows keep their image. The open focus goes to the first row's button.

## [0.13.0] - 2026-11-27

Game: Nuclear Nightmare V8.3 (build 26967657). UE4SS: v3.0.1-1181-g83330635. Needs Nucleus 0.45.1 (with the UI design system's drop-down and active-filter line).

For players: the filters are drop-down lists that show how many mods each choice would list (empty choices dimmed), and a line under them says how many mods are shown, which filters are on, and offers CLEAR (or press R, or the right stick) to drop them all.

### Added

- Mod Manager v2 story 14. Nucleus's active-filter line under the filter row: `SHOWING <X> OF <Y>` (X the rows listed; Y the tab's rows before its filters, on BROWSE the packages FOR admits), one plate per active filter (`SEARCH: <text>`, `SHOW: ON`, `CATEGORY: USER INTERFACE`, `SCOPE: HOST ONLY`, `FOR: ALL BUILDS`; at most 64 characters each), and CLEAR while one is set: a click, R or the right stick pressed resets every filter and the search.
- Log lines `FILTERS tab=<tab> shown=<X> total=<Y> active=<plates | ->` (every fill), `COUNTS <show|cat|scope|for> <n,...>` (when a drop-down's counts change) and `CLEAR tab=<tab>`.

### Changed

- SHOW, CATEGORY, SCOPE and FOR are Nucleus's drop-downs (`core.ui.dropdown`) instead of prev/next pickers; each choice carries its count (faceted: every other filter and the search as they are; before BROWSE's 120-row cap), refreshed on every fill. The search box is 240 units wide so each tab's controls fit one row at 1280x720.
- A tab applies only its own filters: INSTALLED the search, SHOW and CATEGORY; BROWSE the search, CATEGORY, SCOPE and FOR. A SCOPE chosen on BROWSE no longer narrows INSTALLED.
- Game update V8.3 story 7: made for V8.3 (build 26967657), and the test fixtures with it (`ModManagerFixture` keeps V0.0.0 / 1: the `screen` scenario checks its build warning). The test driver finds MANAGE MODS in V8.3's grouped title-menu column too (Nucleus's `columnButtons` rule) and reads its neighbours in the entry's own box.
- Needs Nucleus `>=0.45.1`; with a Nucleus that lacks `ui.dropdown` or `ui.filterline` (`core.has`) the window logs one WARN and shows the search box without drop-downs or filter line.

### Removed

- The count text at the end of the filter row (`<n> MODS`, `SHOWING <n> OF <m> MODS`, `SHOWING THE FIRST 120`): the filter line says it.

## [0.12.0] - not released on its own (ships with 0.13.0)

Game: Nuclear Nightmare V8.2.3 (build 26601774). UE4SS: v3.0.1-1181-g83330635. Needs Nucleus 0.41.0.

For players: the MOD MANAGER window keeps one size, says for every installed mod whether it is on, off, paused or always on, has an UPDATE ALL button and says what a mod needs in plain words. It now uses Nucleus's standard window (the title above it, the tabs centred, a clean flat look) with a clearer details panel, and the CONFIGURE window shows only the settings, marks the ones you changed, and resets one (Y) or all (X).

### Added

- Mod Manager v2 story 13. INSTALLED rows: a state column (a mark and a word: `ALWAYS ON` with a lock for Nucleus and the Mod Manager, `ON`, `OFF`, `PAUSED` with our own two-bar mark `img/paused.png`, `ON AFTER RESTART`, `OFF AFTER RESTART`) and at most one flag (`AFTER RESTART`, `REVOKED`, `NEEDS`, `UPDATE`; its tooltip says the whole sentence). Revoked rows sort first.
- SHOW on INSTALLED: ALL, ON, OFF, UPDATES, PROBLEMS. The count on the filter row: `<n> MODS`, or `SHOWING <n> OF <m> MODS`.
- UPDATE ALL (`<n>`): every update of a mod that is on (paused and always-on mods included; off mods are left out and update from their row), with every missing or too-old dependency, in one confirm and one stage job (`Catalog.installSetMany`).
- UNDO: TURN ON / TURN OFF on a mod changed this session reads UNDO and puts it back.
- The details panel's always-on line for Nucleus and the Mod Manager, its NEEDS heading with one icon per need, `VERSION · FOR GAME · <state>`.
- Log lines `SHOW <value> shown=<n> total=<n>`, `UPDATEALL n=<n> skipped=<ids|->`, `UPDATE ask all n=<n> set=...`, `NEEDTEXT <id> <i> <text>`.

### Changed

- UI design system story 4 (user notes MM 1-8): the window is Nucleus's standard panel in the nucleus theme: the title MOD MANAGER under FIELD TERMINAL MODIFICATIONS outside the card, the tab bar centred in the card's top bar, the paused notice as Nucleus's warn notice with its RESUME MODS across the card, the body sized from the panel (no scrollbar at 1280x720 or 1920x1080). Every text has a type-scale role: a row's name (row title, cut with an ellipsis) and its version (meta, its own text after the name); the state word (a caption, 108 units, centred on its mark, 12 units before the tile); the details panel's name and version line (`<version> · FOR GAME <v> · <state>`, no VERSION) beside the tile, the description, and CATEGORY, WHO NEEDS IT and NEEDS as captions with their values. Button groups are plain rows (only the focused button highlights), the info row (a strip under the search box) is gone: the catalog's status and age lines are the message line's. Configure is a 900 x 660 panel titled with the mod's name under CONFIGURE: only the settings (each with a custom-value marker, `img/custom.png`, while it differs from its default), the note line `CHANGES APPLY AT ONCE.` (or NOT SAVED), and the hints A CHANGE, Y RESET ROW, X RESET ALL, B BACK; the version, needs, game build, RUNS ON and problem lines are gone from it (the details panel has them). The confirm, alert, revoked, install and uninstall windows use the nucleus theme.
- The window was a fixed card (1500 x 900, Nucleus's `screen.open{ size }`): focus moves, the details panel, filters and the refresh tick never resize or move it. The list and the details panel are fixed boxes; the panel's text wraps at its width, the description stops at 4 lines, and SOURCE is the first line dropped when the panel runs out of height.
- Tabs are Nucleus's tab bar: INSTALLED (with the update count) and BROWSE (disabled without the catalog); LB/RB and Q/E wrap. The UPDATES tab is INSTALLED's SHOW UPDATES. SCOPE is on BROWSE only.
- Key hints are Nucleus's hint bar (A, X HIDE / SHOW DETAILS, Y SEARCH, LB/RB TABS, B BACK at the right, the last-used device's glyphs); the coloured glyph tiles and the separate BACK button are gone.
- The message line always keeps its space and shows `CHANGES APPLY AFTER A RESTART.` while changes are pending (no banner of its own).
- Needs in words everywhere (the panel, the status tooltips, Configure's NUCLEUS line): `NUCLEUS (MOD CORE) 0.31.0 OR LATER · YOU HAVE 0.34.0`, `... · NOT INSTALLED`, `<NAME> · TURNED OFF`, `<NAME> · UNKNOWN VERSION NEED`, `MADE FOR AN OLDER NUCLEUS: THIS MOD NEEDS AN UPDATE`. MET and NOT MET are gone.
- Pausing is worded PAUSE MODS (the footer, only while nothing is paused) and RESUME MODS (only in the window's notice slot, present when the mods were paused at the open, and the title-screen notice `MODS PAUSED (<n>) · RESUME`): `MODS PAUSED: ONLY NUCLEUS AND MOD MANAGER RUN.`, `<n> MODS PAUSE WHEN THE GAME RESTARTS.`, `<n> MODS RESUME WHEN THE GAME RESTARTS.`. The log keeps its `PAUSE` / `ENABLE` tags.
- `MROW <tab> <id> state=<key> flag=<key|none> act=<act>` (was `MROW <tab> <n> id=<id> act=<act> state=<s>`).
- The package ships `Mods/ModManager/img/paused.png` and (UI design system story 4) `img/custom.png`.
- Needs Nucleus 0.41.0 or newer, to install and to run (`dependsOn` and the connect need `>=0.41.0`; UI design system story 4: the standard panel and the nucleus theme).
- Tests (UI design system story 4): `check.ps1` judges the UI audits (`AUDIT mm-main`, `mm-configure/*`, `mm-paused` need `faults=0`); the screen scenario checks Configure's title, hints, size, markers and RESET ROW (`CFGTITLE`, `CFGHINTS`, `CFGSIZE`, `CFGMARK`, `CFGRESET`); its `ROW` lines no longer carry need, build or RUNS ON.
- Tests: the `layout` scenario drives the fixed card (`FIXSIZE`), the state words, SHOW, the flags, the needs, UNDO and the always-on line (screenshots `sp-p13-*`); `update` drives UPDATE ALL with WhistleMute off (the fixture offers it one patch newer); `pause` checks the notice slot's single RESUME MODS.

## [0.11.0] - not released on its own (ships with 0.12.0)

### Added

- PAUSE MODS / RESUME MODS (Mod Manager v2 story 11; the words are 0.12.0's). PAUSE MODS in the footer turns every mod that is on off for the next start (not Nucleus, the Mod Manager or UE4SS's own), Blueprint mods (paks) included; RESUME MODS (in the window's notice slot, or the title-screen notice `MODS PAUSED (<n>) · RESUME`) puts back exactly the set that was on. Both are applied by Nucleus's helper after the game has closed (RESTART NOW), with a full rollback on any failure. While paused the window shows the notice slot and each paused mod as `PAUSED` with its TURN ON disabled. A mod installed while paused stays off until RESUME MODS.
- Refusals: while a switch waits for the restart, INSTALL, UPDATE, UNINSTALL, TURN OFF / ON and a second switch say `THE MODS SWITCH AT THE NEXT RESTART. RESTART FIRST.`; while another change waits, a switch says `RESTART FIRST: OTHER CHANGES WAIT FOR A RESTART.`
- Log lines `PAUSE state paused=<bool> n=<n> staged=<s>`, `PAUSE keep=<names>`, `PAUSE stage n=<n> asked=<n>`, `ENABLE stage n=<n> missing=<n>`, `PAUSE|ENABLE refuse ...`, `PAUSE|ENABLE stage refused <reason>`, `NOTICE paused shown n=<n>` and `NOTICE paused removed`.
- The `pause` test scenario (VM, three sessions; screenshots `sp-pz-staged`, `sp-pz-notice`, `sp-p13-paused` (0.12.0), `sp-pz-session3`). Test deploys write `Mods/ModManager/pause-keep.txt` naming the driver; the package never has it.

### Changed

- Needs Nucleus 0.34.0 or newer, to install and to run (`dependsOn` and the connect need `>=0.34.0`).
- Paks are still never renamed while the game runs; the README's "What it writes" says when they are now.

## [0.10.0] - 2026-11-23

### Added

- Mod icons (Mod Manager v2 story 12). After every successful catalog refresh, the icon of each package's shown version (`icon = { url, sha256, size }` in the catalog) is fetched through Nucleus (`core.catalog.icon`, kept as `NucleusData/downloads/<sha256>.png`), one at a time in catalog order, at most 64 per session and each picture once per session. A row's letter tile and the details panel's new tile slot (above the title) show the icon instead, 56 units (`m<n>.im`, `dp.tile`, `dp.im`); an installed mod shows its catalog package's icon. The letter tile stays when there is no icon, the download fails, or Nucleus can't show the picture (`image.status` failed). A refresh, install, update or uninstall pressed while an icon downloads waits for it, never CATALOG BUSY. A malformed icon in the catalog is treated as none (one WARN per package).
- Log lines `ICON fetch <id> v=<v> job=<n>`, `ICON done <id> outcome=<o> cached=<0|1>`, `ICON busy-wait <action>`, `ICON show <row|panel> <id> as=<icon|letter>`, `ICON failed <id> <reason>`.
- The `icons` test scenario (VM, the layout deploy with icons drawn at deploy time; screenshots `sp-ic-installed`, `sp-ic-browse`, `sp-ic-panel-icon`, `sp-ic-panel-letter`). The workspace's fixture server holds an answer while a named file exists (`holdFile`).

### Changed

- Installs with Nucleus 0.33.0 or newer (`dependsOn` `>=0.33.0`, was `>=0.28.0`), which downloads and shows icons. It still runs on Nucleus 0.28.0 or newer (the connect need stays `>=0.28.0`) and then shows letter tiles only.

## [0.9.0] - 2026-11-21

### Changed

- One screen, one row per mod (Mod Manager v2 story 9, layout D). MANAGE MODS opens one window, MOD MANAGER, with the tabs INSTALLED, BROWSE and UPDATES (<n>), one filter row (search, CATEGORY, SCOPE, and FOR on BROWSE), and one list row per mod: a letter tile, the name and version, a one-line description, `<state> · <primary category>`, a warning image, and exactly one button (INSTALL, UPDATE, CONFIGURE or DETAILS), so every mod is one focus stop. A details panel on the right follows the focused row (description, CATEGORY, WHO NEEDS IT, NEEDS, SOURCE, status lines) and holds every action: INSTALL or UPDATE, CONFIGURE, TURN OFF / TURN ON (it replaces the row's checkbox) and UNINSTALL. RIGHT from a row goes into the panel, LEFT comes back.
- Gamepad: X hides or shows the details (the list grows), Y focuses the search box, LB / RB switch tabs; on a keyboard X, Y, Q and E. A prompt row at the bottom shows the glyphs and what A does on the focused row, and `<shown> OF <total> MODS`.
- Needs Nucleus 0.28.0 or newer (`>=0.28.0`, was `>=0.27.0`): a list's `onFocus` and `side`, window `actions`, `core.ui.focus`, a button's `selected`, a text's `minWidth` and `align`, a vertical panel inside a row.

### Added

- `Scripts/rows.lua` (pure): each tab's rows, the filters, the row's action and state text, the tile's letter and colour. `Scripts/manager.lua`: the one window. `catalog.lua`'s model carries `repo` (display text, shown only when it is a plain `owner/repo` of at most 100 characters).
- Log lines `TAB <tab> shown=<n> total=<n>`, `MROW <tab> <n> id=<id|folder> act=<act> state=<s>`, `PANEL <id|none> visible=<0|1>`, `ACTION <act> <id>`.
- The `layout` test scenario (VM, the update fixture with Waypoints offered, two sessions; screenshots `sp-d-installed`, `sp-d-browse`, `sp-d-updates`, `sp-d-nodetails`, `sp-d-session2`). The other scenarios' driver finders moved to the new window's ids.

### Removed

- The separate BROWSE MODS and DETAILS windows, the main window's BROWSE button and its notice line (the UPDATES tab shows the count; the title-screen notice and the REVOKED MODS window stay). Configure, the confirm, alert, install, uninstall and revoked windows are unchanged.

## [0.8.0] - 2026-11-21

- Catalog listing: the description now says what Mod Manager does with browsing and installing in place.

### Added

- UPDATE (Mod Manager v2 story 6). Browse rows with an update (`UPDATE AVAILABLE`), and installed mods whose version was revoked when the catalog offers another good version, get an **UPDATE** button where INSTALL sits, and so does their DETAILS window. It works like INSTALL: the confirm window reads `UPDATE <NAME> <FROM> → <TO>?` with ALSO INSTALLS and DOWNLOAD, its button UPDATE; the result reads `<NAME> UPDATES WHEN THE GAME RESTARTS`, `UPDATE REFUSED (<outcome>)` or `UPDATE FAILED`. Nucleus and the Mod Manager update like any mod. Going down a version is offered only away from a revoked version (Nucleus checks that again against its own verified list).
- The MOD MANAGER window shows `<installed> → <offered>` in the version column of a mod with an update, and one notice line under the title, `<n> REVOKED` and/or `<m> UPDATES AVAILABLE`, with **REVIEW** (the revoked window) and **UPDATES** (Browse showing UPDATE AVAILABLE).
- Revocations are flagged, never acted on. An installed version the verified revoked list names (same id and version, and the revoked SHA-256 is the catalog's for that version, or the catalog no longer lists that version; either action) gets a red badge (Nucleus's warning icon tinted red, tooltip `REVOKED: <reason>`) on its main-window row, reads `REVOKED` in Browse, and a notice shows on the title screen (top right): `<NAME> <V> WAS REVOKED` or `<n> INSTALLED MODS WERE REVOKED`, with **REVIEW**. It shows at every launch until the mod is updated, uninstalled, or a fix is staged; there is no "seen" and no timer.
- The **REVOKED MODS** window: each revoked mod with its version and reason (at most 120 characters), **UPDATE TO <v>** (the newest good version for this build, newer or older; none when there is none) and **UNINSTALL**; BACK is LATER and changes nothing. Keys and a gamepad reach every button.
- UNINSTALL (story 7, merged into 6). In DETAILS of an installed mod (not Nucleus or the Mod Manager) and in the revoked window. Refused without a confirm while an installed mod, or one staged this session, needs it: `CAN'T UNINSTALL <NAME>: NEEDED BY <A>, <B>` (at most 4 names, then `AND <n> MORE`). Otherwise the confirm `UNINSTALL <NAME> <V>?`, `REMOVES ITS FILES AND ITS MODS.TXT LINE`; confirming hands the id and version to Nucleus (`core.catalog.unstage`), which stages the removal of exactly that version's files (a file the player changed is kept) and of its `mods.txt` line. Then `<NAME> IS REMOVED WHEN THE GAME RESTARTS`, RESTART NOW, and the row reads `PENDING RESTART`; otherwise `UNINSTALL REFUSED (<outcome>)` or `UNINSTALL FAILED`.
- `Scripts/catalog.lua`: `revokedMatch`, `revokedInstalled`, `dependents`, `action`, `canUninstall`; rows gain `revoked`. Log lines `UPDATE ask|refuse|cancel|stage|done|message`, `REVOKED <id> v=<v> action=<a> fix=<v|none>`, `NOTICE shown n=<n>` / `NOTICE removed`, `REVIEW open n=<n>` / `REVIEW closed (<reason>)`, `UNINSTALL ask <id>|refuse <id> needed-by=<ids>|cancel|stage job=<n>|<reason>|done outcome=<o> txn=<t> files=<n> kept=<n>|message`.

### Changed

- Needs Nucleus 0.27.0 or newer (`>=0.27.0`, was `>=0.26.0`), which stages removals (`core.catalog.unstage`).
- The main window's status slot has four icons (build, dependency, restart, revoked).
- Opening MANAGE MODS or the REVOKED MODS window works the catalog model out again, as BROWSE does: a startup refresh that finishes before the title screen's footer shows the game's version leaves the build unknown, and then updates and a revoked version's fix only appeared after BROWSE was opened (found in the VM `update` run).
- Browse's `REVOKED` state text sits on a red box in the badge colour.
- The revocations of the last verified catalog stay when a later REFRESH fails (refused, unavailable or error): the title-screen notice, the red badges and the REVOKED MODS window keep them until resolved.
- An installed version of a package the catalog dropped entirely counts as revoked when the verified revoked list names its id and version ("the index no longer lists that version"): it gets the red badge, the notice and a REVOKED MODS row with UNINSTALL only (`Catalog.model` returns these as a fourth value, the orphans).
- The `update` test scenario's session 2 also uninstalls HUD Clock 0.3.1 (its files from `installed.txt`), which starts Nucleus's helper, and checks that the helper's renamed copy from the self-update (`bin\<Core>Restart.<txn>.old`) is deleted (it was only reported).

## [0.7.0] - 2026-11-21

### Added

- INSTALL (Mod Manager v2 story 5). Browse's rows of mods that aren't installed get an **INSTALL** button (beside the description), and so does their DETAILS window. INSTALL works out everything needed: the mod's version for this build and every dependency that is missing or too old (checked recursively, dependencies first, at most 16), and asks in one window: `INSTALL <NAME> <VERSION>?`, `ALSO INSTALLS:` (`<NAME> <VERSION> (NEW)` or `(UPDATE FROM <v>)`, at most 8 lines, then `AND <n> MORE`) and `DOWNLOAD <size>`. Confirming hands the list to Nucleus (`core.catalog.stage`), which downloads, verifies and opens each mod and stages its files; the Mod Manager polls it from the game thread, shows `DOWNLOADING <NAME>...`, then starts Nucleus's helper, marks the rows `PENDING RESTART` and shows `<NAME> INSTALLS WHEN THE GAME RESTARTS` with QUIT GAME and RESTART NOW: the mod is put in place when the game closes. A refusal changes nothing and says why (`INSTALL REFUSED (<outcome>)`, `INSTALL FAILED`, `CATALOG BUSY`, `CAN'T INSTALL: <NAME> NEEDS <DEP> <need>`, `CAN'T INSTALL <NAME> (<REASON>)`). A second install before the restart joins the same change.
- `Scripts/catalog.lua` `installSet` and `sizeText`; log lines `INSTALL ask|refuse|cancel|stage|done|message` and `APPLY start` after an install; the `install` test scenario (VM, the live catalog, two sessions: install HUD Clock, RESTART NOW, HUD Clock runs).

### Changed

- Needs Nucleus 0.26.0 or newer (`>=0.26.0`, was `>=0.25.0`), which stages installs (`core.catalog.stage`). Without it Browse has no INSTALL (one `WARN`).
- The `mod.json` description says the catalog's mods can be installed too.

## [0.6.0] - 2026-11-21

### Added

- Browse (Mod Manager v2 story 4). A **BROWSE** button at the top right of the MOD MANAGER window opens **BROWSE MODS**: every mod the verified community catalog offers for this game build. Nucleus's `core.catalog` fetches and verifies the catalog (the Mod Manager reads no catalog file and fetches nothing itself): once when the game starts and again on **REFRESH**, polled from the game thread every 250 ms, one refresh at a time (`CATALOG BUSY` otherwise; never on a timer).
- Search (a text box: every word must be in the name or the description) and four filters: CATEGORY (the 14 catalog categories), SHOW (all, installed, not installed, update available), SCOPE (the four scopes) and FOR (this game, ready to run with the installed Nucleus, all builds). All reset when Browse opens. Each filter is its own row, so keys and a gamepad reach every one; search needs a keyboard.
- Each mod: name, primary category, the version offered for this build (the newest one of this build that isn't revoked and whose dependencies can be met), the scope icon, its state (`INSTALLED`, `UPDATE AVAILABLE`, `NOT INSTALLED`, `FOLDER IN USE`, `OTHER GAME BUILD`), a warning when it needs a newer Nucleus, a DETAILS button, and its description. The catalog's age (`CATALOG UPDATED ...`, `REVOCATIONS CHECKED ...`), `OFFLINE: SAVED CATALOG` when the catalog came from the last verified copy, and `<n> OF <m> MODS` (at most 120 shown).
- DETAILS: the description, categories, version, RUNS ON, the game it is for, what it needs (met or not), whether it is installed, publisher and license.
- Offline and refusals: no endpoint reachable and no saved copy shows `CATALOG UNAVAILABLE. CHECK YOUR CONNECTION AND PRESS REFRESH.`; a catalog the verifier rejects shows only `CATALOG REFUSED (<outcome>)`, never the saved copy; a catalog schema too new shows `CATALOG NEEDS A NEWER MOD MANAGER`.
- Log lines `CATALOG refresh`, `CATALOG done`, `CATALOG message`, `BUILD`, `BROWSE open`, `BROWSE pkg`, `BROWSE filter`, `DETAILS`; the `browse` test scenario (VM, the live catalog).
- Nothing is installed, downloaded or updated from Browse yet.

### Changed

- Needs Nucleus 0.25.0 or newer (`>=0.25.0`, was `>=0.24.0`), which has the text box (`core.ui.textbox`); `core.catalog` (Nucleus 0.23.0) shows BROWSE, and without it the button is absent (one `WARN`).
- The `mod.json` description mentions browsing instead of "coming".

## [0.5.0] - 2026-11-21

### Added

- Changes staged until the game exits (Mod Manager v2 story 3). Installs, updates and removals from the catalog (coming next) can't replace the files of a running game, so they are staged and Nucleus's helper applies them once the game has closed, however it closes. At start the Mod Manager reads the staged change's state (`core.apply.status`, `APPLY status ...`) and, when a change is staged and no helper waits for it yet, starts the helper (`APPLY start ok`). A staged change counts as one pending change: the banner, QUIT GAME and RESTART NOW show for it, and RESTART NOW applies it before the game starts again. The first time the window opens after a change was applied or not, its message line says so once (`THE STAGED CHANGE WAS APPLIED.`, `A STAGED CHANGE COULD NOT BE APPLIED (<file>). IT IS TRIED AGAIN AT THE NEXT RESTART.` or `A STAGED CHANGE COULD NOT BE APPLIED AND WAS DROPPED.`) and the result is acknowledged (`APPLY result ...`, `APPLY ack ...`). The Mod Manager itself stages nothing yet.
- The `apply` test scenario (VM only): four game sessions ending by RESTART NOW, a kill and a window close, and a change rolled back because one of its files was held open.

### Changed

- Needs Nucleus 0.24.0 or newer (`>=0.24.0`, was `>=0.21.0`), which has `core.apply`.

## [0.4.0] - 2026-11-20

- Catalog listing: the display name "Mod Manager", a description and categories.

### Added

- Where a mod runs (story 12). A new column between the version and the status icons shows one icon per mod from its `mod.json` `scope`: a house for `host` (HOST ONLY), a person for `client` (JUST YOU), a house with a small person for `host-plus` (HOST, PLAYERS OPTIONAL), a house and a person with a plus for `both` (HOST AND PLAYERS), and a question mark for anything else (UNKNOWN: no scope, the retired `all`, a wrong case, a Blueprint-only mod). The icon's tooltip says what it means, and Configure repeats it as a `RUNS ON:` line, so keyboard and gamepad players get the words through the gear. The icon only informs; nothing is turned off because of it.

### Changed

- Needs Nucleus 0.21.0 or newer (`>=0.21.0`, was `>=0.20.0`), which has the five scope icons.
- Configure's settings list is 46 units shorter (its reserve is 586 units, was 540) to make room for the RUNS ON line.

## [0.3.0] - 2026-11-20

### Added

- RESTART NOW (story 8). While changes are pending and the game can be started again the way it was launched, a RESTART NOW button shows right above QUIT GAME. It closes the game and starts it again: through Steam on a normal Steam install (with your Steam launch options), or the same exe with the same command line on a dev copy. Nucleus's small relaunch helper does the waiting and the starting; the Mod Manager asks `core.restart` once per session which way applies (`RESTARTMODE`), and a click starts the helper and then quits like QUIT GAME (`RESTART mode=<m> pending=<n>`). If the helper can't start, the game keeps running and the window says `CAN'T RESTART: USE QUIT GAME AND START THE GAME AGAIN.` (one `WARN`). A game started some other way shows QUIT GAME only. Pending Blueprint (pak) changes are still not applied by a restart. Needs Nucleus 0.20.0 or newer (`>=0.20.0`).

## [0.2.1] - 2026-11-17

### Fixed

- 0.2.1 (story 11): the game no longer freezes on the first mod turned on or off in a session. A row's checkbox, a Configure control and TURN OFF used to save and redraw the window inside Nucleus's click hook, where the first restart icon of a session loads its texture and stalls the engine. That work now runs on the game thread about 10 ms later, after the hook has returned, and checks first that the same row or setting is still under the click (if the list changed in between, nothing is written and the box shows its row's real state). BACK on the confirm between the click and that work still cancels. A TURN OFF that fails sets the box back on with `COULD NOT SAVE THE CHANGE`, and a setting that fails before it is saved goes back with `NOT SAVED (error)`. Still needs Nucleus 0.12.0 or newer (`>=0.12.0`).

## [0.2.0] - 2026-11-17

### Added

- 0.2.0 (story 6): turning mods on and off, warnings, Configure and Quit. Still needs Nucleus 0.12.0 or newer (`>=0.12.0`).
  - The row's toggle is Nucleus's checkbox. A click writes `mods.txt` at once (atomically, through `.mm-tmp` and `.mm-bak`; only the value after the line's last `:` changes, every other byte stays; with no line, `<Folder> : 1` goes above `Keybinds`), and turning off renames a folder's `enabled.txt` to `enabled.txt.disabled`. The change applies at the next start; the row shows it as pending. A failed write puts everything back, sets the box back and shows `COULD NOT SAVE THE CHANGE`.
  - Turning off a mod that other enabled mods need asks first (`TURN OFF <name>? <names> NEED IT.`); BACK cancels and writes nothing. Nothing is ever turned off by itself.
  - Nucleus and the Mod Manager keep the lock. Blueprint (pak) mods show their state in a disabled box: renaming a mounted pak crashes the game, so pak toggles wait for the installer or the relaunch helper.
  - The status slot shows up to three icons with tooltips: made for another game build (the running version from the title-screen footer, the build from Steam's appmanifest when there is one), dependency problems (not installed, turned off, too old), and a restart pending.
  - One alert when Nucleus itself was made for another game, once per Nucleus version and game.
  - Configure lists the status problems and the mod's settings from `core.settings` with checkboxes, choices, sliders and read-only values (`SET BY <SOURCE>`); a change is saved through `core.settings.setFor`, a refusal shows `NOT SAVED (<code>)`.
  - While changes are pending, `CHANGES APPLY AFTER A RESTART.` and a `QUIT GAME` button.
  - The Mod Manager's own state: `Mods/ModManager/state.json` (the folders turned off here, the alerts already shown), for the installer to honour later.
  - New log lines `STATUS`, `TOGGLE`, `CONFIRM`, `ALERT`, `SET`, `QUIT`, `RESTORED`; `OPEN` names the running game and build.
  - The main list is 100 units shorter (about 10 rows before it scrolls), leaving room for QUIT GAME and the banner on the window's card.

### Fixed

- 0.1.1 (story 9): the MOD MANAGER window fits Nucleus 0.12.0's window card. Its title, header and list stack in the card's top-left corner instead of sitting at fixed full-screen offsets, and the list's height leaves room for the title, the header and BACK, so the card is no longer clamped (no `WARN window 'main': its content ... the card is clamped` in the log), the list no longer draws past the card's bottom edge, and the empty band on the card's left side is gone. The Configure window's heading and lines stack in its card's top-left corner the same way. Still needs Nucleus 0.12.0 or newer (`>=0.12.0`).

## [0.1.0] - 2026-11-14

### Added

- 0.1.0 (story 3): MANAGE MODS in the title-screen menu opens a full-screen MOD MANAGER window listing every installed mod (toggle box, name, version, status slot, gear), read-only. The gear opens a Configure window with the mod's version, Nucleus need and game build. Game: Nuclear Nightmare V8.2.3 (build 26601774). UE4SS: v3.0.1-1181-g83330635. Needs Nucleus 0.12.0 or newer (`>=0.12.0`).

### Changed

- Distribution story 13: mod ids go through core's shared normalizer `nucleus.modid` (Nucleus 0.12.0, which also renamed core's id to `nuclearnightmare-community.nucleus`), so the Mod Manager needs Nucleus `>=0.12.0`. The local `Scripts/modid.lua` and its test are gone, and so is the legacy bare `nucleus` alias (`inventory.lua`, `deploy-lib.ps1`). The unit tests load `nucleus.modid` from the Nucleus repo (`test.ps1 -Nucleus`), and `deploy_test.ps1` runs the dev-only `ConvertTo-ModId` over the workspace's shared id cases.
