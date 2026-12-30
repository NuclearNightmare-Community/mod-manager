-- ModManagerDriver: the Mod Manager's test driver (story 3). Installed only by deploy.ps1 -Test, never shipped. Plain
-- UE4SS Lua: it doesn't connect to core (no-core runs without it), and it can't reach the Mod Manager's Lua state, so
-- it judges what is on screen: the entry in the menu's column, the windows (core's WBP_<Core>Screen widgets) and their
-- elements, found by core's tags (a text's ToolTipText, every other kind's CoreTag: "<core>:ModManager:<id>").
-- Clicks, the wheel and screenshots are asked of run.ps1 (or the VM runner) through request.txt / done.txt next to
-- this file; points are desktop pixels from core's geometry natives on its ModActor CDO.
--
-- mods.txt order (deploy.ps1): <Core>, ModManagerDriver, ModManager.
--
-- Scenarios (Scripts/scenario.txt, written by deploy.ps1):
--   screen:   the entry; the main window's rows (ROW lines with the toggle, its box, the status icons, story 12's scope
--             icon and its tooltip; the gear, need, build and the RUNS ON line (CFGSCOPE) from each row's Configure window: gear=dim when the panel's CONFIGURE is disabled (no window), lit when it lists
--             settings; GEARLOOK: the gear drawn that way, judged only when it doesn't hold keyboard focus); one DOWN
--             right after the first open and a focus shot; story 11: the first toggle before any Configure (cold
--             T_Restart): DOWN to Dep's checkbox (TGFIRSTFOCUS), ENTER, Dep off with the restart icon within 10 s
--             (TGFIRST); core story 42: CIPROBE (core's CommonInput calls work), the chip stays on Dep's focused
--             checkbox after that ENTER (CHIP enter1, box off, shot mm-chip-enter-off) and after a second ENTER
--             (CHIP enter2, box on, shot mm-chip-enter-on), a third ENTER turns it off again; a mouse click back on
--             within 10 s (TGFIRSTCLICK), the IconBack hidden after it (CHIP backoff); MEASURE of the long name;
--             CARDFIT (the content inside the card, the list above BACK); story 6: Dep off and on with mods.txt and state.json read back, Base off
--             through the confirm (CANCEL, then TURN OFF; TGCONF*: CANCEL left of the action, focus on CANCEL, the key hints, as
--             for every confirm below), the restart and dependency icons, the banner and RESTART NOW
--             (CARDFIT2), Nucleus's lock and a pak's disabled box changing nothing (FIXED); the fixture's Configure:
--             its problem lines, its settings' controls, a checkbox click, a choice arrow, a typed slider value, the
--             restart setting, settings.json read back; Configure on top of the main window, a mod without settings' disabled CONFIGURE (CFGDIMINERT; CFGDIMDRAW per theme),
--             the main window's Close blocked under it; closes; Tower Island and back three times (core story 35:
--             every menu sampled each frame for pop-in, NOPOPIN menu1..4, HIDDENFIRST menu2..4; a menu<k>-return shot once
--             its entry is in);
--             the entry again, the same rows (DW-59); END; then the window closed and the game menu's QUIT, which closes the game.
--   alert:    story 26 (F12-3, VM only): core's mod.json names another game build; the first OPEN shows the nucleus-build alert
--             (ALERTSHOWN, ALERTTEXT, shot mm-alert), BACK closes it (ALERTCLOSED), the main window is up (ALERTMAIN), ALERTFOCUS lines
--             record where the keyboard focus is, and the keys reach Dep's TURN OFF (ALERTKEYS); END.
--   restart:  story 8, two sessions (VM only; the runner lets the game relaunch itself once). Session 1 (no
--             restart-facts.txt next to this file): ModManagerRestart loaded; its row on, nothing pending, no RESTART NOW;
--             its box clicked off: the restart icon, the banner and RESTART NOW (no QUIT GAME button);
--             core.restart (core's own module, required here: this driver doesn't connect) mode() is "direct", start()
--             is true, a second start() is nil, "already started"; the facts saved to restart-facts.txt; then a real
--             click on RESTART NOW (the Mod Manager's start() gets "already started", the first helper relaunches the
--             game). No END line in session 1 unless a check failed before the click (END result=FAIL, no click).
--             Session 2 (the facts file there): the facts logged and judged; ModManagerRestart not loaded; its row
--             off with nothing pending (no banner or RESTART NOW), mods.txt ': 0'; the box clicked back on
--             (pending again, RESTART NOW shown); END; then the window closed and the game menu's QUIT.
--   apply:    Mod Manager v2 story 3, five sessions (VM only; the runner follows the game across exits: -RepeatUntilEnd),
--             counted in apply-session.txt next to this file. Plan A (ModManagerApplyA) is staged by deploy.ps1; core's
--             own nucleus.apply in this state reads the status and starts the helper (never acks: the Mod Manager does).
--             Session 1: the Mod Manager started the helper at onReady (status waiting), no result yet, A not loaded;
--             the window shows the banner and RESTART NOW; a real click on RESTART NOW (the helper applies
--             A, then relaunches the game). Session 2: A loaded, the result applied; opening the window lets the Mod
--             Manager show and ack it; "stage B" (pending), start() true (waiting), then "kill". Session 3: A and B
--             loaded, the result applied; "stage C", "lock <A's Scripts\main.lua>" (a write open of it fails), start()
--             true (waiting), then "close" (WM_CLOSE, as Alt+F4). Session 4: the result failed, reason locked, that
--             path, attempts 1; A's files byte-identical to the copy deploy.ps1 put in Scripts\apply-expect\; none of
--             C's files; C not loaded and not in mods.txt; C still staged; the window shows RESTART NOW; "unlock", the helper waiting,
--             the window closed and a real click on the game menu's QUIT (v2 story 26). Session 5: the result applied,
--             nothing staged, C's files in place, C on in mods.txt and loaded; END.
--   browse:   Mod Manager v2 story 4 (VM, the live catalog): waits for the startup refresh's "[ModManager] CATALOG done"
--             (read back from UE4SS.log), opens Manage Mods (ROW <name> | <version> per installed row), BROWSE (BWOPEN,
--             BWLIST, the filter line BWLINE0, the row BWFIT, shot browse); v2 story 14: CATEGORY's drop-down (its list
--             judged BWDDCAT, DDFIT, DDCLIP; shot f14-bcat-open), AUDIO (BWCAT, BWCOUNTCAT); SCOPE's (BWDDSCOPE; shot
--             f14-scope-open), JUST YOU (BWSCOPE, BWCOUNTSCOPE, the line with both plates BWLINE; shot f14-line-browse);
--             FOR's list (BWDDFOR; shot f14-for-open), ESCAPE (BWFOR); BACK and BROWSE again: the filters reset
--             (BWRESET), a click on the search box, "type clock", ENTER: only
--             HUD Clock (BWSEARCH), DETAILS on row 1 (BWDETAILS, shot details), its BACK, REFRESH and a second CATALOG
--             done (BWDONE); END. check.ps1 judges the Mod Manager's CATALOG, BUILD and BROWSE lines.
--   install:  Mod Manager v2 story 5, two sessions (VM, the live catalog; -RepeatUntilEnd), counted in
--             install-session.txt next to this file; deploy.ps1 made sure HudClock isn't installed. Session 1: the
--             startup refresh's CATALOG done; Manage Mods, BROWSE, the search box, "type clock", ENTER: one row, HUD
--             Clock, NOT INSTALLED, with INSTALL (INROW, INSTATE, INBUTTON); INSTALL: the confirm reads INSTALL HUD CLOCK
--             0.3.0?, no ALSO INSTALLS, DOWNLOAD 9 KB (INTITLE, INNOALSO, INSIZE, INOK; shot install-confirm); its
--             INSTALL; "[ModManager] INSTALL done" read back from UE4SS.log: ok, core's helper waiting, the row PENDING
--             RESTART without INSTALL, the message (INDONE, INWAIT, INPENDING, INNOBUTTON, INMSG; shot install-pending);
--             BACK, RESTART NOW shown (INRESTART), a real click on RESTART NOW (the helper applies the
--             change, then relaunches the game). Session 2: "[HudClock]" in UE4SS.log, nothing staged, mods.txt's
--             HudClock line above Keybinds, Mods/HudClock/mod.json 0.3.0 (INAPPLIED, INLOADED, INMODSTXT, INJSON);
--             BROWSE, "clock": HUD Clock INSTALLED without INSTALL (INROW2, ININSTALLED, INNOBUTTON2; shot
--             install-installed); END.
--   update:   Mod Manager v2 story 6, reworked by v2 story 13: two sessions (VM, a fixture catalog served in the VM;
--             -RepeatUntilEnd), counted in update-session.txt next to this file; deploy.ps1 installed core's test
--             main.dll, HUD Clock 0.3.0 (revoked in the fixture catalog, 0.3.1 its fix) and WhistleMute (off; the
--             catalog offers it one patch newer). Session 1: the startup refresh's CATALOG done; the title-screen notice
--             reads HUD CLOCK 0.3.0 WAS REVOKED (UPNOTICE, shot update-notice); its REVIEW: the revoked window (UPRV*),
--             LATER; MANAGE MODS: the INSTALLED badge (3), UPDATE ALL (2), WhistleMute OFF with UPDATE, HUD Clock REVOKED,
--             core UPDATE and ALWAYS ON (UPLINE, UPALLBTN, UPWMOFF, UPFLAGS; shot p13-update-main); UPDATE ALL: one
--             confirm UPDATE 2 MODS? listing the set (UPALLTITLE, UPALLALSO), UPDATE, one "UPDATE done", NOTICE removed,
--             the two rows AFTER RESTART and WhistleMute still UPDATE, the helper waiting (UPDONEALL, UPREMOVED,
--             UPNONOTICE, UPPENDING, UPWAIT); BROWSE, "unverified": Unverified Allow (a catalog-only fixture made for another
--             game build with game.unverified allow) reads NOT VERIFIED HERE with INSTALL, its confirm's note, INSTALL
--             staged (UNVROW, UNVSTATE, UNVBUTTON, UNVTITLE, UNVNOTE, UNVOK, UNVDONE, UNVNOBUTTON; shot
--             update-unverified-confirm); RESTART NOW. Session 2: core one patch newer and HUD Clock 0.3.1 run, the
--             file only 0.3.0 had is gone, WhistleMute keeps its old version and its 0 line (UPWMKEPT, UPWMLINE), no
--             title notice (UP* checks), the helper's renamed copy bin\<Core>Restart.<txn>.old still there
--             (UPOLDBEFORE), the rows (UPROW2; UPWMROW2: WhistleMute at its old version, OFF); BROWSE, "type clock", HUD Clock's DETAILS, UNINSTALL and its
--             confirm (UPUNTITLE2, UPUNDONE2, UPWAIT2: its files from installed.txt; core's helper starts and waits),
--             the .old deleted by that helper (UPOLD); END. The run stops that helper before the game closes, so the
--             removal is never applied.
--   pause:    Mod Manager v2 story 11 (v2 story 13's words), three sessions (VM only; -RepeatUntilEnd), counted in
--             pause-session.txt: PAUSE MODS and RESTART NOW, then the paused session (the three mods not loaded, the pak
--             .disabled, paused.txt, the notice MODS PAUSED (3) · RESUME, the window's notice slot with the one RESUME
--             MODS and no PAUSE MODS, PAUSED rows, the off fixtures OFF, Nucleus and the Mod Manager ALWAYS ON) and
--             RESUME MODS and RESTART NOW, then the first session's set again (mods.txt byte-identical, the pak back, no
--             record, no notice); the settings files and state.json as in session 1 throughout (buildPause).
--   catalogs: catalogs-by-url story 5, two sessions (VM; the fixture catalogs served in the VM; -RepeatUntilEnd),
--             counted in catalogs-session.txt: deploy.ps1 installed core's test main.dll. Session 1: the CATALOGS tab
--             with only the official catalog; ADD with an http address (refused), DECLINE (nothing kept), ACCEPT for two
--             catalogs (the second a look-alike of the official one); BROWSE: one id from both as two DIFFERENT FILE rows
--             with their marks, the CATALOG filter; INSTALL Fixture Alpha; RESTART NOW. Session 2: it runs; the first
--             catalog signed by another key and refreshed (KEY CHANGED, CATALOG UNREACHABLE), then removed (CATALOG
--             REMOVED) and the mod uninstalled; END. Screenshots cat-*.
--   no-core:  (run.ps1 moves core aside) the menu has no MANAGE MODS entry.
--   old-core: (run.ps1 sets core's installed mod.json to 0.1.0) publishes that version as <core>.version before the
--             Mod Manager connects, as an old core would; the menu has no MANAGE MODS entry.
-- Never keeps a UObject across steps: widgets are found again by tag every time.
local CORE = "Nucleus"      -- core's name: the one place the driver spells it
local MOD = "ModManager"    -- the Mod Manager's connect name (its log tag and its tags' mod part)
local ME = "ModManagerDriver"
local ENTRY_LABEL = "MANAGE MODS"
local scriptDir = debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*)[/\\]")

local function say(fmt, ...) print("[" .. ME .. "] " .. string.format(fmt, ...) .. "\n") end
local function firstLine(e) return (tostring(e):match("^[^\n]*")) end

local SCENARIO = "screen"
do
    local f = io.open(scriptDir .. "\\scenario.txt", "r")
    if f then SCENARIO = (f:read("*a") or ""):match("^%s*([%w%-]+)") or SCENARIO; f:close() end
end
say("SCENARIO %s", SCENARIO)

-- old-core: an old core publishes its own version. The installed core's mod.json says what version to pretend.
if SCENARIO == "old-core" then
    local modsDir = scriptDir:match("^(.*)[/\\][^/\\]+[/\\][Ss]cripts$")
    local f = io.open(modsDir .. "\\" .. CORE .. "\\mod.json", "r")
    local claimed = f and (f:read("*a") or ""):match('"version"%s*:%s*"([^"]+)"')
    if f then f:close() end
    if claimed then
        ModRef:SetSharedVariable(CORE:lower() .. ".version", claimed)
        say("OLDCORE published %s.version=%s (from %s's installed mod.json)", CORE:lower(), claimed, CORE)
    else
        say("FAIL OLDCORE could not read the version from %s's installed mod.json", CORE)
    end
end

local ANSWERS_BEFORE -- alert scenario (story 57): { path, text | false } of Mods/Nucleus/unverified.txt as found
local ALERT_INDEX -- alert scenario (v2 story 29): the fixture catalog's index.json, moved aside until the "not loaded" shots are taken

-- alert (story 26): core made for another game build. The driver loads before the Mod Manager scans, so it sets the installed
-- core's mod.json game.build itself (the VM copy's restore puts the file back; the VM pre-flight compares the stage's mod.json
-- with the source's before the game starts, so run.ps1 can't edit it).
if SCENARIO == "alert" then
    local modsDir = scriptDir:match("^(.*)[/\\][^/\\]+[/\\][Ss]cripts$")
    local path = (modsDir or "") .. "\\" .. CORE .. "\\mod.json"
    local f = io.open(path, "rb")
    local text = f and f:read("*a")
    if f then f:close() end
    -- (the running game's build is unknown on V8.3.3, so the Mod Manager compares the versions: both fields are changed)
    local new, n1 = (text or ""):gsub('("game"%s*:%s*{[^}]*"version"%s*:%s*")[^"]*(")', "%1V8.2.3%2", 1)
    local n2
    new, n2 = new:gsub('("game"%s*:%s*{[^}]*"build"%s*:%s*")[^"]*(")', "%11000001%2", 1)
    local w = n1 == 1 and n2 == 1 and io.open(path, "wb")
    if w then w:write(new); w:close(); say("ALERTSETUP set %s's mod.json game to V8.2.3 / 1000001", CORE)
    else say("FAIL ALERTSETUP could not set game.version and game.build in %s (%s)", path, text and "no game.version / game.build string in it" or "unreadable") end
    -- game update V8.3.3 story 45: ModManagerBase (on) is made for another game too, so core's unverified-state is asked for it
    local bpath = (modsDir or "") .. "\\ModManagerBase\\mod.json"
    local bf = io.open(bpath, "rb")
    local btext = bf and bf:read("*a")
    if bf then bf:close() end
    local bnew, b1 = (btext or ""):gsub('("game"%s*:%s*{[^}]*"version"%s*:%s*")[^"]*(")', "%1V8.2.3%2", 1)
    local b2
    bnew, b2 = bnew:gsub('("game"%s*:%s*{[^}]*"build"%s*:%s*")[^"]*(")', "%11000001%2", 1)
    local bw = b1 == 1 and b2 == 1 and io.open(bpath, "wb")
    if bw then bw:write(bnew); bw:close(); say("ALERTSETUP set ModManagerBase's mod.json game to V8.2.3 / 1000001")
    else say("FAIL ALERTSETUP could not set the game fields in %s", bpath) end
    -- story 49: ModManagerDep (on; dependsOn Base only, never core) is made for another game too: core isn't asked, the row says it runs regardless
    local dpath = (modsDir or "") .. "\\ModManagerDep\\mod.json"
    local df = io.open(dpath, "rb")
    local dtext = df and df:read("*a")
    if df then df:close() end
    local dnew, d1 = (dtext or ""):gsub('("game"%s*:%s*{[^}]*"version"%s*:%s*")[^"]*(")', "%1V8.2.3%2", 1)
    local d2
    dnew, d2 = dnew:gsub('("game"%s*:%s*{[^}]*"build"%s*:%s*")[^"]*(")', "%11000001%2", 1)
    local dw = d1 == 1 and d2 == 1 and io.open(dpath, "wb")
    if dw then dw:write(dnew); dw:close(); say("ALERTSETUP set ModManagerDep's mod.json game to V8.2.3 / 1000001")
    else say("FAIL ALERTSETUP could not set the game fields in %s", dpath) end
    -- v2 story 29: the startup refresh finds no index (the fixture server drops the request), so the catalog is not
    -- loaded; the file is put back before the driver clicks REFRESH
    local fixtureDir = (scriptDir:match("^(.*)[/\\][Ss]cripts$") or "") .. "\\fixture\\"
    ALERT_INDEX = { path = fixtureDir .. "index.json", held = fixtureDir .. "index.json.held" }
    os.remove(ALERT_INDEX.held)
    if os.rename(ALERT_INDEX.path, ALERT_INDEX.held) then say("ALERTSETUP moved the fixture index aside")
    else say("FAIL ALERTSETUP could not move %s aside", ALERT_INDEX.path) end
    -- game update V8.3.3 story 57: Dep is also what Mod Manager itself asks about (setting Ask, the default). The answers file
    -- (Mods/Nucleus/unverified.txt) is put back at the end of the scenario; its first content is kept here.
    local apath = (modsDir or "") .. "\\" .. CORE .. "\\unverified.txt"
    local af = io.open(apath, "rb")
    ANSWERS_BEFORE = { path = apath, text = af and af:read("*a") or false }
    if af then af:close() end
end

local REQ, DONE = scriptDir .. "\\request.txt", scriptDir .. "\\done.txt"
os.remove(REQ); os.remove(DONE)

local MENU_MAP = "/Game/Maps/NewMainMenu"
local MATCH_MAP = "/Game/Maps/SmallLoweIsland/SmallMap"
local W = "WBP_" .. CORE
local TEXT_S, SCREEN_S = W .. "Text_C", W .. "Screen_C"
local TAG = CORE:lower() .. ":" .. MOD .. ":"
local ACTOR_CDO = "/Game/Mods/" .. CORE .. "/ModActor.Default__ModActor_C"
local TEMPLATE = { UI_Button_Master = true, UI_Button_Master_1 = true, UI_Button_Master_6 = true, UI_Button_Master_2 = true, UI_Button_Master_3 = true }
local DIM = { 0.36, 0.41, 0.43, 0.55 } -- core's dimmed colour (the game's disabled text colour)
local VIS_VISIBLE, VIS_COLLAPSED, VIS_HIDDEN, VIS_HTI = 0, 1, 2, 3
local TEX = { T_CheckboxOn = "on", T_CheckboxOff = "off", T_Lock = "lock", checkbox_ticked = "on", checkbox_unticked = "off" }
local STATUS_TEX = { T_Warning = "warning", T_Restart = "restart" }
-- Story 12: the scope icon's texture -> the scope it shows (read from the texture, which focus doesn't change).
local SCOPE_TEX = { T_ScopeHost = "host", T_ScopeClient = "client", T_ScopeHostPlus = "host-plus", T_ScopeBoth = "both",
    T_ScopeUnknown = "unknown" }

local S = { failures = 0, checks = 0 }

-- ---------------------------------------------------------------- helpers
local function v(o)
    if o == nil then return false end
    local ok, y = pcall(function() return o:IsValid() end)
    return ok and y == true
end
local function try(fn) local ok, r = pcall(fn) if ok then return r end return nil end
local function fname(w) if not v(w) then return "?" end return try(function() return w:GetFName():ToString() end) or "?" end
local function cname(w) if not v(w) then return "?" end return try(function() return w:GetClass():GetFName():ToString() end) or "?" end
local function prop(o, k) if not v(o) then return nil end local p = try(function() return o[k] end) return v(p) and p or nil end
local function check(cond, fmt, ...)
    S.checks = S.checks + 1
    if not cond then S.failures = S.failures + 1 end
    say("%s " .. fmt, cond and "OK" or "FAIL", ...)
    return cond
end
local function GS() return StaticFindObject("/Script/Engine.Default__GameplayStatics") end
local function WLL() return StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary") end
local function pc() return FindFirstOf("PlayerController") end
local function worldName() local p = pc() return v(p) and (try(function() return p:GetWorld():GetFullName() end) or "") or "" end
local function liveAll(short)
    local out = {}
    for _, w in ipairs(FindAllOf(short) or {}) do
        if v(w) and try(function() return w:IsInViewport() end) then out[#out + 1] = w end
    end
    return out
end
local function liveOf(short) return liveAll(short)[1] end
local function menu() return liveOf("MainMenu_C") end
local function visOf(w) return v(w) and (try(function() return w:GetVisibility() end) or -1) or -1 end
local function scale() local mm = menu() return mm and (try(function() return WLL():GetViewportScale(mm) end) or 1) or 1 end
-- Screen rectangle in desktop pixels from Slate's cached geometry (core's natives), or nil.
local function absR(w)
    local cdo = StaticFindObject(ACTOR_CDO)
    if not (v(cdo) and v(w)) then return nil end
    local ok, r = pcall(function()
        local a, b = cdo[CORE .. "_AbsTopLeft"](cdo, w), cdo[CORE .. "_AbsBottomRight"](cdo, w)
        return { l = a.X, t = a.Y, r = b.X, b = b.Y }
    end)
    if ok and r and r.r > r.l and r.b > r.t then return r end
    return nil
end
local function center(r) return math.floor((r.l + r.r) / 2 + 0.5), math.floor((r.t + r.b) / 2 + 0.5) end
local function rs(r) return r and string.format("(%.0f,%.0f)-(%.0f,%.0f)", r.l, r.t, r.r, r.b) or "?" end

-- A core widget's tag: a text's ToolTipText, every other kind's CoreTag.
local function ctag(w)
    local k = cname(w)
    if k == TEXT_S then return try(function() return w.ToolTipText:ToString() end) end
    if k:sub(1, #W) == W then return try(function() return w.CoreTag:ToString() end) end
    return nil
end
local function childTagged(container, id)
    if not v(container) then return nil end
    local want = TAG .. id
    local n = try(function() return container:GetChildrenCount() end) or 0
    for i = 0, n - 1 do
        local c = try(function() return container:GetChildAt(i) end)
        if v(c) and ctag(c) == want then return c end
    end
    return nil
end
local function textOf(w) return try(function() return w.Text:GetText():ToString() end) end

-- The Mod Manager's windows: a live WBP_<Core>Screen tagged "#screen:<id>", and its canvas.
local function screenOf(id)
    for _, s in ipairs(liveAll(SCREEN_S)) do
        if ctag(s) == TAG .. "#screen:" .. id then return s, prop(s, "Canvas") end
    end
    return nil
end
local function closeOf(id)
    local _, canvas = screenOf(id)
    return childTagged(canvas, "#close:" .. id)
end
-- v2 story 9 (layout D): the one window "main". Its list "list" holds one row m<n> per mod: m<n>.ic (the letter tile),
-- m<n>.tx (a vertical panel: m<n>.nm "<name>  <version>", m<n>.ds the description, m<n>.sub "<state> · <category>"),
-- m<n>.w (the warning image). Direction A (v2 story 16): a row has no action button; m<n>.nm is a button with no face
-- (the row's stop, its label the name) and cell(n, "act") means it. The details panel "dp" (top right) holds texts and the
-- actions row dp.acts (dp.tog, dp.inst, dp.cfg, dp.det, dp.fg) and, apart at the bottom, dp.acts2 (dp.un). The filter row "flt", the footer row "foot" (refresh, pause,
-- restart) are rows on the window. v2 story 13: INSTALLED rows show the state column (m<n>.sm the mark, m<n>.sw
-- the word) and at most one flag (m<n>.fi, m<n>.ft) instead of m<n>.ds, m<n>.sub and m<n>.w; the tabs are core's tab
-- bar "tabs" (its HBox holds a WBP_<Core>Tab per tab tagged "#tab:tabs:<id>", with Label and Badge); the info row
-- "info" holds age and status; the notice slot "pz" (pz.t, pz.res); core's hint bar is in the screen widget's
-- HintLeft ("#hint:hints:<i>:<slot>") and HintRight ("#hint:hints:back").
-- UI design system story 4 (Nucleus 0.41.0): the main window and Configure are core's standard panels in the nucleus
-- theme: the title is the screen widget's TextBlock "Title" (in "TitleBlock"), the tab bar sits in its "TabRow", the
-- paused notice "pz" (a WBP_<Core>Notice: its TextBlock "Text", its action button "#notice:pz" in "Action") in its
-- "BannerArea", the body's elements in "Canvas" (inside the ScrollBox "Body"), the key hints in "HintLeft" /
-- "HintRight" (core draws no BACK button of its own then). A row's name m<n>.nm and version m<n>.vr are texts of the
-- row; BROWSE's description and state sit in m<n>.tx.
local function mainList() local _, c = screenOf("main") return childTagged(c, "list") end
local function rowW(n) return childTagged(prop(mainList(), "VBox"), "m" .. n) end
local function cell(n, part)
    if part == "act" then part = "nm" end -- story 16: no action button in a row; its stop is the name
    return childTagged(prop(rowW(n), "HBox"), "m" .. n .. "." .. part)
end
-- Story 16: every visible row of the list is 38 units high. Measured in Slate (layout) units with the widget's desired
-- size, as core's listsel scenario does (LSROWH): the viewport scale is not the canvas scale, so desktop pixels over it
-- are 1.5 x too big in the VM (rows read 57). The pixel height over the viewport scale is logged beside it.
local function rowHeights(id, tab)
    local sc = scale()
    do -- the scale it used, and the card it is derived from: the card is 1500 units wide at core's default
        local _, c = screenOf("main")
        local cr = c and absR(prop(screenOf("main"), "Card"))
        say("ROWH scale=%.3f (GetViewportScale); card %.1f desktop px = %.1f units at that scale (want 1500)", sc, cr and (cr.r - cr.l) or -1, cr and (cr.r - cr.l) / sc or -1)
    end
    local bad, n = {}, 0
    for k = 1, 256 do
        local rw = rowW(k)
        if not rw then break end
        if visOf(rw) ~= VIS_COLLAPSED and visOf(rw) ~= VIS_HIDDEN then
            local h = try(function() rw:ForceLayoutPrepass() return rw:GetDesiredSize().Y end) or -1
            local rr = absR(rw)
            n = n + 1
            say("ROWH %s m%d desired=%.1f px/scale=%.1f", tab, k, h, rr and (rr.b - rr.t) / sc or -1)
            if math.abs(h - 38) > 1.0 then bad[#bad + 1] = string.format("m%d=%.1f", k, h) end
        end
    end
    check(n > 0 and #bad == 0, "%s every %s row is 38 units high (%d rows; off: %s)", id, tab, n, #bad > 0 and table.concat(bad, ",") or "none")
end
local function rowText(n, part)
    if part == "nm" or part == "vr" then return cell(n, part) end
    return childTagged(prop(cell(n, "tx"), "VBox"), "m" .. n .. "." .. part)
end
-- A panel window's title (its TitleBlock's Title, as drawn: upper case) and whether its title block is shown.
local function panelTitle(id) local s = screenOf(id) return s and try(function() return prop(s, "Title"):GetText():ToString() end) end
local function titleShown(id) local s = screenOf(id) local tb = s and prop(s, "TitleBlock") return tb ~= nil and visOf(tb) ~= VIS_COLLAPSED and visOf(tb) ~= VIS_HIDDEN end
-- An element in a panel window's area: "tabs" (TabRow) or "banner" (BannerArea).
local function areaEl(win, area, id) local s = screenOf(win) return childTagged(prop(s, area == "tabs" and "TabRow" or "BannerArea"), id) end
-- A panel window's B BACK in its hint bar (bar: the hint bar's id).
local function hintBackOf(win, bar) local s = screenOf(win) return childTagged(prop(s, "HintRight"), "#hint:" .. bar .. ":back") end
-- Whether a panel window's body scrolls (its content taller than the body: the ScrollBox's end offset above 0).
local function bodyScrolls(win)
    local s = screenOf(win)
    local b = s and prop(s, "Body")
    local e = b and try(function() return b:GetScrollOffsetOfEnd() end)
    return type(e) == "number" and e > 0.5, e
end
local function choiceText(w) return try(function() return w.Value:GetText():ToString() end) end -- a choice's value
-- A core button's label (WBP_<Core>Button's TextBlock "Label").
local function labelOf(w) local l = prop(w, "Label") return l and try(function() return l:GetText():ToString() end) end
-- Core story 39 (0.15.4): the focus chip on a row control (a core button widget: its Btn). of(w) -> on, what: on when
-- Btn's Normal brush is an instance of M_NN_CinematicSelection in the chip's base colour (core's theme, read in this
-- state; core 0.15.5, story 41: light blue #6dd5ed, its linear value theme.game.focusChipColor) and Btn's render scale is above 1 (the chip reaches past the icon; Content is scaled back, < 1).
local CHIP = {}
function CHIP.base()
    local b = { r = 0.1529, g = 0.6654, b = 0.8469 } -- core 0.15.5's theme.game.focusChipColors.CinematicBaseColor (#6dd5ed, linear)
    local okT, th = pcall(require, CORE:lower() .. ".ui.theme")
    if okT and type(th) == "table" and th.game and th.game.focusChipColors then b = th.game.focusChipColors.CinematicBaseColor end
    return b
end
-- UI design system story 1 (core 0.41.0): Mod Manager's windows name no theme, so they are core's nightmare, which
-- draws no focus chip (alpha 0): keyboard and pad focus is the control's own focus look, the game's selection material
-- itself (M_NN_CinematicSelection, a Material, not an instance) as Btn's Normal brush, at render scale 1 (the driver
-- reads it from the widget: core's theme module isn't on its package path). Story 4 moves Mod Manager to nucleus.
-- The chip as core story 39 draws it (a MaterialInstanceDynamic of the selection in the chip's base colour, Btn scaled up).
function CHIP.isChip(w)
    local base = CHIP.base()
    local b = prop(w, "Btn")
    local mi = try(function() return b.WidgetStyle.Normal.ResourceObject end)
    local cls, par = cname(mi), (v(mi) and try(function() return mi.Parent:GetFName():ToString() end)) or "?"
    local c = v(mi) and try(function() return mi:K2_GetVectorParameterValue(FName("CinematicBaseColor")) end)
    local cr, cg, cb = try(function() return c.R end), try(function() return c.G end), try(function() return c.B end)
    local sb = try(function() return b.RenderTransform.Scale.X end)
    local sc = try(function() return prop(w, "Content").RenderTransform.Scale.X end)
    local near = function(x, y) return type(x) == "number" and math.abs(x - y) < 0.002 end
    local on = cls == "MaterialInstanceDynamic" and par == "M_NN_CinematicSelection"
        and near(cr, base.r) and near(cg, base.g) and near(cb, base.b)
        and type(sb) == "number" and sb > 1.01 and type(sc) == "number" and sc < 0.99
    return on, string.format("%s parent %s base %s,%s,%s scale %s content %s", cls, par, tostring(cr), tostring(cg), tostring(cb), tostring(sb), tostring(sc))
end
-- UI design system story 4: Mod Manager's windows are nucleus, whose focus chip is flat: Btn's Normal brush has no
-- resource and is tinted the polar-night accent (#6dd5ed, core's N_ACCENT in lua/pkg/ui/theme.lua; red #d0443a is only for errors). The accent's linear value, from its hex the
-- way core's theme.srgb works it out (read from the widget: core's theme module isn't on this state's path).
local function lin(c) c = c / 255 if c <= 0.04045 then return c / 12.92 end return ((c + 0.055) / 1.055) ^ 2.4 end
CHIP.ACCENT = { r = lin(0x6d), g = lin(0xd5), b = lin(0xed) } -- #6dd5ed, core N_ACCENT
function CHIP.isFlat(w)
    local b = prop(w, "Btn")
    local mo = try(function() return b.WidgetStyle.Normal.ResourceObject end)
    local c = try(function() return b.WidgetStyle.Normal.TintColor.SpecifiedColor end)
    local cr, cg, cb, ca = try(function() return c.R end), try(function() return c.G end), try(function() return c.B end), try(function() return c.A end)
    local near = function(x, y) return type(x) == "number" and math.abs(x - y) < 0.01 end
    local on = not v(mo) and near(cr, CHIP.ACCENT.r) and near(cg, CHIP.ACCENT.g) and near(cb, CHIP.ACCENT.b) and near(ca, 1)
    return on, string.format("flat %s,%s,%s,%s resource %s", tostring(cr), tostring(cg), tostring(cb), tostring(ca), cname(mo))
end
-- UI design system story 8 (core 0.41.0): a labelled nucleus button shows keyboard and pad focus as its own focused
-- state (core's StyleFlat), no chip: Btn's Normal brush a RoundedBox (DrawAs 4) with no resource, its outline the accent,
-- 2 units wide (the unfocused state's outline is the 1-unit divider).
function CHIP.isFrame(w)
    local b = prop(w, "Btn")
    local n = try(function() return b.WidgetStyle.Normal end)
    local draw = n and try(function() return n.DrawAs end)
    local mo = n and try(function() return n.ResourceObject end)
    local c = n and try(function() return n.OutlineSettings.Color.SpecifiedColor end)
    local cr, cg, cb = try(function() return c.R end), try(function() return c.G end), try(function() return c.B end)
    local ow = n and try(function() return n.OutlineSettings.Width end)
    local near = function(x, y) return type(x) == "number" and math.abs(x - y) < 0.01 end
    -- ds story 22: the focus frame is a rounded outline at least 2 wide with no resource; its colour is the theme's (not pinned here)
    local on = draw == 4 and not v(mo) and type(ow) == "number" and ow >= 1.99
    return on, string.format("frame draw %s outline %s,%s,%s width %s", tostring(draw), tostring(cr), tostring(cg), tostring(cb), tostring(ow))
end
-- of(w) -> on, what: the focus look a focused row control shows with keys: core story 39's chip, nucleus's flat chip in
-- the accent (story 4; a checkbox still), the focused state's accent frame (story 8: a labelled button), or (core
-- 0.41.0's nightmare) the game's selection material as the face, unscaled.
function CHIP.of(w)
    local chip, what = CHIP.isChip(w)
    if chip then return true, what end
    local flat, fwhat = CHIP.isFlat(w)
    if flat then return true, fwhat end
    local frame, rwhat = CHIP.isFrame(w)
    if frame then return true, rwhat end
    local b = prop(w, "Btn")
    local mo = try(function() return b.WidgetStyle.Normal.ResourceObject end)
    local cls, name = cname(mo), (v(mo) and try(function() return mo:GetFName():ToString() end)) or "?"
    local sb = try(function() return b.RenderTransform.Scale.X end)
    local on = cls == "Material" and name == "M_NN_CinematicSelection" and (type(sb) ~= "number" or sb <= 1.01)
    return on, string.format("the selection look: %s %s scale %s (chip: %s; %s)", cls, name, tostring(sb), what, rwhat)
end
function CHIP.hasFocus(w) local b = prop(w, "Btn") return b ~= nil and try(function() return b:HasKeyboardFocus() end) == true end
-- Core story 53: mark(n) -> ok, what: row n's name (a faceless button) holds the keyboard focus and draws no chip and no
-- frame; the row shows Polar Night's band (rowFocus, #22262a) and its accent bar (SelBar shown).
CHIP.BAND = { r = lin(0x22), g = lin(0x26), b = lin(0x2a) }
function CHIP.mark(n)
    local name, row = n and cell(n, "nm"), n and rowW(n)
    local on, what = CHIP.of(name)
    local c = try(function() return row.Background.BrushColor end)
    local cr, cg, cb = try(function() return c.R end), try(function() return c.G end), try(function() return c.B end)
    local near = function(x, y) return type(x) == "number" and math.abs(x - y) < 0.002 end
    local band = near(cr, CHIP.BAND.r) and near(cg, CHIP.BAND.g) and near(cb, CHIP.BAND.b)
    local bar = try(function() return prop(row, "SelBar"):GetVisibility() end)
    local focus = CHIP.hasFocus(name)
    return focus and not on and band and bar == 3, string.format("focus %s, mark on the name %s (%s), band %s,%s,%s, bar visibility %s",
        tostring(focus), tostring(on), what, tostring(cr), tostring(cg), tostring(cb), tostring(bar))
end
-- UI design system story 29: CBFACE(w, state) -> ratio, what: the WCAG contrast of a core checkbox's Icon colour
-- (Image ColorAndOpacity, linear) on Btn's brush tint for the state ("Normal" | "Hovered"; core's SetColors puts the
-- face there), each composited over the nucleus panel (#17191b, linear) the card draws under it. nil when unreadable.
local CB_PANEL = { r = lin(0x17), g = lin(0x19), b = lin(0x1b) }
local function CBFACE(w, state)
    local function rgba(c)
        local r, g, b, a = try(function() return c.R end), try(function() return c.G end), try(function() return c.B end), try(function() return c.A end)
        if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" or type(a) ~= "number" then return nil end
        return { r = r, g = g, b = b, a = a }
    end
    local function over(a, u) return { r = a.r * a.a + u.r * (1 - a.a), g = a.g * a.a + u.g * (1 - a.a), b = a.b * a.a + u.b * (1 - a.a) } end
    local function lum(c) return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b end
    local ic, b = w and prop(w, "Icon"), w and prop(w, "Btn")
    local icon = v(ic) and rgba(try(function() return ic.ColorAndOpacity end))
    local face = v(b) and rgba(try(function() return b.WidgetStyle[state].TintColor.SpecifiedColor end))
    if not (icon and face) then return nil, string.format("icon %s face %s unreadable", tostring(icon ~= nil), tostring(face ~= nil)) end
    local under = over(face, CB_PANEL)
    local top = over(icon, under)
    local la, lb = lum(top), lum(under)
    if la < lb then la, lb = lb, la end
    local ratio = (la + 0.05) / (lb + 0.05)
    return ratio, string.format("%.2f:1 (icon %.3f,%.3f,%.3f,%.2f on %s face %.3f,%.3f,%.3f,%.2f)", ratio, icon.r, icon.g, icon.b, icon.a,
        state, face.r, face.g, face.b, face.a)
end
-- Core story 42 (0.17.1): the dark box behind a chipped checkbox's icon (core's button widget's IconBack). back(w) ->
-- ok, what: ok when IconBack is shown (HitTestInvisible, 3) in core's theme.game.focusChipBack (read in this state;
-- core 0.17.1: the panel's dark, linear 0.0052, 0.0070, 0.0091) and not in the chip's colour, and the Icon itself is
-- not drawn in the chip's ink (theme.game.focusChipInk: the ink tinted the tick before 0.17.1).
function CHIP.back(w)
    local want = { r = 0.0052, g = 0.0070, b = 0.0091, a = 1 } -- core 0.17.1's theme.game.focusChipBack
    local ink = { r = 0.0052, g = 0.0070, b = 0.0091 } -- core 0.15.5's theme.game.focusChipInk
    local okT, th = pcall(require, CORE:lower() .. ".ui.theme")
    if okT and type(th) == "table" and th.game and th.game.focusChipBack then want = th.game.focusChipBack end
    if okT and type(th) == "table" and th.game and th.game.focusChipInk then ink = th.game.focusChipInk end
    local ic = prop(w, "Icon")
    local icc = v(ic) and try(function() return ic.ColorAndOpacity end)
    local ir, ig, ibl, ia = try(function() return icc.R end), try(function() return icc.G end), try(function() return icc.B end), try(function() return icc.A end)
    local chip = CHIP.base()
    local ib = prop(w, "IconBack")
    local vis = v(ib) and try(function() return ib:GetVisibility() end)
    local c = v(ib) and try(function() return ib.ColorAndOpacity end)
    local cr, cg, cb, ca = try(function() return c.R end), try(function() return c.G end), try(function() return c.B end), try(function() return c.A end)
    local near = function(x, y) return type(x) == "number" and math.abs(x - y) < 0.002 end
    local ok = vis == 3 and near(cr, want.r) and near(cg, want.g) and near(cb, want.b) and near(ca, want.a)
        and not (near(cr, chip.r) and near(cg, chip.g) and near(cb, chip.b))
        and type(ir) == "number" and not (near(ir, ink.r) and near(ig, ink.g) and near(ibl, ink.b))
    return ok, string.format("IconBack %s visibility %s colour %s,%s,%s,%s; icon %s,%s,%s,%s", tostring(v(ib)), tostring(vis), tostring(cr), tostring(cg), tostring(cb), tostring(ca),
        tostring(ir), tostring(ig), tostring(ibl), tostring(ia))
end
local function cfgText(part)
    if part == "title" then return panelTitle("configure") end -- story 4: the panel's title (the mod's name)
    local _, c = screenOf("configure")
    return textOf(childTagged(c, "cfg." .. part))
end
-- Story 6: the main window's own elements (banner, msg), Configure's, and its settings rows (s<i>.<part>).
local function mainEl(id) local _, c = screenOf("main") return childTagged(c, id) end
-- v2 story 9: an element of a row placed on the main window (tabs, flt, foot, prompt), the details panel's texts and
-- its actions; RESTART NOW and REFRESH are in the footer row.
local function winRowEl(rowId, id) return childTagged(prop(mainEl(rowId), "HBox"), id) end
-- story 4: the details panel's name and version line sit in dp.hd's vertical panel dp.hx; a caption / value row's
-- value is dp.<x>.v
local function dpEl(id)
    if id == "dp.title" or id == "dp.ver" then
        local hd = childTagged(prop(mainEl("dp"), "VBox"), "dp.hd")
        return childTagged(prop(childTagged(prop(hd, "HBox"), "dp.hx"), "VBox"), id)
    end
    return childTagged(prop(mainEl("dp"), "VBox"), id)
end
local function dpVal(id) return childTagged(prop(dpEl(id), "HBox"), id .. ".v") end
local function dpAct(id)
    return childTagged(prop(dpEl("dp.acts"), "HBox"), id) or childTagged(prop(dpEl("dp.acts2"), "HBox"), id) -- UNINSTALL: its own row
end
local function footEl(id) return winRowEl("foot", id) end
-- v2 story 26: the footer has no QUIT GAME button (none by id, none with that label).
local function noQuitButton()
    local box = prop(mainEl("foot"), "HBox")
    local n = box and math.tointeger(tonumber(try(function() return box:GetChildrenCount() end)))
    if not n then return false end
    for i = 0, math.min(n, 64) - 1 do
        local c = try(function() return box:GetChildAt(i) end)
        if v(c) and labelOf(c) == "QUIT GAME" then return false end
    end
    return footEl("quit") == nil
end
local function tabEl(t) return childTagged(prop(areaEl("main", "tabs", "tabs"), "HBox"), "#tab:tabs:" .. t) end
-- story 4: the paused notice (core's notice in the banner area), its text and its RESUME MODS
local function pzEl() return areaEl("main", "banner", "pz") end
local function pzText() return textOf(pzEl()) end
local function pzAction() return childTagged(prop(pzEl(), "Action"), "#notice:pz") end
-- v2 story 13: a tab's badge text, the info row's texts, the hint bar's items, the card's rectangle.
local function tabBadge(t)
    local b = prop(tabEl(t), "Badge")
    local vis = visOf(b)
    if not b or vis == VIS_COLLAPSED or vis == VIS_HIDDEN then return "" end
    return try(function() return b:GetText():ToString() end) or ""
end
local function hintEl(i, slot) local s = screenOf("main") return childTagged(prop(s, "HintLeft"), string.format("#hint:hints:%d:%d", i, slot or 1)) end
local function hintBack() return hintBackOf("main", "hints") end
local function cfgHintBack() return hintBackOf("configure", "cfg.hints") end
local function cardRect() local s = screenOf("main") return absR(prop(s, "Card")) end
local function sameRect(a, b) return a ~= nil and b ~= nil and math.abs(a.l - b.l) <= 1 and math.abs(a.t - b.t) <= 1 and math.abs(a.r - b.r) <= 1 and math.abs(a.b - b.b) <= 1 end
-- The pending text on the message line (v2 story 13: no banner of its own).
local BANNER = "Changes apply after a restart."
local function fltEl(id) return winRowEl("flt", id) end
local function hasKeyFocus(w) local b = prop(w, "Btn") return b ~= nil and try(function() return b:HasKeyboardFocus() end) == true end
-- Story 16: a row holds the keyboard focus on its name (its stop) or on its box (reached with Left from the name).
local function rowHeld(k) return hasKeyFocus(cell(k, "nm")) or hasKeyFocus(cell(k, "cb")) end
local function cfgEl(part) local _, c = screenOf("configure") return childTagged(c, "cfg." .. part) end
local function setRow(i) return childTagged(prop(cfgEl("list"), "VBox"), "s" .. i) end
local function setCell(i, part) return childTagged(prop(setRow(i), "HBox"), "s" .. i .. "." .. part) end
-- The files the Mod Manager writes, read back (relative to ue4ss/Mods; read only).
local MODS_DIR = scriptDir:match("^(.*)[/\\][^/\\]+[/\\][Ss]cripts$") or "."
local STATE_REL = "ModManager\\state.json"
local function readFile(rel)
    local f = io.open(MODS_DIR .. "\\" .. rel, "rb")
    if not f then return nil end
    local s = f:read("a")
    f:close()
    return s
end
-- Whether a file under ue4ss\Mods exists (opened and closed, nothing read).
local function exists(rel)
    local f = io.open(MODS_DIR .. "\\" .. rel, "rb")
    if not f then return false end
    f:close()
    return true
end

-- The Mod Manager's own log lines, read back from UE4SS.log next to Mods (the menu spike's way).
local LOG_FILE = MODS_DIR .. "\\..\\UE4SS.log"
local function logCount(plain)
    local f = io.open(LOG_FILE, "rb")
    if not f then return nil end
    local s = f:read("a") or ""
    f:close()
    local n, i = 0, 1
    while true do
        local a, b = s:find(plain, i, true)
        if not a then break end
        n, i = n + 1, b + 1
    end
    return n
end
local function texOf(img) return try(function() local o = img.Brush.ResourceObject if v(o) then return fname(o) end return "none" end) or "?" end
-- UI design system story 4: Configure's custom-value marker on setting row i: our texture drawn (not none, not core's
-- warning placeholder for a file it could not show)
local function markShown(img) local t = texOf(img) return t ~= "none" and t ~= "?" and t ~= "T_Warning" end
local function shownW(w) local s = visOf(w) return v(w) and s ~= VIS_COLLAPSED and s ~= VIS_HIDDEN end
-- Core's confirm ("#confirm", Nucleus 0.41.0): every Mod Manager confirm since v2 story 23.
local CONF = {}
function CONF.isOpen() return screenOf("#confirm") ~= nil end
function CONF.text(part) local _, c = screenOf("#confirm") return c and textOf(childTagged(c, "#confirm:" .. part)) end
function CONF.btn(which) -- "ok" or "cancel"
    local _, c = screenOf("#confirm")
    local row = c and childTagged(c, "#confirm:btns")
    local box = row and (prop(row, "HBox") or row)
    return box and childTagged(box, "#confirm:" .. which)
end
-- The buttons (CANCEL left of the action), the focus on CANCEL and core's key hints (ENTER CHOOSE, ESC CANCEL).
function CONF.look(name, action)
    local cancel, ok = CONF.btn("cancel"), CONF.btn("ok")
    local rc, ro = absR(cancel), absR(ok)
    local cl, ol = string.upper(tostring(cancel and labelOf(cancel))), string.upper(tostring(ok and labelOf(ok)))
    check(shownW(cancel) and shownW(ok) and cl == "CANCEL" and ol == action and rc ~= nil and ro ~= nil and rc.r <= ro.l + 0.5,
        "%sBTNS CANCEL left of %s (%s %s, %s %s)", name, action, cl, rs(rc), ol, rs(ro))
    check(cancel ~= nil and hasKeyFocus(cancel), "%sFOCUS the focus is on CANCEL", name)
    local s = screenOf("#confirm")
    local function unchip(t) return (tostring(t):gsub("^%[[^%]]*%] ", "")) end
    local choose, choiceShown = "", false
    for slot = 1, 3 do -- the label sits in the last of the item's key-glyph slots
        local w = s and childTagged(prop(s, "HintLeft"), string.format("#hint:#corebar:#confirm:1:%d", slot))
        local l = w and labelOf(w)
        if l and l ~= "" then choose, choiceShown = unchip(l), shownW(w) break end
    end
    local back = s and childTagged(prop(s, "HintRight"), "#hint:#corebar:#confirm:back")
    local bl = back and unchip(labelOf(back))
    check(choiceShown and choose == "CHOOSE" and shownW(back) and bl == "CANCEL", "%sHINTS the key hints ENTER %s, ESC %s", name, choose, tostring(bl))
end
local function tipOf(w) return try(function() return w.ToolTipText:ToString() end) end
local function near4(c, want) return c ~= nil and math.abs(c.R - want[1]) < 0.01 and math.abs(c.G - want[2]) < 0.01 and math.abs(c.B - want[3]) < 0.01 and math.abs(c.A - want[4]) < 0.01 end
-- v2 story 9: one row as drawn: name and version (m<n>.nm "<name>  <version>"), its state (m<n>.sub before " · "),
-- toggle (off when the state reads OFF, else on; the panel says lock and the box: panelOf), its button's label
-- (m<n>.act), the warning image (m<n>.w: warning | restart, else -) with its tooltip, and its rectangle. status is how
-- many warning images show (0 or 1: one per row now).
-- v2 story 13: on INSTALLED the state is the state column's word (m<n>.sw), flag the flag's word (m<n>.ft) and icons its
-- icon (m<n>.fi); on BROWSE the state is m<n>.sub's and icons the warning image's (m<n>.w). desc: m<n>.ds shows.
-- UI design system story 4: the name (m<n>.nm, cut with an ellipsis past 32 characters) and the version (m<n>.vr) are
-- two texts; a change waiting for a restart (ON / OFF AFTER RESTART: the state column, no flag) reads as the restart
-- icon, its tip the state word.
local OFF_WORDS = { Off = true, ["Off after restart"] = true, Paused = true }
-- Story 16: a row has no button; its main action (the panel's first of INSTALL / UPDATE, DETAILS, CONFIGURE for it) from
-- what the row shows, as rows.lua's action decides: an update flag or state UPDATE, NOT INSTALLED / NOT VERIFIED INSTALL,
-- a revoked flag with no fix or a change staged DETAILS, else CONFIGURE.
local function rowAction(inst, state, flag)
    local st = tostring(state):lower()
    if inst then
        if flag == "Update" then return "UPDATE" end
        if flag == "Revoked" or flag == "After restart" then return "DETAILS" end
        return "CONFIGURE"
    end
    if st:find("^not installed") or st:find("^not verified") then return "INSTALL" end
    if st:find("^update") then return "UPDATE" end
    if st:find("^installed") or st:find("^off") then return "CONFIGURE" end
    return "DETAILS"
end
local function readRow(n)
    local r = rowW(n)
    if not r or visOf(r) == VIS_COLLAPSED or visOf(r) == VIS_HIDDEN then return nil end
    local name, ver = labelOf(rowText(n, "nm")) or "?", textOf(rowText(n, "vr")) or "?"
    local sw, ft = cell(n, "sw"), cell(n, "ft")
    local inst = shownW(sw)
    local state, flag, img
    if inst then
        state = textOf(sw) or "?"
        flag = shownW(ft) and (textOf(ft) or "?") or "-"
        img = shownW(cell(n, "fi")) and prop(cell(n, "fi"), "Img") or nil
    else
        local sub = textOf(rowText(n, "sub")) or "?"
        state = sub:gsub(" \u{B7} .*$", "")
        flag = "-"
        img = prop(cell(n, "w"), "Img")
    end
    local kind = img and STATUS_TEX[texOf(img)] or nil
    local tips = {}
    if kind then tips[1] = tipOf(img) or "" end
    if not kind and inst and state:upper():find("AFTER RESTART$") then kind, tips[1] = "restart", state end
    return { n = n, name = name, ver = ver, state = state, toggle = OFF_WORDS[state] and "off" or "on", act = rowAction(inst, state, flag),
        status = kind and 1 or 0, icons = kind or "-", tips = tips, rect = absR(r), flag = flag, installed = inst,
        mark = inst and texOf(prop(cell(n, "sm"), "Img")) or nil, desc = shownW(cell(n, "tx")) and shownW(rowText(n, "ds")) }
end
local function readRows()
    local rows = {}
    for n = 1, 256 do
        if not rowW(n) then break end
        local r = readRow(n)
        if r then rows[#rows + 1] = r end
    end
    return rows
end
local function sig(rows)
    local t = {}
    for i, r in ipairs(rows) do t[i] = string.format("%s|%s|%s|%s|%d|%s", r.name, r.ver, r.state, r.act, r.status, r.icons) end
    return table.concat(t, "\n")
end
-- Story 12's scope words (Scripts/strings.lua, en) -> the scope key, for the panel's WHO NEEDS IT line.
local SCOPE_OF_WORDS = {
    ["Host Only - Only the host needs it; players who join don't"] = "host",
    ["Just You - Works on its own, whether you host or join"] = "client",
    ["Host, Players Optional - The host needs it; players who have it get more"] = "host-plus",
    ["Host and Players - The host and every player need it"] = "both",
    ["Unknown - This mod doesn't say where it runs"] = "unknown",
}
-- The details panel as drawn: its title, toggle (lock when TURN OFF / ON isn't shown, else on or off by its label), box
-- (live, fixed when disabled, none for the lock), who (the WHO NEEDS IT words) and scope (their key), and whether its
-- CONFIGURE, INSTALL / UPDATE and UNINSTALL show.
local function panelOf()
    local tog = dpAct("dp.tog")
    local toggle, box = "lock", "none"
    if shownW(tog) then
        local l = labelOf(tog)
        toggle = l == "TURN OFF" and "on" or (l == "TURN ON" and "off" or tostring(l))
        local en = try(function() return prop(tog, "Btn"):GetIsEnabled() end)
        local op = try(function() return tog:GetRenderOpacity() end) or 1
        box = (en == false or op < 0.9) and "fixed" or "live"
    end
    local who = shownW(dpEl("dp.who")) and textOf(dpVal("dp.who")) or "?" -- story 4: WHO NEEDS IT's value, its own text
    return { title = textOf(dpEl("dp.title")), toggle = toggle, box = box, who = who, scope = SCOPE_OF_WORDS[who] or "?",
        cfg = shownW(dpAct("dp.cfg")), inst = shownW(dpAct("dp.inst")) and labelOf(dpAct("dp.inst")) or nil, un = shownW(dpAct("dp.un")),
        none = shownW(dpEl("dp.none")), shown = shownW(mainEl("dp")) }
end

-- The entry: the column's button that isn't one of the template's buttons and reads MANAGE MODS.
-- Game update V8.3 story 7: the buttons are VerticalBox_104's children (V8.2.3) or sit in boxes nested in it (V8.3's
-- native groups: Border > VerticalBox (NN_SecondaryActions) > buttons). Core's rule (Nucleus lua/pkg/ui/common.lua
-- C.columnButtons), copied: the driver doesn't load core's internals. In display order; buttons are never entered; at
-- most MENU_NEST panels deep; at most 64 children per panel. Each button comes with its parent box and its index there.
local MENU_NEST = 2
local function column(mm) return prop(mm, "VerticalBox_104") end
local function buttonText(w) return try(function() return w.ButtonText:GetText():ToString() end) end
local function buttonsIn(col)
    local out = {}
    local function walk(w, depth)
        local n = try(function() return w:GetChildrenCount() end)
        n = math.tointeger(tonumber(n)) or 0
        for i = 0, math.min(n, 64) - 1 do
            local c = try(function() return w:GetChildAt(i) end)
            if v(c) then
                if cname(c) == "UI_Button_Master_C" then out[#out + 1] = { w = c, box = w, i = i }
                elseif depth < MENU_NEST then walk(c, depth + 1) end
            end
        end
    end
    if v(col) then walk(col, 0) end
    return out
end
-- (button, its parent box, its index in that box), or nil.
local function entryOf(mm)
    for _, b in ipairs(buttonsIn(column(mm))) do
        if not TEMPLATE[fname(b.w)] and buttonText(b.w) == ENTRY_LABEL then return b.w, b.box, b.i end
    end
    return nil
end
-- The entry and its neighbours in its own box (V8.2.3: the column; V8.3: NN_SecondaryActions), or nil.
local function entryPlace(mm)
    local e, box, i = entryOf(mm)
    if not e then return nil end
    return e, try(function() return box:GetChildAt(i - 1) end), try(function() return box:GetChildAt(i + 1) end)
end
-- The unit test (test/unit/driver_test.lua) reads these through a table it sets before loading the driver.
do
    local seam = rawget(_G, "MM_DRIVER_TEST")
    if type(seam) == "table" then seam.entryOf, seam.entryPlace, seam.buttonText = entryOf, entryPlace, buttonText end
end

-- ---------------------------------------------------------------- core story 35: the per-frame pop-in sampler
-- On each new MainMenu_C (its own NotifyOnNewObject; only the path is kept, nothing is called in the callback) a chain
-- of ExecuteInGameThreadAfterFrames(1) samples the menu every frame for at most 20 s, re-found with StaticFindObject
-- each time. A pop-in frame: the menu in the viewport, its opacity > 0.01, switcher page 0, Overlay_0 drawn and the
-- column's opacity > 0.01 while the column has no MANAGE MODS entry (what was painted the frame before); a frame in
-- the viewport without the entry where one of those can't be read is unreadable and counts against the menu. Per menu
-- it records the first frame the column's opacity is below 0.01 (core's hide), the first frame Overlay_0 is drawn and
-- the first frame with the entry. Once the entry is in a drawn column (or at the time-out): POPIN menu<k> ..., the
-- NOPOPIN menu<k> check (the entry seen in a drawn column, no pop-in frame, no unreadable one) and, for the returns
-- (menu2..), HIDDENFIRST menu<k> (the column hidden on or before the first frame Overlay_0 was drawn; menu1's entry can
-- come from entry() before any hide, so it is logged only). k counts menus that reached the viewport.
local MENU_PKG = "/Game/Graphics/MainMenu/MainMenu"
local MENU_CLASS = MENU_PKG .. ".MainMenu_C"
local POP = { n = 0, judged = {} }
local function opacityOf(w) local o = v(w) and try(function() return w:GetRenderOpacity() end) return type(o) == "number" and o or nil end
local function drawnVis(x) return x ~= VIS_COLLAPSED and x ~= VIS_HIDDEN end
local function sampleStart(path)
    local s = { path = path, k = nil, frames = 0, pop = 0, seen = 0, unread = 0, t0 = os.clock() }
    local function judge(why)
        if not s.k then say("POPIN skipped %s: never in the viewport (%s)", s.path:match("[^.]+$") or "?", why) return end
        local inDrawn = why == "entry in"
        say("POPIN menu%d frames=%d visible=%d pop=%d firstPop=%s unreadable=%d hidden=%s overlay=%s entry=%s (%s)", s.k, s.frames, s.seen, s.pop,
            tostring(s.firstPop), s.unread, tostring(s.firstHidden), tostring(s.firstOverlay), tostring(s.entryFrame), why)
        check(inDrawn and s.pop == 0 and s.unread == 0,
            "NOPOPIN menu%d no frame drew the column without the %s entry (%d of %d visible frames did, %d unreadable; entry in a drawn column: %s)",
            s.k, ENTRY_LABEL, s.pop, s.seen, s.unread, tostring(inDrawn))
        if s.k >= 2 then
            check(s.firstHidden ~= nil and s.firstOverlay ~= nil and s.firstHidden <= s.firstOverlay,
                "HIDDENFIRST menu%d the column was hidden (frame %s) on or before Overlay_0 was first drawn (frame %s)", s.k, tostring(s.firstHidden), tostring(s.firstOverlay))
        end
        POP.judged[s.k] = true
    end
    local sample
    sample = function()
        local okS, err = pcall(function()
            s.frames = s.frames + 1
            local mm = StaticFindObject(s.path)
            if not v(mm) then judge("menu gone") return end
            local inVp = try(function() return mm:IsInViewport() end)
            local page = try(function() return mm.WidgetTree.RootWidget:GetActiveWidgetIndex() end)
            local vb = column(mm)
            local mOp, cOp, ovVis = opacityOf(mm), opacityOf(vb), visOf(prop(mm, "Overlay_0"))
            if cOp and cOp < 0.01 and not s.firstHidden then s.firstHidden = s.frames end
            if ovVis ~= -1 and drawnVis(ovVis) and not s.firstOverlay then s.firstOverlay = s.frames end
            if inVp == true and not s.k then POP.n = POP.n + 1; s.k = POP.n end
            local has = entryOf(mm) ~= nil
            if has and not s.entryFrame then s.entryFrame = s.frames end
            if inVp == true then
                if type(page) ~= "number" or not mOp or not cOp or ovVis == -1 then
                    if not has then s.unread = s.unread + 1 end
                elseif mOp > 0.01 and page == 0 and drawnVis(ovVis) and cOp > 0.01 then
                    s.seen = s.seen + 1
                    if has then judge("entry in") return end
                    s.pop = s.pop + 1; s.firstPop = s.firstPop or s.frames
                end
            end
            if os.clock() - s.t0 > 20 then judge("time-out") return end
            ExecuteInGameThreadAfterFrames(1, sample)
        end)
        if not okS then check(false, "POPIN sampler for %s: %s", s.path:match("[^.]+$") or "?", firstLine(err)) end
    end
    local okA, errA = pcall(ExecuteInGameThreadAfterFrames, 1, sample)
    if not okA then check(false, "POPIN can't sample per frame: %s", firstLine(errA)) end
end
if SCENARIO == "screen" then
    local okN, errN = pcall(NotifyOnNewObject, MENU_CLASS, function(obj)
        local okP, path = pcall(function() return (obj:GetFullName():gsub("^%S+ ", "")) end)
        if okP and type(path) == "string" and not path:find("Default__", 1, true) and path:sub(1, #MENU_PKG + 1) ~= MENU_PKG .. "." then
            sampleStart(path)
        end
        return false
    end)
    if not okN then say("FAIL POPIN NotifyOnNewObject(%s): %s", MENU_CLASS, firstLine(errN)) end
end
local function popJudged(k) return function() return POP.judged[k] == true end end

-- ---------------------------------------------------------------- requests and steps
local seq = 0
local function request(cmd)
    seq = seq + 1
    local mine, line = seq, seq .. " " .. cmd
    -- The runner may hold the request file open for a moment: a failed open is retried on each wait tick.
    local written = false
    local function write()
        local f = io.open(REQ, "w")
        if f then f:write(line); f:close(); written = true end
    end
    write()
    return function()
        if not written then write() return false end
        local d = io.open(DONE, "r")
        if not d then return false end
        local s = d:read("*a"); d:close()
        return tonumber(s) == mine
    end
end
local function after(sec) local t = os.clock() + sec return function() return os.clock() >= t end end

-- The steps run one at a time on the game-thread loop (never in a coroutine: UE4SS calls no UFunction from one). A step
-- returns nothing, or a predicate to wait for (with a time limit; running out logs one FAIL TIMEOUT line). A running
-- step can add steps right after itself (nested), for parts that depend on what it read (one group per row).
local steps = {}
local idx = 0
local target -- where step() appends: the scenario's list, or a nested group being built
local function step(name, fn) local t = target or steps; t[#t + 1] = { name = name, fn = fn } end
local function nested(build)
    local saved = target
    target = {}
    build()
    local list = target
    target = saved
    for k, s in ipairs(list) do table.insert(steps, idx + k, s) end
end
local function waitFor(what, pred, sec) step("wait " .. what, function() return pred, sec, what end) end
local function settle(sec) step("settle", function() return after(sec), sec + 5, "settle" end) end
-- A real click at the centre of the widget finder() returns (re-found when the step runs), then 1.5 s.
local function clickOn(label, finder)
    step("click " .. label, function()
        local r = absR(finder())
        if not check(r ~= nil, "POINT %s has a point to click", label) then return end
        local x, y = center(r)
        say("CLICK %s at (%d,%d)", label, x, y)
        return request(string.format("click %d %d", x, y)), 40, "click " .. label
    end)
    settle(1.5)
end
-- A real click at a fraction (fx, fy) of the widget's rectangle (a slider's number box: its right part), then 1.5 s.
local function clickAt(label, finder, fx, fy)
    step("click " .. label, function()
        local r = absR(finder())
        if not check(r ~= nil, "POINT %s has a point to click", label) then return end
        local x, y = math.floor(r.l + (r.r - r.l) * fx + 0.5), math.floor(r.t + (r.b - r.t) * fy + 0.5)
        say("CLICK %s at (%d,%d)", label, x, y)
        return request(string.format("click %d %d", x, y)), 40, "click " .. label
    end)
    settle(1.5)
end
local function shot(label) step("shot " .. label, function() return request("shot " .. label), 30, "screenshot " .. label end) end
-- UI design system story 3 (Nucleus 0.41.0): a UI audit request for Mod Manager's open windows (core.ui reads the
-- shared variable on its UI tick and logs AUDIT <label> ... lines with Mod Manager's tag). Report only: check.ps1 doesn't
-- judge the lines (story 4 makes the audit pass); a core without the audit ignores the variable.
local auditSeq = 0
local function auditReq(label)
    step("audit " .. label, function()
        auditSeq = auditSeq + 1
        local v = string.format("%d %s %s", auditSeq, label, MOD)
        say("AUDITREQ %s", v)
        ModRef:SetSharedVariable(CORE:lower() .. ".ui.audit", v)
        return after(1.5), 6, "audit " .. label
    end)
end

local function travel(phase, map, options)
    step(phase .. ": travel", function()
        say("TRAVEL %s OpenLevel %s%s", phase, map, options ~= "" and ("?" .. options) or "")
        GS():OpenLevel(pc(), FName(map), true, options)
        return after(3), 8, "travel start"
    end)
end
local function waitWorld(phase, part, sec)
    step(phase .. ": world", function()
        return function()
            if worldName():find(part, 1, true) then say("WORLD %s %s", phase, worldName():match("/Game/[^ ]+") or "?") return true end
            return false
        end, sec, phase .. " world " .. part
    end)
end

-- The press-any-key screen takes keys only once it is up: wait for it, a moment, then Enter, again every 15 s until a
-- MainMenu_C exists (the menu spike's way; one early Enter was lost in the VM).
local function pastStartup()
    waitFor("startup screen", function() return liveOf("UI_Startup_C") ~= nil or menu() ~= nil end, 60)
    settle(2)
    step("startup Enter", function()
        if menu() then return end
        say("STARTUP Enter (1)")
        local done, deadline, tries = request("key ENTER"), os.clock() + 15, 1
        return function()
            if menu() then return true end
            if os.clock() > deadline and done() and tries < 4 then
                tries, deadline = tries + 1, os.clock() + 15
                say("STARTUP Enter (%d)", tries)
                done = request("key ENTER")
            end
            return false
        end, 75, "menu after Enter"
    end)
end

-- ---------------------------------------------------------------- the screen scenario
local R = { cfg = {} } -- what earlier steps read, for later ones
local finish -- the runner's (below); a scenario's last step calls it before the game menu's QUIT

-- v2 story 26: quitting goes through the game's own menu. Close the window (BACK), then a real click on the menu's
-- QUIT, the button below MANAGE MODS (it quits at once, no confirm).
local function closeForQuit()
    clickOn("the main window's BACK", hintBack)
    waitFor("main window closed", function() return screenOf("main") == nil end, 10)
    settle(1)
end
local function menuQuit()
    local mm = menu()
    if not mm then return nil end
    local _, _, below = entryPlace(mm)
    if below and fname(below) == "UI_Button_Master_3" then return absR(below) end
    return nil
end
local function clickQuit(r)
    local x, y = center(r)
    say("CLICK QUIT at (%d,%d)", x, y)
    request(string.format("click %d %d", x, y))
end
-- The end of a scenario: END, and after a PASS the game menu's QUIT: the game closes itself (run.ps1 waits for that).
-- Nothing runs after the last step.
local function endAndQuit()
    closeForQuit()
    step("end and quit", function()
        local r = menuQuit()
        check(r ~= nil, "QUITPOINT the game menu's QUIT has a point to click")
        local pass = S.failures == 0
        finish()
        if pass and r then clickQuit(r) end
    end)
end

local function entryChecks(phase)
    step(phase .. ": entry", function()
        local mm = menu()
        local e, above, below = entryPlace(mm)
        if not check(e ~= nil, "ENTRY %s the column has a %s entry", phase, ENTRY_LABEL) then return end
        say("ENTRY %s text=%s above=%s below=%s", phase, tostring(buttonText(e)), tostring(buttonText(above)), tostring(buttonText(below)))
        check(fname(above) == "UI_Button_Master_2" and fname(below) == "UI_Button_Master_3",
            "ENTRYPOS %s between OPTIONS (%s) and QUIT (%s)", phase, fname(above), fname(below))
        local opt = prop(mm, "UI_Button_Master_2")
        local es, os_ = prop(e, "Style"), prop(opt, "Style")
        local function font(b) return try(function() local f = b.ButtonText.Font return fname(f.FontObject) .. "/" .. tostring(f.Size) end) end
        check(es ~= nil and fname(es) == fname(os_) and font(e) == font(opt), "ENTRYLOOK %s style %s / %s font %s / %s (the options style)",
            phase, fname(es), fname(os_), tostring(font(e)), tostring(font(opt)))
    end)
end

local function openMain(phase)
    clickOn("entry " .. phase, function() return (entryOf(menu())) end)
    step("open " .. phase, function()
        return function() return screenOf("main") ~= nil and rowW(1) ~= nil end, 20, "main window " .. phase
    end)
    settle(2) -- textures and layout settle (core applies a missed texture on its next 500 ms tick)
    step("opened " .. phase, function()
        local _, c = screenOf("main")
        check(c ~= nil and rowW(1) ~= nil, "OPEN %s the MOD MANAGER window opened from the entry", phase)
        -- UI design system story 4: the panel's title (its TitleBlock, outside the card) and no title text in the body
        check(panelTitle("main") == "Mod Manager" and titleShown("main") and childTagged(c, "title") == nil,
            "TITLE %s the panel's title reads MOD MANAGER (%s), shown, none in the body", phase, tostring(panelTitle("main")))
    end)
end

-- Scrolls the list until row n is inside it (the wheel over the list), at most 10 times.
local function intoView(n, tries)
    tries = tries or 1
    step("view row " .. n, function()
        local rr, lr = absR(rowW(n)), absR(mainList())
        if rr and lr and rr.t >= lr.t - 1 and rr.b <= lr.b + 1 then return end
        if not lr or tries > 10 then check(false, "VIEW row %d can't be scrolled into the list (%s in %s)", n, rs(rr), rs(lr)) return end
        local x, y = center(lr)
        local done = request(string.format("wheel %d %d %d", x, y, (rr and rr.b > lr.b) and -3 or 3))
        nested(function() settle(1) intoView(n, tries + 1) end)
        return done, 30, "wheel"
    end)
end

-- Whether the panel's CONFIGURE is enabled (v2 story 27: disabled for a mod without settings), or nil when unreadable.
local function cfgEnabled()
    local b = prop(dpAct("dp.cfg"), "Btn")
    return b and try(function() return b:GetIsEnabled() end)
end
-- A row's Configure window (nOf: a function giving the row's index when the steps run): open it with the panel's
-- CONFIGURE and read it into R.cfg[n] (gear: lit when it lists settings, empty when it shows NO SETTINGS, else ?); it
-- stays open. A disabled CONFIGURE opens nothing: R.cfg[n] = { gear = "dim", off = true }.
local function configureOf(nOf, label)
    step("view " .. label, function()
        local n = nOf()
        if not check(n ~= nil, "CFGROW %s has a row", label) then return end
        nested(function() intoView(n) end)
    end)
    -- v2 story 9: the pointer onto the row (the details panel follows: R.panel[n]), then the panel's CONFIGURE
    step("hover " .. label, function()
        local n = nOf()
        local r = n and absR(rowText(n, "nm"))
        if not check(r ~= nil, "POINT %s's row has a point to hover", label) then return end
        local x, y = center(r)
        return request(string.format("click %d %d", x, y)), 40, "select " .. label
    end)
    settle(1)
    step("panel " .. label, function()
        local n = nOf()
        if n then R.panel = R.panel or {}; R.panel[n] = panelOf() end
    end)
    step("CONFIGURE? " .. label, function()
        local n = nOf()
        if shownW(dpAct("dp.cfg")) and cfgEnabled() == false then
            if n then R.cfg[n] = { gear = "dim", off = true } end
            return
        end
        nested(function()
    clickOn("CONFIGURE " .. label, function() return dpAct("dp.cfg") end)
    waitFor("Configure for " .. label, function() return screenOf("configure") ~= nil and cfgText("title") ~= nil end, 10)
    settle(0.5)
    -- UI design system story 4: Configure is a panel titled with the mod's name (no version, need, build or RUNS ON lines:
    -- the details panel's); the main window's title block is collapsed under it
    step("read Configure " .. label, function()
        local n = nOf()
        if n then
            R.cfg[n] = screenOf("configure") and { title = cfgText("title"), mainTitle = titleShown("main"),
                gone = cfgEl("ver") == nil and cfgEl("need") == nil and cfgEl("build") == nil and cfgEl("scope") == nil and cfgEl("p1") == nil,
                gear = shownW(cfgEl("none")) and "empty" or (shownW(cfgEl("list")) and "lit" or "?") } or nil
        end
    end)
        end)
    end)
end
-- Configure's B BACK (its hint bar's; story 4: a panel has no BACK button of core's own).
local function closeConfigure(label)
    clickOn("Configure's BACK " .. label, cfgHintBack)
    waitFor("Configure closed " .. label, function() return screenOf("configure") == nil end, 10)
end

local function buildScreen()
    -- 1. The menu and the entry.
    waitWorld("menu1", "NewMainMenu", 120)
    pastStartup()
    waitFor("the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
    waitFor("menu1 pop-in judged", popJudged(1), 30)
    settle(3)
    entryChecks("menu1")
    shot("mm-menu")

    -- (story 6 helpers, used from the first toggle on)
    -- (core's row reads its mod.json name, "Nucleus (Mod Core)": CORE names it)
    local function isCore(nm) return nm == CORE or tostring(nm):find("^" .. CORE .. " %(") ~= nil end
    local function rowNamed(name) for _, r in ipairs(readRows()) do if r.name == name or (name == CORE and isCore(r.name)) then return r end end end
    local function nOf(name) return function() local r = rowNamed(name) return r and r.n end end
    local function viewRow(nOfF, label)
        step("view " .. label, function() local n = nOfF() if n then nested(function() intoView(n) end) end end)
    end
    -- v2 story 9: the pointer onto a row (core's hover: the focus and the details panel follow it), then the panel's
    -- TURN OFF / TURN ON ("tg") or CONFIGURE ("cfg"); "panel" only moves the panel to the row.
    local DP = { tg = "dp.tog", cfg = "dp.cfg" }
    local function clickBox(name, part)
        viewRow(nOf(name), name .. "'s row")
        step("hover " .. name, function()
            local n = nOf(name)()
            local r = n and absR(rowText(n, "nm"))
            if not check(r ~= nil, "POINT %s's row has a point to hover", name) then return end
            local x, y = center(r)
            return request(string.format("click %d %d", x, y)), 40, "select " .. name
        end)
        settle(1)
        if DP[part] then clickOn(name .. "'s " .. DP[part], function() return dpAct(DP[part]) end) end
    end
    local function fileWait(what, rel, pred, sec)
        waitFor(what, function() local t = readFile(rel) return t ~= nil and pred(t) end, sec or 10)
    end
    -- pending: RESTART NOW (the dev copy has a restart mode) and the pending text, no message covering it
    local function pendingShown() return shownW(footEl("restart")) and textOf(mainEl("msg")) == BANNER end
    local function pendingHidden() return textOf(mainEl("msg")) ~= BANNER and not shownW(footEl("restart")) end
    local BASE, DEP = "Mod Manager Base", "Mod Manager Dep"

    -- 2. The rows, each one's Configure data, the long name's measure, a screenshot.
    openMain("first")
    -- Core story 39 (0.15.4): the window was opened by a mouse click on the entry, so the input mode is the mouse's: no
    -- row button or panel action shows the focus chip (CHIP open), shot mm-chip-open. CHIP.of(w): whether a core button
    -- inside a row (a list row's m<n>.act, the panel's actions row) shows the chip and what it shows.
    local PANEL_ACTS = { "dp.tog", "dp.inst", "dp.cfg", "dp.det", "dp.fg", "dp.un" }
    step("chip: open", function()
        local onAny, focused = nil, "none"
        for n = 1, 256 do
            if not rowW(n) then break end
            local w = cell(n, "act")
            if w and CHIP.isChip(w) then onAny = "m" .. n .. ".act" end
            if w and CHIP.hasFocus(w) then focused = "m" .. n .. ".act" end
        end
        for _, id in ipairs(PANEL_ACTS) do local w = dpAct(id) if w and CHIP.isChip(w) then onAny = id end end
        check(focused ~= "none" and onAny == nil, "CHIP open after a mouse click on the entry: focus on %s, no focus chip (%s)", focused, tostring(onAny))
    end)
    shot("mm-chip-open")
    -- One DOWN with the keyboard right after the first open, while the window's focus is still on its first line (row
    -- 1's button), then a shot of the focus: row 2's button, which core shows as a band across the whole row, and the
    -- details panel following it (v2 story 9). FOCUS only says where the keyboard focus is.
    step("focus: cursor away", function() return request("move 5 5"), 30, "cursor away" end)
    step("focus: DOWN", function()
        say("KEY DOWN")
        return request("key DOWN"), 30, "key DOWN"
    end)
    settle(1)
    local function focusRow()
        for n = 1, 256 do
            if not rowW(n) then break end
            if rowHeld(n) then return n end
        end
        return nil
    end
    local function focusPanel()
        for _, id in ipairs(PANEL_ACTS) do if hasKeyFocus(dpAct(id)) then return id end end
        return nil
    end
    step("focus: where", function()
        local at = focusRow()
        say("FOCUS after DOWN: %s (panel %s)", at and ("m" .. at .. ".act") or tostring(focusPanel() or (hasKeyFocus(hintBack()) and "BACK") or "none"),
            tostring(textOf(dpEl("dp.title"))))
    end)
    shot("mm-focus")
    -- 2a. Core story 39: the focus chip. Focus is on row 2's button (after the DOWN above): DOWN moves it to Base's row
    -- (row 3): its name button shows no chip and no frame, only the row's band and bar (CHIP tg), the panel's no chip; RIGHT moves it into the
    -- details panel (v2 story 9: the list's side panel; its first action, CONFIGURE): the panel's CONFIGURE shows the
    -- chip, the row's button doesn't (CHIP cfg); LEFT back to Base's row. A shot after each.
    do
        local function chipKey(key, label)
            step("chip: " .. key .. " " .. label, function()
                say("KEY %s (%s)", key, label)
                return request("key " .. key), 30, "key " .. key
            end)
            settle(1)
        end
        local function chipCheck(name, onOf, offOf, what)
            step("chip: " .. name, function()
                local r = rowNamed(BASE)
                local n = r and r.n
                local wOn, wOff = n and onOf(n), n and offOf(n)
                local chipA, whatA = CHIP.of(wOn)
                local chipB, whatB = CHIP.of(wOff)
                check(n ~= nil and CHIP.hasFocus(wOn) and chipA and not chipB,
                    "CHIP %s Base's row %s: the focused %s shows the focus chip (%s), the other doesn't (%s)", name, tostring(n), what, whatA, whatB)
            end)
        end
        -- direction A (v2 story 16): the row's stop is its name (the box before it is reached with Left): DOWN lands on the
        -- row (its name or its box, by column); RIGHT (once more from the box) to the name, then into the panel's first
        -- button (TURN OFF / ON for Base). CHIP tg: the row's name; CHIP cfg: the panel's first button.
        local function rowAct(n) return cell(n, "nm") end
        local function panelCfg() return dpAct("dp.tog") end
        chipKey("DOWN", "to Base's row")
        step("chip: onto Base's name", function()
            local r = rowNamed(BASE)
            local n = r and r.n
            if n and hasKeyFocus(cell(n, "cb")) then
                say("KEY RIGHT (the box has the focus: on to the name)")
                return request("key RIGHT"), 30, "key RIGHT"
            end
        end)
        settle(1)
        -- core story 53: the name has no face, so it shows no chip and no frame: the row's band and bar mark it
        step("chip: tg", function()
            local r = rowNamed(BASE)
            local n = r and r.n
            local good, what = CHIP.mark(n)
            local chipB, whatB = CHIP.of(panelCfg())
            check(good and not chipB, "CHIP tg Base's row %s: the focused row name shows no chip and no frame, the row its band and bar (%s), the panel's button nothing (%s)",
                tostring(n), what, whatB)
        end)
        shot("mm-chip-tg")
        chipKey("RIGHT", "into the details panel")
        chipCheck("cfg", panelCfg, rowAct, "panel TURN OFF")
        shot("mm-chip-cfg")
        chipKey("ESCAPE", "back to Base's row")
    end
    -- 2b. Story 11: the first toggle of the session, before any Configure (none may draw a restart mark first), so core's
    -- T_Restart texture is still cold when the toggle draws the first restart icon. In 0.2.0 that load ran inside the
    -- checkbox's click hook and froze the game (hand test 2026-11-17). Keyboard: DOWN until Dep's row holds the focus,
    -- RIGHT twice to the panel's TURN OFF (v2 story 9), ENTER (TGFIRST within 10 s of the key); then a mouse click turns
    -- it back on (TGFIRSTCLICK within 10 s). A freeze means no further line and no END: the run fails.
    local function depTg() return dpAct("dp.tog") end
    step("first: cold", function()
        R.txtFirst = readFile("mods.txt")
        local cold = true
        for _, r in ipairs(readRows()) do if r.icons:find("restart", 1, true) then cold = false end end
        check(cold and R.txtFirst ~= nil and R.txtFirst:find("ModManagerDep : 1", 1, true) ~= nil,
            "TGFIRSTCOLD no Configure opened yet, no restart icon shown, Dep on in mods.txt")
    end)
    -- ds story 22: a row now holds a checkbox before its button (story 16), so the focus is found by what the details panel
    -- shows: DOWN until it shows Dep, then RIGHT until the panel's TURN OFF holds the keyboard focus.
    local function toDep(tries)
        step("first: focus " .. tries, function()
            if textOf(dpEl("dp.title")) == DEP or tries > 10 then return end
            say("KEY DOWN (the panel shows %s, want %s)", tostring(textOf(dpEl("dp.title"))), DEP)
            local done = request("key DOWN")
            nested(function() settle(1) toDep(tries + 1) end)
            return done, 30, "key DOWN"
        end)
    end
    toDep(1)
    local function toTog(tries)
        step("first: RIGHT " .. tries, function()
            if hasKeyFocus(depTg()) or tries > 5 then return end
            say("KEY RIGHT (toward the panel's TURN OFF, %d)", tries)
            local done = request("key RIGHT")
            nested(function() settle(1) toTog(tries + 1) end)
            return done, 30, "key RIGHT"
        end)
    end
    toTog(1)
    step("first: focus", function()
        check(hasKeyFocus(depTg()) and textOf(dpEl("dp.title")) == DEP, "TGFIRSTFOCUS the panel's TURN OFF holds the keyboard focus, the panel shows %s (%s)",
            DEP, tostring(textOf(dpEl("dp.title"))))
    end)
    step("first: ENTER", function()
        say("KEY ENTER on Dep's TURN OFF (the first toggle)")
        R.firstAt = os.clock()
        return request("key ENTER"), 30, "key ENTER"
    end)
    fileWait("first toggle: Dep off in mods.txt", "mods.txt", function(t) return t:find("ModManagerDep : 0", 1, true) ~= nil end)
    waitFor("first toggle: the restart icon", function() local d = rowNamed(DEP) return d ~= nil and d.icons == "restart" and pendingShown() end, 5)
    step("first: judged", function()
        local sec = os.clock() - (R.firstAt or 0)
        local t = readFile("mods.txt")
        local d = rowNamed(DEP)
        check(sec <= 10 and t ~= nil and R.txtFirst ~= nil and t == (R.txtFirst:gsub("ModManagerDep : 1", "ModManagerDep : 0")) and d ~= nil and d.toggle == "off"
            and d.icons == "restart" and pendingShown(),
            "TGFIRST ENTER on Dep's TURN OFF: ': 0', state %s, icons %s, banner and RESTART NOW %s, %.1f s after the key (at most 10)",
            tostring(d and d.state), tostring(d and d.icons), tostring(pendingShown()), sec)
    end)
    -- 2c. Core story 42: ENTER keeps the focus chip on the panel's TURN OFF / TURN ON. CHIP enter1: focus, chip, Dep off
    -- (the button reads TURN ON); ENTER turns it on (mods.txt back to the session start's): CHIP enter2: focus, chip, on;
    -- ENTER turns it off again, so the mouse click below finds it as before.
    local function chipEnter(name, want)
        step("chip: " .. name, function()
            local d = rowNamed(DEP)
            local w = depTg()
            local on, what = CHIP.of(w)
            check(d ~= nil and CHIP.hasFocus(w) and on and d.toggle == want,
                "CHIP %s the panel's %s (Dep, row %s): focus %s, the focus chip (%s), Dep %s (want %s)", name, tostring(labelOf(w)), tostring(d and d.n),
                tostring(CHIP.hasFocus(w)), what, tostring(d and d.toggle), want)
        end)
    end
    local function enterDep(label)
        step("chip: ENTER " .. label, function()
            say("KEY ENTER on Dep's TURN OFF / ON (%s)", label)
            return request("key ENTER"), 30, "key ENTER"
        end)
    end
    -- CIPROBE: the CommonInput chain core's gamepad check relies on works under UE4SS (the native class found,
    -- GetLocalPlayerSubsystem(the local player controller, class) a valid subsystem, GetCurrentInputType a Lua number:
    -- 0 under the VM's keyboard input) and its simulated-click flag reads.
    step("chip: CommonInput probe", function()
        local cls = StaticFindObject("/Script/CommonInput.CommonInputSubsystem")
        local p = pc()
        local sub = v(cls) and v(p) and try(function()
            return StaticFindObject("/Script/Engine.Default__SubsystemBlueprintLibrary"):GetLocalPlayerSubsystem(p, cls)
        end) or nil
        local t = v(sub) and try(function() return sub:GetCurrentInputType() end)
        local sim = v(sub) and try(function() return sub.bIsGamepadSimulatedClick end)
        check(v(cls) and v(sub) and type(t) == "number" and type(sim) == "boolean", "CIPROBE class %s subsystem %s type %s (%s) simulated %s",
            tostring(v(cls)), tostring(v(sub)), tostring(t), type(t), tostring(sim))
    end)
    settle(1)
    chipEnter("enter1", "off")
    shot("mm-chip-enter-off")
    enterDep("back on")
    fileWait("chip: Dep on in mods.txt", "mods.txt", function(t) return t == R.txtFirst end)
    waitFor("chip: Dep on", function() local d = rowNamed(DEP) return d ~= nil and d.toggle == "on" and d.icons == "-" end, 5)
    settle(1)
    chipEnter("enter2", "on")
    shot("mm-chip-enter-on")
    enterDep("off again")
    fileWait("chip: Dep off in mods.txt", "mods.txt", function(t) return t:find("ModManagerDep : 0", 1, true) ~= nil end)
    waitFor("chip: Dep off", function() local d = rowNamed(DEP) return d ~= nil and d.toggle == "off" and d.icons == "restart" and pendingShown() end, 5)
    step("first: click start", function() R.firstClickAt = os.clock() end)
    clickOn("Dep's TURN ON (back on)", depTg)
    fileWait("first toggle: mods.txt back", "mods.txt", function(t) return t == R.txtFirst end)
    waitFor("first toggle: no icon", function() local d = rowNamed(DEP) return d ~= nil and d.icons == "-" and d.toggle == "on" and pendingHidden() end, 5)
    step("first: click judged", function()
        local sec = os.clock() - (R.firstClickAt or 0)
        local d = rowNamed(DEP)
        check(sec <= 10 and readFile("mods.txt") == R.txtFirst and d ~= nil and d.toggle == "on" and d.icons == "-" and pendingHidden(),
            "TGFIRSTCLICK a mouse click turns Dep back on: mods.txt as at the start, Dep %s, icons %s, banner hidden %s, %.1f s after the click (at most 10)",
            tostring(d and d.toggle), tostring(d and d.icons), tostring(pendingHidden()), sec)
    end)
    -- 2d. Story 16, ROWA: A on the selected row moves focus into the details panel, onto its first button (TURN OFF for
    -- Base), and B (Escape) returns to the same row. A click on Base's name selects it; ENTER then ESCAPE.
    do
        step("rowa: select", function()
            local n = nOf(BASE)()
            local r = n and absR(rowText(n, "nm"))
            if not check(r ~= nil, "POINT Base's row has a point to click") then return end
            local x, y = center(r)
            return request(string.format("click %d %d", x, y)), 40, "select Base"
        end)
        settle(1)
        step("rowa: ENTER", function() say("KEY ENTER on Base's selected row (into the panel)") return request("key ENTER"), 30, "key ENTER" end)
        settle(1)
        step("rowa: judged", function()
            local n = nOf(BASE)()
            check(n ~= nil and hasKeyFocus(dpAct("dp.tog")) and textOf(dpEl("dp.title")) == BASE and screenOf("configure") == nil,
                "ROWA A on Base's selected row moved focus to the panel's first button (%s), the panel shows %s, nothing ran",
                tostring(labelOf(dpAct("dp.tog"))), tostring(textOf(dpEl("dp.title"))))
        end)
        step("rowa: ESCAPE", function() say("KEY ESCAPE in the panel (back to Base's row)") return request("key ESCAPE"), 30, "key ESCAPE" end)
        settle(1)
        step("rowa: back", function()
            local n = nOf(BASE)()
            -- core returns to the row's first focusable: its box (Base is switchable) or its name
            check(n ~= nil and rowHeld(n) and not hasKeyFocus(dpAct("dp.tog")) and screenOf("main") ~= nil, "ROWAB B (Escape) in the panel returned focus to Base's row (box or name)")
        end)
        -- story 16: Left from the name reaches the row's box (RIGHT first when focus came back on the box)
        step("rowleft: onto the name", function()
            local n = nOf(BASE)()
            if n and hasKeyFocus(cell(n, "cb")) then return request("key RIGHT"), 30, "key RIGHT" end
        end)
        settle(1)
        step("rowleft: LEFT", function() say("KEY LEFT on Base's name (to its box)") return request("key LEFT"), 30, "key LEFT" end)
        settle(1)
        step("rowleft: judged", function()
            local n = nOf(BASE)()
            check(n ~= nil and hasKeyFocus(cell(n, "cb")) and not hasKeyFocus(cell(n, "nm")), "ROWLEFT Left from Base's name reached the row's box")
        end)
    end
    -- 2e. Story 17 (core's row click, design-language story 41): a real click on a row's tile (ROWTILE), version
    -- (ROWVER) or empty right part (ROWEMPTY) selects that row (the details panel follows); each on a row other than
    -- the selected one. ROWGAP: the selection bar clears the row's checkbox by at least 8 units. Shots mm-row-empty and
    -- mm-row-gap.
    do
        local RC = {}
        local function rowClick(id, name, part, pointOf)
            step("rowclick " .. id .. ": click", function()
                local d = rowNamed(name)
                RC.n = d and d.n
                RC.before = textOf(dpEl("dp.title"))
                local x, y = pointOf(RC.n)
                if not check(x ~= nil, "POINT %s %s's %s has a point to click", id, name, part) then RC.n = nil return end
                say("CLICK %s %s's %s at (%d,%d), the panel shows %s", id, name, part, x, y, tostring(RC.before))
                return request(string.format("click %d %d", x, y)), 40, "click " .. id
            end)
            settle(1)
            step("rowclick " .. id .. ": judged", function()
                local now = textOf(dpEl("dp.title"))
                local n = RC.n
                check(n ~= nil and RC.before ~= nil and RC.before ~= now and now == name,
                    "%s a click on %s's %s selected its row: the panel followed from %s to %s", id, name, part, tostring(RC.before), tostring(now))
            end)
        end
        rowClick("ROWTILE", DEP, "tile", function(n) local r = n and absR(cell(n, "ic")) if r then return center(r) end end)
        rowClick("ROWVER", BASE, "version", function(n) local r = n and absR(cell(n, "vr")) if r then return center(r) end end)
        rowClick("ROWEMPTY", DEP, "empty part", function(n)
            local rr, sr = n and absR(rowW(n)), n and absR(cell(n, "sp"))
            if not rr then return nil end
            local x = math.floor((sr and sr.r - 15 > sr.l) and sr.r - 15 or rr.r - 15)
            say("ROWEMPTY row rect %s, spacer rect %s, click x %d", rs(rr), rs(sr), x)
            return math.floor(x), math.floor((rr.t + rr.b) / 2 + 0.5)
        end)
        shot("mm-row-empty")
        step("ROWGAP", function()
            local n = RC.n
            local row = n and rowW(n)
            local sb = row and prop(row, "SelBar")
            local br, cb = sb and absR(sb), n and absR(cell(n, "cb"))
            local barW = br and (br.r - br.l) or 0
            local gap = (br and cb and barW > 0) and (cb.l - br.r) / (barW / 2) or nil -- in units: the bar is 2 units wide
            say("ROWGAP bar %s checkbox %s gap %s units", rs(br), rs(cb), gap and string.format("%.1f", gap) or "-")
            check(cb ~= nil and (br == nil or (gap ~= nil and gap > 0)),
                "ROWGAP the selection bar (%s) clears the row's checkbox by %s units (more than 0, core LSGAP)", br and "drawn" or "not drawn in this theme", gap and string.format("%.1f", gap) or "-")
        end)
        shot("mm-row-gap")
        -- MORE: Nucleus's description is cut by the panel (it ends "...in the game's own style, and"): the panel shows
        -- the ...more button, and a click on it opens core's one-button confirm (story 20: cancel = false, CLOSE) with the
        -- whole description (longer than the lines shown). CLOSE and Escape close it, and focus is back on ...more. Both themes.
        local function moreBtn() return childTagged(prop(dpEl("dp.mr"), "HBox"), "dp.more") end
        local function confirmBtns()
            local _, c = screenOf("#confirm")
            local row = c and childTagged(c, "#confirm:btns")
            local box = row and (prop(row, "HBox") or row)
            return box and childTagged(box, "#confirm:ok"), box and childTagged(box, "#confirm:cancel")
        end
        local function moreRound(theme, tag)
            step("MORE " .. theme .. ": theme", function()
                ModRef:SetSharedVariable(CORE:lower() .. ".ui.theme", theme)
                return after(2.5), 10, "theme " .. theme
            end)
            clickOn("Nucleus's name (for MORE, " .. theme .. ")", function() local d = rowNamed(CORE) return d and cell(d.n, "nm") end)
            step("MORE " .. theme .. ": shown", function()
                local b = moreBtn()
                local shown = {}
                for k = 1, 4 do local t = dpEl("dp.d" .. k) if t and shownW(t) then shown[#shown + 1] = textOf(t) or "" end end
                RC.shown = table.concat(shown, " ")
                RC.first = shown[1] or ""
                check(b ~= nil and shownW(b) and textOf(dpEl("dp.title")) == (rowNamed(CORE) or {}).name, "MORE_SHOWN%s Nucleus's panel (%s) shows the ...more button under its cut description (%d lines)",
                    tag, tostring(textOf(dpEl("dp.title"))), #shown)
            end)
            if tag == "" then shot("mm-more-button") end -- the panel before the click: the description ends with the ...more button
            clickOn("...more (" .. theme .. ")", moreBtn)
            waitFor("MORE " .. theme .. ": the confirm", function() return screenOf("#confirm") ~= nil end, 10)
            step("MORE " .. theme .. ": judged", function()
                local _, c = screenOf("#confirm")
                local body = c and textOf(childTagged(c, "#confirm:body")) or nil
                local cut = (RC.shown or ""):gsub("%.%.%.$", "")
                check(body ~= nil and #body > #cut and RC.first ~= "" and body:sub(1, 20) == RC.first:sub(1, 20),
                    "MORE%s ...more opened the confirm with the whole description (%d characters, the panel shows %d)", tag, body and #body or -1, #cut)
                local ok, cancel = confirmBtns()
                local shown = (ok and shownW(ok) and 1 or 0) + (cancel and shownW(cancel) and 1 or 0)
                check(ok ~= nil and shownW(ok) and (cancel == nil or not shownW(cancel)) and labelOf(ok) == "CLOSE",
                    "MOREONE%s the box has one button, %s (buttons shown %d, cancel %s)", tag, tostring(ok and labelOf(ok)), shown, cancel and (shownW(cancel) and "shown" or "hidden") or "absent")
            end)
            shot("mm-more" .. (tag == "" and "" or "-" .. theme))
            clickOn("CLOSE (" .. theme .. ")", function() local ok = confirmBtns() return ok end)
            waitFor("MORE " .. theme .. ": CLOSE closed the confirm", function() return screenOf("#confirm") == nil end, 10)
            step("MORE " .. theme .. ": CLOSE judged", function()
                local b = moreBtn()
                check(screenOf("#confirm") == nil and b ~= nil and hasKeyFocus(b), "MORECLOSE%s CLOSE closed the box and focus is back on ...more (focus %s)", tag, tostring(b ~= nil and hasKeyFocus(b)))
            end)
            clickOn("...more again (" .. theme .. ")", moreBtn)
            waitFor("MORE " .. theme .. ": the confirm again", function() return screenOf("#confirm") ~= nil end, 10)
            step("MORE " .. theme .. ": Escape", function() return request("key ESCAPE"), 30, "key ESCAPE" end)
            waitFor("MORE " .. theme .. ": Escape closed the confirm", function() return screenOf("#confirm") == nil end, 10)
            settle(1)
            step("MORE " .. theme .. ": Escape judged", function()
                local b = moreBtn()
                check(screenOf("#confirm") == nil and b ~= nil and hasKeyFocus(b), "MOREESC%s Escape closed the box and focus is back on ...more (focus %s)", tag, tostring(b ~= nil and hasKeyFocus(b)))
            end)
        end
        moreRound("nightmare", "")
        moreRound("polar-night", "PN")
        step("MORE: theme back", function()
            ModRef:SetSharedVariable(CORE:lower() .. ".ui.theme", "auto")
            return after(2.5), 10, "theme auto (the setting's default; the checks below were written for it)"
        end)
        -- back to Base's row (the state ROWCB below starts from)
        clickOn("Base's name (after the row clicks)", function() local d = rowNamed(BASE) return d and cell(d.n, "nm") end)
    end
    -- the row's checkbox: a click on Dep's turns it off (the restart icon, ': 0' in mods.txt) and selects its row (the
    -- panel shows Dep), and a second click turns it on again.
    local function depCb() local d = rowNamed(DEP) return d and cell(d.n, "cb") end
    clickOn("Dep's row checkbox (off)", depCb)
    fileWait("row checkbox: Dep off in mods.txt", "mods.txt", function(t) return t:find("ModManagerDep : 0", 1, true) ~= nil end)
    waitFor("row checkbox: Dep off", function() local d = rowNamed(DEP) return d ~= nil and d.toggle == "off" and d.icons == "restart" and pendingShown() end, 5)
    step("row checkbox: judged", function()
        local d = rowNamed(DEP)
        local w = depCb()
        check(d ~= nil and d.toggle == "off" and d.icons == "restart" and w ~= nil and shownW(w) and textOf(dpEl("dp.title")) == DEP,
            "ROWCB a mouse click on Dep's row checkbox turned Dep off (state %s, icons %s); the click selected Dep's row (the panel shows %s)",
            tostring(d and d.state), tostring(d and d.icons), tostring(textOf(dpEl("dp.title"))))
    end)
    -- Game update V8.3.6 story 11: the click refreshed the list; the keyboard focus is on the row the details panel shows
    step("row checkbox: focus after the refresh", function()
        local d = rowNamed(DEP)
        local at = nil
        for n = 1, 256 do
            if not rowW(n) then break end
            if rowHeld(n) then at = n break end
        end
        check(d ~= nil and at == d.n and textOf(dpEl("dp.title")) == DEP,
            "ROWCBFOCUS after the refresh the keyboard focus is on row %s (Dep is row %s), the panel shows %s", tostring(at), tostring(d and d.n), tostring(textOf(dpEl("dp.title"))))
    end)
    clickOn("Dep's row checkbox (back on)", depCb)
    fileWait("row checkbox: mods.txt back", "mods.txt", function(t) return t == R.txtFirst end)
    waitFor("row checkbox: Dep on", function() local d = rowNamed(DEP) return d ~= nil and d.icons == "-" and d.toggle == "on" and pendingHidden() end, 5)
    -- UI design system story 29: the tick just drawn by that click, with the pointer still on the box, is visible on the
    -- face it sits on (the hover face; nucleus: the accent, so the tick is the accent's ink, not the accent), and still
    -- after the pointer leaves (the normal face). CBFACE reads the Icon's colour and Btn's brush tint for the state.
    settle(1)
    step("row checkbox: tick on the hover face", function()
        local w = depCb()
        local hov = w and try(function() return prop(w, "Btn"):IsHovered() end)
        local ratio, what = CBFACE(w, "Hovered")
        check(hov == true and ratio ~= nil and ratio >= 3, "CBHOVER the tick under the pointer (hovered %s) reads on the hover face: %s",
            tostring(hov), what)
    end)
    shot("mm-cb-tick-hover")
    step("cursor away again", function() return request("move 5 5"), 30, "cursor away" end)
    settle(1)
    step("row checkbox: tick on the normal face", function()
        local w = depCb()
        local hov = w and try(function() return prop(w, "Btn"):IsHovered() end)
        local ratio, what = CBFACE(w, "Normal")
        check(hov == false and ratio ~= nil and ratio >= 3, "CBAWAY the tick with the pointer gone (hovered %s) reads on the normal face: %s",
            tostring(hov), what)
    end)
    shot("mm-cb-tick-away")
    step("rows", function()
        R.rows = readRows()
        R.sig = sig(R.rows)
        R.panel = {}
        check(#R.rows >= 8, "ROWS %d visible rows (at least the 8 the scenario installs)", #R.rows)
        nested(function()
            for _, r in ipairs(R.rows) do
                configureOf(function() return r.n end, r.name)
                step("ROW " .. r.n, function()
                    local d, p = R.cfg[r.n], R.panel[r.n] or {}
                    -- core 0.41.0: the panel's title draws upper case, so it is compared without case; UI design system
                    -- story 4: the title is the mod's name (it starts with the row's name, which the row cuts with an
                    -- ellipsis), only the settings in the body, MOD MANAGER's title hidden under it
                    local prefix = tostring(r.name):gsub("\u{2026}$", ""):upper()
                    if d and d.off then
                        -- the row cuts a long name with an ellipsis, the panel with three dots, each at its own length
                        local shown = tostring(p.title):gsub("%.%.%.$", ""):upper()
                        local same = shown ~= "" and (shown:sub(1, #prefix) == prefix or prefix:sub(1, #shown) == shown)
                        check(screenOf("configure") == nil and same,
                            "CFGOFF %d %s has no settings: the panel shows it (%s), CONFIGURE disabled, no Configure", r.n, tostring(r.name), tostring(p.title))
                    else
                        check(d ~= nil and type(d.title) == "string" and d.title:upper():sub(1, #prefix) == prefix and #d.title <= 64 and d.gone and d.mainTitle == false,
                            "CFGDATA %d Configure titled %s (the row's %s), no detail lines %s, MOD MANAGER's title hidden %s", r.n, tostring(d and d.title), tostring(r.name),
                            tostring(d and d.gone), tostring(d and d.mainTitle == false))
                    end
                    local gear = d and d.gear or "?"
                    say("ROW %s | %s | toggle=%s | box=%s | gear=%s | status=%d | icons=%s | scope=%s | stip=%s", r.name, r.ver,
                        tostring(p.toggle), tostring(p.box), gear, r.status, r.icons, tostring(p.scope), tostring(p.who))
                end)
                step("close " .. r.n, function()
                    if screenOf("configure") then nested(function() closeConfigure(r.name) end) end
                end)
            end
        end)
    end)
    -- MEASURE (UI design system story 4, MM 2): the long name is cut with an ellipsis (it hugs), its version follows it
    -- and both end inside the row.
    step("measure", function()
        local long
        for _, r in ipairs(R.rows or {}) do if r.name:sub(1, 14) == "ModManagerLong" then long = r end end
        if not check(long ~= nil, "LONG the ModManagerLong row is listed") then return end
        local sc = scale()
        local nameW, verW, actW = rowText(long.n, "nm"), rowText(long.n, "vr"), rowW(long.n)
        local nr, vr, ar = absR(nameW), absR(verW), absR(actW)
        local function u(x) return x and x / sc or -1 end
        local cut = (labelOf(nameW) or ""):find("\u{2026}$") ~= nil
        local lr = absR(mainList())
        local rowH = try(function() rowW(long.n):ForceLayoutPrepass() return rowW(long.n):GetDesiredSize().Y end) or -1
        say("MEASURE name width=%.1f cut=%s right=%.1f verLeft=%.1f verRight=%.1f rowRight=%.1f listRight=%.1f rowH=%.1f ver=%s", nr and (nr.r - nr.l) / sc or -1, tostring(cut),
            u(nr and nr.r), u(vr and vr.l), u(vr and vr.r), u(ar and ar.r), u(lr and lr.r), rowH, tostring(textOf(verW)))
        rowHeights("ROWHEIGHT", "installed")
        check(cut, "MEASURECUT the long name is cut with an ellipsis (%s)", tostring(labelOf(nameW)))
        check(nr ~= nil and vr ~= nil and ar ~= nil and nr.r <= vr.l + 0.5 and vr.r <= ar.r + 0.5 and lr ~= nil and ar.r <= lr.r + 0.5 and textOf(verW) == long.ver,
            "MEASUREEDGE the name %s, then its version %s (%s), inside the row %s (desktop px)", rs(nr), rs(vr), tostring(textOf(verW)), rs(ar))
        return request("move 5 5"), 30, "cursor away" -- for the screenshot
    end)
    -- CARDFIT (UI design system story 4): the panel's title block sits outside the card, above it; the tab bar is in the
    -- card's top bar (centred); the filter row, the list and the details panel lie inside the body (its Canvas) within 1
    -- unit; the list ends above the message line and the footer row; the body doesn't scroll.
    step("card fit", function()
        local sc = scale()
        local s, c = screenOf("main")
        local cr, card = absR(c), absR(prop(s, "Card"))
        local tb, tabs = absR(prop(s, "TitleBlock")), absR(areaEl("main", "tabs", "tabs"))
        local rects, okIn = {}, cr ~= nil
        for _, id in ipairs({ "flt", "list", "dp", "msg", "foot" }) do
            local r = absR(childTagged(c, id))
            rects[id] = r
            local inside = r ~= nil and cr ~= nil and (cr.l - r.l) / sc <= 1 and (cr.t - r.t) / sc <= 1 and (r.r - cr.r) / sc <= 1 and (r.b - cr.b) / sc <= 1
            if not inside then okIn = false end
        end
        local lr = rects.list
        local clear = lr ~= nil and rects.msg ~= nil and rects.foot ~= nil and rects.msg.t >= lr.b - 0.5 and rects.foot.t >= lr.b - 0.5
        local outside = tb ~= nil and card ~= nil and tb.b <= card.t + 0.5
        local centred = tabs ~= nil and card ~= nil and math.abs((tabs.l + tabs.r) / 2 - (card.l + card.r) / 2) / sc <= 2 and tabs.t >= card.t and tabs.b <= cr.t + 0.5
        local scrolls, endOff = bodyScrolls("main")
        say("CARDFIT card=%s body=%s title=%s tabs=%s filters=%s list=%s panel=%s msg=%s foot=%s scrollEnd=%s scale=%.3f", rs(card), rs(cr), rs(tb), rs(tabs), rs(rects.flt),
            rs(lr), rs(rects.dp), rs(rects.msg), rs(rects.foot), tostring(endOff), sc)
        check(okIn and clear and outside and centred and not scrolls,
            "CARDFIT the title above the card (%s), the tabs centred in its top bar (%s), the filters, list, panel, message line and footer in the body (%s), the list above the bottom (%s), no scrollbar (%s)",
            tostring(outside), tostring(centred), tostring(okIn), tostring(clear), tostring(not scrolls))
    end)
    settle(1)
    shot("mm-main")
    auditReq("mm-main")

    -- 3. Story 6: on/off. Dep off and on (mods.txt read back after each: the value, then the session start's bytes);
    -- Base off through the confirm (CANCEL first: nothing written; then TURN OFF); the restart and dependency icons, the
    -- banner and RESTART NOW, state.json; then Nucleus's lock and a pak row's disabled box change nothing.
    step("toggle: begin", function()
        for _, r in ipairs(R.rows or {}) do
            if r.name == "ModManagerFixture" then R.fixture = r.n end
            if isCore(r.name) then R.nucleus = r.n end
            if r.name == BASE then R.base = r.n end -- core 0.41.0: the disabled-CONFIGURE checks' mod (it declares no settings)
            if r.name == "ModManagerPak" then R.pak = r.n end
        end
        check(R.fixture ~= nil and R.nucleus ~= nil and R.pak ~= nil, "TGROWS the fixture's, Nucleus's and the pak's rows found")
        R.txt0 = readFile("mods.txt")
        check(R.txt0 ~= nil and R.txt0:find("ModManagerBase : 1", 1, true) ~= nil and R.txt0:find("ModManagerDep : 1", 1, true) ~= nil,
            "TXT0 mods.txt read at the session start: Base and Dep on")
        local b, d = R.panel and R.panel[(rowNamed(BASE) or {}).n or 0], R.panel and R.panel[(rowNamed(DEP) or {}).n or 0]
        check(b ~= nil and d ~= nil and b.toggle == "on" and b.box == "live" and d.toggle == "on" and d.box == "live",
            "TGLIVE Base and Dep show a live TURN OFF in the panel (%s/%s, %s/%s)", tostring(b and b.toggle), tostring(b and b.box), tostring(d and d.toggle), tostring(d and d.box))
        -- (the first toggle, off and back on, left state.json with nothing off)
        local st = readFile(STATE_REL)
        check(pendingHidden() and (st == nil or st == '{"version":1,"off":[],"seen":[]}'), "TGSTART nothing pending: no banner, no RESTART NOW, nothing off in state.json (%s)", tostring(st))
        say("TOGGLE begin")
    end)
    -- Dep off: no dependents, so no confirm.
    clickBox(DEP, "tg")
    fileWait("Dep off in mods.txt", "mods.txt", function(t) return t:find("ModManagerDep : 0", 1, true) ~= nil end)
    settle(1)
    step("dep off", function()
        local t = readFile("mods.txt")
        check(t ~= nil and t == (R.txt0:gsub("ModManagerDep : 1", "ModManagerDep : 0")), "TGDEPOFF mods.txt: Dep's value is 0, every other byte as at the start")
        check(not CONF.isOpen(), "TGNOCONFIRM no confirm for a mod nothing needs")
        local d = rowNamed(DEP)
        check(d ~= nil and d.toggle == "off" and d.icons == "restart" and d.state == "Off after restart",
            "TGDEPICON Dep: off, OFF AFTER RESTART (%s, %s, %s)", tostring(d and d.toggle), tostring(d and d.icons), tostring(d and d.state))
        check(pendingShown() and noQuitButton(), "PENDINGUI the banner and RESTART NOW are shown, no QUIT GAME button")
        local st = readFile(STATE_REL)
        check(st == '{"version":1,"off":["ModManagerDep"],"seen":[]}', "STATEOFF state.json lists Dep (%s)", tostring(st))
    end)
    -- CARDFIT2: with RESTART NOW in the footer row and the pending text on the message line, the body still
    -- holds everything, below the list, and doesn't scroll.
    step("card fit pending", function()
        local sc = scale()
        local _, c = screenOf("main")
        local cr = absR(c)
        local ok2 = cr ~= nil
        for _, id in ipairs({ "flt", "list", "foot", "msg" }) do
            local r = absR(childTagged(c, id))
            if not (r and cr and (cr.l - r.l) / sc <= 1 and (cr.t - r.t) / sc <= 1 and (r.r - cr.r) / sc <= 1 and (r.b - cr.b) / sc <= 1) then ok2 = false end
        end
        local qr, mr, lr = absR(childTagged(c, "foot")), absR(childTagged(c, "msg")), absR(childTagged(c, "list"))
        check(ok2 and qr ~= nil and mr ~= nil and lr ~= nil and qr.t >= lr.b - 0.5 and mr.t >= lr.b - 0.5 and textOf(mainEl("msg")) == BANNER and not bodyScrolls("main"),
            "CARDFIT2 with changes pending, the pending text and the footer row sit in the body, below the list, no scrollbar")
    end)
    step("cursor away", function() return request("move 5 5"), 30, "cursor away" end)
    shot("mm-pending")
    clickBox(DEP, "tg")
    fileWait("mods.txt back", "mods.txt", function(t) return t == R.txt0 end)
    settle(1)
    step("dep on", function()
        check(readFile("mods.txt") == R.txt0, "TGDEPON mods.txt's bytes equal the session start's")
        local d = rowNamed(DEP)
        check(d ~= nil and d.toggle == "on" and d.icons == "-", "TGDEPON2 Dep: box on, no icon (%s, %s)", tostring(d and d.toggle), tostring(d and d.icons))
        check(pendingHidden(), "PENDINGOFF the banner and RESTART NOW are hidden again")
        check(readFile(STATE_REL) == '{"version":1,"off":[],"seen":[]}', "STATEON state.json: Dep removed (%s)", tostring(readFile(STATE_REL)))
    end)
    -- v2 story 24: a met need is words alone in the panel; one not met has the warning icon (shots mm-need-met, -unmet).
    local function needIcon() return childTagged(prop(dpEl("dp.n1"), "HBox"), "dp.n1.i") end
    clickBox(DEP, "panel")
    step("need met", function()
        local text = textOf(dpVal("dp.n1"))
        check(textOf(dpEl("dp.title")) == DEP and text ~= nil and text:find("Mod Manager Base 1.0.0 or later", 1, true) == 1 and needIcon() ~= nil and not shownW(needIcon()),
            "NEEDMET Dep's need on Base, met: words only, its icon not drawn (%s, icon %s)", tostring(text), tostring(shownW(needIcon())))
    end)
    step("cursor away", function() return request("move 5 5"), 30, "cursor away" end)
    shot("mm-need-met")
    -- Base: Dep needs it, so core's confirm asks; CANCEL cancels.
    clickBox(BASE, "tg")
    waitFor("the confirm", CONF.isOpen, 10)
    settle(1)
    step("confirm", function()
        local title, body = CONF.text("title"), CONF.text("body")
        check(title == "Turn off Mod Manager Base?" and body == "Mod Manager Dep needs it.", "CONFIRMTEXT %s / %s", tostring(title), tostring(body))
        check(readFile("mods.txt") == R.txt0, "CONFIRMWAIT nothing written while it asks")
        CONF.look("TGCONF", "TURN OFF")
    end)
    step("cursor away", function() return request("move 5 5"), 30, "cursor away" end)
    shot("mm-confirm")
    clickOn("the confirm's CANCEL", function() return CONF.btn("cancel") end)
    waitFor("the confirm closed", function() return not CONF.isOpen() end, 10)
    settle(1)
    step("confirm back", function()
        local b = rowNamed(BASE)
        check(b ~= nil and b.toggle == "on" and readFile("mods.txt") == R.txt0, "CONFIRMBACK CANCEL: Base still on, nothing written (%s)", tostring(b and b.toggle))
        check(hasKeyFocus(dpAct("dp.tog")), "CONFIRMFOCUS the focus is back on TURN OFF")
    end)
    clickBox(BASE, "tg")
    waitFor("the confirm again", CONF.isOpen, 10)
    settle(1)
    clickOn("TURN OFF", function() return CONF.btn("ok") end)
    fileWait("Base off in mods.txt", "mods.txt", function(t) return t:find("ModManagerBase : 0", 1, true) ~= nil end)
    settle(1)
    step("base off", function()
        check(not CONF.isOpen(), "CONFIRMCLOSED TURN OFF closed the confirm")
        check(readFile("mods.txt") == (R.txt0:gsub("ModManagerBase : 1", "ModManagerBase : 0")), "CONFIRMOFF mods.txt: Base's value is 0, every other byte as at the start")
        local b, d = rowNamed(BASE), rowNamed(DEP)
        check(b ~= nil and b.toggle == "off" and b.icons == "restart", "TGBASEICON Base: off, the restart icon (%s)", tostring(b and b.icons))
        check(d ~= nil and d.toggle == "on" and d.icons == "warning" and d.flag == "Needs" and tostring(d.tips[1]):find("Mod Manager Base", 1, true) ~= nil
            and tostring(d.tips[1]):find("turned off", 1, true) ~= nil,
            "DEPICON Dep: still on, the NEEDS flag, its tooltip naming Mod Manager Base TURNED OFF (%s, %s)", tostring(d and d.icons), tostring(d and d.tips[1]))
        check(pendingShown() and noQuitButton(), "PENDINGUI2 the banner and RESTART NOW are shown, no QUIT GAME button")
        check(readFile(STATE_REL) == '{"version":1,"off":["ModManagerBase"],"seen":[]}', "STATEBASE state.json lists exactly Base (%s)", tostring(readFile(STATE_REL)))
    end)
    clickBox(DEP, "panel")
    step("need unmet", function()
        local text = textOf(dpVal("dp.n1"))
        check(textOf(dpEl("dp.title")) == DEP and text ~= nil and text:find("turned off", 1, true) ~= nil and needIcon() ~= nil and shownW(needIcon()),
            "NEEDUNMET Dep's need on Base, turned off: the warning icon drawn (%s, icon %s)", tostring(text), tostring(shownW(needIcon())))
    end)
    step("cursor away", function() return request("move 5 5"), 30, "cursor away" end)
    shot("mm-need-unmet")
    -- Fixed rows: Nucleus's lock and a pak row's disabled box change nothing, write nothing, log nothing.
    step("fixed: begin", function()
        R.before = sig(readRows())
        R.txtB = readFile("mods.txt")
        local pn = (rowNamed("ModManagerPak") or {}).n
        local p = pn and R.panel and R.panel[pn]
        check(p ~= nil and p.toggle == "on" and p.box == "fixed", "PAKFIXED the pak row's panel shows its state in a disabled TURN OFF (%s/%s)", tostring(p and p.toggle), tostring(p and p.box))
        local cn = (rowNamed(CORE) or {}).n
        local c = cn and R.panel and R.panel[cn]
        check(c ~= nil and c.toggle == "lock", "LOCKPANEL Nucleus's panel has no TURN OFF (%s)", tostring(c and c.toggle))
        say("FIXED begin")
    end)
    clickBox(CORE, "panel")
    clickBox("ModManagerPak", "tg")
    settle(1)
    step("fixed: end", function()
        say("FIXED end")
        local now = sig(readRows())
        check(now == R.before and readFile("mods.txt") == R.txtB and screenOf("configure") == nil and not CONF.isOpen() and visOf(screenOf("main")) == VIS_VISIBLE,
            "FIXEDINERT the lock and the pak's box changed nothing (rows the same: %s, mods.txt the same, main window on top)", tostring(now == R.before))
    end)

    -- 4. Configure on top of the main window; Close; the disabled CONFIGURE of a mod without settings.
    local function fixture() return R.fixture end
    local function nucleus() return R.nucleus end
    local function base() return R.base end
    configureOf(fixture, "fixture")
    step("configure: on top", function()
        local d = R.cfg[R.fixture or 0]
        local mainS, cfgS = screenOf("main"), screenOf("configure")
        check(cfgS ~= nil and visOf(cfgS) == VIS_VISIBLE and visOf(mainS) == VIS_HTI, "CFGTOP Configure on top (Visible), the main window below takes no input (%s, %s)", tostring(visOf(cfgS)), tostring(visOf(mainS)))
        -- UI design system story 4 (MM 7): the panel's title is the mod's name under CONFIGURE, MOD MANAGER's title
        -- block is collapsed while it shows; only the settings, the note line and the key hints (A, Y, X, B BACK)
        local eb = try(function() return prop(cfgS, "Eyebrow"):GetText():ToString() end)
        check(d ~= nil and d.title == "ModManagerFixture" and eb == "CONFIGURE" and not titleShown("main") and titleShown("configure"),
            "CFGTITLE Configure titled %s under %s; MOD MANAGER's title block hidden (%s)", tostring(d and d.title), tostring(eb), tostring(not titleShown("main")))
        check(d ~= nil and d.gone and textOf(cfgEl("note")) == "Changes apply at once." and shownW(cfgEl("note")),
            "CFGDATA fixture: no version, need, build, RUNS ON or problem lines; the note line %s", tostring(textOf(cfgEl("note"))))
        local hs = {}
        -- Nucleus puts an item's label in its LAST slot (one per key glyph); V8.3.7 draws the keyboard glyphs, so the label of
        -- Shift+Del's item is in slot 3, not 1. Take the nonempty label of slots 1..3.
        for i = 1, 3 do
            hs[i] = ""
            for slot = 1, 3 do
                local l = labelOf(childTagged(prop(cfgS, "HintLeft"), string.format("#hint:cfg.hints:%d:%d", i, slot)))
                if l and l ~= "" then hs[i] = l break end
            end
        end
        for i = 1, 3 do hs[i] = (hs[i]:gsub("^%[[^%]]*%] ", "")) end -- story 39: the keyboard chips
        check(table.concat(hs, ",") == "CHANGE,RESET ROW,RESET ALL" and shownW(cfgHintBack()), "CFGHINTS Configure's hints %s and B BACK", table.concat(hs, ","))
        local card = absR(prop(cfgS, "Card"))
        local sc = scale()
        check(card ~= nil and math.abs((card.r - card.l) / sc - 900) <= 2 and math.abs((card.b - card.t) / sc - 660) <= 2 and not bodyScrolls("configure"),
            "CFGSIZE Configure's card 900 x 660 (%s), no scrollbar", rs(card))
    end)
    shot("mm-cfg-hints")
    -- Story 6: the fixture's Configure lists one row per declared setting with its control (UI design system story 4:
    -- no problem lines; the details panel shows them).
    step("configure: settings", function()
        R.set = {}
        for i = 1, 64 do
            if not setRow(i) then break end
            local label = textOf(setCell(i, "lbl"))
            if label then R.set[label] = i end
        end
        local function kind(label)
            local i = R.set[label]
            if not i then return "missing" end
            local out = {}
            for _, k in ipairs({ "cb", "ch", "sl", "ro" }) do if shownW(setCell(i, k)) then out[#out + 1] = k end end
            return table.concat(out, ",")
        end
        local kinds = string.format("Example=%s Flag=%s Ratio=%s Mode=%s Restart flag=%s Preset value=%s Free number=%s", kind("Example"), kind("Flag"),
            kind("Ratio"), kind("Mode"), kind("Restart flag"), kind("Preset value"), kind("Free number"))
        say("SETTINGS %s", kinds)
        check(kinds == "Example=sl Flag=cb Ratio=sl Mode=ch Restart flag=cb Preset value=ro Free number=ro", "SETKINDS a slider, a checkbox, a slider, a choice, a checkbox, two texts")
        local pre, free = R.set["Preset value"], R.set["Free number"]
        check(pre ~= nil and textOf(setCell(pre, "ro")) == "Set by presets", "SETBY the source setting reads %s", tostring(pre and textOf(setCell(pre, "ro"))))
        check(free ~= nil and textOf(setCell(free, "ro")) == "5", "SETRO the int without bounds shows its value (%s)", tostring(free and textOf(setCell(free, "ro"))))
        local rs = R.set["Restart flag"] and prop(setCell(R.set["Restart flag"], "rs"), "Img")
        check(rs ~= nil and STATUS_TEX[texOf(rs)] == "restart" and tipOf(rs) == "Applies after a restart", "SETMARK the restart setting's mark (%s, %s)", tostring(rs and texOf(rs)), tostring(rs and tipOf(rs)))
    end)
    local function setOf(label) return function() return R.set and R.set[label] end end
    local function settingsHas(pat) return function(t) return t:find(pat) ~= nil end end
    local SETTINGS_REL = "ModManagerFixture\\settings.json"
    clickOn("the Flag checkbox", function() local i = setOf("Flag")() return i and setCell(i, "cb") end)
    fileWait("flag in settings.json", SETTINGS_REL, settingsHas('"flag"%s*:%s*true'))
    -- ds story 22: Mode is a drop-down under the polar-night theme (story 15): a click opens its list, a click picks "two"
    clickOn("Mode's drop-down", function() local i = setOf("Mode")() local c = i and setCell(i, "ch") return c and (prop(c, "Btn") or c) end)
    waitFor("Mode's list open", function() return screenOf("#dd") ~= nil end, 10)
    settle(1)
    clickOn("Mode's option two", function()
        local _, c = screenOf("#dd")
        local list = c and prop(childTagged(c, "#dd:list"), "VBox")
        for n = 1, 64 do
            local o = list and childTagged(list, "#dd:o" .. n)
            if not o then break end
            local t = try(function() return prop(o, "Label"):GetText():ToString() end)
            if type(t) == "string" and t:lower() == "two" then return o end
        end
        return nil
    end)
    fileWait("mode in settings.json", SETTINGS_REL, settingsHas('"mode"%s*:%s*"two"'))
    clickAt("Example's number box", function() local i = setOf("Example")() return i and prop(setCell(i, "sl"), "Box") end, 0.85, 0.5)
    step("type 7", function() return request("type 7"), 30, "type 7" end)
    settle(0.8)
    step("Enter", function() return request("key ENTER"), 30, "Enter" end)
    fileWait("example in settings.json", SETTINGS_REL, settingsHas('"example"%s*:%s*7[^%d%.]'))
    clickOn("the Restart flag checkbox", function() local i = setOf("Restart flag")() return i and setCell(i, "cb") end)
    fileWait("later in settings.json", SETTINGS_REL, settingsHas('"later"%s*:%s*true'))
    settle(1)
    step("settings: saved", function()
        local t = readFile(SETTINGS_REL) or ""
        say("SETTINGSJSON %s", (t:gsub("[\r\n]", " ")))
        check(t:find('"flag"%s*:%s*true') and t:find('"mode"%s*:%s*"two"') and t:find('"example"%s*:%s*7[^%d%.]') and t:find('"later"%s*:%s*true'),
            "SETFILE settings.json holds flag=true, mode=two, example=7, later=true")
        -- v2 story 9: one warning image per row (its first problem: the build); the restart is in the status (log)
        local f = R.fixture and readRow(R.fixture)
        local n = logCount("[" .. MOD .. "] STATUS ModManagerFixture build,dep,restart | ")
        check(f ~= nil and f.icons == "warning" and (n or 0) >= 1,
            "RESTARTICON the restart setting adds the restart to the fixture's status (%s, STATUS lines %s)", tostring(f and f.icons), tostring(n))
        local mark = R.set["Restart flag"] and prop(setCell(R.set["Restart flag"], "rs"), "Img")
        check(not shownW(cfgEl("msg")), "SETNOMSG no NOT SAVED line")
        say("SETMARK after %s", tostring(mark and texOf(mark)))
        -- UI design system story 4: the custom-value marker beside each setting off its default (flag, mode, example,
        -- the restart flag), none beside the others
        local marked = {}
        for label, i in pairs(R.set) do if markShown(prop(setCell(i, "mk"), "Img")) then marked[#marked + 1] = label end end
        table.sort(marked)
        check(table.concat(marked, ",") == "Example,Flag,Mode,Restart flag", "CFGMARK the custom markers: %s", table.concat(marked, ","))
    end)
    step("cursor away", function() return request("move 5 5"), 30, "cursor away" end)
    shot("mm-settings")
    -- UI design system story 4: Y (RESET ROW) on Mode, focused by the pointer: one SET to its default, its marker gone
    step("reset: hover Mode", function()
        local i = R.set and R.set.Mode
        local r = i and absR(setCell(i, "ch"))
        if not check(r ~= nil, "POINT Mode's choice has a point to hover") then return end
        R.setsBefore = logCount("[" .. MOD .. "] SET ModManagerFixture ") or 0
        local x, y = center(r)
        return request(string.format("move %d %d", x, y)), 30, "hover Mode"
    end)
    settle(1)
    -- UI design system story 38: the keyboard's reset row is Delete (the printable Y no longer acts)
    step("reset: Delete", function() say("KEY DELETE (RESET ROW on Mode)") return request("key DELETE"), 30, "key DELETE" end)
    -- (core keeps no default value in settings.json: the SET line says the reset was saved)
    waitFor("SET mode=one", function() return (logCount("[" .. MOD .. "] SET ModManagerFixture mode=one") or 0) >= 1 end, 10)
    settle(1)
    step("reset: judged", function()
        local i = R.set and R.set.Mode
        local n = (logCount("[" .. MOD .. "] SET ModManagerFixture ") or 0) - (R.setsBefore or 0)
        local mk = i and texOf(prop(setCell(i, "mk"), "Img"))
        local gone = i ~= nil and not markShown(prop(setCell(i, "mk"), "Img"))
        check(n == 1 and (logCount("[" .. MOD .. "] SET ModManagerFixture mode=one") or 0) == 1 and gone and tostring(choiceText(setCell(i, "ch"))):lower() == "one",
            "CFGRESET Delete on Mode: one SET (%d), mode=one, the marker gone (%s), the choice reads %s", n, tostring(mk), tostring(i and choiceText(setCell(i, "ch"))))
    end)
    step("cursor away", function() return request("move 5 5"), 30, "cursor away" end)
    settle(0.5)
    shot("mm-configure")
    auditReq("mm-configure")
    closeConfigure("fixture")

    step("configure: closed", function()
        check(screenOf("configure") == nil and visOf(screenOf("main")) == VIS_VISIBLE, "CFGCLOSE Configure's BACK closed it; the main window takes input again")
        check(titleShown("main") and panelTitle("main") == "Mod Manager", "CFGTITLE2 MOD MANAGER's title block shown again")
        -- core 0.41.0 declares its Theme setting (its CONFIGURE is lit), so the mod with no settings is Mod Manager Base
        local row = R.base and readRow(R.base)
        check(row ~= nil and row.act == "CONFIGURE", "CFGDIM Mod Manager Base's main action is CONFIGURE (the panel's, disabled: no settings) (%s)", row and row.act or "?")
    end)
    -- v2 story 27 (R10): CONFIGURE of Base (no settings) is a disabled button: per theme it keeps its border and its styling
    -- is unchanged with the pointer on it (the shots show what is drawn) (CFGDIMDRAW, shots mm-cfg-off-rest-<theme> and -hover-<theme>); a click and the keys
    -- open nothing (CFGDIMINERT).
    do
        -- everything of the button that a hover or a theme could change: its states' brushes, its label's colour, its
        -- render opacity and scale
        local function brush(b, state)
            local s = try(function() return b.WidgetStyle[state] end)
            if not s then return "?" end
            local function col(c)
                return string.format("%.3f,%.3f,%.3f,%.3f", try(function() return c.R end) or -1, try(function() return c.G end) or -1,
                    try(function() return c.B end) or -1, try(function() return c.A end) or -1)
            end
            local mo = try(function() return s.ResourceObject end)
            return string.format("draw %s tint %s res %s outline %s w %.2f", tostring(try(function() return s.DrawAs end)),
                col(try(function() return s.TintColor.SpecifiedColor end)), v(mo) and cname(mo) or "-",
                col(try(function() return s.OutlineSettings.Color.SpecifiedColor end)), try(function() return s.OutlineSettings.Width end) or -1)
        end
        local function drawn()
            local w = dpAct("dp.cfg")
            local b, l = prop(w, "Btn"), prop(w, "Label")
            if not (b and l) then return "unreadable" end
            local lc = try(function() return l.ColorAndOpacity.SpecifiedColor end)
            return string.format("normal [%s] hovered [%s] disabled [%s] label %.3f,%.3f,%.3f,%.3f opacity %.2f scale %s", brush(b, "Normal"),
                brush(b, "Hovered"), brush(b, "Disabled"), try(function() return lc.R end) or -1, try(function() return lc.G end) or -1,
                try(function() return lc.B end) or -1, try(function() return lc.A end) or -1, try(function() return w:GetRenderOpacity() end) or -1,
                tostring(try(function() return b.RenderTransform.Scale.X end)))
        end
        -- the border: the Disabled brush draws something (Polar Night: a rounded box with an outline; nightmare: its strip)
        local function bordered(theme)
            local b = prop(dpAct("dp.cfg"), "Btn")
            local s = b and try(function() return b.WidgetStyle.Disabled end)
            local draw = s and try(function() return s.DrawAs end)
            local a = s and try(function() return s.TintColor.SpecifiedColor.A end)
            if theme == "polar-night" then
                local ow, oa = s and try(function() return s.OutlineSettings.Width end), s and try(function() return s.OutlineSettings.Color.SpecifiedColor.A end)
                return draw == 4 and type(ow) == "number" and ow >= 0.99 and type(oa) == "number" and oa > 0
            end
            return type(draw) == "number" and draw ~= 0 and type(a) == "number" and a > 0 and v(try(function() return s.ResourceObject end))
        end
        step("cfg off: Base's row", function() local n = R.base if n then nested(function() intoView(n) end) end end)
        clickOn("Base's name (disabled CONFIGURE)", function() local d = rowNamed(BASE) return d and cell(d.n, "nm") end)
        for _, theme in ipairs({ "polar-night", "nightmare" }) do
            local rest
            step("cfg off " .. theme .. ": theme", function()
                ModRef:SetSharedVariable(CORE:lower() .. ".ui.theme", theme)
                return after(2.5), 10, "theme " .. theme
            end)
            step("cfg off " .. theme .. ": cursor away", function() return request("move 5 5"), 30, "cursor away" end)
            settle(1)
            step("cfg off " .. theme .. ": rest", function()
                rest = drawn()
                say("CFGOFF %s rest %s", theme, rest)
            end)
            shot("mm-cfg-off-rest-" .. theme)
            step("cfg off " .. theme .. ": hover", function()
                local r = absR(dpAct("dp.cfg"))
                if not check(r ~= nil, "POINT the disabled CONFIGURE has a point to hover") then return end
                local x, y = center(r)
                return request(string.format("move %d %d", x, y)), 30, "hover CONFIGURE"
            end)
            settle(1)
            step("cfg off " .. theme .. ": judged", function()
                local now = drawn()
                say("CFGOFF %s hover %s", theme, now)
                local en, edge = cfgEnabled(), bordered(theme)
                check(textOf(dpEl("dp.title")) == BASE and shownW(dpAct("dp.cfg")) and en == false and edge and rest ~= "unreadable" and now == rest,
                    "CFGDIMDRAW %s Base's CONFIGURE: enabled %s, a border %s, the same styling at rest and hover %s", theme, tostring(en), tostring(edge), tostring(now == rest))
            end)
            shot("mm-cfg-off-hover-" .. theme)
        end
        step("cfg off: theme back", function()
            ModRef:SetSharedVariable(CORE:lower() .. ".ui.theme", "auto")
            return after(2.5), 10, "theme auto"
        end)
        local acted
        local function configureActions() return logCount("[" .. MOD .. "] ACTION configure ") or 0 end
        step("cfg off: before", function() acted = configureActions() end)
        clickOn("Base's disabled CONFIGURE", function() return dpAct("dp.cfg") end)
        -- the keys: into the panel from Base's row, then RIGHT: the focus never lands on CONFIGURE
        clickOn("Base's name (for the keys)", function() local d = rowNamed(BASE) return d and cell(d.n, "nm") end)
        local onCfg, inPanel = false, false
        for _, key in ipairs({ "ENTER", "RIGHT", "RIGHT" }) do
            step("cfg off: " .. key, function() say("KEY %s (Base, disabled CONFIGURE)", key) return request("key " .. key), 30, "key " .. key end)
            settle(1)
            step("cfg off: after " .. key, function()
                if hasKeyFocus(dpAct("dp.cfg")) then onCfg = true end
                if key == "ENTER" then inPanel = hasKeyFocus(dpAct("dp.tog")) end
            end)
        end
        step("cfg off: judged", function()
            local n = configureActions() - (acted or 0)
            check(inPanel and not onCfg and screenOf("configure") == nil and n == 0,
                "CFGDIMINERT a click and the keys on Base's CONFIGURE opened nothing (in the panel %s, focus on it %s, Configure %s, ACTION configure %d)",
                tostring(inPanel), tostring(onCfg), tostring(screenOf("configure") ~= nil), n)
        end)
        step("cfg off: back", function()
            if hasKeyFocus(dpAct("dp.tog")) then return request("key ESCAPE"), 30, "key ESCAPE" end
        end)
        settle(1)
    end
    configureOf(fixture, "fixture again")
    -- 5. The main window under Configure takes no input. Its gears: a click on Nucleus's gear, under Configure's
    -- backdrop, changes nothing. Its Close (core 0.12.0: BACK in the bottom-left of the main window's card): a click
    -- there lands on Configure's backdrop (or, were the cards alike, on Configure's own BACK); had it reached the main
    -- window's BACK, both windows would close (a Close closes the windows above too). So the main window must still be
    -- open after it, whether or not Configure is still open.
    clickOn("Nucleus's button under Configure", function() return R.nucleus and cell(R.nucleus, "act") end)
    settle(1)
    step("blocked gear", function()
        check(screenOf("configure") ~= nil and tostring(cfgText("title")):upper() == "MODMANAGERFIXTURE" and screenOf("main") ~= nil,
            "BLOCKEDGEAR a click on the main window's row button under Configure changed nothing (Configure still shows %s)", tostring(cfgText("title")))
    end)
    clickOn("the main window's BACK under Configure", hintBack)
    settle(1)
    step("blocked", function()
        local cfgOpen = screenOf("configure") ~= nil
        local mainVis = visOf(screenOf("main"))
        check(screenOf("main") ~= nil and mainVis == (cfgOpen and VIS_HTI or VIS_VISIBLE),
            "BLOCKED the main window's Close did not act under Configure: the main window is still open (visibility %s; Configure open=%s)", tostring(mainVis), tostring(cfgOpen))
    end)
    -- 6. Configure's Close (if the click above didn't already), then the main window's Close: the menu with the entry.
    step("configure: close if open", function()
        if screenOf("configure") then nested(function() closeConfigure("before the main window's") end) end
    end)
    step("configure: closed again", function()
        check(screenOf("configure") == nil and visOf(screenOf("main")) == VIS_VISIBLE, "CFGCLOSE2 Configure closed; the main window takes input again")
        R.sig2 = sig(readRows()) -- the rows before the match (story 6: Base off, the fixture's restart setting pending)
    end)
    -- 6b. THINPUT (tester release blocker, 2026-11-29): Nucleus's own Configure, its Theme changed live through the
    -- drop-down by real clicks. Under it the main window must still take no input: the pointer over a main row's
    -- control inside Configure's card neither hovers it (the details panel keeps its row) nor acts on it, and the main
    -- window's root stays HitTestInvisible (3). After Configure's BACK the same click reaches the row (control).
    -- Theme is put back. THINPUT VIS lines log every open window's root visibility and the Theme choice's.
    local TH, PB = {}, {}
    local function thMain() return screenOf("main") end
    local function thDump(tag)
        local parts = {}
        for _, s in ipairs(liveAll(SCREEN_S)) do parts[#parts + 1] = string.format("%s=%s", (tostring(ctag(s)):gsub("^.*#screen:", "")), tostring(visOf(s))) end
        local cfg = screenOf("configure")
        local ch = TH.set and setCell(TH.set, "ch")
        local btn = ch and prop(ch, "Btn")
        say("THINPUT VIS %s: windows [%s]; Configure card %s body %s; Theme choice %s, Btn %s enabled %s rect %s; row 1 %s",
            tag, table.concat(parts, " "), tostring(visOf(prop(cfg, "Card"))), tostring(visOf(prop(cfg, "Body"))), tostring(visOf(ch)), tostring(visOf(btn)),
            tostring(btn and try(function() return btn:GetIsEnabled() end)), rs(absR(btn or ch)), tostring(visOf(TH.set and setRow(TH.set))))
    end
    local function thClickTheme(label, n)
        step("THINPUT " .. label .. " click Theme #" .. n, function()
            if n == 2 and screenOf("#dd") then return end
            local c = TH.set and setCell(TH.set, "ch")
            local r = absR(c and (prop(c, "Btn") or c))
            if not check(r ~= nil, "POINT THINPUT %s Theme drop-down has a point to click (#%d)", label, n) then return end
            if n == 2 then thDump(label .. " list did not open") end
            local x, y = center(r)
            say("CLICK THINPUT %s Theme drop-down at (%d,%d) try %d, rect %s", label, x, y, n, rs(r))
            return request(string.format("click %d %d", x, y)), 40, "THINPUT click Theme"
        end)
        settle(2.5)
    end
    local function thPickTheme(label, wantOther)
        thDump(label .. " before open")
        thClickTheme(label, 1)
        thClickTheme(label, 2)
        step("THINPUT " .. label .. " list open?", function()
            check(screenOf("#dd") ~= nil, "THINPUT_LIST %s the Theme drop-down's list opened (%s)", label, screenOf("#dd") ~= nil and "yes" or "no")
            thDump(label .. " list state")
            -- story 17 THLABELS: the options read core's labels (Auto, Nightmare, Polar Night), never "Polar-night"
            local texts, low = {}, {}
            local _, dc = screenOf("#dd")
            local dl = dc and prop(childTagged(dc, "#dd:list"), "VBox")
            for n = 1, 16 do
                local o = dl and childTagged(dl, "#dd:o" .. n)
                if not o then break end
                local t = try(function() return prop(o, "Label"):GetText():ToString() end) or "?"
                texts[#texts + 1] = t
                low[t:lower()] = true
            end
            check(low["auto"] and low["nightmare"] and low["polar night"] and not low["polar-night"],
                "THLABELS %s the Theme options read: %s (Auto, Nightmare, Polar Night)", label, table.concat(texts, ", "))
            if label == "to the other" then nested(function() shot("mm-cfg-theme") end) end
        end)
        clickOn(label .. ": Theme option", function()
            local _, c = screenOf("#dd")
            local list = c and prop(childTagged(c, "#dd:list"), "VBox")
            for n = 1, 16 do
                local o = list and childTagged(list, "#dd:o" .. n)
                if not o then break end
                local t = try(function() return prop(o, "Label"):GetText():ToString() end)
                if type(t) == "string" and wantOther(t) then say("THINPUT %s picks option '%s'", label, t) TH.picked = t return o end
            end
            return nil
        end)
        waitFor(label .. ": Theme list closed", function() return screenOf("#dd") == nil end, 10)
        settle(3) -- the live retheme and its re-fit (a couple of seconds)
        step("THINPUT " .. label .. " after", function() thDump(label .. " after the pick") end)
    end
    configureOf(function() return R.nucleus end, "Nucleus (THINPUT)")
    step("THINPUT: read", function()
        for i = 1, 64 do
            if not setRow(i) then break end
            local l = textOf(setCell(i, "lbl"))
            if l and l:lower() == "theme" then TH.set = i end
        end
        TH.old = TH.set and choiceText(setCell(TH.set, "ch"))
        PB.title0 = textOf(dpEl("dp.title")) -- story 26: the mod the details panel shows before the Theme changes
        check(screenOf("configure") ~= nil and TH.set ~= nil and TH.old ~= nil,
            "THINPUT_OPEN Nucleus's Configure has a Theme choice (row %s, reads %s)", tostring(TH.set), tostring(TH.old))
        thDump("Configure just opened")
    end)
    step("THINPUT: change theme", function()
        local old = tostring(TH.old):lower()
        nested(function() thPickTheme("to the other", function(t) return t:lower() ~= old end) end)
    end)
    step("THINPUT: retheme read", function()
        TH.new = TH.set and choiceText(setCell(TH.set, "ch"))
        check(TH.new ~= nil and TH.picked ~= nil and tostring(TH.new):lower() == tostring(TH.picked):lower() and tostring(TH.new):lower() ~= tostring(TH.old):lower(),
            "THINPUT_THEME the Theme changed live from %s to %s", tostring(TH.old), tostring(TH.new))
    end)
    -- a point inside Configure's card, over no Configure widget, where a main row's control lies: Dep's checkbox first,
    -- any row's checkbox, then a row's name or button (a hover / a click on those shows in the details panel or opens a
    -- Configure). Every candidate is logged.
    step("THINPUT: pick the point", function()
        local cfg = screenOf("configure")
        local cfgCard = absR(prop(cfg, "Card"))
        local busy = {}
        for i = 1, 64 do
            local r = setRow(i) and absR(setRow(i))
            if r then busy[#busy + 1] = r end
        end
        for _, w in ipairs({ cfgHintBack(), prop(cfg, "TitleBlock"), prop(cfg, "TabRow"), prop(cfg, "HintLeft"), prop(cfg, "HintRight") }) do
            local r = absR(w)
            if r then busy[#busy + 1] = r end
        end
        local function inR(r, x, y) return x >= r.l and x <= r.r and y >= r.t and y <= r.b end
        local cands = {}
        local lr = absR(mainList())
        for _, row in ipairs(readRows()) do
            if row.n ~= R.nucleus then
                for _, part in ipairs({ "cb", "nm" }) do
                    local w = part == "nm" and rowText(row.n, "nm") or cell(row.n, part)
                    local r = w and shownW(w) and absR(w)
                    if r then
                        local x, y = center(r)
                        local free = true
                        for _, b in ipairs(busy) do if inR(b, x, y) then free = false end end
                        local inside = cfgCard ~= nil and inR(cfgCard, x, y)
                        local inList = lr ~= nil and inR(lr, x, y)
                        say("THINPUT candidate row %d %s %s (%d,%d) free %s inside Configure's card %s in the main list %s", row.n, tostring(row.name), part, x, y, tostring(free), tostring(inside), tostring(inList))
                        if free and inside and inList then cands[#cands + 1] = { n = row.n, name = row.name, part = part, x = x, y = y } end
                    end
                end
            end
        end
        say("THINPUT Configure's card %s, %d busy rects", rs(cfgCard), #busy)
        local function pickBy(f) for _, c in ipairs(cands) do if f(c) then return c end end end
        TH.pt = pickBy(function(c) return c.part == "cb" and c.name == "Mod Manager Dep" end) or pickBy(function(c) return c.part == "cb" end)
            or pickBy(function(c) return c.part == "nm" end) or pickBy(function(c) return true end)
        if not check(TH.pt ~= nil, "THINPUT_POINT a main row's control lies inside Configure's card over no Configure widget (%d candidates)", #cands) then return end
        TH.txt0 = readFile("mods.txt")
        TH.dpTitle = textOf(dpEl("dp.title"))
        TH.cfgTitle = cfgText("title")
        TH.state0 = readRow(TH.pt.n).state
        say("THINPUT point row %d %s %s at (%d,%d) state '%s' details panel '%s'", TH.pt.n, TH.pt.name, TH.pt.part, TH.pt.x, TH.pt.y, TH.state0, tostring(TH.dpTitle))
    end)
    local function thChanged()
        local row = readRow(TH.pt.n)
        local ct = screenOf("configure") and cfgText("title")
        return (readFile("mods.txt") ~= TH.txt0) or (row ~= nil and tostring(row.state):lower() ~= tostring(TH.state0):lower()) or (tostring(ct):lower() ~= tostring(TH.cfgTitle):lower()) or (tostring(textOf(dpEl("dp.title"))):lower() ~= tostring(TH.dpTitle):lower()), row, ct
    end
    -- the probe: the pointer onto the point (the details panel must keep its row), a real click there (nothing may change),
    -- the lower window's root must read HitTestInvisible (3) in both
    local function thProbe(tag)
        step("THINPUT: hover " .. tag, function()
            if not TH.pt then return end
            return request(string.format("move %d %d", TH.pt.x, TH.pt.y)), 30, "THINPUT hover"
        end)
        settle(1.5)
        step("THINPUT: hover judged " .. tag, function()
            if not TH.pt then return end
            local t = textOf(dpEl("dp.title"))
            local vis = visOf(thMain())
            thDump("after the hover (" .. tag .. ")")
            say("THINPUT main root visibility after %s and a hover: %s; details panel '%s' (was '%s')", tag, tostring(vis), tostring(t), tostring(TH.dpTitle))
            check(vis == VIS_HTI and tostring(t):lower() == tostring(TH.dpTitle):lower(), "THINPUT_HOVER the lower window took no hover through Configure after %s (root visibility %s, want 3; panel '%s' unchanged '%s')",
                tag, tostring(vis), tostring(t), tostring(TH.dpTitle))
        end)
        step("THINPUT: click " .. tag, function()
            if not TH.pt then return end
            say("CLICK THINPUT lower window's %s through Configure at (%d,%d) after %s", TH.pt.part, TH.pt.x, TH.pt.y, tag)
            return request(string.format("click %d %d", TH.pt.x, TH.pt.y)), 40, "THINPUT click"
        end)
        settle(2)
        step("THINPUT: click judged " .. tag, function()
            if not TH.pt then return end
            local vis = visOf(thMain())
            local changed, row, ct = thChanged()
            thDump("after the click (" .. tag .. ")")
            say("THINPUT main root visibility after the click (%s): %s; row %s state '%s' (was '%s'); Configure title '%s' (was '%s'); changed %s", tag, tostring(vis), TH.pt.name,
                tostring(row and row.state), tostring(TH.state0), tostring(ct), tostring(TH.cfgTitle), tostring(changed))
            check(vis == VIS_HTI and not changed,
                "THINPUT_CLICK a real click through Configure after %s did not reach the lower window (root visibility %s, want 3; changed %s)", tag, tostring(vis), tostring(changed))
            if changed then TH.leaked = true end
        end)
        -- a leaked click on a checkbox toggled the row: a second click puts it back
        step("THINPUT: undo a leak " .. tag, function()
            if TH.pt and TH.leaked and TH.pt.part == "cb" and readFile("mods.txt") ~= TH.txt0 then
                say("THINPUT undoing the leaked toggle with a second click")
                return request(string.format("click %d %d", TH.pt.x, TH.pt.y)), 40, "THINPUT undo"
            end
        end)
        settle(1.5)
    end
    thProbe("the live Theme change")
    -- put the Theme back (a second live retheme): through the drop-down when the choice is one, else its left arrow
    -- (the nightmare look draws a choice as arrows, with no popup)
    local function thArrowBack(k)
        step("THINPUT: arrow back " .. k, function()
            local c = TH.set and setCell(TH.set, "ch")
            local now = tostring(c and choiceText(c)):lower()
            if now == tostring(TH.old):lower() or k > 4 then return end
            local r = absR(c)
            if not check(r ~= nil, "POINT THINPUT the Theme choice has a point to click (arrow, step %d)", k) then return end
            local x, y = center(r)
            say("THINPUT pointer onto the Theme choice (%d,%d), then Left, reads '%s' (step %d)", x, y, now, k)
            nested(function()
                step("THINPUT: Left", function() return request("key LEFT"), 30, "THINPUT key LEFT" end)
                settle(2.5)
                thArrowBack(k + 1)
            end)
            return request(string.format("move %d %d", x, y)), 30, "THINPUT move"
        end)
    end
    step("THINPUT: theme back", function()
        local c = TH.set and setCell(TH.set, "ch")
        thDump("before putting the theme back")
        if TH.leaked and screenOf("configure") and tostring(cfgText("title")):lower() ~= tostring(TH.cfgTitle):lower() then say("THINPUT a leaked click opened another Configure; leaving it to the close below") end
        if c and prop(c, "Btn") then
            local want = tostring(TH.old):lower()
            nested(function() thPickTheme("back", function(t) return t:lower() == want end) end)
        else
            say("THINPUT the Theme choice has no drop-down button now (arrows); stepping back with its left arrow")
            nested(function() thArrowBack(1) end)
        end
    end)
    step("THINPUT: after theme back", function() thDump("theme back done") end)
    step("THINPUT: theme restored", function()
        local now = TH.set and choiceText(setCell(TH.set, "ch"))
        check(tostring(now):lower() == tostring(TH.old):lower(), "THINPUT_RESTORE the Theme is back to %s (reads %s)", tostring(TH.old), tostring(now))
    end)
    thProbe("the Theme put back")
    -- 6c. PANELBOUND (story 26, the user's steps 2026-11-29: change the Theme in Nucleus's Configure, then sweep rows and
    -- click values): with Configure open after the live Theme changes (two refills of the list), the pointer sweeps over
    -- Configure's controls and the main rows under its card with real mouse input; the details panel must still show the
    -- mod it showed before (the list is frozen under Configure). After Configure's BACK, a click on the panel's CONFIGURE
    -- opens the Configure of the mod the panel shows (the button is bound to it).
    step("PANELBOUND: sweep points", function()
        PB.pts = {}
        for i = 1, 64 do
            if not setRow(i) then break end
            local c = setCell(i, "ch") or setCell(i, "cb") or setCell(i, "sl")
            local r = c and shownW(c) and absR(c)
            if r and #PB.pts < 4 then local x, y = center(r) PB.pts[#PB.pts + 1] = { x = x, y = y, what = "Configure control " .. i } end
        end
        if TH.pt then PB.pts[#PB.pts + 1] = { x = TH.pt.x, y = TH.pt.y, what = "a main row under Configure's card" } end
        say("PANELBOUND sweeping %d points; the panel showed '%s' before the Theme change, shows '%s' now", #PB.pts, tostring(PB.title0), tostring(textOf(dpEl("dp.title"))))
    end)
    for k = 1, 5 do
        step("PANELBOUND: sweep " .. k, function()
            local pt = PB.pts and PB.pts[k]
            if not pt then return end
            say("MOVE PANELBOUND %s at (%d,%d)", pt.what, pt.x, pt.y)
            return request(string.format("move %d %d", pt.x, pt.y)), 30, "PANELBOUND sweep"
        end)
        settle(0.8)
    end
    step("PANELBOUND: panel kept its mod", function()
        local t = textOf(dpEl("dp.title"))
        PB.kept = t
        check(t ~= nil and PB.title0 ~= nil and tostring(t):lower() == tostring(PB.title0):lower(),
            "PANELBOUND_KEEP the details panel kept '%s' under Configure through the Theme changes and the sweep (shows '%s')", tostring(PB.title0), tostring(t))
    end)
    closeConfigure("Nucleus (THINPUT)")
    step("THINPUT: closed", function()
        thDump("after Configure's BACK")
        check(screenOf("configure") == nil and visOf(thMain()) == VIS_VISIBLE, "THINPUT_CLOSED Configure closed; the main window's root is Visible again (%s)", tostring(visOf(thMain())))
    end)
    -- PANELBOUND, after the thaw: the panel's CONFIGURE opens the Configure of the mod the panel shows
    step("PANELBOUND: panel after the close", function()
        PB.title1 = textOf(dpEl("dp.title"))
        PB.cfgShown = shownW(dpAct("dp.cfg"))
        say("PANELBOUND the panel shows '%s' after Configure closed (CONFIGURE visible %s)", tostring(PB.title1), tostring(PB.cfgShown))
    end)
    step("PANELBOUND: click CONFIGURE", function()
        if not PB.cfgShown then return end
        local r = absR(dpAct("dp.cfg"))
        if not check(r ~= nil, "POINT PANELBOUND the panel's CONFIGURE has a point to click") then return end
        local x, y = center(r)
        say("CLICK PANELBOUND the panel's CONFIGURE at (%d,%d)", x, y)
        return request(string.format("click %d %d", x, y)), 40, "PANELBOUND click CONFIGURE"
    end)
    settle(2)
    step("PANELBOUND: Configure of the panel's mod", function()
        local function norm(x) return (tostring(x):lower():gsub("[^%w]", "")) end
        local ct = screenOf("configure") and cfgText("title")
        local a, b = norm(ct), norm(PB.title1)
        check(PB.cfgShown and ct ~= nil and a ~= "" and (a == b or a:find(b, 1, true) ~= nil or b:find(a, 1, true) ~= nil),
            "PANELBOUND_OPEN the panel's CONFIGURE opened the Configure of the mod it showed ('%s'; Configure '%s')", tostring(PB.title1), tostring(ct))
        if screenOf("configure") then nested(function() closeConfigure("PANELBOUND") end) end
    end)
    settle(1)
    -- control: the same point now reaches the lower window
    step("THINPUT: control click", function()
        if not TH.pt then return end
        say("CLICK THINPUT control, the same point with Configure closed (%d,%d)", TH.pt.x, TH.pt.y)
        return request(string.format("click %d %d", TH.pt.x, TH.pt.y)), 40, "THINPUT control click"
    end)
    settle(2)
    step("THINPUT: control judged", function()
        if not TH.pt then return end
        local changed, row, ct = thChanged()
        check(changed, "THINPUT_CONTROL with Configure closed the same click on %s reached the row (state '%s', was '%s'; Configure '%s'; mods.txt changed %s)",
            TH.pt.part, tostring(row and row.state), tostring(TH.state0), tostring(ct), tostring(readFile("mods.txt") ~= TH.txt0))
        if screenOf("configure") then nested(function() closeConfigure("THINPUT control") end)
        elseif readFile("mods.txt") ~= TH.txt0 then return request(string.format("click %d %d", TH.pt.x, TH.pt.y)), 40, "THINPUT control undo" end
    end)
    settle(2)
    step("THINPUT: restored", function()
        if not TH.pt then return end
        local row = readRow(TH.pt.n)
        check(row ~= nil and tostring(row.state):lower() == tostring(TH.state0):lower() and readFile("mods.txt") == TH.txt0 and screenOf("configure") == nil,
            "THINPUT_RESTORED the row and mods.txt are as found (%s)", tostring(row and row.state))
    end)
    step("THINPUT: cursor away", function() return request("move 5 5"), 30, "cursor away" end)
    clickOn("the main window's BACK", hintBack)
    waitFor("main window closed", function() return screenOf("main") == nil end, 10)
    settle(1)
    step("menu back", function()
        check(screenOf("main") == nil, "CLOSEMAIN the main window closed")
        local mm = menu()
        check(mm ~= nil and entryOf(mm) ~= nil and #liveAll(SCREEN_S) == 0, "MENUBACK the menu is shown with the entry, no window left")
    end)

    -- 7.-9. Tower Island and back; the entry again opens the same rows (DW-59: the open from a click after a match).
    travel("match", MATCH_MAP, "listen")
    waitWorld("match", "SmallMap", 150)
    settle(6)
    travel("menu2", MENU_MAP, "")
    waitWorld("menu2", "NewMainMenu", 150)
    waitFor("menu2 with the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
    waitFor("menu2 pop-in judged", popJudged(2), 30)
    shot("menu2-return") -- the returned menu with its entry in, before anything else in this phase
    settle(3)
    step("menu2: entry back", function() check(entryOf(menu()) ~= nil, "ENTRYUP2 the entry is back after the match") end)
    entryChecks("menu2")
    -- Core story 35: two more round trips, each return sampled for pop-in (NOPOPIN menu3, menu4).
    for k = 3, 4 do
        local match, back = "match" .. (k - 1), "menu" .. k
        travel(match, MATCH_MAP, "listen")
        waitWorld(match, "SmallMap", 150)
        settle(6)
        travel(back, MENU_MAP, "")
        waitWorld(back, "NewMainMenu", 150)
        waitFor(back .. " with the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
        waitFor(back .. " pop-in judged", popJudged(k), 30)
        shot(back .. "-return")
        settle(3)
        step(back .. ": entry back", function() check(entryOf(menu()) ~= nil, "ENTRYUP%d the entry is back after the match", k) end)
        entryChecks(back)
    end
    openMain("after the match")
    step("same rows", function()
        local rows = readRows()
        local same = sig(rows) == R.sig2
        check(same, "SAME the window after the match lists the same %d rows, with their states and icons (%d now)", R.rows and #R.rows or -1, #rows)
        if not same then say("SAME before: %s", (tostring(R.sig2):gsub("\n", " / "))) say("SAME now: %s", (sig(rows):gsub("\n", " / "))) end
        check(shownW(footEl("restart")) and noQuitButton(), "NOQUIT changes pending after the match: RESTART NOW is shown, no QUIT GAME button")
        check(textOf(mainEl("msg")) == BANNER, "BANNER the message line reads %s", tostring(textOf(mainEl("msg"))))
    end)
    shot("mm-reopen")
    -- 9b. v2 story 18: SAVE PROBLEM REPORT. run.ps1 planted (in the VM copy's _userdir\Saved) a newest crash folder with a
    -- message and a stack, an older one that is newer on disk (it must lose by TimeOfCrash) and a backup log with no exit
    -- line holding the account name in a path, a Steam ID, an address and a lobby name. The click writes the file, the
    -- message line names it; the file is read back and checked, then removed (it is on the VM's Desktop).
    do
        local RP = {}
        clickOn("SAVE PROBLEM REPORT", function() return footEl("report") end)
        step("REPORT: the button and the message", function()
            check(shownW(footEl("report")), "REPORTBTN the footer shows SAVE PROBLEM REPORT")
            local msg = textOf(mainEl("msg")) or ""
            RP.path = msg:match("^Drag this file into Discord: (.+)$")
            -- the path is shown with the profile folder as %USERPROFILE% (it fits the message line); the driver expands it
            local prof = os.getenv("USERPROFILE")
            if RP.path and prof then RP.path = RP.path:gsub("^%%USERPROFILE%%", (prof:gsub("%%", "%%%%"))) end
            check(RP.path ~= nil, "REPORTMSG the message line shows the Discord hint and the path (%s)", msg)
        end)
        step("REPORT: the file", function()
            local f = RP.path and io.open(RP.path, "rb")
            local text = f and f:read("a") or ""
            if f then f:close() end
            check(#text > 0 and #text <= 2 * 1024 * 1024, "REPORTFILE the file exists and is within 2 MB (%d bytes)", #text)
            local missing = {}
            for _, h in ipairs({ "PRIVACY", "== Game ==", "== Nucleus ==", "== Installed mods (", "== UE4SS.log", "== Previous session ==",
                "== Latest crash ==", "== End of report ==" }) do
                if not text:find(h, 1, true) then missing[#missing + 1] = h end
            end
            check(#missing == 0, "REPORTSECT every section is in it (missing: %s)", table.concat(missing, ","))
            check(text:find("NNPLANT-CRASH-MESSAGE", 1, true) ~= nil and text:find("NNPLANT-CRASH-FRAME", 1, true) ~= nil,
                "REPORTCRASH the planted newest crash's message and call stack are in it")
            check(text:find("NNPLANT-OLDER-CRASH", 1, true) == nil, "REPORTCRASHPICK the crash with the earlier TimeOfCrash (newer on disk) is not in it")
            check(text:find("NNPLANT-PREVIOUS-SESSION", 1, true) ~= nil, "REPORTPREV the planted backup log's tail is in it")
            local user = os.getenv("USERNAME") or ""
            check(#user >= 3 and text:lower():find(user:lower(), 1, true) == nil, "REPORTPRIVACY the account name (%d characters) appears nowhere in it", #user)
            check(text:find("%USERPROFILE%", 1, true) ~= nil, "REPORTPROFILE the profile path is shown as %%USERPROFILE%%")
            check(text:find("[steamid]", 1, true) ~= nil and text:find("7656119", 1, true) == nil and text:find("[ip]", 1, true) ~= nil
                and text:find("203.0.113.", 1, true) == nil, "REPORTMASK the planted Steam ID and address are masked")
            check(text:find("PlantedPlayer", 1, true) == nil and text:find("player1", 1, true) ~= nil, "REPORTNAMES the planted lobby name is player1")
            if RP.path then os.remove(RP.path) end
        end)
        shot("mm-report")
    end
    -- 10. END, then the game menu's QUIT (check.ps1 wants CLICK QUIT after END result=PASS, the game closing itself and
    -- no crash).
    endAndQuit()
end

-- ---------------------------------------------------------------- restart (story 8): two sessions around RESTART NOW
local function buildRestart()
    local RSNAME = "ModManagerRestart"
    local LOADED_KEY = "modmanagerrestart.loaded"
    local FACTS = scriptDir .. "\\restart-facts.txt"
    local RS = {}
    local function rowNamed(name) for _, r in ipairs(readRows()) do if r.name == name then return r end end end
    local function nOf() local r = rowNamed(RSNAME) return r and r.n end
    -- v2 story 9: the pointer onto its row (the details panel follows), then the panel's TURN OFF / TURN ON
    local function clickBox()
        step("view " .. RSNAME, function() local n = nOf() if n then nested(function() intoView(n) end) end end)
        step("hover " .. RSNAME, function()
            local n = nOf()
            local r = n and absR(rowText(n, "nm"))
            if not check(r ~= nil, "POINT %s's row has a point to hover", RSNAME) then return end
            local x, y = center(r)
            return request(string.format("click %d %d", x, y)), 40, "select " .. RSNAME
        end)
        settle(1)
        clickOn(RSNAME .. "'s TURN OFF / ON", function() return dpAct("dp.tog") end)
    end
    local function txtHas(s) return function() local t = readFile("mods.txt") return t ~= nil and t:find(s, 1, true) ~= nil end end
    local function pendingShown() return shownW(footEl("restart")) and textOf(mainEl("msg")) == BANNER end
    local function noneShown() return textOf(mainEl("msg")) ~= BANNER and not shownW(footEl("restart")) end
    local facts
    do
        local f = io.open(FACTS, "r")
        if f then
            facts = {}
            for line in (f:read("a") or ""):gmatch("[^\r\n]+") do
                local k, val = line:match("^(%w+)=(.*)$")
                if k then facts[k] = val end
            end
            f:close()
        end
    end
    say("RESTART session %d", facts and 2 or 1)

    local function menuUp(phase)
        waitWorld(phase, "NewMainMenu", 120)
        pastStartup()
        waitFor("the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
        settle(3)
    end

    if not facts then
        -- ---- session 1
        menuUp("menu1")
        step("restart: fixture loaded", function()
            check(ModRef:GetSharedVariable(LOADED_KEY) == true, "RSLOADED1 %s loaded in session 1", RSNAME)
        end)
        openMain("first")
        step("restart: begin", function()
            local r = rowNamed(RSNAME)
            check(r ~= nil and r.toggle == "on" and r.icons == "-", "RSROW1 %s: on, no icon (%s, %s, %s)",
                RSNAME, tostring(r and r.toggle), tostring(r and r.state), tostring(r and r.icons))
            check(noneShown(), "RSHIDDEN nothing pending: no banner or RESTART NOW")
            local t = readFile("mods.txt")
            check(t ~= nil and t:find(RSNAME .. " : 1", 1, true) ~= nil, "RSTXT0 mods.txt has '%s : 1'", RSNAME)
        end)
        clickBox()
        waitFor(RSNAME .. " off in mods.txt", txtHas(RSNAME .. " : 0"), 10)
        settle(1.5)
        step("restart: pending", function()
            local r = rowNamed(RSNAME)
            check(r ~= nil and r.toggle == "off" and r.icons == "restart", "RSOFF %s: box off, the restart icon (%s, %s)", RSNAME, tostring(r and r.toggle), tostring(r and r.icons))
            check(pendingShown(), "RSSHOWN changes pending: the banner and RESTART NOW are shown")
            check(noQuitButton(), "RSNOQUIT the footer has no QUIT GAME button")
        end)
        step("cursor away", function() return request("move 5 5"), 30, "cursor away" end)
        shot("mm-restart-pending")
        step("restart: core.restart twice", function()
            local mods = scriptDir:match("^(.*)[/\\][^/\\]+[/\\][Ss]cripts$") or "."
            local add = mods .. "\\" .. CORE .. "\\Scripts\\?.lua"
            if not package.path:find(add, 1, true) then package.path = package.path .. ";" .. add end
            local okM, RM = pcall(require, CORE:lower() .. ".restart")
            if not check(okM and type(RM) == "table", "RSMODULE %s.restart loads in the driver's state (%s)", CORE:lower(), okM and type(RM) or firstLine(RM)) then return end
            local m, mw = RM.mode()
            local a1, w1 = RM.start()
            local a2, w2 = RM.start()
            RS.mode, RS.s1, RS.s2 = tostring(m), tostring(a1) .. (w1 and (" " .. tostring(w1)) or ""), tostring(a2) .. (w2 and (" " .. tostring(w2)) or "")
            check(m == "direct", "RSMODE core.restart.mode() is direct on the dev copy (%s, %s)", tostring(m), tostring(mw))
            check(a1 == true, "RSSTART1 the first core.restart.start() is true (%s)", RS.s1)
            check(a2 == nil and w2 == "already started", "RSSTART2 the second is nil, \"already started\" (%s)", RS.s2)
        end)
        step("restart: save the facts", function()
            local text = string.format("mode=%s\nstart1=%s\nstart2=%s\nchecks=%d\nfailures=%d\n", RS.mode or "?", RS.s1 or "?", RS.s2 or "?", S.checks, S.failures)
            local f = io.open(FACTS, "w")
            if f then f:write(text); f:close() end
            local g = io.open(FACTS, "r")
            local back = g and g:read("a")
            if g then g:close() end
            check(back == text, "RSFACTS session 1's facts saved to restart-facts.txt")
        end)
        step("restart: click", function()
            if S.failures > 0 then
                say("RESTART not clicked: %d check(s) failed in session 1", S.failures)
                finish() -- END result=FAIL; the runner stops the game and the waiting helper
                return
            end
            local r = absR(footEl("restart"))
            if not check(r ~= nil, "RSPOINT RESTART NOW has a point to click") then finish() return end
            local x, y = center(r)
            say("CLICK RESTART NOW at (%d,%d)", x, y)
            request(string.format("click %d %d", x, y))
            -- The game closes; this session ends here without an END line.
            return after(120), 130, "the game to close after RESTART NOW"
        end)
        step("restart: still running", function() check(false, "RSQUIT the game did not close within 120 s of the RESTART NOW click") end)
        return
    end

    -- ---- session 2
    step("restart: session 1's facts", function()
        say("FACTS mode=%s start1=%s start2=%s checks=%s failures=%s", tostring(facts.mode), tostring(facts.start1), tostring(facts.start2), tostring(facts.checks), tostring(facts.failures))
        check(facts.mode == "direct" and facts.start1 == "true" and facts.start2 == "nil already started" and facts.failures == "0" and (tonumber(facts.checks) or 0) > 0,
            "RSFACTS2 session 1: mode direct, start() true then nil \"already started\", no failed check")
    end)
    menuUp("menu1")
    step("restart: not loaded", function()
        check(ModRef:GetSharedVariable(LOADED_KEY) == nil, "RSNOTLOADED %s did not load in the relaunched game", RSNAME)
    end)
    openMain("relaunched")
    step("restart: row off", function()
        local r = rowNamed(RSNAME)
        check(r ~= nil and r.toggle == "off" and r.icons == "-", "RSROW2 %s: off, no icon (%s, %s, %s)",
            RSNAME, tostring(r and r.toggle), tostring(r and r.state), tostring(r and r.icons))
        check(noneShown(), "RSNOPENDING nothing pending after the restart: no banner or RESTART NOW")
        local t = readFile("mods.txt")
        check(t ~= nil and t:find(RSNAME .. " : 0", 1, true) ~= nil, "RSTXT2 mods.txt has '%s : 0'", RSNAME)
    end)
    shot("mm-restart-relaunched")
    clickBox()
    waitFor(RSNAME .. " back on in mods.txt", txtHas(RSNAME .. " : 1"), 10)
    settle(1.5)
    step("restart: back on", function()
        check(pendingShown(), "RSSHOWN2 turned back on: the banner and RESTART NOW are shown again")
    end)
    endAndQuit()
end

-- ---------------------------------------------------------------- apply (Mod Manager v2 story 3): five sessions
local function buildApply()
    local A, B, C = MOD .. "ApplyA", MOD .. "ApplyB", MOD .. "ApplyC"
    local LOCK_REL = "NuclearNightmare\\Binaries\\Win64\\ue4ss\\Mods\\" .. A .. "\\Scripts\\main.lua" -- relative to the game folder
    local A_FILES = { "mod.json", "Scripts\\main.lua" }
    local SESSION = scriptDir .. "\\apply-session.txt"
    local n = 1
    do
        local f = io.open(SESSION, "r")
        if f then n = (tonumber((f:read("a") or ""):match("%d+")) or 0) + 1; f:close() end
        local g = io.open(SESSION, "w")
        if g then g:write(tostring(n)); g:close() end
    end
    say("APPLY session %d", n)
    -- Core's own nucleus.apply in this state (as the restart scenario's nucleus.restart): the natives are core's.
    local function core()
        local mods = scriptDir:match("^(.*)[/\\][^/\\]+[/\\][Ss]cripts$") or "."
        local add = mods .. "\\" .. CORE .. "\\Scripts\\?.lua"
        if not package.path:find(add, 1, true) then package.path = package.path .. ";" .. add end
        local okM, M = pcall(require, CORE:lower() .. ".apply")
        if okM and type(M) == "table" then return M end
        return nil, okM and type(M) or firstLine(M)
    end
    local function st()
        local M, why = core()
        if not M then return nil, "no " .. CORE:lower() .. ".apply: " .. tostring(why) end
        return M.status()
    end
    local function show(s, why)
        if not s then return "nil, " .. tostring(why) end
        return string.format("staged=%s result=%s reason=%s path=%s attempts=%s changes=%s", tostring(s.staged), tostring(s.result),
            tostring(s.reason), tostring(s.path), tostring(s.attempts), tostring(s.changes))
    end
    local function loaded(m) return ModRef:GetSharedVariable(m:lower() .. ".loaded") == true end
    local function startWaiting(id)
        step("apply: start the helper", function()
            local s, why = st()
            check(s ~= nil and s.staged == "pending", "APSTAGED%d the staged change is pending (%s)", id, show(s, why))
            local M = core()
            local r, rwhy
            if M then r, rwhy = M.start() end
            check(r == true, "APSTART%d core.apply.start() is true (%s, %s)", id, tostring(r), tostring(rwhy))
            s, why = st()
            check(s ~= nil and s.staged == "waiting", "APWAIT%d the helper waits (%s)", id, show(s, why))
        end)
    end
    -- Asks the runner to end this session ("kill" or "close"); a session with a failed check ends the run instead.
    local function endSession(how, label)
        step("apply: " .. how, function()
            if S.failures > 0 then
                say("APPLY not ended by %s: %d check(s) failed in session %d", how, S.failures, n)
                finish()
                return
            end
            say("%s requested", label)
            request(how)
            return after(60), 70, "the game to exit after " .. how
        end)
        step("apply: still running", function() check(false, "APEXIT the game did not exit within 60 s of %s", how) end)
    end
    local function menuUp(phase)
        waitWorld(phase, "NewMainMenu", 120)
        pastStartup()
        waitFor("the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
        settle(3)
    end

    menuUp("menu" .. n)
    if n == 1 then
        waitFor("the apply helper waiting", function() local s = st() return s ~= nil and s.staged == "waiting" end, 30)
        step("apply: session 1", function()
            local s, why = st()
            check(s ~= nil and s.staged == "waiting", "APWAIT1 the Mod Manager started the helper at launch: staged is waiting (%s)", show(s, why))
            check(s ~= nil and s.result == "none" and (s.changes or 0) > 0, "APRESULT1 no result yet, plan A staged (%s)", show(s, why))
            check(not loaded(A), "APNOTLOADED1 %s is not loaded yet", A)
        end)
        openMain("first")
        step("apply: pending", function()
            check(shownW(footEl("restart")) and textOf(mainEl("msg")) == BANNER and noQuitButton(), "APSHOWN1 the staged change is pending: the banner and RESTART NOW are shown, no QUIT GAME button")
        end)
        step("cursor away", function() return request("move 5 5"), 30, "cursor away" end)
        shot("mm-apply-pending")
        step("apply: click RESTART NOW", function()
            if S.failures > 0 then
                say("RESTART not clicked: %d check(s) failed in session 1", S.failures)
                finish()
                return
            end
            local r = absR(footEl("restart"))
            if not check(r ~= nil, "APPOINT RESTART NOW has a point to click") then finish() return end
            local x, y = center(r)
            say("CLICK RESTART NOW at (%d,%d)", x, y)
            request(string.format("click %d %d", x, y))
            -- The game closes, the helper applies A and starts the game again; this session ends without an END line.
            return after(120), 130, "the game to close after RESTART NOW"
        end)
        step("apply: still running", function() check(false, "APQUIT the game did not close within 120 s of the RESTART NOW click") end)
    elseif n == 2 then
        step("apply: session 2", function()
            check(loaded(A), "APLOADED2 %s loaded: plan A was applied before the relaunch", A)
            local s, why = st()
            check(s ~= nil and s.result == "applied" and s.staged == "none", "APRESULT2 the result is applied, nothing staged (%s)", show(s, why))
        end)
        openMain("session 2")
        waitFor("the Mod Manager acks the result", function() local s = st() return s ~= nil and s.result == "none" end, 10)
        step("apply: acked", function()
            local s, why = st()
            check(s ~= nil and s.result == "none", "APACKED2 the Mod Manager acked the result when its window opened (%s)", show(s, why))
        end)
        shot("mm-apply-applied")
        step("apply: stage B", function() return request("stage B"), 60, "stage B" end)
        startWaiting(2)
        endSession("kill", "KILL")
    elseif n == 3 then
        step("apply: session 3", function()
            check(loaded(A) and loaded(B), "APLOADED3 %s and %s loaded: plan B was applied after the kill", A, B)
            local s, why = st()
            check(s ~= nil and s.result == "applied" and s.staged == "none", "APRESULT3 the result is applied, nothing staged (%s)", show(s, why))
        end)
        step("apply: stage C", function() return request("stage C"), 60, "stage C" end)
        step("apply: lock", function() return request("lock " .. LOCK_REL), 30, "lock" end)
        step("apply: locked", function()
            local f = io.open(MODS_DIR .. "\\" .. A .. "\\Scripts\\main.lua", "r+b")
            if f then f:close() end
            check(f == nil, "APLOCK3 %s's Scripts\\main.lua can't be opened for writing (the runner holds it)", A)
        end)
        startWaiting(3)
        endSession("close", "CLOSE")
    elseif n == 4 then
        step("apply: session 4", function()
            local s, why = st()
            check(s ~= nil and s.result == "failed" and s.reason == "locked" and s.path == LOCK_REL and s.attempts == 1,
                "APRESULT4 the result is failed, locked, %s, attempt 1 (%s)", LOCK_REL, show(s, why))
            check(s ~= nil and s.staged ~= "none", "APPENDING4 plan C is still staged (%s)", show(s, why))
            local same, what = true, {}
            for _, rel in ipairs(A_FILES) do
                local got, want = readFile(A .. "\\" .. rel), readFile(ME .. "\\Scripts\\apply-expect\\" .. A .. "\\" .. rel)
                if got == nil or want == nil or got ~= want then same = false; what[#what + 1] = rel .. (got == nil and " missing" or (want == nil and " (no expected copy)" or " differs")) end
            end
            check(same, "APSAME4 %s's files are byte-identical to the fixture's after the rollback (%s)", A, #what > 0 and table.concat(what, ", ") or "all same")
            local cf = {}
            for _, rel in ipairs(A_FILES) do if readFile(C .. "\\" .. rel) ~= nil then cf[#cf + 1] = rel end end
            check(#cf == 0, "APNOC4 none of %s's files exist (%s)", C, #cf > 0 and table.concat(cf, ", ") or "none")
            local t = readFile("mods.txt")
            check(not loaded(C) and t ~= nil and not t:find(C, 1, true), "APNOTLOADED4 %s not loaded and not in mods.txt", C)
        end)
        openMain("session 4")
        step("apply: still pending", function()
            -- the message line holds the failure, so only the button shows the pending change
            check(shownW(footEl("restart")) and noQuitButton(), "APSHOWN4 plan C is still pending: RESTART NOW is shown, no QUIT GAME button")
        end)
        step("cursor away", function() return request("move 5 5"), 30, "cursor away" end)
        shot("mm-apply-failed")
        -- v2 story 26: the lock released, then the game's own QUIT with plan C staged: the helper applies it
        step("apply: unlock", function() return request("unlock"), 30, "unlock" end)
        step("apply: unlocked", function()
            local f = io.open(MODS_DIR .. "\\" .. A .. "\\Scripts\\main.lua", "r+b")
            if f then f:close() end
            check(f ~= nil, "APUNLOCK4 %s's Scripts\\main.lua can be opened for writing again", A)
            local s, why = st()
            check(s ~= nil and s.staged == "waiting", "APWAIT4 a helper waits to apply plan C (%s)", show(s, why))
        end)
        closeForQuit()
        step("apply: quit", function()
            if S.failures > 0 then
                say("QUIT not clicked: %d check(s) failed in session 4", S.failures)
                finish()
                return
            end
            local r = menuQuit()
            if not check(r ~= nil, "APQUITPOINT4 the game menu's QUIT has a point to click") then finish() return end
            clickQuit(r)
            -- The game closes, the helper applies C, the runner launches the game again: no END line here.
            return after(120), 130, "the game to close after QUIT"
        end)
        step("apply: still running", function() check(false, "APQUIT4 the game did not close within 120 s of the QUIT click") end)
    else
        step("apply: session 5", function()
            local s, why = st()
            check(s ~= nil and s.result == "applied" and s.staged == "none", "APRESULT5 the result is applied, nothing staged (%s)", show(s, why))
            local missing = {}
            for _, rel in ipairs(A_FILES) do if readFile(C .. "\\" .. rel) == nil then missing[#missing + 1] = rel end end
            check(#missing == 0, "APC5 %s's files are in place (missing: %s)", C, #missing > 0 and table.concat(missing, ", ") or "none")
            local t = readFile("mods.txt")
            check(t ~= nil and t:find(C .. " : 1", 1, true) ~= nil, "APTXT5 %s is on in mods.txt", C)
            check(loaded(C), "APLOADED5 %s loaded: plan C was applied after the game menu's QUIT", C)
        end)
        step("apply: end", function() finish() end)
    end
end

-- ---------------------------------------------------------------- browse (Mod Manager v2 story 4; VM, live catalog)
-- The Mod Manager's own log lines (CATALOG done) are read back from UE4SS.log (logCount); v2 story 9: BROWSE is a tab.
local DONE_LINE = "[" .. MOD .. "] CATALOG done "
-- v2 story 9: BROWSE and UPDATES are tabs of the one window; its list rows are the same m<n> rows.
-- The names of the list's visible rows, in order.
local function bwNames()
    local t = {}
    for _, r in ipairs(readRows()) do t[#t + 1] = r.name end
    return t
end
-- The row (1-based) whose name reads name, or nil.
local function bwRowNamed(name)
    for _, r in ipairs(readRows()) do if r.name == name then return r.n end end
    return nil
end
-- A click on tab t (installed, browse, updates), then a moment for the fill.
local function openTab(t, label)
    clickOn("the " .. t .. " tab " .. (label or ""), function() return tabEl(t) end)
    settle(2)
end
-- A click on row n's name: it selects the row and the details panel follows (story 16: hover only lights a row).
local function hoverRow(label, nOf)
    step("select " .. label, function()
        local n = nOf()
        local r = n and absR(rowText(n, "nm"))
        if not check(r ~= nil, "POINT %s has a point to hover", label) then return end
        local x, y = center(r)
        return request(string.format("click %d %d", x, y)), 40, "select " .. label
    end)
    settle(1.5)
end
-- Story 16: a row's main action is the details panel's button: select the row, then click that button.
local function clickRowAction(label, nOf, panelId)
    hoverRow(label .. "'s row", nOf)
    clickOn(label, function() return dpAct(panelId) end)
end

-- ---------------------------------------------------------------- v2 story 14: the drop-downs and the filter line
-- The filter row's drop-downs are core's (WBP_<Core>Dropdown: Btn, Value, Count, Chevron), tagged f.<k>. A click opens
-- core's internal window "#dd": its list "#dd:list" holds the options "#dd:o<n>" (WBP_<Core>Option: Btn, Label, Count,
-- TickMark). The filter line "fline" (WBP_<Core>FilterLine: Pre, Shown, Mid, Total, Post, Plate<i> with PlateText<i>,
-- Action holding CLEAR "#clear:fline") sits on the window under the row.
local DD = {}
function DD.text(id) return choiceText(fltEl(id)) end -- the closed control's value (its TextBlock "Value")
function DD.isOpen() return screenOf("#dd") ~= nil end
function DD.opt(n) local _, c = screenOf("#dd") return childTagged(prop(childTagged(c, "#dd:list"), "VBox"), "#dd:o" .. n) end
local function partText(w, part) local p = prop(w, part) return p and try(function() return p:GetText():ToString() end) end
-- The open list's options as drawn: { n, text, count, tick (the tick shows), ink (the label's colour) }.
function DD.options()
    local out = {}
    for n = 1, 64 do
        local o = DD.opt(n)
        if not o then break end
        if shownW(o) then
            local lab = prop(o, "Label")
            local c = lab and try(function() return lab.ColorAndOpacity.SpecifiedColor end)
            local ink = c and try(function() return string.format("%.3f,%.3f,%.3f,%.3f", c.R, c.G, c.B, c.A) end) or "?"
            -- clipped: the label wants more than it got (an option scrolled out of view has no rectangle: not judged)
            local lr, dw = absR(lab), lab and try(function() return lab:GetDesiredSize().X end)
            local clipped = lr ~= nil and type(dw) == "number" and dw * scale() > (lr.r - lr.l) + 2
            out[#out + 1] = { n = n, text = partText(o, "Label"), count = partText(o, "Count"), tick = visOf(prop(o, "TickMark")) == VIS_HTI, ink = ink, clipped = clipped }
        end
    end
    return out
end
-- The filter line as drawn: text "SHOWING X OF Y", shown, total, plates { text, ... }, clear (CLEAR shown).
function DD.line()
    local w = mainEl("fline")
    if not w then return nil end
    local r = { text = table.concat({ partText(w, "Pre") or "?", partText(w, "Shown") or "?", partText(w, "Mid") or "?", partText(w, "Total") or "?", partText(w, "Post") or "" }),
        shown = tonumber(partText(w, "Shown") or ""), total = tonumber(partText(w, "Total") or ""), plates = {} }
    for i = 0, 7 do if shownW(prop(w, "Plate" .. i)) then r.plates[#r.plates + 1] = partText(w, "PlateText" .. i) or "?" end end
    local act = prop(w, "Action")
    r.clear = shownW(act) and shownW(childTagged(act, "#clear:fline"))
    return r
end
function DD.lineText(l) return l and string.format("'%s' plates [%s] CLEAR %s", l.text, table.concat(l.plates, " | "), l.clear and "shown" or "hidden") or "none" end
-- Opens drop-down id (a real click on it) and judges its list (tag: the check's name, e.g. LYDDSHOW): want options, every
-- one with a count, exactly one tick (on the current value), an empty one (count 0) in another ink than a filled one; a
-- shot of the open list when shotLabel; then a real click on option n, or (n nil) ESCAPE (closes it, no change).
-- R.dd[id] keeps the options read.
function DD.pick(R, label, id, n, want, tag, shotLabel)
    clickOn(label .. " (open its list)", function() return prop(fltEl(id), "Btn") or fltEl(id) end)
    waitFor(label .. "'s list open", DD.isOpen, 10)
    settle(1)
    step(label .. ": the open list", function()
        local opts = DD.options()
        R.dd = R.dd or {}
        R.dd[id] = opts
        local cur = DD.text(id)
        local parts, counted, ticks, tickOn, empty, filled, clipped = {}, 0, 0, nil, nil, nil, {}
        for _, o in ipairs(opts) do
            parts[#parts + 1] = string.format("%s=%s%s", tostring(o.text), tostring(o.count), o.tick and "*" or "")
            if o.clipped then clipped[#clipped + 1] = tostring(o.text) end
            if o.count and o.count:match("^%d+$") then counted = counted + 1 end
            if o.tick then ticks, tickOn = ticks + 1, o.text end
            if o.count == "0" and not o.tick then empty = empty or o.ink end
            if o.count and o.count ~= "0" and not o.tick then filled = filled or o.ink end
        end
        say("DDLIST %s %s", id, table.concat(parts, ", "))
        check(#opts == want and counted == want and ticks == 1 and tickOn == cur and (empty == nil or filled == nil or empty ~= filled),
            "%s %s's list: %d options (want %d), %d with a count, %d tick(s) on %s (the control reads %s), empty ink %s, filled ink %s", tag, label, #opts, want,
            counted, ticks, tostring(tickOn), tostring(cur), tostring(empty), tostring(filled))
        check(#clipped == 0, "DDCLIP %s's options fit the list (%s)", label, #clipped == 0 and "none clipped" or ("clipped: " .. table.concat(clipped, ", ")))
        -- the control's value is not clipped: its desired width fits the room it got (2 px slack) and the chevron (the
        -- row's last part) ends inside the control
        local ctl = fltEl(id)
        local val = prop(ctl, "Value")
        local r, cr, chr = absR(val), absR(ctl), absR(prop(ctl, "Chevron"))
        local dw = val and try(function() return val:GetDesiredSize().X end)
        local s = scale()
        check(r ~= nil and cr ~= nil and type(dw) == "number" and dw * s <= (r.r - r.l) + 2 and (chr == nil or chr.r <= cr.r + 1),
            "DDFIT %s's value '%s' fits its control (desired %s x %.3f, drawn %s; chevron %s in %s)", label, tostring(cur), tostring(dw), s, rs(r), rs(chr), rs(cr))
    end)
    if shotLabel then shot(shotLabel) end
    if n then
        clickOn(label .. " option " .. n, function() local o = DD.opt(n) return prop(o, "Btn") or o end)
    else
        step(label .. ": ESCAPE", function() say("KEY ESCAPE") return request("key ESCAPE"), 30, "key ESCAPE" end)
        settle(1)
    end
    waitFor(label .. "'s list closed", function() return not DD.isOpen() end, 10)
    settle(1)
end
-- The filter row fits one line inside the card: every control's top within 4 px of the search box's and its right
-- edge inside the card (tag LYFIT / BWFIT).
function DD.fits(tag, ids)
    step(tag .. " the filter row fits", function()
        local card = cardRect()
        local q = absR(fltEl("q"))
        local bad = {}
        for _, id in ipairs(ids) do
            local r = absR(fltEl(id))
            if not (r and q and card and math.abs((r.t + r.b) / 2 - (q.t + q.b) / 2) <= 4 and r.r <= card.r) then bad[#bad + 1] = id .. " " .. rs(r) end
        end
        check(#bad == 0 and q ~= nil, "%s the filter row's controls sit on one line inside the card %s (%s)", tag, rs(card), #bad == 0 and "all" or table.concat(bad, ", "))
    end)
end

local function buildBrowse()
    local function waitDone(k, label)
        step("wait CATALOG done " .. label, function()
            local t0 = os.clock()
            return function()
                local n = logCount(DONE_LINE)
                if n == nil then return os.clock() - t0 > 20 end -- the log can't be read: go on after 20 s
                return n >= k
            end, 150, "CATALOG done " .. label
        end)
        step("CATALOG done " .. label, function()
            local n = logCount(DONE_LINE)
            check(n == nil or n >= k, "BWDONE %s %d CATALOG done line(s) (want %d)", label, n or -1, k)
        end)
    end
    local function key(k)
        step("key " .. k, function() say("KEY %s", k) return request("key " .. k), 30, "key " .. k end)
        settle(1)
    end

    -- 1. The menu, the startup refresh's done.
    waitWorld("menu1", "NewMainMenu", 120)
    pastStartup()
    waitFor("the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
    settle(2)
    waitDone(1, "startup")
    -- 2. Manage Mods (the installed rows, ROW lines), then the BROWSE tab.
    openMain("first")
    step("rows", function()
        local rows = readRows()
        check(#rows >= 3, "BWROWS %d installed rows", #rows)
        for _, r in ipairs(rows) do say("ROW %s | %s", r.name, r.ver) end
    end)
    openTab("browse", "first")
    step("browse opened", function()
        check((logCount("[" .. MOD .. "] BROWSE open ") or 0) >= 1 and shownW(fltEl("f.for")), "BWOPEN the BROWSE tab (BROWSE open logged, FOR shown)")
        local names = bwNames()
        check(#names >= 5, "BWLIST %d package rows (at least the five for this build): %s", #names, table.concat(names, ", "))
        say("BROWSE rows %s", table.concat(names, " | "))
        say("BROWSE age %s", tostring(textOf(mainEl("msg")))) -- story 4: the age line is the message line's
        local l = DD.line()
        say("BROWSE line %s", DD.lineText(l))
        check(l ~= nil and l.shown == #names and l.total == #names and #l.plates == 0 and not l.clear, "BWLINE0 the filter line reads %s (want SHOWING %d OF %d, no plate)",
            DD.lineText(l), #names, #names)
    end)
    DD.fits("BWFIT", { "f.cat.l", "f.cat", "f.scope.l", "f.scope", "f.for.l", "f.for" })
    step("cursor away", function() return request("move 5 5"), 30, "cursor away" end)
    settle(1)
    shot("browse")
    -- 3. v2 story 14: CATEGORY's drop-down (shot f14-bcat-open), AUDIO (its 5th option); SCOPE's (shot f14-scope-open),
    -- JUST YOU (its 2nd); each listed count equals the rows the choice then lists; the line with both plates (shot
    -- f14-line-browse); FOR's list (shot f14-for-open), ESCAPE: no change.
    local function countOf(id, text)
        for _, o in ipairs((R.dd or {})[id] or {}) do if o.text == text then return tonumber(o.count or "") end end
        return nil
    end
    DD.pick(R, "Category", "f.cat", 5, 15, "BWDDCAT", "f14-bcat-open")
    step("category audio", function()
        local t, n, want = DD.text("f.cat"), #bwNames(), countOf("f.cat", "Audio")
        check(t == "Audio", "BWCAT CATEGORY reads %s after a click on its option AUDIO (want AUDIO)", tostring(t))
        check(want ~= nil and n == want, "BWCOUNTCAT AUDIO's listed count %s equals the rows it lists (%d)", tostring(want), n)
    end)
    DD.pick(R, "Scope", "f.scope", 2, 5, "BWDDSCOPE", "f14-scope-open")
    step("scope client", function()
        local t, n, want = DD.text("f.scope"), #bwNames(), countOf("f.scope", "Just You")
        check(t == "Just You", "BWSCOPE SCOPE reads %s after a click on its option JUST YOU (want JUST YOU)", tostring(t))
        check(want ~= nil and n == want, "BWCOUNTSCOPE JUST YOU's listed count %s equals the rows it lists (%d)", tostring(want), n)
        local l = DD.line()
        say("BROWSE line %s", DD.lineText(l))
        check(l ~= nil and l.shown == n and l.total ~= nil and l.total >= n and table.concat(l.plates, " | ") == "Category: Audio | Scope: Just You" and l.clear,
            "BWLINE the filter line reads %s (want SHOWING %d OF n, CATEGORY: AUDIO | SCOPE: JUST YOU, CLEAR)", DD.lineText(l), n)
    end)
    step("cursor away (line)", function() return request("move 5 5"), 30, "cursor away" end)
    settle(1)
    shot("f14-line-browse")
    DD.pick(R, "FOR", "f.for", nil, 3, "BWDDFOR", "f14-for-open")
    step("for unchanged", function()
        local t = DD.text("f.for")
        check(t == "This Game" and #(DD.line() or { plates = {} }).plates == 2, "BWFOR ESCAPE closed FOR's list with no change (%s)", tostring(t))
    end)
    -- 4. Reset: BACK, then MANAGE MODS and BROWSE again (filters reset on open); the search box clicked, "clock", ENTER.
    clickOn("the window's BACK", hintBack)
    waitFor("the window closed", function() return screenOf("main") == nil end, 10)
    openMain("again")
    openTab("browse", "again")
    step("reset", function()
        local c, s = DD.text("f.cat"), DD.text("f.scope")
        local l = DD.line()
        check(c == "All" and s == "All" and l ~= nil and #l.plates == 0, "BWRESET the filters are reset on open (CATEGORY %s, SCOPE %s, line %s)", tostring(c), tostring(s), DD.lineText(l))
    end)
    clickOn("the search box", function() return fltEl("q") end)
    step("type clock", function() return request("type clock"), 30, "type clock" end)
    settle(2)
    key("ENTER")
    settle(1)
    step("search clock", function()
        local names = bwNames()
        check(#names == 1 and names[1] == "HUD Clock", "BWSEARCH 'clock' leaves one row: %s", table.concat(names, ", "))
    end)
    -- 5. The details panel on the first row (the pointer onto it), a screenshot.
    hoverRow("row 1", function() return 1 end)
    step("details", function()
        local t = textOf(dpEl("dp.title"))
        check(t == "HUD Clock", "BWDETAILS the details panel shows %s", tostring(t))
    end)
    step("cursor away (details)", function() return request("move 5 5"), 30, "cursor away" end)
    settle(1)
    shot("details")
    -- 6. REFRESH: a second done.
    clickOn("REFRESH", function() return footEl("refresh") end)
    waitDone(2, "after REFRESH")
    settle(2)
    step("browse: end", function() finish() end)
end

-- ---------------------------------------------------------------- install (Mod Manager v2 story 5; VM, live catalog)
-- Two sessions, counted in install-session.txt next to this file. Session 1: INSTALL on HUD Clock (its confirm, the
-- stage, RESTART NOW); session 2: HUD Clock applied by core's helper, loaded, and listed INSTALLED.
local function buildInstall()
    local HC_NAME, HC_TAG = "HUD Clock", "[HudClock]"
    local SESSION = scriptDir .. "\\install-session.txt"
    local n = 1
    do
        local f = io.open(SESSION, "r")
        if f then n = (tonumber((f:read("a") or ""):match("%d+")) or 0) + 1; f:close() end
        local g = io.open(SESSION, "w")
        if g then g:write(tostring(n)); g:close() end
    end
    say("INSTALL session %d", n)
    -- The catalog is the live one: session 1 records the version it offers, session 2 checks that one is installed.
    local VERSION = scriptDir .. "\\install-version.txt"
    local function applyStatus()
        local mods = scriptDir:match("^(.*)[/\\][^/\\]+[/\\][Ss]cripts$") or "."
        local add = mods .. "\\" .. CORE .. "\\Scripts\\?.lua"
        if not package.path:find(add, 1, true) then package.path = package.path .. ";" .. add end
        local okM, M = pcall(require, CORE:lower() .. ".apply")
        if not (okM and type(M) == "table") then return nil, "no " .. CORE:lower() .. ".apply" end
        return M.status()
    end
    local function show(s, why)
        if not s then return "nil, " .. tostring(why) end
        return string.format("staged=%s result=%s reason=%s attempts=%s changes=%s", tostring(s.staged), tostring(s.result), tostring(s.reason), tostring(s.attempts), tostring(s.changes))
    end
    local function waitLog(plain, label, sec)
        step("wait " .. label, function()
            return function() local k = logCount(plain) return k ~= nil and k >= 1 end, sec, label
        end)
    end
    local function search(text)
        clickOn("the search box", function() return fltEl("q") end)
        step("type " .. text, function() return request("type " .. text), 30, "type " .. text end)
        settle(2)
        step("key ENTER", function() return request("key ENTER"), 30, "key ENTER" end)
        settle(1)
    end
    local function openBrowse(label) openTab("browse", label) end

    waitWorld("menu" .. n, "NewMainMenu", 120)
    pastStartup()
    waitFor("the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
    settle(2)
    step("wait CATALOG done", function() return function() local k = logCount(DONE_LINE) return k ~= nil and k >= 1 end, 150, "CATALOG done" end)
    if n == 1 then
        openMain("first")
        openBrowse("first")
        search("clock")
        step("install: the row", function()
            local names = bwNames()
            check(#names == 1 and names[1] == HC_NAME, "INROW 'clock' leaves %s (%s)", HC_NAME, table.concat(names, ", "))
            local r = readRow(1)
            check(r ~= nil and r.state == "Not installed", "INSTATE %s reads NOT INSTALLED (%s)", HC_NAME, tostring(r and r.state))
            check(r ~= nil and r.act == "INSTALL", "INBUTTON %s's row shows INSTALL (%s)", HC_NAME, tostring(r and r.act))
        end)
        clickRowAction("INSTALL", function() return 1 end, "dp.inst")
        waitFor("the install confirm", CONF.isOpen, 15)
        settle(2)
        step("install: the confirm", function()
            local title, body = CONF.text("title"), CONF.text("body") or ""
            local v = tostring(title):match("^Install HUD Clock (%d+%.%d+%.%d+)%?$")
            check(v ~= nil, "INTITLE the confirm reads %s", tostring(title))
            local g = io.open(VERSION, "w")
            if g then g:write(v or ""); g:close() end
            check(body:find("Also installs:", 1, true) == nil, "INNOALSO no ALSO INSTALLS (the installed Nucleus meets HUD Clock's need)")
            check(body:find("^Download [%d%.]+ [KM]B$") ~= nil, "INSIZE the confirm reads %s", body)
            local ok = CONF.btn("ok")
            check(shownW(ok) and string.upper(tostring(ok and labelOf(ok))) == "INSTALL", "INOK the confirm shows INSTALL")
            CONF.look("INCONF", "INSTALL")
        end)
        step("cursor away", function() return request("move 5 5"), 30, "cursor away" end)
        settle(1)
        shot("install-confirm")
        clickOn("the confirm's INSTALL", function() return CONF.btn("ok") end)
        waitLog("[" .. MOD .. "] INSTALL done ", "INSTALL done", 300)
        settle(2)
        step("install: done", function()
            check((logCount("[" .. MOD .. "] INSTALL done outcome=ok ") or 0) == 1, "INDONE the stage ended ok")
            local s, why = applyStatus()
            check(s ~= nil and s.staged == "waiting", "INWAIT core's helper waits for the game to exit (%s)", show(s, why))
            local r = readRow(1)
            check(r ~= nil and r.state == "Pending restart", "INPENDING the row reads PENDING RESTART (%s)", tostring(r and r.state))
            check(r ~= nil and r.act ~= "INSTALL", "INNOBUTTON no INSTALL on a staged row (%s)", tostring(r and r.act))
            local msg = textOf(mainEl("msg"))
            check(msg == "HUD Clock installs when the game restarts", "INMSG the message reads %s", tostring(msg))
        end)
        step("cursor away", function() return request("move 5 5"), 30, "cursor away" end)
        settle(1)
        shot("install-pending")
        step("install: RESTART NOW shown", function()
            check(shownW(footEl("restart")) and noQuitButton(), "INRESTART RESTART NOW is shown, no QUIT GAME button")
        end)
        step("install: click RESTART NOW", function()
            if S.failures > 0 then
                say("RESTART not clicked: %d check(s) failed in session 1", S.failures)
                finish()
                return
            end
            local r = absR(footEl("restart"))
            if not check(r ~= nil, "INPOINT RESTART NOW has a point to click") then finish() return end
            local x, y = center(r)
            say("CLICK RESTART NOW at (%d,%d)", x, y)
            request(string.format("click %d %d", x, y))
            -- The game closes, core's helper applies the staged change and starts the game again: no END line here.
            return after(120), 130, "the game to close after RESTART NOW"
        end)
        step("install: still running", function() check(false, "INQUIT the game did not close within 120 s of the RESTART NOW click") end)
    else
        waitLog(HC_TAG, "HUD Clock's log line", 60)
        step("install: session 2", function()
            local s, why = applyStatus()
            check(s ~= nil and (s.result == "applied" or s.result == "none") and s.staged == "none", "INAPPLIED nothing staged any more (%s)", show(s, why))
            check((logCount(HC_TAG) or 0) >= 1, "INLOADED %s logs: HUD Clock runs", HC_TAG)
            local t = readFile("mods.txt") or ""
            local ih, ik = t:find("HudClock : 1", 1, true), t:find("Keybinds : 1", 1, true)
            check(ih ~= nil and ik ~= nil and ih < ik, "INMODSTXT mods.txt has HudClock : 1 above Keybinds : 1")
            local j = readFile("HudClock\\mod.json") or ""
            local g = io.open(VERSION, "r")
            local v = g and (g:read("a") or ""):match("^%d+%.%d+%.%d+")
            if g then g:close() end
            local found = j:match('"version"%s*:%s*"([^"]*)"')
            check(v ~= nil and found == v, "INJSON Mods/HudClock/mod.json is %s (offered %s)", tostring(found), tostring(v))
        end)
        openMain("session 2")
        openBrowse("session 2")
        search("clock")
        step("install: installed", function()
            local names = bwNames()
            check(#names == 1 and names[1] == HC_NAME, "INROW2 'clock' leaves %s (%s)", HC_NAME, table.concat(names, ", "))
            local r = readRow(1)
            check(r ~= nil and r.state == "Installed", "ININSTALLED %s reads INSTALLED (%s)", HC_NAME, tostring(r and r.state))
            check(r ~= nil and r.act ~= "INSTALL", "INNOBUTTON2 no INSTALL on an installed row (%s)", tostring(r and r.act))
        end)
        step("cursor away", function() return request("move 5 5"), 30, "cursor away" end)
        settle(1)
        shot("install-installed")
        step("install: end", function() finish() end)
    end
end

-- ---------------------------------------------------------------- update (Mod Manager v2 story 6; VM, fixture catalog)
-- Two sessions, counted in update-session.txt next to this file. Session 1: the title-screen notice, REVIEW, UPDATE TO
-- 0.3.1 and its confirm; MANAGE MODS: the notice line, UPDATES, the Nucleus update; BROWSE, WhistleMute's Details,
-- UNINSTALL and its confirm; RESTART NOW. Session 2: what core's helper applied.
-- A core element on the title-screen menu host (page 0 of the menu's root WidgetSwitcher), searched a few levels down.
local function menuHostEl(id)
    local page = try(function() return prop(menu(), "WidgetSwitcher_1"):GetChildAt(0) end)
    if not v(page) then return nil end
    local want = TAG .. id
    local function walk(w, depth)
        if not v(w) or depth > 4 then return nil end
        if ctag(w) == want then return w end
        local n = try(function() return w:GetChildrenCount() end) or 0
        for i = 0, n - 1 do
            local f = walk(try(function() return w:GetChildAt(i) end), depth + 1)
            if f then return f end
        end
        return nil
    end
    return walk(page, 0)
end
local function rvRow(k) local _, c = screenOf("revoked") return childTagged(prop(childTagged(c, "rv.list"), "VBox"), "rv.r" .. k) end
local function rvEl(k, part) return childTagged(prop(rvRow(k), "HBox"), "rv.r" .. k .. "." .. part) end
local function buildUpdate()
    local HC, NU, WM = "HUD Clock", "Nucleus (Mod Core)", "Whistle Emote Mute"
    local ORPH, BASE = "Mod Manager Orphan", "Mod Manager Base" -- v2 story 19: no catalog row; recorded in installed.txt / not
    local SESSION = scriptDir .. "\\update-session.txt"
    local n = 1
    do
        local f = io.open(SESSION, "r")
        if f then n = (tonumber((f:read("a") or ""):match("%d+")) or 0) + 1; f:close() end
        local g = io.open(SESSION, "w")
        if g then g:write(tostring(n)); g:close() end
    end
    say("UPDATE session %d", n)
    local function applyStatus()
        local add = MODS_DIR .. "\\" .. CORE .. "\\Scripts\\?.lua"
        if not package.path:find(add, 1, true) then package.path = package.path .. ";" .. add end
        local okM, M = pcall(require, CORE:lower() .. ".apply")
        if not (okM and type(M) == "table") then return nil, "no " .. CORE:lower() .. ".apply" end
        return M.status()
    end
    local function waitLogN(plain, k0, label, sec)
        step("wait " .. label, function() return function() local k = logCount(plain) return k ~= nil and k >= k0 end, sec, label end)
    end
    local function away() step("cursor away", function() return request("move 5 5"), 30, "cursor away" end) settle(1) end
    local function closeWin(id)
        step("close " .. id, function()
            if not screenOf(id) then return end
            local r = absR(closeOf(id))
            if not check(r ~= nil, "POINT %s's BACK has a point to click", id) then return end
            local x, y = center(r)
            say("CLICK %s BACK at (%d,%d)", id, x, y)
            return request(string.format("click %d %d", x, y)), 40, "close " .. id
        end)
        settle(1.5)
    end
    local function search(text)
        clickOn("the search box", function() return fltEl("q") end)
        step("type " .. text, function() return request("type " .. text), 30, "type " .. text end)
        settle(2)
        step("key ENTER", function() return request("key ENTER"), 30, "key ENTER" end)
        settle(1)
    end
    local UPD_DONE = "[" .. MOD .. "] UPDATE done "
    -- The core version the fixture catalog offers (deploy.ps1 made it one patch above core's build): its index.json (the
    -- package entry: its id followed by its name, unlike a dependsOn entry).
    local CORE_NEW = (readFile(ME .. "\\fixture\\index.json") or ""):match('"id":%s*"nuclearnightmare%-community%.' .. CORE:lower() .. '",%s*"name".-"versions":%s*%[%s*{%s*"version":%s*"([^"]+)"') or "?"
    local ARROW = "\u{2192}"
    -- v2 story 13: WhistleMute's installed version (the fixture offers one patch newer; deploy left it off)
    local WM_OLD = (readFile(ME .. "\\fixture\\whistle-old.txt") or ""):match("(%d+%.%d+%.%d+)") or "?"
    -- game update V8.3.6 story 4: Unverified Allow, a catalog-only fixture package made for another game build (its game
    -- version in fixture\unv-allow.txt) that allows unverified use; BROWSE offers it
    local UA = "Unverified Allow"
    local UA_VER = (readFile(ME .. "\\fixture\\unv-allow.txt") or ""):match("(V%d[%w%.]*)") or "?"
    local oldRel -- session 2: the helper's renamed copy bin\<Core>Restart.<txn>.old (from apply-result.txt)

    waitWorld("menu" .. n, "NewMainMenu", 120)
    pastStartup()
    waitFor("the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
    settle(2)
    step("wait CATALOG done", function() return function() local k = logCount(DONE_LINE) return k ~= nil and k >= 1 end, 150, "CATALOG done" end)
    settle(2)
    if n == 1 then
        -- 1. the title-screen notice
        waitFor("the title notice", function() return menuHostEl("tn.text") ~= nil end, 20)
        step("update: title notice", function()
            local t = textOf(menuHostEl("tn.text"))
            check(t == "HUD Clock 0.3.0 was revoked", "UPNOTICE the title screen reads %s", tostring(t))
            check(shownW(menuHostEl("tn.review")), "UPREVIEWBTN the title screen shows REVIEW")
            check((logCount("[" .. MOD .. "] NOTICE shown n=1") or 0) == 1, "UPNOTICELOG NOTICE shown n=1 logged once")
        end)
        away()
        shot("update-notice")
        -- 2. REVIEW, UPDATE TO 0.3.1, the confirm
        clickOn("the title notice's REVIEW", function() return menuHostEl("tn.review") end)
        waitFor("the revoked window", function() return screenOf("revoked") ~= nil and rvEl(1, "upd") ~= nil end, 15)
        settle(2)
        step("update: revoked window", function()
            check(textOf(rvEl(1, "name")) == HC, "UPRVNAME the revoked window's row is %s (%s)", HC, tostring(textOf(rvEl(1, "name"))))
            check(shownW(rvEl(1, "upd")) and shownW(rvEl(1, "un")), "UPRVBUTTONS UPDATE TO and UNINSTALL are shown")
            check(not shownW(rvRow(2)), "UPRVONE one revoked row")
        end)
        away()
        shot("update-revoked")
        -- v2 story 13: LATER (BACK), then UPDATE ALL in the window: HUD Clock (revoked, its fix) and core, not the off
        -- WhistleMute; one confirm, one stage job
        closeWin("revoked")
        openMain("update")
        step("update: the window", function()
            for _, r in ipairs(readRows()) do say("ROW %s | %s | %s | %s | %s", r.name, r.ver, r.state, r.flag or "-", r.act) end
            check(tabBadge("installed") == "(3)", "UPLINE the INSTALLED tab's badge reads %s (want (3): the off one counts)", tostring(tabBadge("installed")))
            check(shownW(fltEl("upall")) and labelOf(fltEl("upall")) == "UPDATE ALL (2)", "UPALLBTN the filter row shows %s (want UPDATE ALL (2))", tostring(labelOf(fltEl("upall"))))
            local w = readRow(bwRowNamed(WM) or 0) or {}
            check(w.state == "Off" and w.flag == "Update", "UPWMOFF %s reads %s with the flag %s", WM, tostring(w.state), tostring(w.flag))
            local h, c = readRow(bwRowNamed(HC) or 0) or {}, readRow(bwRowNamed(NU) or 0) or {}
            check(h.flag == "Revoked" and c.flag == "Update" and c.state == "Always on", "UPFLAGS %s REVOKED, %s UPDATE and ALWAYS ON (%s, %s, %s)", HC, NU, tostring(h.flag), tostring(c.flag), tostring(c.state))
        end)
        away()
        shot("p13-update-main")
        -- v2 story 28: the details panel of an installed mod reads its mod.json (version 0.9.0, the game, the need), whatever
        -- the fixture's catalog says for it (another game, core >=0.1.0, never offered): 0.8.0 (PanelAhead), 0.9.0
        -- (PanelEven) show no "Not offered"; 1.0.0 (PanelHeld) is an update held back and the line says so
        local GAME = (readFile(ME .. "\\fixture\\index.json") or ""):match('"game_builds":%s*%[%s*{%s*"version":%s*"([^"]+)"') or "?"
        -- a row below the fold has no geometry, so intoView would wheel up: these sit at the list's end, wheel down to them
        local function downTo(name, tries)
            step("view " .. name, function()
                local row = bwRowNamed(name)
                if not check(row ~= nil, "POINT %s is listed", name) then return end
                local rr, lr = absR(rowW(row)), absR(mainList())
                if rr and lr and rr.t >= lr.t - 1 and rr.b <= lr.b + 1 then return end
                if not lr or tries > 12 then check(false, "VIEW %s can't be scrolled into the list (%s in %s)", name, rs(rr), rs(lr)) return end
                local x, y = center(lr)
                local done = request(string.format("wheel %d %d %d", x, y, (rr and rr.t < lr.t) and 3 or -3))
                nested(function() settle(1) downTo(name, tries + 1) end)
                return done, 30, "wheel"
            end)
        end
        local function panelCase(word, tag, heldVer)
            local name = "Z Panel " .. word
            downTo(name, 1)
            hoverRow(name, function() return bwRowNamed(name) end)
            step("update: panel " .. word, function()
                local need = (readFile("Panel" .. word .. "\\mod.json") or ""):match('">=([%d%.]+)"') or "?"
                local ver, n1 = textOf(dpEl("dp.ver")) or "", textOf(dpVal("dp.n1")) or ""
                local lock = shownW(dpEl("dp.lock")) and (textOf(dpEl("dp.lock")) or "") or ""
                local want = "0.9.0 \u{B7} For game " .. GAME .. " \u{B7} On"
                local needWant = NU .. " " .. need .. " or later \u{B7} you have "
                local okLine
                if heldVer then
                    local other = lock:match("^Update " .. heldVer:gsub("%.", "%%.") .. " not offered: made for (V[%d%.]+) ")
                    okLine = other ~= nil and other ~= GAME and lock:find("It allows no other version.", 1, true) ~= nil
                else
                    okLine = lock == ""
                end
                check(ver == want and n1:sub(1, #needWant) == needWant and not shownW(dpEl("dp.n2")) and okLine,
                    "%s %s: %s | need %s | line %s", tag, name, ver, n1, lock ~= "" and lock or "-")
            end)
            away()
            shot("update-panel-" .. word:lower())
        end
        panelCase("Ahead", "UPAHEAD")
        panelCase("Even", "UPEVEN")
        panelCase("Held", "UPHELD", "1.0.0")
        step("update: back to the top", function() nested(function() intoView(1) end) end)
        clickOn("UPDATE ALL", function() return fltEl("upall") end)
        waitFor("the update-all confirm", CONF.isOpen, 15)
        settle(2)
        step("update: the confirm", function()
            local t, body = CONF.text("title"), CONF.text("body") or ""
            check(t == "Update 2 Mods?", "UPALLTITLE the confirm reads %s", tostring(t))
            check(body:find("Also installs:", 1, true) ~= nil and body:find("HUD Clock", 1, true) ~= nil, "UPALLALSO it lists the set (%s)", body)
            local ok = CONF.btn("ok")
            check(shownW(ok) and string.upper(tostring(ok and labelOf(ok))) == "UPDATE", "UPOK the confirm shows UPDATE")
            CONF.look("UPALLCONF", "UPDATE")
        end)
        away()
        shot("update-confirm")
        clickOn("the confirm's UPDATE", function() return CONF.btn("ok") end)
        waitLogN(UPD_DONE, 1, "UPDATE done (UPDATE ALL)", 300)
        settle(2)
        step("update: all staged", function()
            check((logCount(UPD_DONE .. "outcome=ok ") or 0) == 1, "UPDONEALL the UPDATE ALL stage ok (one job)")
            check((logCount("[" .. MOD .. "] NOTICE removed") or 0) == 1, "UPREMOVED NOTICE removed")
            check(not shownW(menuHostEl("tn.text")), "UPNONOTICE the title notice is gone")
            local h, c, w = readRow(bwRowNamed(HC) or 0) or {}, readRow(bwRowNamed(NU) or 0) or {}, readRow(bwRowNamed(WM) or 0) or {}
            check(h.flag == "After restart" and c.flag == "After restart" and w.flag == "Update", "UPPENDING the staged rows read AFTER RESTART, %s still UPDATE (%s, %s, %s)", WM,
                tostring(h.flag), tostring(c.flag), tostring(w.flag))
            local s0, why = applyStatus()
            check(s0 ~= nil and s0.staged == "waiting", "UPWAIT core's helper waits for the game to exit (%s)", s0 and tostring(s0.staged) or tostring(why))
        end)
        away()
        shot("update-staged")
        -- game update V8.3.6 story 4: BROWSE offers the version made for another build that allows unverified use; its
        -- confirm says so; confirming stages it (applied by the same restart)
        openTab("browse")
        search("unverified")
        step("update: unverified row", function()
            local n = bwRowNamed(UA)
            local r = readRow(n or 0)
            check(r ~= nil, "UNVROW BROWSE lists %s", UA)
            check(r ~= nil and r.state == "Not verified here", "UNVSTATE %s reads Not verified here (%s)", UA, tostring(r and r.state))
            check(r ~= nil and r.act == "INSTALL", "UNVBUTTON %s's row shows INSTALL (%s)", UA, tostring(r and r.act))
        end)
        clickRowAction("INSTALL (Unverified Allow)", function() return bwRowNamed(UA) end, "dp.inst")
        waitFor("the unverified install confirm", CONF.isOpen, 15)
        settle(2)
        step("update: unverified confirm", function()
            local t, body = CONF.text("title"), CONF.text("body") or ""
            check(t == "Install " .. UA .. " 0.1.0?", "UNVTITLE the confirm reads %s", tostring(t))
            check(UA_VER ~= "?" and body:find("was made for game " .. UA_VER .. " and is not verified on this game.", 1, true) ~= nil,
                "UNVNOTE the confirm's note reads %s (want ... made for game %s ...)", body, UA_VER)
            local ok = CONF.btn("ok")
            check(shownW(ok) and string.upper(tostring(ok and labelOf(ok))) == "INSTALL", "UNVOK the confirm shows INSTALL")
            CONF.look("UNVCONF", "INSTALL")
        end)
        away()
        shot("update-unverified-confirm")
        clickOn("the confirm's INSTALL", function() return CONF.btn("ok") end)
        waitLogN("[" .. MOD .. "] INSTALL done ", 1, "INSTALL done (Unverified Allow)", 300)
        settle(2)
        step("update: unverified staged", function()
            check((logCount("[" .. MOD .. "] INSTALL done outcome=ok ") or 0) == 1, "UNVDONE the Unverified Allow install staged ok")
            local r = readRow(bwRowNamed(UA) or 0)
            check(r ~= nil and r.act ~= "INSTALL", "UNVNOBUTTON no INSTALL on the staged row (%s)", tostring(r and r.act))
        end)
        step("update: RESTART NOW shown", function()
            check(shownW(footEl("restart")), "UPRESTART RESTART NOW is shown")
        end)
        step("update: click RESTART NOW", function()
            if S.failures > 0 then
                say("RESTART not clicked: %d check(s) failed in session 1", S.failures)
                finish()
                return
            end
            local r = absR(footEl("restart"))
            if not check(r ~= nil, "UPPOINT RESTART NOW has a point to click") then finish() return end
            local x, y = center(r)
            say("CLICK RESTART NOW at (%d,%d)", x, y)
            request(string.format("click %d %d", x, y))
            return after(120), 130, "the game to close after RESTART NOW"
        end)
        step("update: still running", function() check(false, "UPQUIT the game did not close within 120 s of the RESTART NOW click") end)
    else
        waitLogN("[HudClock]", 1, "HUD Clock's log line", 60)
        step("update: session 2", function()
            local s, why = applyStatus()
            check(s ~= nil and s.staged == "none", "UPAPPLIED nothing staged any more (%s)", s and string.format("staged=%s result=%s reason=%s", tostring(s.staged), tostring(s.result), tostring(s.reason)) or tostring(why))
            -- The fixture's core is the normal build with its mod.json version patched (READY reports the version built
            -- into its files): its mod.json, a READY line, and no test main.dll (check.ps1: no catalog-test.json read).
            local cj = readFile(CORE .. "\\mod.json") or ""
            check(cj:find('"version"%s*:%s*"' .. CORE_NEW:gsub("%.", "%%.") .. '"') ~= nil and (logCount("[" .. CORE .. "] READY version=") or 0) >= 1,
                "UPCORE %s %s installed and running", CORE, CORE_NEW)
            check((logCount("[HudClock]") or 0) >= 1, "UPLOADED [HudClock] logs: HUD Clock runs")
            local j = readFile("HudClock\\mod.json") or ""
            check(j:find('"version"%s*:%s*"0%.3%.1"') ~= nil, "UPJSON Mods/HudClock/mod.json is 0.3.1")
            check(readFile("HudClock\\Scripts\\old-0.3.0.txt") == nil, "UPOLDFILE the file only 0.3.0 had is gone")
            -- v2 story 13: the off WhistleMute was left out of UPDATE ALL: its old version, still off
            local wj = readFile("WhistleMute\\mod.json") or ""
            check(WM_OLD ~= "?" and wj:find('"version"%s*:%s*"' .. WM_OLD:gsub("%.", "%%.") .. '"') ~= nil, "UPWMKEPT WhistleMute keeps %s", WM_OLD)
            local t = readFile("mods.txt") or ""
            check(t:find("WhistleMute : 0", 1, true) ~= nil, "UPWMLINE mods.txt keeps WhistleMute : 0")
            local ih, ik = t:find("HudClock : 1", 1, true), t:find("Keybinds : 1", 1, true)
            check(ih ~= nil and ik ~= nil and ih < ik, "UPMODSTXT mods.txt keeps HudClock : 1 above Keybinds : 1")
            check(not shownW(menuHostEl("tn.text")), "UPNONOTICE2 no title notice")
            -- The helper renamed its running copy to bin\<Core>Restart.<txn>.old (core's self-update). A helper that
            -- starts in apply mode deletes it (story 3); none starts while nothing is staged, so the UNINSTALL below
            -- stages something and checks it is gone after core's helper started.
            local r = readFile("..\\" .. CORE .. "Data\\apply-result.txt") or ""
            local txn = r:match("txn\t(%x+)")
            oldRel = txn and (CORE .. "\\bin\\" .. CORE .. "Restart." .. txn .. ".old") or nil
            check(oldRel ~= nil and exists(oldRel), "UPOLDBEFORE the helper's renamed copy %s is there before a helper starts", tostring(oldRel))
        end)
        openMain("session 2")
        step("update: rows", function()
            local hc
            for _, r in ipairs(readRows()) do
                say("ROW %s | %s | %s", r.name, r.ver, r.icons)
                if r.name == HC then hc = r end
            end
            check(hc ~= nil and hc.ver == "0.3.1", "UPROW2 %s's row reads 0.3.1 (%s)", HC, hc and hc.ver or "no row")
            local w = readRow(bwRowNamed(WM) or 0) or {}
            -- (session 2 reads the live catalog, where this version is the newest: no UPDATE flag there)
            check(w.ver == WM_OLD and w.state == "Off", "UPWMROW2 %s %s, OFF (%s)", WM, tostring(w.ver), tostring(w.state))
        end)
        away()
        shot("update-session2")
        -- v2 story 19: a mod the verified catalog no longer lists. ModManagerOrphan is recorded in core's installed.txt (deploy.ps1
        -- wrote it): UNINSTALL, from the record; ModManagerBase has no record (hand-installed): no UNINSTALL, the line says why.
        step("update: the catalog-less rows", function()
            check(bwRowNamed(ORPH) ~= nil and bwRowNamed(BASE) ~= nil, "UPORPHROWS %s and %s are listed (%s)", ORPH, BASE, table.concat(bwNames(), ", "))
        end)
        hoverRow(BASE, function() return bwRowNamed(BASE) end)
        step("update: the hand-installed row's panel", function()
            local l = textOf(dpEl("dp.lock"))
            check(l == "Not installed by Nucleus, so it can't be uninstalled here. Remove its folder yourself." and not shownW(dpAct("dp.un")),
                "UPHAND %s's panel: %s, no UNINSTALL", BASE, tostring(l))
        end)
        shot("update-hand")
        hoverRow(ORPH, function() return bwRowNamed(ORPH) end)
        waitFor("the orphan's UNINSTALL", function() return shownW(dpAct("dp.un")) end, 15)
        step("update: the orphan's panel", function()
            check(not shownW(dpEl("dp.lock")) or (textOf(dpEl("dp.lock")) or "") == "", "UPORPHNOLINE %s's panel has no reason line (%s)", ORPH, tostring(textOf(dpEl("dp.lock"))))
        end)
        shot("update-orphan")
        clickOn("UNINSTALL (orphan)", function() return dpAct("dp.un") end)
        waitFor("the uninstall confirm (orphan)", CONF.isOpen, 15)
        settle(2)
        step("update: the orphan's uninstall confirm", function()
            local t, body = CONF.text("title"), CONF.text("body")
            check(t == "Uninstall " .. ORPH .. " 1.0.0?" and body == "Removes its files and its mods.txt line.", "UPORPHTITLE the confirm reads %s / %s", tostring(t), tostring(body))
            CONF.look("UPORPHCONF", "UNINSTALL")
        end)
        clickOn("the confirm's UNINSTALL (orphan)", function() return CONF.btn("ok") end)
        waitLogN("[" .. MOD .. "] UNINSTALL done ", 1, "UNINSTALL done (orphan)", 300)
        settle(2)
        step("update: the orphan's uninstall staged", function()
            check((logCount("[" .. MOD .. "] UNINSTALL done outcome=ok ") or 0) == 1, "UPORPHDONE the orphan's uninstall staged ok, from installed.txt (core story 73)")
            check((logCount("[" .. MOD .. "] UNINSTALL done outcome=not-in-catalog") or 0) == 0, "UPORPHNOTCAT never not-in-catalog")
        end)
        -- UNINSTALL HUD Clock 0.3.1 (its files from installed.txt, which the helper wrote): core's helper starts and
        -- waits, deleting the old helper copy. The run stops that helper before the game closes and the VM restore puts
        -- the copy back, so the removal is never applied.
        -- (v2 story 19: from the INSTALLED row, not BROWSE: session 2 reads the live catalog, whose HUD Clock is made for another
        -- game build, so BROWSE for this game no longer lists it)
        hoverRow(HC, function() return bwRowNamed(HC) end)
        waitFor("the details panel's UNINSTALL", function() return shownW(dpAct("dp.un")) end, 15)
        clickOn("UNINSTALL", function() return dpAct("dp.un") end)
        waitFor("the uninstall confirm", CONF.isOpen, 15)
        settle(2)
        step("update: the HUD Clock uninstall confirm", function()
            local t, body = CONF.text("title"), CONF.text("body")
            check(t == "Uninstall HUD Clock 0.3.1?" and body == "Removes its files and its mods.txt line.", "UPUNTITLE2 the confirm reads %s / %s", tostring(t), tostring(body))
            CONF.look("UPUNCONF", "UNINSTALL")
        end)
        away()
        shot("update-uninstall-confirm")
        clickOn("the confirm's UNINSTALL", function() return CONF.btn("ok") end)
        waitLogN("[" .. MOD .. "] UNINSTALL done ", 2, "UNINSTALL done (HUD Clock)", 300)
        settle(2)
        step("update: HUD Clock uninstall staged", function()
            check((logCount("[" .. MOD .. "] UNINSTALL done outcome=ok ") or 0) == 2, "UPUNDONE2 the HUD Clock uninstall staged ok (from installed.txt), after the orphan's")
            local s, why = applyStatus()
            check(s ~= nil and s.staged == "waiting", "UPWAIT2 core's helper started and waits (%s)", s and tostring(s.staged) or tostring(why))
        end)
        step("update: the helper's .old", function()
            if not oldRel then check(false, "UPOLD apply-result.txt names the change's txn") return end
            local untilT = os.clock() + 30
            return function()
                local gone = not exists(oldRel)
                if not gone and os.clock() < untilT then return false end
                check(gone, "UPOLD the helper's renamed copy %s is deleted once a helper starts", oldRel)
                return true
            end, 40, "the helper's .old to go"
        end)
        step("update: end", function() finish() end)
    end
end

-- ---------------------------------------------------------------- layout (Mod Manager v2 story 9; VM, the update fixture)
-- Two sessions, counted in layout-session.txt next to this file; deploy.ps1 -Scenario layout laid out the update
-- scenario's fixture (core's test main.dll, HUD Clock 0.3.0 revoked with 0.3.1 offered, WhistleMute installed, core one
-- patch newer and Waypoints offered). Session 1, through the one window (v2 story 13: the fixed card, core's tabs and
-- hints, the state column and flags, SHOW): MANAGE MODS (LYTABS, LYUPDCOUNT, LYSTATECOL, LYNODESC, LYALWAYS, LYFLAGS,
-- LYREVFIRST, LYCOUNT, LYHINTS, LYBACKRIGHT, LYNOBACK; shot p13-installed); DOWN moves the details panel (one PANEL
-- line), DOWN and UP over the rows, a hover (no PANEL line: it only lights the row, LYPANELHOVER) and a click (one PANEL
-- line, LYPANELCLICK); the panel on HUD Clock, its NEEDS in words (LYNEEDS; shot p13-panel); F2 does nothing (LYNOF2);
-- v2 story 14: the row fits (LYFIT); SHOW's drop-down
-- ON (its list LYDDSHOW, DDFIT, DDCLIP; shot f14-show-open), OFF, UPDATES (shot p13-updates), PROBLEMS, ALL (LYSHOW,
-- LYCOUNTSHOW); SHOW ON, CATEGORY's list (LYDDCAT; shot f14-cat-open), its first category with rows (the line LYLINE; shot
-- f14-line-installed); the pointer onto row 1, R (LYCLEAR, LYRFOCUS, LYRNOOP; shot f14-cleared); E: BROWSE (shot p13-browse); Y, "way", ENTER, ENTER (into the panel), ENTER on Waypoints' INSTALL and a click on
-- the confirm; the search cleared (Y, BACK x3, ENTER: it stays across tabs); a click on the INSTALLED tab, a click on HUD
-- Clock's UPDATE and on its confirm; keys to the Nucleus row (its always-on line, LYLOCKLINE), ENTER (into the panel), ENTER (UPDATE), ENTER; Q three times
-- (BROWSE with wrap, then INSTALLED); the off fixture's TURN ON (ON AFTER RESTART, UNDO), UNDO (OFF); keys to
-- WhistleMute's row, RIGHT into the panel (TURN OFF), ENTER (OFF AFTER RESTART, UNDO), DOWN to UNINSTALL, ENTER,
-- ENTER; a click on HUD Clock's CONFIGURE and its BACK; RESTART NOW. The card's rectangle is the same at every FIXSIZE
-- step (LYFIXSIZE). Session 2: Waypoints, HUD Clock 0.3.1 and the new core run, WhistleMute is gone; MANAGE MODS (shot
-- p13-session2); END. X, Y, Q and E are the keyboard twins of the gamepad's X, Y, LB and RB (core's window actions and
-- tab keys).
local function buildLayout()
    local HC, NU, WM, WP = "HUD Clock", "Nucleus (Mod Core)", "Whistle Emote Mute", "Map Waypoints+"
    local FX = "ModManagerFixture" -- v2 story 13: the off fixture turned on and back (ON AFTER RESTART, UNDO)
    local SESSION = scriptDir .. "\\layout-session.txt"
    local n = 1
    do
        local f = io.open(SESSION, "r")
        if f then n = (tonumber((f:read("a") or ""):match("%d+")) or 0) + 1; f:close() end
        local g = io.open(SESSION, "w")
        if g then g:write(tostring(n)); g:close() end
    end
    say("LAYOUT session %d", n)
    local CORE_NEW = (readFile(ME .. "\\fixture\\index.json") or ""):match('"id":%s*"nuclearnightmare%-community%.' .. CORE:lower() .. '",%s*"name".-"versions":%s*%[%s*{%s*"version":%s*"([^"]+)"') or "?"
    local function key(k)
        step("key " .. k, function() say("KEY %s", k) return request("key " .. k), 30, "key " .. k end)
        settle(1)
    end
    local function away() step("cursor away", function() return request("move 5 5"), 30, "cursor away" end) settle(1) end
    local function waitLogN(plain, k0, label, sec)
        step("wait " .. label, function() return function() local k = logCount(plain) return k ~= nil and k >= k0 end, sec, label end)
    end
    local function panelLines() return logCount("[" .. MOD .. "] PANEL ") or 0 end
    local function focusRow()
        for k = 1, 256 do
            if not rowW(k) then break end
            if rowHeld(k) then return k end
        end
        return nil
    end
    -- Typing needs the search box's text field to hold the keyboard focus: Ctrl+F puts the focus on the box; if core
    -- leaves it on the field (not typing yet), ENTER (Accept) starts typing.
    local function boxTyping() local b = prop(fltEl("q"), "Box") return b ~= nil and try(function() return b:HasKeyboardFocus() end) == true end
    local function searchKey()
        key("CTRLF")
        step("search: typing", function()
            if boxTyping() then return end
            say("KEY ENTER (the search field to typing)")
            return request("key ENTER"), 30, "key ENTER"
        end)
        settle(1)
    end
    -- v2 story 25 (R10): a search no mod matches, on the tab shown (tag I: INSTALLED, B: BROWSE). LYNOMATCH: NO MODS
    -- MATCH drawn with its centre within 24 px of the list's on both axes, the corner blank, the details panel not shown.
    -- Then the search is cleared with BACK and ENTER (no CLEAR line; ENTER focuses the first row, as before):
    -- LYCLEARED: the rows back, the panel shown on the first one, the centred text hidden, BROWSE's age line back.
    local function noMatch(tag, shotLabel)
        local query = "qzqzqz"
        step("layout: rows before " .. query .. " " .. tag, function() R.nmRows = #bwNames() end)
        searchKey()
        step("type " .. query, function() return request("type " .. query), 30, "type " .. query end)
        settle(2)
        step("layout: no match " .. tag, function()
            local t = mainEl("nomatch")
            local a, b = absR(t), absR(mainList())
            local dx, dy
            if a and b then dx, dy = (a.l + a.r - b.l - b.r) / 2, (a.t + a.b - b.t - b.b) / 2 end
            local corner = textOf(mainEl("msg"))
            local panel = mainEl("dp")
            check(#bwNames() == 0 and shownW(t) and textOf(t) == "No mods match" and dx ~= nil and math.abs(dx) <= 24 and math.abs(dy) <= 24
                and corner ~= nil and corner:match("^%s*$") ~= nil and panel ~= nil and not shownW(panel),
                "LYNOMATCH_%s %d rows, centred text %s '%s' %s in the list %s (off by %s, %s), corner '%s', panel shown %s", tag, #bwNames(),
                tostring(shownW(t)), tostring(textOf(t)), rs(a), rs(b), tostring(dx), tostring(dy), tostring(corner), tostring(shownW(panel)))
        end)
        away()
        shot(shotLabel)
        searchKey()
        for _ = 1, #query do key("BACK") end
        key("ENTER")
        settle(1.5)
        step("layout: cleared " .. tag, function()
            local rows, title = #bwNames(), textOf(dpEl("dp.title"))
            local corner = textOf(mainEl("msg")) or ""
            check(rows > 0 and rows == R.nmRows and not shownW(mainEl("nomatch")) and shownW(mainEl("dp")) and shownW(dpEl("dp.hd")) and title == (readRow(1) or {}).name
                and (tag ~= "B" or corner:find("Catalog updated", 1, true) ~= nil),
                "LYCLEARED_%s %d rows (before %s), the panel shows %s, centred text shown %s, corner '%s'", tag, rows, tostring(R.nmRows), tostring(title),
                tostring(shownW(mainEl("nomatch"))), corner)
        end)
    end
    -- Keys (UP / DOWN) until the row named name holds the focus, then (story 16) RIGHT off its box onto its name.
    local toRowRaw
    local function toRow(name)
        toRowRaw(name, 1)
        step("focus " .. name .. " name", function()
            local w = bwRowNamed(name)
            if w and hasKeyFocus(cell(w, "cb")) then return request("key RIGHT"), 30, "key RIGHT" end
        end)
        settle(1)
    end
    function toRowRaw(name, tries)
        step("focus " .. name .. " " .. tries, function()
            local want, at = bwRowNamed(name), focusRow()
            if not want or want == at or tries > 30 then return end
            -- No row focused (focus in the details panel after a dialog closed): UP leaves the panel through the filter
            -- and tab rows into the list's last row (core's lines: the list's rows first, then the window's own).
            local k = (at and at < want) and "DOWN" or "UP"
            say("KEY %s (row %s to %s's row %d)", k, tostring(at), name, want)
            local done = request("key " .. k)
            nested(function() settle(1) toRowRaw(name, tries + 1) end)
            return done, 30, "key " .. k
        end)
    end
    local function confirmed(what) waitFor("the " .. what .. " confirm", CONF.isOpen, 15) settle(2) end
    local function applyStatus()
        local add = MODS_DIR .. "\\" .. CORE .. "\\Scripts\\?.lua"
        if not package.path:find(add, 1, true) then package.path = package.path .. ";" .. add end
        local okM, M = pcall(require, CORE:lower() .. ".apply")
        if not (okM and type(M) == "table") then return nil, "no " .. CORE:lower() .. ".apply" end
        return M.status()
    end

    -- Core story 53: a focused row name with keys and with a gamepad current (the driver's device request), a revoked
    -- row's and a normal one's: CHIP.mark (NAMEMARK), shots c53-<tab>-<revoked|normal>-<keys|pad>. The normal row first, so both are reached by keys; ends on the revoked one.
    local devSeq = 0
    local function device(dev)
        step("device " .. dev, function()
            devSeq = devSeq + 1
            local val = string.format("%d %s %s", devSeq, dev, MOD)
            say("DEVICEREQ %s", val)
            ModRef:SetSharedVariable(CORE:lower() .. ".ui.devicetest", val)
            return after(1.5), 6, "device " .. dev
        end)
    end
    local function nameMarks(tab, normal)
        away()
        for _, row in ipairs({ { "normal", normal }, { "revoked", HC } }) do
            toRow(row[2])
            for _, dev in ipairs({ "keys", "pad" }) do
                if dev == "pad" then device("gamepad") end
                step("layout: name mark " .. tab .. " " .. row[1] .. " " .. dev, function()
                    local good, what = CHIP.mark(bwRowNamed(row[2]))
                    check(good, "NAMEMARK %s %s %s %s: no chip and no frame on the name, the row its band and bar (%s)", tab, row[1], dev, row[2], what)
                end)
                shot("c53-" .. tab .. "-" .. row[1] .. "-" .. dev)
            end
            device("none")
        end
    end

    -- v2 story 31 (R10): a revoked BROWSE row, its name focused by keys and then not, in Polar Night and nightmare: the
    -- state line reads Revoked, its Border draws nothing (BrushColor alpha 0: what is drawn) and the warning image shows.
    -- Shots c31-browse-revoked-<focused|unfocused>-<theme>; ends with the theme back and the revoked row focused.
    local function revokedLook(normal)
        for _, theme in ipairs({ "polar-night", "nightmare" }) do
            step("layout: revoked look " .. theme, function()
                ModRef:SetSharedVariable(CORE:lower() .. ".ui.theme", theme)
                return after(2.5), 10, "theme " .. theme
            end)
            for _, case in ipairs({ { "focused", HC }, { "unfocused", normal } }) do
                toRow(case[2])
                step("layout: revoked look " .. theme .. " " .. case[1], function()
                    local row = bwRowNamed(HC)
                    local line = row and rowText(row, "sub")
                    local text = line and textOf(line)
                    local alpha = try(function() return line.Background.BrushColor.A end)
                    local warn = row and shownW(cell(row, "w"))
                    local focus = row and CHIP.hasFocus(cell(row, "nm"))
                    check(type(text) == "string" and text:sub(1, 7) == "Revoked" and alpha == 0 and warn == true and focus == (case[1] == "focused"),
                        "REVLOOK %s %s the revoked row reads '%s', background alpha %s (want 0), warning %s, focused %s", theme, case[1],
                        tostring(text), tostring(alpha), tostring(warn), tostring(focus))
                end)
                shot("c31-browse-revoked-" .. case[1] .. "-" .. theme)
            end
        end
        step("layout: revoked look theme back", function()
            ModRef:SetSharedVariable(CORE:lower() .. ".ui.theme", "auto")
            return after(2.5), 10, "theme auto"
        end)
        toRow(HC)
    end

    waitWorld("menu" .. n, "NewMainMenu", 120)
    pastStartup()
    waitFor("the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
    settle(2)
    step("wait CATALOG done", function() return function() local k = logCount(DONE_LINE) return k ~= nil and k >= 1 end, 150, "CATALOG done" end)
    settle(2)
    -- v2 story 13: the card's rectangle never changes while the window is open (FIXSIZE <when> card=<rect> same=<0|1>).
    local function fixsize(label)
        step("layout: FIXSIZE " .. label, function()
            local r = cardRect()
            if label == "open" then R.card0 = r end
            say("FIXSIZE %s card=%s", label, rs(r))
            check(r ~= nil and sameRect(r, R.card0), "LYFIXSIZE %s the card keeps its rectangle %s (now %s)", label, rs(R.card0), rs(r))
        end)
    end
    local STATE_WORDS = { ["Always on"] = true, On = true, Off = true, Paused = true, ["On after restart"] = true, ["Off after restart"] = true }
    local FLAG_WORDS = { ["-"] = true, ["After restart"] = true, Revoked = true, Needs = true, Update = true }
    -- SHOW's rule over the rows of SHOW ALL (their state words and flags): the names SHOW value lists.
    local SHOW_OF = {
        on = function(r) return r.state == "On" or r.state == "Always on" or r.state == "On after restart" end,
        off = function(r) return r.state == "Off" or r.state == "Off after restart" or r.state == "Paused" end,
        updates = function(r) return r.flag == "Update" or r.flag == "Revoked" end,
        problems = function(r) return r.flag == "Revoked" or r.flag == "Needs" end,
    }
    -- v2 story 14: SHOW is core's drop-down: a click opens its list (judged: LYDDSHOW), a click on the value's option
    -- (ALL 1, ON 2, OFF 3, UPDATES 4, PROBLEMS 5). The rows compared as sets (SHOW ALL puts the revoked rows first, the
    -- others keep the installed order); the value's listed count equals the rows it lists (LYCOUNTSHOW).
    local SHOW_IDX = { all = 1, on = 2, off = 3, updates = 4, problems = 5 }
    local function showNext(value, shotLabel)
        DD.pick(R, "Show", "f.show", SHOW_IDX[value], 5, "LYDDSHOW", shotLabel)
        step("layout: SHOW " .. value, function()
            local want = {}
            for _, r in ipairs(R.all or {}) do if SHOW_OF[value] == nil or SHOW_OF[value](r) then want[#want + 1] = r.name end end
            local got = bwNames()
            table.sort(want)
            table.sort(got)
            local l = DD.line()
            check(table.concat(got, ",") == table.concat(want, ",") and tostring(DD.text("f.show")):upper() == value:upper(), "LYSHOW %s lists %s (want %s; SHOW reads %s; line %s)",
                value, table.concat(got, ", "), table.concat(want, ", "), tostring(DD.text("f.show")), DD.lineText(l))
            local listed
            for _, o in ipairs((R.dd or {})["f.show"] or {}) do if o.n == SHOW_IDX[value] then listed = tonumber(o.count or "") end end
            check(listed == #got and l ~= nil and l.shown == #got, "LYCOUNTSHOW SHOW %s's listed count %s, the rows %d, the line's %s", value, tostring(listed), #got, tostring(l and l.shown))
        end)
        fixsize("show " .. value)
    end
    if n == 1 then
        -- 2. MANAGE MODS: INSTALLED (v2 story 13: core's tabs and hints, the state column, the flags, the count)
        openMain("layout")
        fixsize("open")
        step("layout: installed", function()
            local rows = readRows()
            R.all = rows
            for _, r in ipairs(rows) do say("ROW %s | %s | %s | %s | %s | %s", r.name, r.ver, r.state, r.flag or "-", r.act, r.icons) end
            check(#rows >= 4, "LYINSTALLED INSTALLED lists %d rows (at least 4)", #rows)
            check(labelOf(tabEl("installed")) == "INSTALLED" and labelOf(tabEl("browse")) == "BROWSE" and labelOf(tabEl("catalogs")) == "CATALOGS" and tabEl("updates") == nil, "LYTABS three tabs of core's: %s, %s",
                tostring(labelOf(tabEl("installed"))), tostring(labelOf(tabEl("browse"))))
            check(tabBadge("installed") == "(2)", "LYUPDCOUNT the INSTALLED tab's badge reads %s (want (2))", tostring(tabBadge("installed")))
            local bad, desc = {}, 0
            for _, r in ipairs(rows) do
                if not (r.installed and STATE_WORDS[r.state] and FLAG_WORDS[r.flag]) then bad[#bad + 1] = r.name end
                if r.desc then desc = desc + 1 end
            end
            check(#bad == 0, "LYSTATECOL every row has a state word and at most one flag (%s)", #bad == 0 and "all" or table.concat(bad, ", "))
            check(desc == 0, "LYNODESC no description line on INSTALLED rows (%d shown)", desc)
            local nu, mm = bwRowNamed(NU), bwRowNamed("Mod Manager")
            check(nu and mm and readRow(nu).state == "Always on" and readRow(mm).state == "Always on", "LYALWAYS %s and Mod Manager read ALWAYS ON", NU)
            local hc = bwRowNamed(HC)
            check(hc and readRow(hc).flag == "Revoked" and readRow(nu).flag == "Update", "LYFLAGS %s's flag REVOKED, %s's UPDATE (%s, %s)", HC, NU,
                tostring(hc and readRow(hc).flag), tostring(nu and readRow(nu).flag))
            check(hc == 1, "LYREVFIRST the revoked %s sorts first (row %s)", HC, tostring(hc))
            local l = DD.line()
            check(l ~= nil and l.text == string.format("Showing %d of %d", #rows, #rows) and #l.plates == 0 and not l.clear,
                "LYCOUNT the filter line reads %s (want SHOWING %d OF %d, no plate, no CLEAR)", DD.lineText(l), #rows, #rows)
            -- the items are A, Y, F1, tabs; Nucleus puts an item's label in the last of its key-glyph slots: the nonempty one of 1..3
            local function hintLabel(i)
                for slot = 1, 3 do
                    local l = labelOf(hintEl(i, slot))
                    if l and l ~= "" then return l end
                end
                return ""
            end
            local hx, hy, hb = hintLabel(1), hintLabel(2), hintBack()
            local function unchip(t) return t and (t:gsub("^%[[^%]]*%] ", "")) end -- story 39: the keyboard chips
            check(unchip(hx) == "ACTIONS" and unchip(hy) == "SEARCH" and shownW(hb), "LYHINTS core's key hints: A %s, Y %s, B BACK %s (story 16: A ACTIONS, no X / F2)", tostring(hx), tostring(hy), tostring(shownW(hb)))
            local h1, rb = absR(hintEl(1)), absR(hb)
            check(h1 ~= nil and rb ~= nil and rb.l > h1.r and rb.b <= (R.card0 or rb).b + 1, "LYBACKRIGHT B BACK at the right, inside the card (%s, %s)", rs(h1), rs(rb))
            check(not shownW(closeOf("main")), "LYNOBACK no separate BACK button")
            local p = panelOf()
            check(p.shown and p.title ~= nil and not p.none, "LYPANEL the details panel shows %s", tostring(p.title))
        end)
        away()
        shot("p13-installed")
        -- 3. DOWN: one PANEL line; then DOWN over the rest of the rows (the card never moves); 4. a hover: one more
        step("layout: before DOWN", function() R.p0 = panelLines() end)
        key("DOWN")
        step("layout: after DOWN", function()
            local d = panelLines() - (R.p0 or 0)
            check(d == 1 and focusRow() == 2 and textOf(dpEl("dp.title")) == (readRow(2) or {}).name, "LYPANELDOWN DOWN: focus on row %s, %d PANEL line(s), the panel shows %s",
                tostring(focusRow()), d, tostring(textOf(dpEl("dp.title"))))
        end)
        for _ = 1, 6 do key("DOWN") end
        for _ = 1, 6 do key("UP") end
        fixsize("focus")
        -- story 16: hover only lights a row (the pointer onto row 3 changes nothing); a click selects it (one PANEL line)
        step("layout: before the hover", function() R.p1, R.t1 = panelLines(), textOf(dpEl("dp.title")) end)
        step("layout: hover row 3", function()
            local r = absR(rowText(3, "nm"))
            if not check(r ~= nil, "POINT row 3 has a point to hover") then return end
            local x, y = center(r)
            return request(string.format("move %d %d", x, y)), 30, "hover row 3"
        end)
        settle(1.5)
        step("layout: after the hover", function()
            local d = panelLines() - (R.p1 or 0)
            check(d == 0 and textOf(dpEl("dp.title")) == R.t1, "LYPANELHOVER the hover lights row 3 only: %d PANEL line(s), the panel still shows %s (was %s)", d, tostring(textOf(dpEl("dp.title"))), tostring(R.t1))
        end)
        hoverRow("row 3", function() return 3 end)
        step("layout: after the click", function()
            local d = panelLines() - (R.p1 or 0)
            check(d == 1 and textOf(dpEl("dp.title")) == (readRow(3) or {}).name, "LYPANELCLICK a click on row 3 selects it: %d PANEL line(s), the panel shows %s", d, tostring(textOf(dpEl("dp.title"))))
        end)
        -- the panel on HUD Clock (its NEEDS in words): shot p13-panel
        hoverRow(HC, function() return bwRowNamed(HC) end)
        step("layout: the panel's needs", function()
            -- UI design system story 4 (MM 3): the NEEDS caption and the need in words, separate texts; the version line
            -- starts with the version itself (no VERSION)
            local nc = textOf(childTagged(prop(dpEl("dp.n1"), "HBox"), "dp.n1.c"))
            local n1 = textOf(dpVal("dp.n1"))
            check(nc == "Needs" and n1 ~= nil and n1:find(" or later \u{B7} you have ", 1, true) ~= nil and not shownW(dpEl("dp.nh")),
                "LYNEEDS the panel's NEEDS caption %s, its value %s", tostring(nc), tostring(n1))
            local v = textOf(dpEl("dp.ver")) or ""
            check(v:find("^%d+%.%d+%.%d+ \u{B7} For game ") ~= nil and v:find("Version", 1, true) == nil and v:find(" \u{B7} Off$") == nil, "LYVERLINE the version line: %s", v)
            local cc, cv = textOf(childTagged(prop(dpEl("dp.cat"), "HBox"), "dp.cat.c")), textOf(dpVal("dp.cat"))
            check(cc == "Category" and cv ~= nil and cv ~= "" and textOf(dpVal("dp.who")) ~= nil, "LYCAPTIONS CATEGORY's caption %s and value %s, WHO NEEDS IT's value %s",
                tostring(cc), tostring(cv), tostring(textOf(dpVal("dp.who"))))
        end)
        away()
        shot("p13-panel")
        -- 5. story 16: the panel is always shown: F2 does nothing
        key("F2")
        step("layout: F2", function() check(shownW(mainEl("dp")), "LYNOF2 F2 does nothing: the details panel stays shown") end)
        fixsize("f2")
        -- 5b. SHOW: ON (its open list: shot f14-show-open), OFF, UPDATES (shot p13-updates), PROBLEMS, ALL; the row fits
        DD.fits("LYFIT", { "f.show.l", "f.show", "f.cat.l", "f.cat", "upall" })
        showNext("on", "f14-show-open")
        showNext("off")
        showNext("updates")
        away()
        shot("p13-updates")
        showNext("problems")
        showNext("all")
        -- 5c. v2 story 14: SHOW ON again, CATEGORY's list (shot f14-cat-open) and its first category with rows under SHOW
        -- ON; the line with two plates (LYLINE, shot f14-line-installed); the pointer onto row 1, R: every filter reset,
        -- no plate, no CLEAR, focus still on row 1, the menu and the window as they were (LYCLEAR, LYRFOCUS, LYRNOOP; shot
        -- f14-cleared)
        DD.pick(R, "Show", "f.show", 2, 5, "LYDDSHOW2")
        clickOn("CATEGORY (open its list)", function() return prop(fltEl("f.cat"), "Btn") or fltEl("f.cat") end)
        waitFor("CATEGORY's list open", DD.isOpen, 10)
        settle(1)
        step("layout: CATEGORY's list", function()
            local opts = DD.options()
            local parts, pick, ticks = {}, nil, 0
            for _, o in ipairs(opts) do
                parts[#parts + 1] = tostring(o.text) .. "=" .. tostring(o.count) .. (o.tick and "*" or "")
                if o.tick then ticks = ticks + 1 end
                if o.n >= 2 and o.n <= 12 and not pick and (tonumber(o.count or "") or 0) > 0 then pick = o end
            end
            say("DDLIST f.cat %s", table.concat(parts, ", "))
            R.catPick = pick
            check(#opts == 15 and ticks == 1 and pick ~= nil, "LYDDCAT CATEGORY's list: %d options (want 15), %d tick, the first with rows under SHOW ON: %s (%s)", #opts,
                ticks, tostring(pick and pick.text), tostring(pick and pick.count))
        end)
        shot("f14-cat-open")
        clickOn("CATEGORY's first option with rows", function() local o = R.catPick and DD.opt(R.catPick.n) return o and (prop(o, "Btn") or o) end)
        waitFor("CATEGORY's list closed", function() return not DD.isOpen() end, 10)
        settle(1)
        step("layout: the line", function()
            local l, n = DD.line(), #bwNames()
            local want = "Show: On | Category: " .. tostring(R.catPick and R.catPick.text)
            check(l ~= nil and l.shown == n and l.total == #(R.all or {}) and table.concat(l.plates, " | ") == want and l.clear and n == tonumber(R.catPick and R.catPick.count or ""),
                "LYLINE the filter line reads %s with %d rows listed (want SHOWING %d OF %d, %s, CLEAR)", DD.lineText(l), n, n, #(R.all or {}), want)
        end)
        away()
        shot("f14-line-installed")
        hoverRow("row 1 (before R)", function() return 1 end)
        step("layout: before R", function() R.rRow, R.rWorld, R.rTitle = focusRow(), worldName(), textOf(dpEl("dp.title")) say("RFOCUS before row %s, panel %s", tostring(R.rRow), tostring(R.rTitle)) end)
        -- Story 32: the printable R does nothing now; the filter line's CLEAR is a click.
        step("key R", function() say("KEY R") return request("key R"), 30, "key R" end)
        settle(1.5)
        step("layout: R does nothing", function()
            local l = DD.line()
            check(l ~= nil and l.clear and #l.plates >= 1 and (logCount("[" .. MOD .. "] CLEAR tab=installed") or 0) == 0,
                "LYRNOKEY the printable R clears nothing: %s, %d CLEAR line(s)", DD.lineText(l), logCount("[" .. MOD .. "] CLEAR tab=installed") or 0)
        end)
        clickOn("the filter line's CLEAR", function() local w = mainEl("fline") return w and childTagged(prop(w, "Action"), "#clear:fline") end)
        step("layout: CLEAR cleared", function()
            local l = DD.line()
            local n = #bwNames()
            check(l ~= nil and l.shown == n and l.total == n and #l.plates == 0 and not l.clear and DD.text("f.show") == "All" and DD.text("f.cat") == "All",
                "LYCLEAR CLEAR reset every filter: %s, SHOW %s, CATEGORY %s, %d rows", DD.lineText(l), tostring(DD.text("f.show")), tostring(DD.text("f.cat")), n)
            check(R.rRow ~= nil and textOf(dpEl("dp.title")) == (readRow(R.rRow) or {}).name, "LYRFOCUS the selection stays on row %s (the panel shows %s, row %s is %s; was %s; keyboard focus on row %s)", tostring(R.rRow), tostring(textOf(dpEl("dp.title"))), tostring(R.rRow), tostring((readRow(R.rRow) or {}).name), tostring(R.rTitle), tostring(focusRow()))
            check(screenOf("main") ~= nil and worldName() == R.rWorld and (logCount("[" .. MOD .. "] CLEAR tab=installed") or 0) == 1,
                "LYRNOOP the window and the menu as they were after R (world %s), one CLEAR line", worldName():match("/Game/[^ ]+") or "?")
        end)
        away()
        shot("f14-cleared")
        nameMarks("installed", FX)
        noMatch("I", "nomatch-installed")
        -- 6. E (RB): BROWSE
        key("E")
        settle(1)
        step("layout: browse", function()
            local names = bwNames()
            local wp = false
            for _, x in ipairs(names) do if x == WP then wp = true end end
            check((logCount("[" .. MOD .. "] BROWSE open ") or 0) >= 1 and #names >= 4 and wp, "LYBROWSE E: BROWSE lists %d rows with %s (%s)", #names, WP, table.concat(names, ", "))
            rowHeights("ROWHEIGHTBROWSE", "browse")
        end)
        fixsize("browse")
        away()
        shot("p13-browse")
        nameMarks("browse", WP) -- before the no-match step, whose clear leaves focus as the steps below expect it
        revokedLook(WP)
        noMatch("B", "nomatch-browse")
        -- 7. Y (the search box), "way", ENTER: the first row; ENTER on Waypoints' INSTALL; the confirm by a click
        searchKey()
        step("type way", function() return request("type way"), 30, "type way" end)
        settle(2)
        key("ENTER")
        settle(1)
        step("layout: search", function()
            local names = bwNames()
            do -- where the keyboard focus is (diagnosis for a miss)
                local at = {}
                for _, part in ipairs({ "cb", "nm", "tx", "vr" }) do if hasKeyFocus(cell(1, part)) then at[#at + 1] = "m1." .. part end end
                for _, id in ipairs({ "dp.tog", "dp.inst", "dp.cfg", "dp.det", "dp.fg", "dp.un" }) do if hasKeyFocus(dpAct(id)) then at[#at + 1] = id end end
                if hasKeyFocus(hintBack()) then at[#at + 1] = "BACK" end
                if boxTyping() then at[#at + 1] = "search box" end
                say("SEARCHFOCUS after ENTER: %s", #at > 0 and table.concat(at, ", ") or "none found")
            end
            check(#names == 1 and names[1] == WP and focusRow() == 1, "LYSEARCH 'way' leaves %s with the focus on its row (%s; focus row %s)", WP, table.concat(names, ", "), tostring(focusRow()))
            check((readRow(1) or {}).act == "INSTALL" and shownW(dpAct("dp.inst")) and labelOf(dpAct("dp.inst")) == "INSTALL",
                "LYWPINSTALL %s's panel offers INSTALL (row %s)", WP, tostring((readRow(1) or {}).act))
        end)
        key("ENTER") -- story 16: A on the row goes into the panel, onto INSTALL
        step("layout: in the panel (INSTALL)", function() check(hasKeyFocus(dpAct("dp.inst")), "LYENTRY A on the row moved focus to the panel's INSTALL") end)
        shot("s16-browse-install")
        key("ENTER")
        confirmed("install")
        step("layout: the install confirm", function()
            local t = CONF.text("title") or ""
            check(t:find("Install Map Waypoints+ ", 1, true) == 1, "LYINTITLE the confirm reads %s", t)
            CONF.look("LYINCONF", "INSTALL")
        end)
        clickOn("the confirm's INSTALL", function() return CONF.btn("ok") end)
        waitLogN("[" .. MOD .. "] INSTALL done ", 1, "INSTALL done", 300)
        settle(2)
        step("layout: installed Waypoints", function()
            check((logCount("[" .. MOD .. "] INSTALL done outcome=ok ") or 0) == 1, "LYINDONE the Waypoints install staged ok")
        end)
        -- 7b. the search stays across tabs: cleared (Y, BACK x3, ENTER)
        searchKey()
        for _ = 1, 3 do key("BACK") end
        key("ENTER")
        -- 8. the INSTALLED tab by a click (core's tab); HUD Clock's UPDATE by a click, its confirm
        openTab("installed")
        step("layout: installed by a click", function()
            check(bwRowNamed(HC) ~= nil and bwRowNamed(WP) == nil, "LYUPDROWS a click on INSTALLED: %s listed (%s)", HC, table.concat(bwNames(), ", "))
        end)
        hoverRow("HUD Clock (UPDATE)", function() return bwRowNamed(HC) end)
        step("layout: HUD Clock's panel", function()
            check(shownW(dpAct("dp.inst")) and labelOf(dpAct("dp.inst")) == "UPDATE", "LYHCUPDATE %s's panel offers UPDATE (%s)", HC, tostring(labelOf(dpAct("dp.inst"))))
        end)
        clickOn("HUD Clock's UPDATE", function() return dpAct("dp.inst") end)
        confirmed("install")
        clickOn("the confirm's UPDATE", function() return CONF.btn("ok") end)
        waitLogN("[" .. MOD .. "] UPDATE done ", 1, "UPDATE done (HUD Clock)", 300)
        settle(2)
        step("layout: HUD Clock staged", function()
            check((logCount("[" .. MOD .. "] UPDATE done outcome=ok ") or 0) == 1, "LYUPD1 the HUD Clock update staged ok")
        end)
        -- 9. keys to the Nucleus row, ENTER, then ENTER on the confirm's UPDATE
        toRow(NU)
        step("layout: Nucleus focused", function()
            check(focusRow() ~= nil and focusRow() == bwRowNamed(NU), "LYCOREFOCUS the keys reach %s's row (focus row %s)", NU, tostring(focusRow()))
            local l = textOf(dpEl("dp.lock"))
            check(l == "Always on: other mods need it. Remove it with the installer." and not shownW(dpAct("dp.tog")) and not shownW(dpAct("dp.un")),
                "LYLOCKLINE %s's panel: %s, no TURN OFF, no UNINSTALL", NU, tostring(l))
        end)
        key("ENTER") -- into the panel, onto UPDATE (Nucleus is always on: no TURN OFF)
        key("ENTER")
        confirmed("install")
        step("layout: the Nucleus confirm", function()
            local t = CONF.text("title") or ""
            check(t:find("Update Nucleus (Mod Core) ", 1, true) == 1 and t:find(CORE_NEW, 1, true) ~= nil, "LYCORETITLE the confirm reads %s", t)
            CONF.look("LYUPCONF", "UPDATE")
        end)
        key("RIGHT") -- the confirm's focus starts on CANCEL
        step("layout: onto UPDATE", function() check(hasKeyFocus(CONF.btn("ok")), "LYUPKEY RIGHT: the focus is on UPDATE") end)
        key("ENTER")
        waitLogN("[" .. MOD .. "] UPDATE done ", 2, "UPDATE done (Nucleus)", 300)
        settle(2)
        step("layout: Nucleus staged", function()
            check((logCount("[" .. MOD .. "] UPDATE done outcome=ok ") or 0) == 2, "LYUPD2 the Nucleus update staged ok")
        end)
        -- 10. Q three times (core's tab keys, with wrap): CATALOGS, BROWSE, then INSTALLED again
        key("Q")
        key("Q")
        key("Q")
        step("layout: installed again", function()
            check(bwRowNamed(WM) ~= nil and bwRowNamed(WP) == nil, "LYQQ Q three times: INSTALLED again (%s listed, %s not)", WM, WP)
        end)
        -- 10b. the off fixture: TURN ON (ON AFTER RESTART), the toggle reads UNDO; UNDO: OFF again, nothing else pending
        toRow(FX)
        key("RIGHT")
        step("layout: the fixture's TURN ON", function()
            check(hasKeyFocus(dpAct("dp.tog")) and labelOf(dpAct("dp.tog")) == "TURN ON" and textOf(dpEl("dp.title")) == FX, "LYFXON RIGHT: TURN ON for %s (%s)", FX, tostring(labelOf(dpAct("dp.tog"))))
        end)
        key("ENTER")
        waitLogN("[" .. MOD .. "] TOGGLE " .. FX .. " on", 1, "TOGGLE " .. FX .. " on", 15)
        settle(1)
        step("layout: ON AFTER RESTART", function()
            local r = readRow(bwRowNamed(FX) or 0) or {}
            check(r.state == "On after restart" and labelOf(dpAct("dp.tog")) == "UNDO", "LYONAFTER %s reads %s, the toggle %s", FX, tostring(r.state), tostring(labelOf(dpAct("dp.tog"))))
        end)
        fixsize("toggle")
        toRow(FX)
        key("RIGHT")
        step("layout: UNDO focused", function() check(hasKeyFocus(dpAct("dp.tog")) and labelOf(dpAct("dp.tog")) == "UNDO", "LYUNDOFOCUS RIGHT: UNDO (%s)", tostring(labelOf(dpAct("dp.tog")))) end)
        key("ENTER")
        waitLogN("[" .. MOD .. "] TOGGLE " .. FX .. " off", 1, "TOGGLE " .. FX .. " off", 15)
        settle(1)
        step("layout: UNDO", function()
            local r = readRow(bwRowNamed(FX) or 0) or {}
            check(r.state == "Off" and labelOf(dpAct("dp.tog")) == "TURN ON", "LYUNDO UNDO: %s reads %s, the toggle %s", FX, tostring(r.state), tostring(labelOf(dpAct("dp.tog"))))
        end)
        -- 10c. WhistleMute: RIGHT into the panel (TURN OFF, its first button), ENTER (UNDO then); DOWN to UNINSTALL (apart
        -- at the bottom), ENTER, ENTER
        toRow(WM)
        key("RIGHT")
        step("layout: in the panel", function()
            check(hasKeyFocus(dpAct("dp.tog")) and textOf(dpEl("dp.title")) == WM, "LYRIGHT RIGHT: the panel's first button for %s (%s)", WM, tostring(textOf(dpEl("dp.title"))))
        end)
        step("layout: TURN OFF", function() check(hasKeyFocus(dpAct("dp.tog")) and labelOf(dpAct("dp.tog")) == "TURN OFF", "LYTOGFOCUS RIGHT: TURN OFF") end)
        key("ENTER")
        waitLogN("[" .. MOD .. "] TOGGLE WhistleMute off", 1, "TOGGLE WhistleMute off", 15)
        settle(1)
        step("layout: toggled", function()
            local t = readFile("mods.txt") or ""
            check(t:find("WhistleMute : 0", 1, true) ~= nil, "LYTOGGLE ENTER: WhistleMute off in mods.txt")
            local r = readRow(bwRowNamed(WM) or 0) or {}
            check(r.state == "Off after restart" and labelOf(dpAct("dp.tog")) == "UNDO", "LYOFFAFTER %s reads %s, the toggle %s", WM, tostring(r.state), tostring(labelOf(dpAct("dp.tog"))))
        end)
        key("DOWN")
        step("layout: UNINSTALL", function() check(hasKeyFocus(dpAct("dp.un")), "LYUNFOCUS DOWN: UNINSTALL, apart below the other buttons") end)
        key("ENTER")
        confirmed("uninstall")
        step("layout: the uninstall confirm", function()
            local t = CONF.text("title")
            check(t ~= nil and t:find("^Uninstall Whistle Emote Mute %d+%.%d+%.%d+%?$") ~= nil, "LYUNTITLE the confirm reads %s", tostring(t))
            CONF.look("LYUNCONF", "UNINSTALL")
        end)
        key("RIGHT")
        step("layout: onto UNINSTALL", function() check(hasKeyFocus(CONF.btn("ok")), "LYUNKEY RIGHT: the focus is on UNINSTALL") end)
        key("ENTER")
        waitLogN("[" .. MOD .. "] UNINSTALL done ", 1, "UNINSTALL done", 300)
        settle(2)
        step("layout: uninstalled", function()
            check((logCount("[" .. MOD .. "] UNINSTALL done outcome=ok ") or 0) == 1, "LYUNDONE the WhistleMute uninstall staged ok")
            local s, why = applyStatus()
            check(s ~= nil and s.staged == "waiting", "LYWAIT core's helper waits for the game to exit (%s)", s and tostring(s.staged) or tostring(why))
        end)
        -- 11. CONFIGURE on HUD Clock by a click, then BACK. Keys bring its row into view first: the list scrolled to
        -- WhistleMute's row, and a row scrolled out of the list still has a rectangle (VM layout run 1 clicked the filters).
        toRow(HC)
        clickRowAction("HUD Clock's CONFIGURE", function() return bwRowNamed(HC) end, "dp.cfg")
        waitFor("Configure for HUD Clock", function() return screenOf("configure") ~= nil and cfgText("title") ~= nil end, 15)
        settle(1)
        step("layout: Configure", function() check(tostring(cfgText("title")):upper() == HC:upper(), "LYCFG CONFIGURE opens Configure for %s (%s)", HC, tostring(cfgText("title"))) end)
        closeConfigure("HUD Clock")
        -- 12. RESTART NOW
        step("layout: RESTART NOW shown", function() check(shownW(footEl("restart")), "LYRESTART RESTART NOW is shown") end)
        step("layout: click RESTART NOW", function()
            if S.failures > 0 then
                say("RESTART not clicked: %d check(s) failed in session 1", S.failures)
                finish()
                return
            end
            local r = absR(footEl("restart"))
            if not check(r ~= nil, "LYPOINT RESTART NOW has a point to click") then finish() return end
            local x, y = center(r)
            say("CLICK RESTART NOW at (%d,%d)", x, y)
            request(string.format("click %d %d", x, y))
            return after(120), 130, "the game to close after RESTART NOW"
        end)
        step("layout: still running", function() check(false, "LYQUIT the game did not close within 120 s of the RESTART NOW click") end)
    else
        waitLogN("[HudClock]", 1, "HUD Clock's log line", 60)
        waitLogN("[Waypoints]", 1, "Waypoints' log line", 60)
        step("layout: session 2", function()
            local s, why = applyStatus()
            check(s ~= nil and s.staged == "none", "LYAPPLIED nothing staged any more (%s)", s and string.format("staged=%s result=%s", tostring(s.staged), tostring(s.result)) or tostring(why))
            local cj = readFile(CORE .. "\\mod.json") or ""
            check(cj:find('"version"%s*:%s*"' .. CORE_NEW:gsub("%.", "%%.") .. '"') ~= nil and (logCount("[" .. CORE .. "] READY version=") or 0) >= 1,
                "LYCORE %s %s installed and running", CORE, CORE_NEW)
            check((logCount("[HudClock]") or 0) >= 1 and (readFile("HudClock\\mod.json") or ""):find('"version"%s*:%s*"0%.3%.1"') ~= nil, "LYHC HUD Clock 0.3.1 runs")
            check((logCount("[Waypoints]") or 0) >= 1 and readFile("Waypoints\\mod.json") ~= nil, "LYWP Waypoints is installed and runs")
            local t = readFile("mods.txt") or ""
            check(readFile("WhistleMute\\mod.json") == nil and not t:find("WhistleMute", 1, true), "LYWMGONE WhistleMute's files and mods.txt line are gone")
            local iw, ik = t:find("Waypoints : 1", 1, true), t:find("Keybinds : 1", 1, true)
            check(iw ~= nil and ik ~= nil and iw < ik, "LYMODSTXT mods.txt has Waypoints : 1 above Keybinds : 1")
        end)
        openMain("session 2")
        step("layout: rows", function()
            local hc
            for _, r in ipairs(readRows()) do
                say("ROW %s | %s | %s | %s", r.name, r.ver, r.state, r.act)
                if r.name == HC then hc = r end
            end
            check(hc ~= nil and hc.ver == "0.3.1", "LYROW2 %s's row reads 0.3.1 (%s)", HC, hc and hc.ver or "no row")
            check(bwRowNamed(WP) ~= nil and bwRowNamed(WM) == nil, "LYROWS2 %s listed, %s gone", WP, WM)
        end)
        away()
        shot("p13-session2")
        step("layout: end", function() finish() end)
    end
end

-- ---------------------------------------------------------------- pause (Mod Manager v2 story 11; v2 story 13's words)
-- Three sessions (VM only; -RepeatUntilEnd), counted in pause-session.txt next to this file. deploy.ps1 -Test -Scenario
-- pause installed HUD Clock (with a pak, HudClock_P.pak), WhistleMute and Waypoints, all on; ModManagerBase and
-- ModManagerDep off, the only fixture pak ModManagerPakOff_P.pak.disabled (off); pause-keep.txt names this driver.
-- Session 1: the three loaded; their mods.txt, settings files and the Mod Manager's state.json saved next to this file
-- (pause-s1-*); PAUSE MODS (PAUSE stage n=3, PAUSE keep=ModManagerDriver), core's helper waiting; RESTART NOW.
-- Session 2: none of the three loaded (core, the Mod Manager and this driver are); the pak .disabled, their lines 0;
-- NucleusData\paused.txt lists 3 mods; the title-screen notice MODS PAUSED (3) · RESUME; the window's notice slot with
-- the one RESUME MODS, no PAUSE MODS, the three rows PAUSED, the two off fixtures OFF, core and the Mod Manager ALWAYS ON
-- (shot p13-paused); the settings as saved; the slot's RESUME MODS (ENABLE stage n=3), RESTART NOW. Session 3: the
-- three loaded again, mods.txt byte-identical to session 1's, the pak back, paused.txt gone, no notice, the settings as
-- saved; END. (run.ps1's FILES line compares mods.txt's hash and the pak names before and after the run.)
local function buildPause()
    local HC, WM, WP = "HUD Clock", "Whistle Emote Mute", "Map Waypoints+"
    local MODS3 = { "HudClock", "WhistleMute", "Waypoints" }
    local SESSION = scriptDir .. "\\pause-session.txt"
    local n = 1
    do
        local f = io.open(SESSION, "r")
        if f then n = (tonumber((f:read("a") or ""):match("%d+")) or 0) + 1; f:close() end
        local g = io.open(SESSION, "w")
        if g then g:write(tostring(n)); g:close() end
    end
    say("PAUSE session %d", n)
    local PAK = "..\\..\\..\\..\\Content\\Paks\\HudClock_P.pak"
    local PAUSED = "..\\" .. CORE .. "Data\\paused.txt"
    -- The files a switch must never touch: every mod's settings, the Mod Manager's state.
    local KEEP = { "ModManager\\state.json" }
    for _, m in ipairs({ "HudClock", "WhistleMute", "Waypoints", "ModManager", CORE }) do KEEP[#KEEP + 1] = m .. "\\settings.json"; KEEP[#KEEP + 1] = m .. "\\settings.json.bak" end
    local function saved(i) return scriptDir .. "\\pause-s1-" .. i .. ".txt" end
    local function writeAll(path, s) local f = io.open(path, "wb") if not f then return false end f:write(s) f:close() return true end
    local function readAll(path) local f = io.open(path, "rb") if not f then return nil end local s = f:read("a") f:close() return s end
    local function snap(rel) local s = readFile(rel) return s and ("present\n" .. s) or "absent" end
    local function loaded(m) return (logCount("Starting Lua mod '" .. m .. "'") or 0) >= 1 end
    local function L(t) return "[" .. MOD .. "] " .. t end
    local function waitLogN(plain, k0, label, sec)
        step("wait " .. label, function() return function() local k = logCount(plain) return k ~= nil and k >= k0 end, sec, label end)
    end
    local function applyStatus()
        local add = MODS_DIR .. "\\" .. CORE .. "\\Scripts\\?.lua"
        if not package.path:find(add, 1, true) then package.path = package.path .. ";" .. add end
        local okM, M = pcall(require, CORE:lower() .. ".apply")
        if not (okM and type(M) == "table") then return nil, "no " .. CORE:lower() .. ".apply" end
        return M.status()
    end
    local function settingsSame(tag)
        local diff = {}
        for i, rel in ipairs(KEEP) do if readAll(saved("k" .. i)) ~= snap(rel) then diff[#diff + 1] = rel end end
        check(#diff == 0, "PZSETTINGS%s the settings files and state.json as in session 1 (%s)", tag, #diff == 0 and "all same" or table.concat(diff, ", "))
    end
    local function away() step("cursor away", function() return request("move 5 5"), 30, "cursor away" end) settle(1) end
    local function restartNow(tag)
        step("pause: RESTART NOW shown " .. tag, function() check(shownW(footEl("restart")), "PZRESTART%s RESTART NOW is shown", tag) end)
        step("pause: click RESTART NOW " .. tag, function()
            if S.failures > 0 then
                say("RESTART not clicked: %d check(s) failed in session %d", S.failures, n)
                finish()
                return
            end
            local r = absR(footEl("restart"))
            if not check(r ~= nil, "PZPOINT%s RESTART NOW has a point to click", tag) then finish() return end
            local x, y = center(r)
            say("CLICK RESTART NOW at (%d,%d)", x, y)
            request(string.format("click %d %d", x, y))
            return after(120), 130, "the game to close after RESTART NOW"
        end)
        step("pause: still running " .. tag, function() check(false, "PZQUIT%s the game did not close within 120 s of the RESTART NOW click", tag) end)
    end

    waitWorld("menu" .. n, "NewMainMenu", 120)
    pastStartup()
    waitFor("the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
    waitLogN(L("READY "), 1, "the Mod Manager's READY", 60)
    settle(2)
    if n == 1 then
        step("pause: session 1", function()
            for _, m in ipairs(MODS3) do check(loaded(m), "PZLOADED1 %s loaded", m) end
            check(exists(PAK) and not exists(PAK .. ".disabled"), "PZPAK1 HudClock_P.pak in place")
            check(not exists(PAUSED), "PZNOREC1 no pause record")
            check((logCount(L("PAUSE keep=" .. ME)) or 0) >= 1, "PZKEEP the Mod Manager logged PAUSE keep=%s", ME)
            check(writeAll(saved("mods"), readFile("mods.txt") or ""), "PZSAVED mods.txt saved for session 3")
            for i, rel in ipairs(KEEP) do writeAll(saved("k" .. i), snap(rel)) end
        end)
        openMain("pause")
        step("pause: PAUSE MODS shown", function()
            check(shownW(footEl("pause")) and labelOf(footEl("pause")) == "PAUSE MODS", "PZBUTTON the footer shows PAUSE MODS (%s)", tostring(labelOf(footEl("pause"))))
            check(not shownW(pzEl()), "PZNOSLOT1 no paused notice while nothing is paused")
        end)
        clickOn("PAUSE MODS", function() return footEl("pause") end)
        waitLogN(L("PAUSE stage n="), 1, "PAUSE stage", 30)
        settle(2)
        step("pause: staged", function()
            check((logCount(L("PAUSE stage n=3 ")) or 0) == 1, "PZSTAGE PAUSE stage n=3 logged")
            local s, why = applyStatus()
            check(s ~= nil and s.staged == "waiting", "PZWAIT core's helper waits for the game to exit (%s)", s and tostring(s.staged) or tostring(why))
            local t = readFile("mods.txt") or ""
            check(t == readAll(saved("mods")), "PZNOTYET mods.txt unchanged until the exit")
        end)
        away()
        shot("pz-staged")
        restartNow("1")
    elseif n == 2 then
        step("pause: session 2", function()
            for _, m in ipairs(MODS3) do check(not loaded(m), "PZOFF2 %s not loaded", m) end
            for _, m in ipairs({ CORE, MOD, ME }) do check(loaded(m), "PZCORE2 %s loaded", m) end
            check(exists(PAK .. ".disabled") and not exists(PAK), "PZPAK2 HudClock_P.pak is HudClock_P.pak.disabled")
            check(exists("..\\..\\..\\..\\Content\\Paks\\" .. MOD .. "PakOff_P.pak.disabled"), "PZOFFPAK the pak that was off stays off")
            local t = readFile("mods.txt") or ""
            for _, m in ipairs(MODS3) do check(t:find("\n" .. m .. " : 0", 1, true) ~= nil, "PZLINE2 %s : 0 in mods.txt", m) end
            check(t:find(ME .. " : 1", 1, true) ~= nil and t:find(MOD .. " : 1", 1, true) ~= nil, "PZKEEPON2 the driver's and the Mod Manager's lines on")
            local rec = readFile(PAUSED) or ""
            local _, nm = rec:gsub("\nmod\t", "")
            check(nm == 3 and rec:find("\npak\tHudClock\t", 1, true) ~= nil, "PZREC paused.txt lists 3 mods and HudClock's pak (%d mods)", nm)
            check(not rec:find("ModManagerBase", 1, true) and not rec:find("PakOff", 1, true), "PZRECOFF mods that were off are not in the record")
        end)
        settingsSame("2")
        waitFor("the paused notice", function() return menuHostEl("tn.paused") ~= nil end, 20)
        step("pause: the notice", function()
            local w = menuHostEl("tn.paused")
            check(shownW(w) and labelOf(w) == "MODS PAUSED (3) \u{B7} RESUME", "PZNOTICE the title screen shows %s", tostring(labelOf(w)))
            check((logCount(L("NOTICE paused shown n=3")) or 0) == 1, "PZNOTICELOG NOTICE paused shown n=3 logged once")
            check((logCount(L("PAUSE state paused=true n=3 ")) or 0) >= 1, "PZSTATE2 PAUSE state paused=true n=3")
        end)
        shot("pz-notice")
        openMain("pause 2")
        step("pause: paused rows", function()
            for _, r in ipairs(readRows()) do say("ROW %s | %s | %s | %s", r.name, r.state, r.flag or "-", tostring(r.mark)) end
            for _, nm in ipairs({ HC, WM, WP }) do
                local k = bwRowNamed(nm)
                local r = k and readRow(k)
                check(r ~= nil and r.state == "Paused", "PZROW %s reads %s", nm, r and r.state or "no row")
            end
            for _, nm in ipairs({ "Mod Manager Base", "Mod Manager Dep" }) do
                local k = bwRowNamed(nm)
                local r = k and readRow(k)
                check(r ~= nil and r.state == "Off", "PZROWOFF %s (off before the pause) reads %s", nm, r and r.state or "no row")
            end
            for _, nm in ipairs({ "Nucleus (Mod Core)", "Mod Manager" }) do
                local k = bwRowNamed(nm)
                local r = k and readRow(k)
                check(r ~= nil and r.state == "Always on", "PZROWCORE %s reads %s", nm, r and r.state or "no row")
            end
            -- UI design system story 4 (MM 6): core's warn notice in the panel's banner area, as wide as the card's inner
            -- width, its action RESUME MODS; the body still fits (no scrollbar)
            local s = screenOf("main")
            local nr, card = absR(pzEl()), absR(prop(s, "Card"))
            local sc = scale()
            local innerW = card and (card.r - card.l) / sc - 48 or -1
            local nw = nr and (nr.r - nr.l) / sc or -1
            check(shownW(pzEl()) and pzText() == "Mods paused: only Nucleus and Mod Manager run." and shownW(pzAction()) and labelOf(pzAction()) == "RESUME MODS"
                and math.abs(nw - innerW) <= 2 and not bodyScrolls("main"),
                "PZBANNER the notice %s with its RESUME MODS, %.0f wide (the card's inner %.0f), no scrollbar", tostring(pzText()), nw, innerW)
            check(not shownW(footEl("pause")), "PZBUTTON2 no PAUSE MODS in the footer while paused")
            local n0 = 0
            for _, id in ipairs({ "refresh", "pause", "restart" }) do
                local l = shownW(footEl(id)) and labelOf(footEl(id)) or ""
                if l:find("RESUME", 1, true) or l:find("ENABLE", 1, true) then n0 = n0 + 1 end
            end
            check(n0 == 0, "PZONERESUME exactly one RESUME MODS: none in the footer (%d)", n0)
        end)
        away()
        shot("p13-paused")
        auditReq("mm-paused")
        clickOn("the notice's RESUME MODS", pzAction)
        waitLogN(L("ENABLE stage n="), 1, "ENABLE stage", 30)
        settle(2)
        step("pause: enable staged", function()
            check((logCount(L("ENABLE stage n=3 missing=0")) or 0) == 1, "PZENABLE ENABLE stage n=3 missing=0 logged")
            local s, why = applyStatus()
            check(s ~= nil and s.staged == "waiting", "PZWAIT2 core's helper waits for the game to exit (%s)", s and tostring(s.staged) or tostring(why))
        end)
        restartNow("2")
    else
        step("pause: session 3", function()
            for _, m in ipairs(MODS3) do check(loaded(m), "PZLOADED3 %s loaded again", m) end
            check(exists(PAK) and not exists(PAK .. ".disabled"), "PZPAK3 HudClock_P.pak back")
            check((readFile("mods.txt") or "") == readAll(saved("mods")), "PZMODSTXT mods.txt byte-identical to session 1's")
            check(not exists(PAUSED), "PZNOREC3 paused.txt gone")
            check((logCount(L("PAUSE state paused=false n=0 ")) or 0) >= 1, "PZSTATE3 PAUSE state paused=false")
            local s, why = applyStatus()
            check(s ~= nil and s.staged == "none", "PZAPPLIED3 nothing staged (%s)", s and string.format("staged=%s result=%s", tostring(s.staged), tostring(s.result)) or tostring(why))
        end)
        settingsSame("3")
        settle(3)
        step("pause: no notice", function()
            check(menuHostEl("tn.paused") == nil and (logCount(L("NOTICE paused")) or 0) == 0, "PZNONOTICE no paused notice")
        end)
        shot("pz-session3")
        step("pause: end", function() finish() end)
    end
end

-- ---------------------------------------------------------------- icons (Mod Manager v2 story 12)
-- One session at the title screen with the layout scenario's fixture catalog and its icons. HUD Clock's icon is the
-- first fetched and the fixture server holds it while fixture\hold-hud-clock.txt exists: INSTALL (Waypoints) meets a
-- running icon job (ICON busy-wait), then the driver deletes the file and the stage starts. Then every icon is done:
-- INSTALLED, BROWSE and the panel on an icon row and on a letter row (screenshots), and the ICON show lines.
local function buildIcons()
    local HC, NU, WM, WP, IM = "HUD Clock", "Nucleus (Mod Core)", "Whistle Emote Mute", "Map Waypoints+", "Icon Mismatch"
    local NN = "nuclearnightmare-community."
    local HOLD = MODS_DIR .. "\\" .. ME .. "\\fixture\\hold-hud-clock.txt"
    local function L(t) return "[" .. MOD .. "] " .. t end
    local function key(k)
        step("key " .. k, function() say("KEY %s", k) return request("key " .. k), 30, "key " .. k end)
        settle(1)
    end
    local function away() step("cursor away", function() return request("move 5 5"), 30, "cursor away" end) settle(1) end
    local function waitLogN(plain, k0, label, sec)
        step("wait " .. label, function() return function() local k = logCount(plain) return k ~= nil and k >= k0 end, sec, label end)
    end
    local function focusRow()
        for k = 1, 256 do
            if not rowW(k) then break end
            if rowHeld(k) then return k end
        end
        return nil
    end
    local function toRow(name, tries)
        tries = tries or 1
        step("focus " .. name .. " " .. tries, function()
            local want, at = bwRowNamed(name), focusRow()
            if not want or want == at or tries > 30 then return end
            local k = (at and at < want) and "DOWN" or "UP"
            say("KEY %s (row %s to %s's row %d)", k, tostring(at), name, want)
            local done = request("key " .. k)
            nested(function() settle(1) toRow(name, tries + 1) end)
            return done, 30, "key " .. k
        end)
    end
    -- What row n's slot shows: "icon" (m<n>.im with a texture, the tile hidden), "letter" (the tile, no image),
    -- else what it is ("both", "none", "icon-no-texture").
    local function slotOf(n)
        local im, ic = cell(n, "im"), cell(n, "ic")
        local imOn, icOn = shownW(im), shownW(ic)
        if imOn and icOn then return "both" end
        if imOn then return texOf(prop(im, "Img")) ~= "none" and "icon" or "icon-no-texture" end
        if icOn then return "letter" end
        return "none"
    end
    local function panelSlot()
        local hd = prop(dpEl("dp.hd"), "HBox")
        local im, tile = childTagged(hd, "dp.im"), childTagged(hd, "dp.tile")
        local imOn, tOn = shownW(im), shownW(tile)
        if imOn and tOn then return "both" end
        if imOn then return texOf(prop(im, "Img")) ~= "none" and "icon" or "icon-no-texture" end
        if tOn then return "letter" end
        return "none"
    end
    -- Each name's slot on the list shown now must read want ({ name = "icon" | "letter" }).
    local function slotsAre(tag, want)
        step("icons: " .. tag, function()
            for _, r in ipairs(readRows()) do say("ICONROW %s | %s | %s", tag, r.name, slotOf(r.n)) end
            for name, w in pairs(want) do
                local n = bwRowNamed(name)
                check(n ~= nil and slotOf(n) == w, "ICSLOT %s %s shows %s (%s)", tag, name, w, n and slotOf(n) or "no row")
            end
        end)
    end

    waitWorld("menu1", "NewMainMenu", 120)
    pastStartup()
    waitFor("the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
    step("wait CATALOG done", function() return function() local k = logCount(DONE_LINE) return k ~= nil and k >= 1 end, 150, "CATALOG done" end)
    -- HUD Clock's icon job runs (held by the fixture server)
    waitLogN(L("ICON fetch " .. NN .. "hud-clock "), 1, "ICON fetch HUD Clock", 60)
    step("icons: held", function()
        check((logCount(L("ICON done " .. NN .. "hud-clock ")) or 0) == 0, "ICHELD HUD Clock's icon job runs (held by the fixture server)")
    end)
    openMain("icons")
    key("E")
    settle(1)
    toRow(WP)
    step("icons: Waypoints", function()
        local n = bwRowNamed(WP)
        check(n ~= nil and focusRow() == n and (readRow(n) or {}).act == "INSTALL", "ICWPROW the keys reach %s's row, whose action is INSTALL (focus row %s)", WP, tostring(focusRow()))
    end)
    key("ENTER") -- into the panel, onto INSTALL
    key("ENTER")
    waitFor("the install confirm", CONF.isOpen, 15)
    settle(2)
    clickOn("the confirm's INSTALL", function() return CONF.btn("ok") end)
    waitLogN(L("ICON busy-wait install"), 1, "ICON busy-wait install", 20)
    step("icons: busy-wait", function()
        check((logCount(L("INSTALL stage job")) or 0) == 0 and (logCount(L("ICON done " .. NN .. "hud-clock ")) or 0) == 0,
            "ICBUSYWAIT INSTALL waits for the running icon job (no stage yet)")
        check(textOf(mainEl("msg")) ~= "Catalog busy", "ICNOTBUSY the message line doesn't read CATALOG BUSY (%s)", tostring(textOf(mainEl("msg"))))
        local okR, why = os.remove(HOLD)
        check(okR ~= nil, "ICRELEASE the held icon released (%s deleted: %s)", "hold-hud-clock.txt", tostring(why or "ok"))
    end)
    waitLogN(L("ICON done " .. NN .. "hud-clock "), 1, "ICON done HUD Clock", 60)
    waitLogN(L("INSTALL done "), 1, "INSTALL done", 300)
    step("icons: installed", function()
        check((logCount(L("INSTALL done outcome=ok ")) or 0) == 1, "ICINSTALL the waiting INSTALL staged Waypoints ok")
    end)
    -- every icon done (four fetches), WhistleMute's 600x600 refused by core's image check
    waitLogN(L("ICON done "), 4, "four ICON done lines", 240)
    waitLogN(L("ICON failed " .. NN .. "whistle-mute "), 1, "ICON failed WhistleMute", 30)
    settle(2)
    -- INSTALLED (Q from BROWSE)
    key("Q")
    settle(2)
    away()
    slotsAre("installed", { [HC] = "icon", [WM] = "letter", [NU] = "letter" })
    shot("ic-installed")
    -- BROWSE (E)
    key("E")
    settle(2)
    away()
    slotsAre("browse", { [HC] = "icon", [WP] = "icon", [WM] = "letter", [IM] = "letter", [NU] = "letter" })
    shot("ic-browse")
    -- the panel on an icon row, then on a letter row
    toRow(HC)
    settle(2)
    away()
    step("icons: panel icon", function()
        check(textOf(dpEl("dp.title")) == HC and panelSlot() == "icon", "ICPANELICON the panel shows %s with its icon (%s, %s)", HC, tostring(textOf(dpEl("dp.title"))), panelSlot())
    end)
    shot("ic-panel-icon")
    toRow(NU)
    settle(2)
    away()
    step("icons: panel letter", function()
        check(textOf(dpEl("dp.title")) == NU and panelSlot() == "letter" and textOf(childTagged(prop(dpEl("dp.hd"), "HBox"), "dp.tile")) == "N", "ICPANELLETTER the panel shows %s with its letter tile (%s, %s)",
            NU, tostring(textOf(dpEl("dp.title"))), panelSlot())
    end)
    shot("ic-panel-letter")
    step("icons: the log", function()
        for _, c in ipairs({ { "row", "hud-clock", "icon" }, { "row", "waypoints", "icon" }, { "panel", "hud-clock", "icon" }, { "row", "whistle-mute", "letter" },
            { "row", "icon-mismatch", "letter" }, { "row", CORE:lower(), "letter" }, { "panel", CORE:lower(), "letter" } }) do
            check((logCount(L("ICON show " .. c[1] .. " " .. NN .. c[2] .. " as=" .. c[3])) or 0) >= 1, "ICLOG ICON show %s %s as=%s", c[1], c[2], c[3])
        end
        check((logCount(L("ICON done " .. NN .. "icon-mismatch outcome=hash-mismatch")) or 0) == 1, "ICMISMATCH IconMismatch's icon: hash-mismatch")
        check((logCount(L("ICON fetch " .. NN .. CORE:lower() .. " ")) or 0) == 0, "ICNOCORE no icon asked for %s (its version has none)", CORE)
    end)
    step("icons: end", function() finish() end)
end

-- ---------------------------------------------------------------- no-core and old-core: no entry
local function buildNoEntry()
    waitWorld("menu1", "NewMainMenu", 120)
    pastStartup()
    step("menu1: up", function() check(menu() ~= nil, "STARTUP the title-screen menu is up") end)
    step("menu1: no entry", function()
        local seen, untilT = false, os.clock() + 15
        return function()
            if entryOf(menu()) then seen = true end
            if os.clock() < untilT then return false end
            check(not seen, "NOENTRY no %s entry in the menu for 15 s", ENTRY_LABEL)
            return true
        end, 25, "watch for an entry"
    end)
end

-- ---------------------------------------------------------------- runner (game thread, every 250 ms)
local waiting, busy, finished = nil, false, false
finish = function()
    finished = true
    say("END result=%s checks=%d failures=%d", (S.failures == 0 and S.checks > 0) and "PASS" or "FAIL", S.checks, S.failures)
end
local function tick()
    if busy or finished then return end
    busy = true
    local ok, err = pcall(function()
        if waiting then
            if not waiting.pred() then
                if os.clock() <= waiting.deadline then return end
                check(false, "TIMEOUT %s", waiting.what)
            end
            waiting = nil
        end
        idx = idx + 1
        local s = steps[idx]
        if not s then finish() return end
        local pred, timeout, what = s.fn()
        if pred then waiting = { pred = pred, deadline = os.clock() + (timeout or 10), what = what or s.name } end
    end)
    if not ok then
        check(false, "STEP '%s' threw: %s", steps[idx] and steps[idx].name or "?", firstLine(err))
        waiting = nil
    end
    busy = false
end

-- ---------------------------------------------------------------- keys (UI design system story 38; VM only)
-- One keyboard map on the real window: F2 does nothing (story 16: the panel is always shown), F1 shows the focused mod's whole description,
-- Ctrl+F focuses the search box, Q / E step the tabs (and type while the search box types), Delete and Shift+Delete reset a
-- Configure row and every setting; the printable X, Y and R act as nothing, in or out of the search box.
local function buildKeys()
    local function key(k)
        step("key " .. k, function() say("KEY %s", k) return request("key " .. k), 30, "key " .. k end)
        settle(1)
    end
    local function away() step("cursor away", function() return request("move 5 5"), 30, "cursor away" end) settle(1) end
    local function boxTyping() local b = prop(fltEl("q"), "Box") return b ~= nil and try(function() return b:HasKeyboardFocus() end) == true end
    local function browseOpens() return logCount("[" .. MOD .. "] BROWSE open ") or 0 end
    local R = {}
    waitWorld("menu1", "NewMainMenu", 120)
    pastStartup()
    waitFor("the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
    settle(2)
    openMain("keys")
    step("keys: rows", function()
        local rows = readRows()
        check(#rows >= 3, "KEYROWS %d installed rows", #rows)
        for _, r in ipairs(rows) do if r.name == "ModManagerFixture" then R.fixture = r.n end end
        R.opens0 = browseOpens()
    end)
    away()
    -- 1. story 16: no F2 (the panel is always shown); the printable X acts as nothing
    key("F2")
    step("keys: F2", function() check(shownW(mainEl("dp")), "KEYNOF2 F2 does nothing: the details panel stays shown") end)
    key("X")
    key("Y")
    key("R")
    step("keys: printable", function()
        check(shownW(mainEl("dp")) and not boxTyping() and browseOpens() == R.opens0, "KEYPRINTABLE X, Y and R act as nothing (the details panel shown, the search box not typing)")
    end)
    -- 2. Q / E step the tabs with no text box typing: E opens BROWSE, Q returns to INSTALLED
    key("E")
    step("keys: E", function() check(browseOpens() > R.opens0 and shownW(fltEl("f.for")), "KEYE E steps to the BROWSE tab") end)
    key("Q")
    step("keys: Q", function() check(not shownW(fltEl("f.for")), "KEYQ Q steps back to the INSTALLED tab") end)
    -- 3. F1: the focused row's whole description in core's confirm
    away()
    step("keys: focus a row", function() return request("key DOWN"), 30, "key DOWN" end)
    settle(1)
    key("F1")
    step("keys: F1", function()
        check((logCount("[" .. MOD .. "] FULLTEXT ") or 0) >= 1,
            "KEYF1 F1 showed the focused mod's whole description")
    end)
    shot("keys-f1")
    key("ESCAPE")
    -- 4. Ctrl+F focuses the search box (ENTER starts typing when core leaves the focus on the field)
    key("CTRLF")
    step("keys: search typing", function()
        if boxTyping() then return end
        say("KEY ENTER (the search field to typing)")
        return request("key ENTER"), 30, "key ENTER"
    end)
    settle(1)
    step("keys: Ctrl+F", function() check(boxTyping(), "KEYCTRLF Ctrl+F put the typing focus on the search box") end)
    -- 5. Typing: letters are typed (a search that matches nothing), Q and E type and step no tab
    step("type xyr", function() return request("type xyr"), 30, "type xyr" end)
    settle(1)
    key("Q")
    key("E")
    step("keys: typing", function()
        local b = prop(fltEl("q"), "Box")
        local text = b and try(function() return b:GetText():ToString() end)
        check(boxTyping() and not shownW(fltEl("f.for")) and browseOpens() == R.opens0 + 1 and text == "xyrqe",
            "KEYTYPING Q and E in the search box typed (the box reads '%s') and stepped no tab (INSTALLED stays, BROWSE opened %d time(s) in all)", tostring(text), browseOpens() - R.opens0)
    end)
    shot("keys-typing")
    -- the search cleared again (BACKSPACE x5, ENTER): the rows are back for the steps below
    for _ = 1, 5 do key("BACK") end
    key("ENTER")
    away()
    -- 6. Delete and Shift+Delete in Configure: a changed setting is reset by Delete; every changed one by Shift+Delete
    configureOf(function() return R.fixture end, "fixture")
    step("keys: configure rows", function()
        R.set = {}
        for i = 1, 64 do
            if not setRow(i) then break end
            local label = textOf(setCell(i, "lbl"))
            if label then R.set[label] = i end
        end
        check(R.set["Flag"] ~= nil and R.set["Restart flag"] ~= nil, "KEYCFGROWS Configure lists Flag and Restart flag")
    end)
    clickOn("the Flag checkbox", function() local i = R.set["Flag"] return i and setCell(i, "cb") end)
    clickOn("the Restart flag checkbox", function() local i = R.set["Restart flag"] return i and setCell(i, "cb") end)
    step("keys: two marks", function()
        local n = 0
        for _, label in ipairs({ "Flag", "Restart flag" }) do if markShown(prop(setCell(R.set[label], "mk"), "Img")) then n = n + 1 end end
        check(n == 2, "KEYMARKS two settings are off their default (%d markers)", n)
    end)
    step("keys: hover Flag", function()
        local r = absR(setCell(R.set["Flag"], "cb"))
        if not check(r ~= nil, "POINT Flag's checkbox has a point to hover") then return end
        local x, y = center(r)
        return request(string.format("move %d %d", x, y)), 30, "hover Flag"
    end)
    settle(1)
    key("DELETE")
    step("keys: Delete", function()
        local a, b = markShown(prop(setCell(R.set["Flag"], "mk"), "Img")), markShown(prop(setCell(R.set["Restart flag"], "mk"), "Img"))
        check(not a and b, "KEYDELETE Delete reset the focused row only (Flag's marker gone: %s, Restart flag's still shown: %s)", tostring(not a), tostring(b))
    end)
    key("SHIFTDELETE")
    step("keys: Shift+Delete", function()
        local a, b = markShown(prop(setCell(R.set["Flag"], "mk"), "Img")), markShown(prop(setCell(R.set["Restart flag"], "mk"), "Img"))
        check(not a and not b, "KEYSHIFTDEL Shift+Delete reset every changed setting (markers gone: %s, %s)", tostring(not a), tostring(not b))
    end)
    away()
    shot("keys-configure")
    closeConfigure("keys")
    step("keys: end", function() finish() end)
end

-- ---------------------------------------------------------------- hints (UI design system story 39; VM only)
-- The clickable hint bars on the real windows. With the keyboard current the main window's hints read ACTIONS,
-- [Ctrl+F] SEARCH, [F1] FULL TEXT and the tab keys; a click on each enabled hint runs what its key runs; FULL TEXT is greyed
-- (still there, a click runs nothing) while no mod shows. With the pad current (the driver's device request: the VM sends
-- no pad input) the same bar shows the pad's glyphs, no chips and no FULL TEXT. Configure: [Del] RESET ROW and
-- [Shift+Del] RESET ALL, greyed while there is nothing to reset, clicked when there is. Screenshots of both bars and both devices.
local function buildHints()
    local devSeq = 0
    local function device(dev)
        step("device " .. dev, function()
            devSeq = devSeq + 1
            local val = string.format("%d %s %s", devSeq, dev, MOD)
            say("DEVICEREQ %s", val)
            ModRef:SetSharedVariable(CORE:lower() .. ".ui.devicetest", val)
            return after(1.5), 6, "device " .. dev
        end)
    end
    local function away() step("cursor away", function() return request("move 5 5"), 30, "cursor away" end) settle(1) end
    local function key(k)
        step("key " .. k, function() say("KEY %s", k) return request("key " .. k), 30, "key " .. k end)
        settle(1)
    end
    -- The bar's items as drawn: { label, vis, w } per hint widget that has a label, in order (B BACK is left out).
    local function bar(win, id)
        local s = screenOf(win)
        local box = s and prop(s, "HintLeft")
        local out, n = {}, box and (try(function() return box:GetChildrenCount() end) or 0) or 0
        for i = 0, n - 1 do
            local c = try(function() return box:GetChildAt(i) end)
            local t = v(c) and ctag(c) or nil
            if t and t:find("#hint:" .. id .. ":", 1, true) and not t:find(":back", 1, true) then
                local l = labelOf(c)
                if l and l ~= "" then out[#out + 1] = { label = l, vis = visOf(c), w = c } end
            end
        end
        return out
    end
    local function find(win, id, text)
        for _, it in ipairs(bar(win, id)) do if it.label:find(text, 1, true) then return it end end
        return nil
    end
    local function names(win, id) local t = {} for _, it in ipairs(bar(win, id)) do t[#t + 1] = it.label end return table.concat(t, "|") end
    local function boxTyping() local b = prop(fltEl("q"), "Box") return b ~= nil and try(function() return b:HasKeyboardFocus() end) == true end
    local H = {}
    waitWorld("menu1", "NewMainMenu", 120)
    pastStartup()
    waitFor("the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
    settle(2)
    openMain("hints")
    step("hints: rows", function()
        local rows = readRows()
        check(#rows >= 3, "HINTROWS %d installed rows", #rows)
        for _, r in ipairs(rows) do if r.name == "ModManagerFixture" then H.fixture = r.n end end
    end)
    device("none")
    away()
    -- 1. keyboard: the chips
    step("hints: keyboard bar", function()
        local list = names("main", "hints")
        say("HINTBAR keyboard %s", list)
        check(find("main", "hints", "ACTIONS") and find("main", "hints", "SEARCH") and find("main", "hints", "FULL TEXT"), -- V8.3.7 draws the key glyphs as images: no chip text to read
            "HINTKB the keyboard bar shows ACTIONS and the Ctrl+F and F1 chips (%s)", list)
        local ft = find("main", "hints", "FULL TEXT")
        check(ft ~= nil and ft.vis ~= VIS_COLLAPSED and ft.vis ~= VIS_HTI, "HINTENABLED FULL TEXT is a button while a mod shows")
    end)
    shot("hints-main-kb")
    -- 2. story 16: no DETAILS (X / F2) hint: the panel is always shown
    step("hints: no details hint", function()
        check(find("main", "hints", "DETAILS") == nil and shownW(mainEl("dp")), "HINTNODET no DETAILS hint (%s), the panel shown", names("main", "hints"))
    end)
    -- 3. a click on [Ctrl+F] SEARCH puts the focus on the search box
    clickOn("the SEARCH hint", function() local it = find("main", "hints", "SEARCH") return it and it.w end)
    step("hints: search focus", function()
        if boxTyping() then return end
        say("KEY ENTER (the search field to typing)")
        return request("key ENTER"), 30, "key ENTER"
    end)
    settle(1)
    step("hints: search", function() check(boxTyping(), "HINTCLICKSEARCH a click on the SEARCH hint put the focus on the search box") end)
    key("ESCAPE")
    -- 4. a click on [F1] FULL TEXT shows the shown mod's whole description
    away()
    step("hints: fulltext0", function() H.ft0 = logCount("[" .. MOD .. "] FULLTEXT ") or 0 end)
    clickOn("the FULL TEXT hint", function() local it = find("main", "hints", "FULL TEXT") return it and it.w end)
    step("hints: fulltext", function()
        check((logCount("[" .. MOD .. "] FULLTEXT ") or 0) == H.ft0 + 1, "HINTCLICKFULL a click on the FULL TEXT hint showed the whole description")
    end)
    shot("hints-fulltext")
    key("ESCAPE")
    -- 5. no mod shown: FULL TEXT greyed, still there; a click runs nothing (the search box by the SEARCH hint again)
    away()
    clickOn("the SEARCH hint (again)", function() local it = find("main", "hints", "SEARCH") return it and it.w end)
    step("hints: search typing", function()
        if boxTyping() then return end
        return request("key ENTER"), 30, "key ENTER"
    end)
    settle(1)
    step("type nomatch", function() return request("type qzqzqz"), 30, "type qzqzqz" end)
    settle(2)
    step("hints: greyed", function()
        local ft = find("main", "hints", "FULL TEXT")
        check(ft ~= nil and ft.vis == VIS_HTI, "HINTGREY FULL TEXT stays in the bar, greyed and not clickable (vis %s)", tostring(ft and ft.vis))
        H.ft1 = logCount("[" .. MOD .. "] FULLTEXT ") or 0
    end)
    shot("hints-main-greyed")
    clickOn("the greyed FULL TEXT hint", function() local it = find("main", "hints", "FULL TEXT") return it and it.w end)
    step("hints: greyed click", function()
        check((logCount("[" .. MOD .. "] FULLTEXT ") or 0) == H.ft1, "HINTGREYCLICK a click on the greyed hint ran nothing")
        check(find("main", "hints", "FULL TEXT") ~= nil, "HINTGREYSHOWN the greyed hint is still shown after the click")
    end)
    -- the search cleared again (the greyed click left the box: the SEARCH hint puts the focus back, ENTER types)
    clickOn("the SEARCH hint (to clear)", function() local it = find("main", "hints", "SEARCH") return it and it.w end)
    step("hints: search typing (to clear)", function()
        if boxTyping() then return end
        return request("key ENTER"), 30, "key ENTER"
    end)
    settle(1)
    for _ = 1, 6 do key("BACK") end
    key("ENTER")
    step("hints: search cleared", function()
        local rows = readRows()
        check(#rows >= 3 and not boxTyping(), "HINTCLEAR the search is cleared again (%d rows)", #rows)
    end)
    away()
    -- 6. the pad current: glyphs, no chips, no FULL TEXT
    device("gamepad")
    step("hints: pad bar", function()
        local list = names("main", "hints")
        say("HINTBAR gamepad %s", list)
        check(find("main", "hints", "ACTIONS") and find("main", "hints", "SEARCH") and not list:find("[", 1, true) and not list:find("FULL TEXT", 1, true),
            "HINTPAD the pad bar shows ACTIONS and SEARCH with no chip and no FULL TEXT (%s)", list)
    end)
    shot("hints-main-pad")
    device("none")
    step("hints: keyboard again", function()
        check(find("main", "hints", "SEARCH") ~= nil and find("main", "hints", "FULL TEXT") ~= nil, "HINTBACKKB the chips are back with the keyboard current (%s)", names("main", "hints"))
    end)
    -- 6b. Story 16 contact sheet, both themes (Nucleus's Theme setting, set through the shared variable the windows poll):
    -- a row selected by a click while the pointer lights another (S16HOVER, shot s16-hover-<theme>), then focus in the
    -- details panel on its first button, TURN OFF for Base, by A (ENTER) with the pad current (S16PAD, shot s16-pad-<theme>).
    for _, theme in ipairs({ "nightmare", "polar-night" }) do
        local function byName(nm) for _, r in ipairs(readRows()) do if r.name == nm then return r.n end end end
        step("s16 " .. theme .. ": theme", function()
            ModRef:SetSharedVariable(CORE:lower() .. ".ui.theme", theme)
            return after(2.5), 10, "theme " .. theme
        end)
        step("s16 " .. theme .. ": select Base", function()
            local n = byName("Mod Manager Base")
            local r = n and absR(rowText(n, "nm"))
            if not check(r ~= nil, "S16POINT %s: Base's row has a point to click", theme) then return end
            local x, y = center(r)
            return request(string.format("click %d %d", x, y)), 40, "s16 select Base"
        end)
        settle(1)
        step("s16 " .. theme .. ": hover Dep", function()
            local n = byName("Mod Manager Dep")
            local r = n and absR(rowText(n, "nm"))
            if not check(r ~= nil, "S16POINT %s: Dep's row has a point to hover", theme) then return end
            local x, y = center(r)
            return request(string.format("move %d %d", x, y)), 30, "s16 hover Dep"
        end)
        settle(1.5)
        step("s16 " .. theme .. ": hover judged", function()
            check(textOf(dpEl("dp.title")) == "Mod Manager Base", "S16HOVER %s: Base stays selected (panel shows %s) while the pointer is on Dep's row", theme, tostring(textOf(dpEl("dp.title"))))
        end)
        shot("s16-hover-" .. theme)
        away()
        device("gamepad")
        step("s16 " .. theme .. ": ENTER", function() say("KEY ENTER on Base's selected row (into the panel)") return request("key ENTER"), 30, "key ENTER" end)
        settle(1)
        step("s16 " .. theme .. ": pad judged", function()
            check(hasKeyFocus(dpAct("dp.tog")) and textOf(dpEl("dp.title")) == "Mod Manager Base",
                "S16PAD %s: focus is on the panel's first button (%s), the panel shows %s", theme, tostring(labelOf(dpAct("dp.tog"))), tostring(textOf(dpEl("dp.title"))))
        end)
        shot("s16-pad-" .. theme)
        key("ESCAPE")
        device("none")
    end
    -- 7. Configure: [Del] RESET ROW and [Shift+Del] RESET ALL
    configureOf(function() return H.fixture end, "fixture")
    step("hints: configure rows", function()
        H.set = {}
        for i = 1, 64 do
            if not setRow(i) then break end
            local label = textOf(setCell(i, "lbl"))
            if label then H.set[label] = i end
        end
        check(H.set["Flag"] ~= nil and H.set["Restart flag"] ~= nil, "HINTCFGROWS Configure lists Flag and Restart flag")
    end)
    step("hints: configure bar", function()
        local list = names("configure", "cfg.hints")
        say("HINTBAR configure %s", list)
        local row, all = find("configure", "cfg.hints", "RESET ROW"), find("configure", "cfg.hints", "RESET ALL")
        check(find("configure", "cfg.hints", "CHANGE") and row and all and row.label:find("RESET ROW", 1, true) and all.label:find("RESET ALL", 1, true), -- the chip text is a glyph image on V8.3.7
            "HINTCFGKB Configure's bar reads [Del] RESET ROW and [Shift+Del] RESET ALL (%s)", list)
        check(row and all and row.vis == VIS_HTI and all.vis == VIS_HTI, "HINTCFGGREY both reset hints are greyed while nothing differs (vis %s, %s)",
            tostring(row and row.vis), tostring(all and all.vis))
    end)
    shot("hints-cfg-greyed")
    clickOn("the Flag checkbox", function() local i = H.set["Flag"] return i and setCell(i, "cb") end)
    clickOn("the Restart flag checkbox", function() local i = H.set["Restart flag"] return i and setCell(i, "cb") end)
    step("hints: two marks", function()
        local n = 0
        for _, label in ipairs({ "Flag", "Restart flag" }) do if markShown(prop(setCell(H.set[label], "mk"), "Img")) then n = n + 1 end end
        local row, all = find("configure", "cfg.hints", "RESET ROW"), find("configure", "cfg.hints", "RESET ALL")
        check(n == 2 and all and all.vis ~= VIS_HTI and row and row.vis ~= VIS_HTI,
            "HINTCFGON two settings differ and both reset hints are buttons (%d markers, vis %s, %s)", n, tostring(row and row.vis), tostring(all and all.vis))
    end)
    shot("hints-cfg-kb")
    -- RESET ROW resets the focused (last clicked) setting only
    clickOn("the RESET ROW hint", function() local it = find("configure", "cfg.hints", "RESET ROW") return it and it.w end)
    step("hints: reset row", function()
        local a, b = markShown(prop(setCell(H.set["Flag"], "mk"), "Img")), markShown(prop(setCell(H.set["Restart flag"], "mk"), "Img"))
        check(a ~= b, "HINTCLICKROW a click on RESET ROW reset one setting only (Flag marker %s, Restart flag marker %s)", tostring(a), tostring(b))
    end)
    clickOn("the RESET ALL hint", function() local it = find("configure", "cfg.hints", "RESET ALL") return it and it.w end)
    step("hints: reset all", function()
        local a, b = markShown(prop(setCell(H.set["Flag"], "mk"), "Img")), markShown(prop(setCell(H.set["Restart flag"], "mk"), "Img"))
        local all = find("configure", "cfg.hints", "RESET ALL")
        check(not a and not b, "HINTCLICKALL a click on RESET ALL reset every changed setting (markers gone: %s, %s)", tostring(not a), tostring(not b))
        check(all ~= nil and all.vis == VIS_HTI, "HINTCFGGREY2 RESET ALL is greyed again, still shown (vis %s)", tostring(all and all.vis))
    end)
    -- a click on the greyed RESET ALL changes nothing
    clickOn("the greyed RESET ALL hint", function() local it = find("configure", "cfg.hints", "RESET ALL") return it and it.w end)
    step("hints: greyed reset", function()
        local a, b = markShown(prop(setCell(H.set["Flag"], "mk"), "Img")), markShown(prop(setCell(H.set["Restart flag"], "mk"), "Img"))
        check(not a and not b and find("configure", "cfg.hints", "RESET ALL") ~= nil, "HINTCFGGREYCLICK a click on the greyed hint ran nothing, the hint stays")
    end)
    device("gamepad")
    step("hints: configure pad", function()
        local list = names("configure", "cfg.hints")
        say("HINTBAR configure gamepad %s", list)
        check(not list:find("[", 1, true) and find("configure", "cfg.hints", "RESET ROW") and find("configure", "cfg.hints", "RESET ALL"),
            "HINTCFGPAD Configure's bar with the pad current: no chips, both reset hints (%s)", list)
    end)
    shot("hints-cfg-pad")
    device("none")
    closeConfigure("hints")
    step("hints: end", function() finish() end)
end

-- ---------------------------------------------------------------- alert (story 26, F12-3; v2 story 29; VM only)
-- Core's mod.json names another game (the driver sets it when it loads), so an OPEN shows the nucleus-build alert: a
-- heading, a table (row labels, INSTALLED, NEEDED), a message and OKAY, no BACK button. The first OPEN (the catalog not
-- loaded) also runs the flow behind the alert: OKAY closes it, the ask window follows, the keys reach a mod's TURN OFF.
-- Each later OPEN has a new installed Nucleus version (a new alert key): the catalog not loaded, a newer Nucleus offered,
-- none out yet; each at the launch size and at 1920x1080, shot in Polar Night and Nightmare; closed with OKAY, ESC or a
-- mouse click on the B BACK hint (the VM sends no gamepad input). The same version a second time shows no alert.
local function buildAlert()
    local DEP = "Mod Manager Dep"
    local okRes, Res = pcall(require, "nn_res")
    local HEAD = { wait = "Nucleus isn't ready for this game version", update = "Nucleus is out of date" }
    local MSG = { wait = "Some mods may not work until Nucleus is updated.", update = "Some mods may not work until you update Nucleus." }
    local function alertEl(id) local _, c = screenOf("alert") return childTagged(c, id) end
    local function cell(col, i)
        local panel = childTagged(prop(alertEl("alert.table"), "HBox"), "alert." .. col)
        return childTagged(prop(panel, "VBox"), "alert." .. col .. i)
    end
    local function focusWhere()
        if screenOf("main") then
            for n = 1, 256 do
                if not rowW(n) then break end
                if rowHeld(n) then return "m" .. n .. ".nm" end
            end
            for _, id in ipairs({ "dp.tog", "dp.inst", "dp.cfg", "dp.det", "dp.fg", "dp.un" }) do
                if hasKeyFocus(dpAct(id)) then return id end
            end
            if hasKeyFocus(hintBack()) then return "main BACK" end
        end
        if screenOf("alert") and hasKeyFocus(alertEl("alert.ok")) then return "alert OKAY" end
        return "none"
    end
    -- The alert as drawn. kind "wait" | "update"; have / need = the installed Nucleus and what it was made for.
    local function drawn(label, kind, installed, needNucleus)
        step("alert: drawn " .. label, function()
            local s, c = screenOf("alert")
            check(c ~= nil, "ALERTSHOWN %s: the alert is open", label)
            if not c then return end
            local got = {}
            for _, col in ipairs({ "what", "have", "need" }) do
                got[col] = {}
                for i = 1, 3 do got[col][i] = tostring(textOf(cell(col, i))) end
            end
            local heading, message = tostring(textOf(alertEl("alert.heading"))), tostring(textOf(alertEl("alert.message")))
            say("ALERTDRAWN %s: %s | %s | %s | %s | %s | ok=%s", label, heading, table.concat(got.what, "/"),
                table.concat(got.have, "/"), table.concat(got.need, "/"), message, tostring(labelOf(alertEl("alert.ok"))))
            check(heading == HEAD[kind] and message == MSG[kind] and labelOf(alertEl("alert.ok")) == "OKAY",
                "ALERTTEXT %s: the heading, message and OKAY", label)
            check(got.what[2] == "Nucleus" and got.what[3] == "Made for game" and got.have[1] == "Installed" and got.need[1] == "Needed"
                and got.have[2] == installed and got.have[3] == "V8.2.3" and got.need[2] == needNucleus
                and got.need[3]:match("^V%d+%.%d+[%.%d]*$") ~= nil and got.need[3] ~= "V8.2.3",
                "ALERTTABLE %s: Installed %s / V8.2.3, Needed %s / this game", label, installed, needNucleus)
            local card, sc = absR(prop(s, "Card")), scale()
            local parts = { alertEl("alert.heading"), alertEl("alert.message"), alertEl("alert.ok") }
            for _, col in ipairs({ "what", "have", "need" }) do
                for i = (col == "what" and 2 or 1), 3 do parts[#parts + 1] = cell(col, i) end
            end
            local inside, out = card ~= nil, {}
            for k = 1, 11 do
                local w = parts[k]
                local r = w and shownW(w) and absR(w)
                if not (card and r and r.l >= card.l - 1 and r.t >= card.t - 1 and r.r <= card.r + 1 and r.b <= card.b + 1) then
                    inside = false
                    out[#out + 1] = k .. " " .. rs(r)
                end
            end
            check(inside, "ALERTINSIDE %s: the heading, table, message and OKAY are drawn inside the card %s (%s)", label, rs(card), table.concat(out, "; "))
            check(card ~= nil and (card.r - card.l) / sc <= 900, "ALERTNARROW %s: the card is %.0f units wide (the screen is 1920)",
                label, card and (card.r - card.l) / sc or -1)
            local h2, n2, n3 = absR(cell("have", 2)), absR(cell("need", 2)), absR(cell("need", 3))
            local w2 = absR(cell("what", 2))
            check(h2 and n2 and n3 and w2 and math.abs(h2.t - n2.t) <= 2 and math.abs(w2.t - n2.t) <= 2 and math.abs(n2.l - n3.l) <= 2
                and h2.l >= w2.r and n2.l >= h2.r, "ALERTCOLUMNS %s: the rows line up and the columns don't overlap", label)
            local close = closeOf("alert")
            check(not (close and shownW(close)), "ALERTNOBACK %s: no BACK button on the alert", label)
            check(hasKeyFocus(alertEl("alert.ok")), "ALERTHOLDS %s: OKAY holds the keyboard focus", label)
        end)
    end
    local function theme(value)
        step("alert: theme " .. value, function()
            ModRef:SetSharedVariable(CORE:lower() .. ".ui.theme", value)
            return after(2.5), 8, "theme " .. value
        end)
    end
    local function shots(case, size)
        shot("mm-alert-" .. case .. "-pn-" .. size)
        theme("nightmare")
        shot("mm-alert-" .. case .. "-nm-" .. size)
        theme("auto")
    end
    local function setVersion(version)
        step("alert: installed Nucleus " .. version, function()
            local path = MODS_DIR .. "\\" .. CORE .. "\\mod.json"
            local new, n = (readFile(CORE .. "\\mod.json") or ""):gsub('("version"%s*:%s*")[^"]*(")', "%1" .. version .. "%2", 1)
            local f = n == 1 and io.open(path, "wb")
            if f then f:write(new); f:close() end
            check(f and true or false, "ALERTVERSION the installed Nucleus is %s now", version)
        end)
    end
    local function openMain_(label)
        clickOn("the entry (" .. label .. ")", function() return (entryOf(menu())) end)
    end
    -- a click on BACK, not Escape: with the focus in the details panel, Escape only returns to the row
    local function closeMain(label)
        clickOn("the main window's BACK (" .. label .. ")", hintBack)
        waitFor("the main window closed (" .. label .. ")", function() return screenOf("main") == nil end, 10)
        settle(1)
    end
    local function dismissAsk(label)
        waitFor("the ask window (" .. label .. ")", function() return screenOf("ask") ~= nil end, 20)
        step("alert: ask follows " .. label, function() check(screenOf("ask") ~= nil, "ALERTASK %s: the ask window follows the alert", label) end)
        step("alert: ask away " .. label, function() return request("key ESCAPE"), 30, "key ESCAPE" end)
        waitFor("the ask closed (" .. label .. ")", function() return screenOf("ask") == nil end, 10)
        settle(1)
    end
    local DEVSEQ = 0
    local function device(dev)
        step("device " .. dev, function()
            DEVSEQ = DEVSEQ + 1
            ModRef:SetSharedVariable(CORE:lower() .. ".ui.devicetest", string.format("%d %s %s", DEVSEQ, dev, MOD))
            return after(1.5), 6, "device " .. dev
        end)
    end
    -- One later OPEN: a new version, the alert checked and shot, closed by `how` ("OKAY" | "ESC" | "B": a click on the
    -- B BACK hint), the ask after it.
    local function round(case, kind, version, needNucleus, size, how)
        local label = case .. "-" .. size
        setVersion(version)
        openMain_(label)
        waitFor("the alert (" .. label .. ")", function() return screenOf("alert") ~= nil end, 20)
        settle(2)
        drawn(label, kind, version, needNucleus)
        shots(case, size)
        if how == "OKAY" then
            clickOn("OKAY", function() return alertEl("alert.ok") end)
        elseif how == "ESC" then
            step("alert: ESCAPE " .. label, function() return request("key ESCAPE"), 30, "key ESCAPE" end)
        else
            device("gamepad")
            shot("mm-alert-padhint-" .. size)
            clickOn("the B BACK hint", function() return hintBackOf("alert", "alert.hints") end)
        end
        waitFor("the alert closed (" .. label .. ")", function() return screenOf("alert") == nil end, 10)
        step("alert: closed " .. label, function() check(screenOf("alert") == nil, "ALERTCLOSE %s: %s closed the alert", label, how == "B" and "a click on the B BACK hint" or how) end)
        if how == "B" then device("none") end
        dismissAsk(label)
        closeMain(label)
    end
    local function resolution(w, h)
        step("alert: resolution " .. w .. "x" .. h, function()
            if not okRes then check(false, "RES nn_res is missing: %s", tostring(Res)) return end
            local job = Res.switch(w, h, { log = say, check = check, request = request })
            return function() return job:poll() end, 60, "res " .. w .. "x" .. h
        end)
        settle(3)
    end
    -- The versions, from what this run has (never fixed numbers): the installed package's, and the one the fixture catalog
    -- offers (its index.json, moved aside as index.json.held at load; deploy.ps1 made it some patches above core's build).
    -- Each OPEN gets its own version, so a new alert key: a few patches above the installed one (still below the offered
    -- one), or above the offered one for "none out yet".
    local INSTALLED = (readFile(CORE .. "\\mod.json") or ""):match('"version"%s*:%s*"(%d+%.%d+%.%d+)"')
    local OFFERED = (readFile(ME .. "\\fixture\\index.json.held") or readFile(ME .. "\\fixture\\index.json") or "")
        :match('"id":%s*"nuclearnightmare%-community%.' .. CORE:lower() .. '",%s*"name".-"versions":%s*%[%s*{%s*"version":%s*"(%d+%.%d+%.%d+)"')
    local function above(version, n)
        local head, patch = (version or "0.0.0"):match("^(%d+%.%d+%.)(%d+)$")
        return head .. (tonumber(patch) + n)
    end
    waitWorld("menu1", "NewMainMenu", 120)
    pastStartup()
    waitFor("the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
    settle(3)
    entryChecks("menu1")
    step("alert: versions", function()
        say("ALERTVERSIONS installed %s offered %s", tostring(INSTALLED), tostring(OFFERED))
        local head, patch = (INSTALLED or ""):match("^(%d+%.%d+%.)(%d+)$")
        local ohead, opatch = (OFFERED or ""):match("^(%d+%.%d+%.)(%d+)$")
        check(head ~= nil and head == ohead and tonumber(opatch) > tonumber(patch) + 3,
            "ALERTOFFER the fixture offers %s, more than 3 patches above the installed %s", tostring(OFFERED), tostring(INSTALLED))
    end)
    clickOn("the entry", function() return (entryOf(menu())) end)
    waitFor("the alert", function() return screenOf("alert") ~= nil end, 20)
    settle(2)
    step("alert: first", function()
        -- the installed version isn't known when the steps are built
        nested(function()
            drawn("unknown-720", "wait", INSTALLED, "Unknown")
            shots("unknown", "720")
        end)
    end)
    step("alert: shown", function()
        say("ALERTFOCUS with the alert up: %s (main window open %s, rows %s)", focusWhere(), tostring(screenOf("main") ~= nil),
            tostring(screenOf("main") ~= nil and rowW(1) ~= nil))
    end)
    clickOn("OKAY", function() return alertEl("alert.ok") end)
    waitFor("the alert closed", function() return screenOf("alert") == nil end, 10)
    settle(1)
    -- game update V8.3.3 story 57: setting Ask, no answer: Mod Manager asks about Dep (made for another game, no Nucleus) after the alert
    waitFor("the ask window", function() return screenOf("ask") ~= nil end, 20)
    settle(1)
    step("alert: ask shown", function()
        local _, c = screenOf("ask")
        local text = c and textOf(childTagged(c, "ask.text"))
        check(c ~= nil and type(text) == "string" and text:find(DEP .. " was made for V8.2.3 (build 1000001). You are running", 1, true) ~= nil,
            "ASKSHOWN Mod Manager asks about %s after the alert (%s)", DEP, tostring(text))
        check(c ~= nil and v(childTagged(c, "ask.run")) and v(childTagged(c, "ask.off")), "ASKBUTTONS RUN IT and KEEP IT OFF are on the window")
    end)
    shot("mm-alert-ask")
    clickOn("RUN IT", function() local _, c = screenOf("ask") return childTagged(c, "ask.run") end)
    waitFor("the ask closed", function() return screenOf("ask") == nil end, 10)
    settle(1)
    step("alert: ask answered", function()
        local f = ANSWERS_BEFORE and io.open(ANSWERS_BEFORE.path, "rb")
        local text = f and f:read("*a") or ""
        if f then f:close() end
        check(screenOf("ask") == nil and text:find("ModManagerDep [bv][%w%.%-_]+=run\n") ~= nil,
            "ASKANSWER RUN IT closed the window and recorded the answer run in unverified.txt (%s)", text:gsub("\n", " | "))
    end)
    step("alert: after OKAY", function()
        check(screenOf("alert") == nil, "ALERTCLOSED OKAY closed the alert")
        check(screenOf("main") ~= nil and rowW(1) ~= nil and panelTitle("main") == "Mod Manager" and titleShown("main"),
            "ALERTMAIN the main window is up behind it: title %s, row 1 %s", tostring(panelTitle("main")), tostring(rowW(1) ~= nil))
        local at = focusWhere()
        say("ALERTFOCUS after OKAY (a click): %s", at)
        check(at ~= "none" and at ~= "alert OKAY", "ALERTBACKFOCUS after OKAY the main window holds the keyboard focus (%s)", at)
    end)
    shot("mm-alert-after")
    step("alert: cursor away", function() return request("move 5 5"), 30, "cursor away" end)
    local function toDep(tries)
        step("alert: DOWN " .. tries, function()
            if tries > 12 then say("KEY DOWN gave up after 12 tries (the panel shows %s)", tostring(textOf(dpEl("dp.title")))) return end
            if textOf(dpEl("dp.title")) == DEP then return end
            say("KEY DOWN (the panel shows %s, want %s; focus %s)", tostring(textOf(dpEl("dp.title"))), DEP, focusWhere())
            local done = request("key DOWN")
            nested(function() settle(1) toDep(tries + 1) end)
            return done, 30, "key DOWN"
        end)
    end
    toDep(1)
    local function toTog(tries)
        step("alert: RIGHT " .. tries, function()
            if tries > 5 then say("KEY RIGHT gave up after 5 tries (focus %s)", focusWhere()) return end
            if hasKeyFocus(dpAct("dp.tog")) then return end
            say("KEY RIGHT (toward the panel's TURN OFF, %d; focus %s)", tries, focusWhere())
            local done = request("key RIGHT")
            nested(function() settle(1) toTog(tries + 1) end)
            return done, 30, "key RIGHT"
        end)
    end
    toTog(1)
    step("alert: keys", function()
        say("ALERTFOCUS after the keys: %s (panel %s)", focusWhere(), tostring(textOf(dpEl("dp.title"))))
        check(hasKeyFocus(dpAct("dp.tog")) and textOf(dpEl("dp.title")) == DEP,
            "ALERTKEYS the keys reach the panel's TURN OFF for %s after the alert (focus %s, panel %s)", DEP, focusWhere(), tostring(textOf(dpEl("dp.title"))))
    end)
    step("alert: chip", function()
        local on, what = CHIP.of(dpAct("dp.tog"))
        check(on, "ALERTCHIP the focused TURN OFF shows the focus look (%s)", tostring(what))
    end)
    shot("mm-alert-keys")
    -- game update V8.3.3 story 58: the answer RUN IT wrote is forgotten from the panel (core never saw that line: Mod Manager removes it)
    step("alert: forget shown", function()
        check(shownW(dpAct("dp.fg")),
            "FORGETSHOWN FORGET MY ANSWER is on the panel of %s, which has a remembered answer", DEP)
    end)
    shot("mm-alert-forget")
    clickOn("FORGET MY ANSWER", function() return dpAct("dp.fg") end)
    waitFor("the forget confirm", CONF.isOpen, 20)
    settle(1)
    step("alert: forget confirm", function()
        local t, body = CONF.text("title"), CONF.text("body")
        check(t == "Forget your answer for " .. DEP .. "?" and body == "You are asked about it again.", "FORGETTEXT the confirm reads %s / %s", tostring(t), tostring(body))
        CONF.look("FORGETCONF", "FORGET")
    end)
    clickOn("FORGET", function() return CONF.btn("ok") end)
    waitFor("the forget closed", function() return not CONF.isOpen() end, 10)
    settle(1)
    step("alert: forgotten", function()
        local f = ANSWERS_BEFORE and io.open(ANSWERS_BEFORE.path, "rb")
        local text = f and f:read("*a") or ""
        if f then f:close() end
        check(not CONF.isOpen() and text:find("^ModManagerDep ") == nil and text:find("\nModManagerDep ") == nil,
            "FORGETDONE FORGET closed the window and no line of %s is left in unverified.txt (%s)", DEP, text:gsub("\n", " | "))
        check(not shownW(dpAct("dp.fg")), "FORGETGONE the FORGET MY ANSWER button is gone")
    end)
    shot("mm-alert-forgotten")
    step("alert: answers restored", function()
        local b = ANSWERS_BEFORE
        if not b then return end
        if b.text then
            local w = io.open(b.path, "wb")
            if w then w:write(b.text); w:close() end
        else
            os.remove(b.path)
        end
        say("ALERTANSWERS unverified.txt put back (%s)", b.text and "as it was" or "removed")
    end)
    closeMain("first")
    -- the same version and game again: no alert (the ask window comes at once), then the catalog is loaded with REFRESH
    -- after the second "not loaded" round
    local alerts
    step("alert: once", function() alerts = logCount("ALERT nucleus-build") end)
    openMain_("again")
    waitFor("the main window", function() return screenOf("main") ~= nil end, 20)
    dismissAsk("again")
    step("alert: once only", function()
        check(screenOf("alert") == nil and logCount("ALERT nucleus-build") == alerts,
            "ALERTONCE the same Nucleus version and game showed no second alert (%s ALERT line(s))", tostring(alerts))
    end)
    closeMain("again")
    resolution(1920, 1080)
    round("unknown", "wait", above(INSTALLED, 1), "Unknown", "1080", "ESC")
    openMain_("refresh")
    waitFor("the main window", function() return screenOf("main") ~= nil end, 20)
    dismissAsk("refresh")
    step("alert: index back", function()
        check(ALERT_INDEX and os.rename(ALERT_INDEX.held, ALERT_INDEX.path) and true or false, "ALERTINDEX the fixture index is back")
    end)
    clickOn("REFRESH", function() return footEl("refresh") end)
    waitFor("the catalog", function() return (logCount("CATALOG done outcome=ok") or 0) >= 1 end, 60)
    settle(2)
    closeMain("refresh")
    round("offered", "update", above(INSTALLED, 2), OFFERED, "1080", "B")
    round("none", "wait", above(OFFERED, 1), "Not out yet", "1080", "OKAY")
    resolution(1280, 720)
    round("offered", "update", above(INSTALLED, 3), OFFERED, "720", "ESC")
    round("none", "wait", above(OFFERED, 2), "Not out yet", "720", "B")
    step("alert: end", function() finish() end)
end

-- ---------------------------------------------------------------- catalogs (catalogs-by-url story 5; VM, fixture catalogs)
-- Two sessions, counted in catalogs-session.txt next to this file. Session 1: the CATALOGS tab with only the official
-- catalog, ADD (an http address refused; DECLINE; ACCEPT) for two catalogs, the list and a detail, BROWSE (two rows of one
-- id, DIFFERENT FILE, the marks, the CATALOG filter), INSTALL Fixture Alpha, RESTART NOW. Session 2: it runs, its mark;
-- the first catalog re-signed with another key and refreshed; then removed; UNINSTALL; last, a catalog with a hostile
-- 64-character name added and one with a 65-character name refused.
local function buildCatalogs()
    local SESSION = scriptDir .. "\\catalogs-session.txt"
    local FIX = (scriptDir:match("^(.*)[/\\][Ss]cripts$") or ".") .. "\\fixture\\site\\"
    local ALPHA, GAUGE = "Fixture Alpha", "Shared Gauge"
    local A_NAME, B_NAME = "Fixture Mods", "Official catalog" -- B declares the official catalog's name and icon (R3)
    local B_MARK = "OFFICIAL CA\u{2026}" -- its row mark: the name cut at 12, never the official plate's "OFFICIAL"
    local A_URL, B_URL = "https://catalogs.example/fixture/", "https://other.example/catalog/"
    -- catalogs-fixture.ps1's site c (64 characters) and d (65, refused by core)
    local C_NAME, C_URL, D_URL = string.rep("W", 24) .. "'Official' %s %d %n [b]&amp;{0} " .. string.rep("W", 8), "https://hostile.example/catalog/", "https://long.example/catalog/"
    local function fixtureKeys()
        local f = io.open(FIX .. "keys.txt", "r")
        local s = f and f:read("a") or ""
        if f then f:close() end
        local function grouped(id) return (id:gsub("(%x%x%x%x)", "%1 "):sub(1, -2)) end
        local a, a2 = s:match("^(%x+) (%x+)")
        if a then return grouped(a), grouped(a2) end
    end
    local DONE = "[" .. MOD .. "] "
    local n = 1
    do
        local f = io.open(SESSION, "r")
        if f then n = (tonumber((f:read("a") or ""):match("%d+")) or 0) + 1; f:close() end
        local g = io.open(SESSION, "w")
        if g then g:write(tostring(n)); g:close() end
    end
    say("CATALOGS session %d", n)

    -- A tagged element of one of the Mod Manager's windows, however deep (rows, lists and panels included).
    local function deep(win, id)
        local _, c = screenOf(win)
        local want = TAG .. id
        local function walk(w, depth)
            if not v(w) or depth > 12 then return nil end
            if ctag(w) == want then return w end
            local k = try(function() return w:GetChildrenCount() end) or 0
            for i = 0, k - 1 do
                local f = walk(try(function() return w:GetChildAt(i) end), depth + 1)
                if f then return f end
            end
            for _, p in ipairs({ "VBox", "HBox" }) do
                local box = prop(w, p)
                if box then
                    local f = walk(box, depth + 1)
                    if f then return f end
                end
            end
            return nil
        end
        return walk(c, 0)
    end
    local function el(id) return deep("main", id) end
    local function words(w) return w and (textOf(w) or labelOf(w)) or nil end
    -- the theme draws plates and names in capitals: compared that way
    local function up(s) return type(s) == "string" and s:upper() or s end
    local function seen(id) local w = el(id) return w ~= nil and shownW(w) end
    local function has(id, part) local t = up(words(el(id))) return t ~= nil and t:find(up(part), 1, true) ~= nil end
    local function away()
        step("cursor away", function() return request("move 5 5"), 30, "cursor away" end)
        settle(1)
    end
    local function picture(label) away(); shot(label) end
    local function waitLog(plain, label, sec)
        step("wait " .. label, function()
            return function() local k = logCount(plain) return k ~= nil and k >= 1 end, sec, label
        end)
    end
    local function waitLogN(plain, want, label, sec)
        step("wait " .. label, function()
            return function() local k = logCount(plain) return k ~= nil and k >= want end, sec, label
        end)
    end
    local function pressKey(name)
        step("key " .. name, function() return request("key " .. name), 30, "key " .. name end)
        settle(1.5)
    end

    local function confirmBtn(which)
        local _, c = screenOf("#confirm")
        local row = c and childTagged(c, "#confirm:btns")
        local box = row and (prop(row, "HBox") or row)
        return box and childTagged(box, "#confirm:" .. which)
    end

    -- The add dialog's field: its EditableText's text set (the runner types only digits and lower-case letters), then
    -- ENTER in it, so the Mod Manager reads it as typed.
    local function address(url)
        clickOn("the address field", function() return deep("catadd", "ca.url") end)
        step("address " .. url, function()
            local box = prop(deep("catadd", "ca.url"), "Box")
            check(box ~= nil and pcall(function() box:SetText(FText(url)) end), "CATFIELD the address field takes %s", url)
        end)
        settle(1)
        pressKey("ENTER")
    end
    local function openAdd(label)
        clickOn("ADD CATALOG " .. label, function() return el("cat.add") end)
        waitFor("the add dialog " .. label, function() return screenOf("catadd") ~= nil end, 15)
        settle(1.5)
    end
    local function checkUrl(url)
        address(url)
        clickOn("CHECK", function() return deep("catadd", "ca.check") end)
    end
    -- ticket 11: which look is drawn. A button's face is Btn's Normal brush (core's flat states and the game's materials
    -- are both drawn there), read only while the button shows no focus. nil when unreadable.
    local function face(w)
        local b = w and prop(w, "Btn")
        local nb = b and try(function() return b.WidgetStyle.Normal end)
        local function rgba(get)
            local c = try(get)
            local r, g, bl, a = try(function() return c.R end), try(function() return c.G end), try(function() return c.B end), try(function() return c.A end)
            if type(r) ~= "number" or type(g) ~= "number" or type(bl) ~= "number" or type(a) ~= "number" then return nil end
            return string.format("%.3f,%.3f,%.3f,%.2f", r, g, bl, a)
        end
        local tint = nb and rgba(function() return nb.TintColor.SpecifiedColor end)
        local line = nb and rgba(function() return nb.OutlineSettings.Color.SpecifiedColor end)
        if not (tint and line) then return nil end
        local mo = try(function() return nb.ResourceObject end)
        return string.format("draw %s resource %s tint %s outline %s width %s", tostring(try(function() return nb.DrawAs end)),
            v(mo) and fname(mo) or "none", tint, line, tostring(try(function() return nb.OutlineSettings.Width end)))
    end
    local function prompt() return deep("cataccept", "cc.decline"), deep("cataccept", "cc.accept") end
    local standard -- DECLINE's unfocused face in Polar Night, read from the mouse-opened prompt
    -- Primary in Polar Night: a face unlike the standard button beside it.
    local function primaryLook(what, get, other)
        step("catalogs: primary " .. what, function()
            local p, o = face(get()), face(other())
            check(p ~= nil and o ~= nil and p ~= o, "CATLOOK4%s %s is drawn primary (%s; standard %s)", what, what, tostring(p), tostring(o))
        end)
    end
    -- The prompt with keys or the pad: only `on` ("decline" | "accept") has the focus frame, and the other button's face is
    -- the standard one (nil std: not compared).
    local function focusedLook(id, on, std)
        step("catalogs: look " .. id, function()
            local d, a = prompt()
            local held, free = d, a
            if on == "accept" then held, free = a, d end
            local heldOn, heldWhat = CHIP.of(held)
            local freeOn, freeWhat = CHIP.of(free)
            local f = face(free)
            check(held ~= nil and free ~= nil and hasKeyFocus(held) and not hasKeyFocus(free) and heldOn and not freeOn,
                "%s only %s has the focus frame (%s; other %s)", id, on:upper(), heldWhat, freeWhat)
            check(f ~= nil and (std == nil or f == std()), "%sFACE the other button's face is the standard one (%s; want %s)", id,
                tostring(f), tostring(std and std()))
        end)
    end
    -- Keys only: presses until the button holds the keyboard focus; choose(tries) names the next key.
    local function walk(what, win, id, choose, tries)
        step("walk to " .. what, function()
            local w = deep(win, id)
            if w and hasKeyFocus(w) then return end
            if not check(tries < 14, "CATWALK %s reached by keys", what) then return end
            local k = choose(tries)
            local done = request("key " .. k)
            nested(function() settle(1) walk(what, win, id, choose, tries + 1) end)
            return done, 30, "key " .. k
        end)
    end
    local devSeq = 0
    local function device(dev)
        step("device " .. dev, function()
            devSeq = devSeq + 1
            local val = string.format("%d %s %s", devSeq, dev, MOD)
            say("DEVICEREQ %s", val)
            ModRef:SetSharedVariable(CORE:lower() .. ".ui.devicetest", val)
            return after(1.5), 6, "device " .. dev
        end)
    end
    local function theme(value)
        step("catalogs: theme " .. value, function()
            ModRef:SetSharedVariable(CORE:lower() .. ".ui.theme", value)
            return after(2.5), 10, "theme " .. value
        end)
    end
    -- The prompt opened with no mouse input: ADD CATALOG, the field, CHECK, all by keys (the pad's Y has no keyboard key).
    local function openByKeys(url, label, dev)
        away()
        walk("ADD CATALOG " .. label, "main", "cat.add", function(tries)
            local all = el("cat.all")
            if all and hasKeyFocus(all) then return "LEFT" end
            return tries < 7 and "DOWN" or "UP"
        end, 0)
        pressKey("ENTER")
        waitFor("the add dialog " .. label, function() return screenOf("catadd") ~= nil end, 15)
        settle(1.5)
        pressKey("ENTER") -- the field: type in it
        step("address " .. url, function()
            local box = prop(deep("catadd", "ca.url"), "Box")
            check(box ~= nil and pcall(function() box:SetText(FText(url)) end), "CATFIELD the address field takes %s", url)
        end)
        settle(1)
        pressKey("ENTER")
        walk("CHECK " .. label, "catadd", "ca.check", function()
            local c = deep("catadd", "ca.cancel")
            return (c and hasKeyFocus(c)) and "RIGHT" or "DOWN"
        end, 0)
        if dev then device(dev) end
        pressKey("ENTER")
        waitFor("the accept prompt " .. label, function() return screenOf("cataccept") ~= nil end, 90)
        settle(2)
    end
    local function declinedByKeys(label, id)
        pressKey("ENTER")
        waitFor("the prompt closed " .. label, function() return screenOf("cataccept") == nil end, 15)
        settle(2)
        step("catalogs: declined " .. label, function()
            check(seen("cr.empty") and not seen("cr.a1") and (logCount(DONE .. "CATALOG accept ok") or 0) == 0,
                "%s ENTER declined and added nothing", id)
        end)
    end
    local function promptByKeys(url)
        local function std() return standard end
        -- Enter at once: nothing was moved
        openByKeys(url, "by keys")
        focusedLook("CATKEYSLOOK", "decline", std)
        shot("cat-accept-keys")
        declinedByKeys("at once", "CATENTERATONCE")

        openByKeys(url, "by keys again")
        pressKey("RIGHT")
        focusedLook("CATKEYSMOVED", "accept", std)
        shot("cat-accept-keys-moved")
        pressKey("LEFT")
        theme("nightmare")
        local nm
        step("catalogs: the nightmare face", function() local _, a = prompt() nm = face(a) end)
        focusedLook("CATNIGHTMARE", "decline")
        shot("cat-accept-nightmare")
        pressKey("RIGHT")
        focusedLook("CATNIGHTMAREMOVED", "accept", function() return nm end)
        pressKey("LEFT")
        theme("auto")
        declinedByKeys("after nightmare", "CATKEYSDECLINED")

        openByKeys(url, "by pad", "gamepad")
        focusedLook("CATPADLOOK", "decline", std)
        shot("cat-accept-pad")
        pressKey("RIGHT")
        focusedLook("CATPADMOVED", "accept", std)
        shot("cat-accept-pad-moved")
        pressKey("LEFT")
        declinedByKeys("by pad", "CATPADDECLINED")
        device("none")
    end

    local function addCatalog(url, label, nth, shots)
        openAdd(label)
        if shots then
            picture("cat-add")
            primaryLook("CHECK", function() return deep("catadd", "ca.check") end, function() return deep("catadd", "ca.cancel") end)
        end
        checkUrl(url)
        waitFor("the accept prompt " .. label, function() return screenOf("cataccept") ~= nil end, 90)
        settle(2)
        if shots then
            step("catalogs: the prompt", function()
                local function t(id) return words(deep("cataccept", id)) or "?" end
                check(up(t("cc.name.v")) == up(A_NAME) and up(t("cc.owner.v")) == "FIXTURE OWNER", "CATPROMPT the prompt names %s by %s", t("cc.name.v"), t("cc.owner.v"))
                local key = t("cc.key.v")
                check(key:match("^%x%x%x%x %x%x%x%x %x%x%x%x %x%x%x%x$") ~= nil, "CATKEY the key reads %s (four groups of four)", key)
                check(up(t("cc.url.v")) == up(A_URL), "CATURL the address reads %s", t("cc.url.v"))
                check(t("cc.count.v"):find("2", 1, true) ~= nil, "CATCOUNT offers %s", t("cc.count.v"))
                check(up(t("cc.warn")):find("MODS ARE PROGRAMS", 1, true) ~= nil and up(t("cc.warn")):find("FIXTURE OWNER", 1, true) ~= nil, "CATWARN the warning names the owner")
                check(up(words(deep("cataccept", "cc.mark"))) == "NOT THE OFFICIAL CATALOG", "CATNOTOFFICIAL the mark reads %s", tostring(words(deep("cataccept", "cc.mark"))))
            end)
            picture("cat-accept")
            step("catalogs: look by mouse", function()
                local d, a = prompt()
                local fd, fa = face(d), face(a)
                local dOn, aOn = d and CHIP.of(d), a and CHIP.of(a)
                standard = fd
                check(fd ~= nil and fa == fd and not dOn and not aOn,
                    "CATMOUSELOOK ACCEPT AND ADD is drawn like DECLINE and neither has a focus frame (accept %s; decline %s; framed %s, %s)",
                    tostring(fa), tostring(fd), tostring(aOn), tostring(dOn))
            end)
            -- the key press a player makes without moving first: DECLINE has the focus, so nothing is added
            -- (a window the mouse opened shows no focus until a key: UP, the first key, shows where it is)
            pressKey("UP")
            step("catalogs: focus", function()
                local d, a = deep("cataccept", "cc.decline"), deep("cataccept", "cc.accept")
                check(d ~= nil and hasKeyFocus(d) and not (a ~= nil and hasKeyFocus(a)), "CATDECLINEFOCUS DECLINE has the focus at the first key")
            end)
            pressKey("ENTER")
            waitFor("the prompt closed", function() return screenOf("cataccept") == nil end, 15)
            settle(2)
            step("catalogs: declined", function()
                check(seen("cr.empty") and not seen("cr.a1"), "CATDECLINED ENTER on the prompt declined and kept nothing")
                check((logCount(DONE .. "CATALOG accept ok") or 0) == 0, "CATDECLINEDLOG no catalog was accepted")
            end)
            promptByKeys(url)
            openAdd(label .. " again")
            checkUrl(url)
            waitFor("the accept prompt " .. label .. " again", function() return screenOf("cataccept") ~= nil end, 90)
            settle(2)
        end
        clickOn("ACCEPT AND ADD " .. label, function() return deep("cataccept", "cc.accept") end)
        waitLogN(DONE .. "CATALOG accept ok", nth, "CATALOG accept ok " .. nth, 90)
        waitFor("the dialogs closed", function() return screenOf("cataccept") == nil and screenOf("catadd") == nil end, 15)
        settle(3)
    end

    local function browseRows(name)
        local t = {}
        for _, r in ipairs(readRows()) do
            if r.name == name then
                local mk, df = cell(r.n, "mk"), cell(r.n, "df")
                t[#t + 1] = { n = r.n, icon = shownW(cell(r.n, "ci")), mark = shownW(mk) and up(words(mk)) or "-", diff = shownW(df) and up(words(df)) or "-", state = r.state }
            end
        end
        return t
    end
    local function marks(t)
        local out = {}
        for _, x in ipairs(t) do out[#out + 1] = x.mark .. "/" .. x.diff end
        return table.concat(out, ", ")
    end
    local function selectRow(id)
        clickOn("the catalog row " .. id, function() return el(id .. ".nm") end)
    end
    local function officialDetail()
        check(seen("cr.official") and seen("cp.ref") and not seen("cp.rm"), "CATOFFICIAL the official catalog's panel has REFRESH and no REMOVE")
        check(has("cr.official.of", "Official"), "CATOFFICIALBADGE the official row has its badge (%s)", tostring(words(el("cr.official.of"))))
    end

    waitWorld("menu" .. n, "NewMainMenu", 120)
    pastStartup()
    waitFor("the entry", function() return menu() ~= nil and entryOf(menu()) ~= nil end, 60)
    settle(2)
    waitLog(DONE .. "CATALOG done outcome=ok", "CATALOG done", 150)
    openMain("session " .. n)

    if n == 1 then
        openTab("catalogs", "first")
        step("catalogs: only official", function()
            check(labelOf(tabEl("catalogs")) == "CATALOGS", "CATTAB the third tab reads %s", tostring(labelOf(tabEl("catalogs"))))
            check(seen("cr.empty") and not seen("cr.a1"), "CATEMPTY no catalog added yet")
            officialDetail()
        end)
        picture("cat-only-official")
        primaryLook("ADDCATALOG", function() return el("cat.add") end, function() return el("cat.all") end)
        openAdd("http")
        checkUrl("http://catalogs.example/fixture/")
        waitFor("the refusal", function() local t = words(deep("catadd", "ca.err")) return t ~= nil and t:find("https", 1, true) ~= nil end, 20)
        step("catalogs: http refused", function()
            check(screenOf("cataccept") == nil and (logCount(DONE .. "CATALOG prompt") or 0) == 0, "CATHTTP %s", tostring(words(deep("catadd", "ca.err"))))
        end)
        picture("cat-add-error")
        clickOn("CANCEL", function() return deep("catadd", "ca.cancel") end)
        waitFor("the add dialog closed", function() return screenOf("catadd") == nil end, 15)
        settle(1)
        addCatalog(A_URL, "first", 1, true)
        addCatalog(B_URL, "second", 2, false)
        step("catalogs: the list", function()
            check(up(words(el("cr.a1.nm"))) == up(A_NAME) and up(words(el("cr.a2.nm"))) == up(B_NAME), "CATLIST the added catalogs: %s, %s", tostring(words(el("cr.a1.nm"))), tostring(words(el("cr.a2.nm"))))
            check(not seen("cr.empty"), "CATLISTNOEMPTY the empty text is gone")
            check(has("cr.a1.st", "OK") and has("cr.a2.st", "OK"), "CATSTATES both OK (%s, %s)", tostring(words(el("cr.a1.st"))), tostring(words(el("cr.a2.st"))))
            check(seen("cr.official.im") and seen("cr.a1.im") and not seen("cr.a2.im") and seen("cr.a2.ic"),
                "CATNOTICK the official tile has its tick, A its icon, the look-alike its letter (%s, %s, %s)", tostring(seen("cr.official.im")),
                tostring(seen("cr.a1.im")), tostring(seen("cr.a2.im")))
        end)
        picture("cat-list")
        selectRow("cr.a1")
        step("catalogs: a detail", function()
            check(up(words(el("cp.title"))) == up(A_NAME) and seen("cp.rm") and seen("cp.ref"), "CATDETAIL %s with REFRESH and REMOVE", tostring(words(el("cp.title"))))
            check(not seen("cp.of"), "CATDETAILNOBADGE no official badge on it")
            check(up(words(el("cp.url.v"))) == up(A_URL), "CATDETAILURL %s", tostring(words(el("cp.url.v"))))
            check(has("cp.mods.v", "2") and seen("cp.im"), "CATDETAILMODS %s, its icon shown %s", tostring(words(el("cp.mods.v"))), tostring(seen("cp.im")))
        end)
        picture("cat-detail")
        selectRow("cr.a2")
        step("catalogs: the look-alike's detail", function()
            check(up(words(el("cp.title"))) == up(B_NAME) and not seen("cp.of") and not seen("cp.im") and seen("cp.ic"),
                "CATLOOKDETAIL the look-alike's panel has a letter tile and no tick or badge (%s)", tostring(seen("cp.im")))
        end)
        picture("cat-detail-lookalike")

        openTab("browse", "first")
        step("catalogs: browse", function()
            local g, a = browseRows(GAUGE), browseRows(ALPHA)
            check(#g == 2 and g[1].diff == "DIFFERENT FILE" and g[2].diff == "DIFFERENT FILE", "CATTWOROWS %s: %d rows (%s)", GAUGE, #g, marks(g))
            check(#g == 2 and (g[1].mark == up(A_NAME)) ~= (g[2].mark == up(A_NAME)), "CATTWOMARKS each row has its catalog's mark (%s)", marks(g))
            check(#a == 1 and a[1].mark == up(A_NAME) and a[1].diff == "-", "CATALPHA %s once, from %s (%s)", ALPHA, A_NAME, marks(a))
            local hc = browseRows("HUD Clock")
            check(#hc == 1 and hc[1].mark == "OFFICIAL", "CATOFFICIALMARK HUD Clock has the official badge (%s)", marks(hc))
            local b
            for _, x in ipairs(g) do if x.mark ~= up(A_NAME) then b = x end end
            -- the third-party mark: the cut name alone (it declares the official picture, which is not drawn)
            check(b ~= nil and b.mark == B_MARK, "CATLOOKMARK the look-alike's mark is its cut name (%s)", tostring(b and b.mark))
            check(b ~= nil and b.mark ~= "OFFICIAL" and b.icon == false, "CATLOOKALIKE the look-alike %s draws the name-only third-party mark (icon %s), not the official plate",
                B_NAME, tostring(b and b.icon))
        end)
        local function gaugeFromA()
            for _, x in ipairs(browseRows(GAUGE)) do if x.mark == up(A_NAME) then return x.n end end
        end
        hoverRow(GAUGE .. " from " .. A_NAME, gaugeFromA)
        step("catalogs: different file", function()
            local ban = words(dpEl("dp.ban")) or ""
            check(up(ban):find(up(A_NAME), 1, true) ~= nil and up(ban):find(up(B_NAME), 1, true) ~= nil, "CATBANNER the banner names both (%s)", ban)
            local b = labelOf(dpAct("dp.inst"))
            check(up(b) == "INSTALL FROM " .. up(A_NAME), "CATFROMBUTTON the button reads %s", tostring(b))
        end)
        picture("cat-browse")
        clickOn("the CATALOG filter", function() local w = mainEl("f.src") return w and (prop(w, "Btn") or w) end)
        waitFor("the CATALOG list", DD.isOpen, 10)
        settle(1)
        step("catalogs: the filter", function()
            local names = {}
            for _, o in ipairs(DD.options()) do names[#names + 1] = o.text end
            local function ends(n, want) return type(names[n]) == "string" and up(names[n]):sub(-#want) == up(want) end
            check(#names == 4 and ends(1, "All") and ends(2, "Official") and ends(3, A_NAME) and up(names[4]):find("OFFICIAL CA", 1, true) ~= nil,
                "CATFILTER All, Official and each added catalog (%s)", table.concat(names, ", "))
        end)
        picture("cat-filter")
        clickOn("the filter's " .. B_NAME, function() return DD.opt(4) end)
        settle(2)
        step("catalogs: filtered", function()
            local rows = readRows()
            check(#rows == 1 and rows[1].name == GAUGE, "CATFILTERED %s leaves its one mod (%d rows, %s)", B_NAME, #rows, tostring(rows[1] and rows[1].name))
        end)
        clickOn("the CATALOG filter again", function() local w = mainEl("f.src") return w and (prop(w, "Btn") or w) end)
        waitFor("the CATALOG list again", DD.isOpen, 10)
        settle(1)
        clickOn("the filter's All", function() return DD.opt(1) end)
        settle(2)

        hoverRow(ALPHA, function() return bwRowNamed(ALPHA) end)
        clickOn("INSTALL " .. ALPHA, function() return dpAct("dp.inst") end)
        waitFor("the install confirm", CONF.isOpen, 15)
        settle(2)
        step("catalogs: the install confirm", function()
            CONF.look("CATINCONF", "INSTALL")
            local body = CONF.text("body") or ""
            check(up(body):find(up('From "' .. A_NAME .. '", a catalog you added.'), 1, true) ~= nil, "CATINFROM the confirm names the catalog (%s)",
                (body:gsub("\n", " / ")))
        end)
        picture("cat-install-confirm")
        clickOn("the confirm's INSTALL", function() return CONF.btn("ok") end)
        waitLog(DONE .. "INSTALL done ", "INSTALL done", 300)
        settle(2)
        step("catalogs: staged", function()
            check((logCount(DONE .. "INSTALL done outcome=ok ") or 0) == 1, "CATSTAGED %s staged from %s", ALPHA, A_NAME)
            local r = bwRowNamed(ALPHA)
            check(r ~= nil and readRow(r).state == "Pending restart", "CATPENDING %s reads PENDING RESTART (%s)", ALPHA, tostring(r and readRow(r).state))
        end)
        step("catalogs: click RESTART NOW", function()
            if S.failures > 0 then
                say("RESTART not clicked: %d check(s) failed in session 1", S.failures)
                finish()
                return
            end
            local r = absR(footEl("restart"))
            if not check(r ~= nil, "CATRESTART RESTART NOW has a point to click") then finish() return end
            local x, y = center(r)
            say("CLICK RESTART NOW at (%d,%d)", x, y)
            request(string.format("click %d %d", x, y))
            return after(120), 130, "the game to close after RESTART NOW"
        end)
        step("catalogs: still running", function() check(false, "CATQUIT the game did not close within 120 s of the RESTART NOW click") end)
        return
    end

    waitLog("[FixtureAlpha] loaded", "Fixture Alpha's log line", 60)
    waitLogN(DONE .. "CATALOG added ", 2, "both added catalogs refreshed", 90)
    settle(3)
    local function installedRow()
        local r = bwRowNamed(ALPHA)
        if not r then return nil end
        local mk = cell(r, "mk")
        return { n = r, state = readRow(r).state, mark = shownW(mk) and up(words(mk)) or "-" }
    end
    step("catalogs: installed", function()
        local r = installedRow()
        check(r ~= nil and r.mark == up(A_NAME) and up(r.state):find("CATALOG", 1, true) == nil, "CATINSTALLED %s runs, marked %s (%s, %s)", ALPHA, A_NAME, tostring(r and r.mark), tostring(r and r.state))
    end)
    hoverRow(ALPHA, function() return bwRowNamed(ALPHA) end)
    picture("cat-installed")

    step("catalogs: re-key", function()
        local ok = true
        for _, f in ipairs({ "index.json", "index.json.minisig", "revoked.json", "revoked.json.minisig" }) do
            local from, to = io.open(FIX .. "a-rekey\\" .. f, "rb"), nil
            local s = from and from:read("a")
            if from then from:close() end
            to = s and io.open(FIX .. "a\\" .. f, "wb")
            if to then to:write(s); to:close() else ok = false end
        end
        check(ok, "CATREKEYFILES the fixture catalog is now signed by another key")
    end)
    openTab("catalogs", "for the refresh")
    selectRow("cr.a1")
    clickOn("REFRESH", function() return el("cp.ref") end)
    waitLog(" outcome=re-keyed state=re-keyed", "the re-keyed refresh", 90)
    settle(3)
    step("catalogs: re-keyed", function()
        check(has("cr.a1.st", "KEY CHANGED"), "CATREKEYED the row reads %s", tostring(words(el("cr.a1.st"))))
        check(seen("cp.ban") and seen("cp.ref"), "CATREKEYBANNER the panel shows its banner")
        local b = prop(el("cp.ref"), "Btn")
        check(b ~= nil and try(function() return b:GetIsEnabled() end) == false, "CATREFRESHOFF REFRESH is disabled")
        check(tabBadge("catalogs") ~= nil and tabBadge("catalogs"):find("1", 1, true) ~= nil, "CATBADGE the CATALOGS tab counts %s", tostring(tabBadge("catalogs")))
        local old, new = fixtureKeys()
        check(old ~= nil and seen("cp.key.v") and seen("cp.newkey.v") and up(words(el("cp.key.c"))) == "ACCEPTED KEY" and up(words(el("cp.newkey.c"))) == "NEW KEY"
            and up(words(el("cp.key.v"))) == old and up(words(el("cp.newkey.v"))) == new, "CATBOTHKEYS accepted %s (%s), new %s (%s)",
            tostring(words(el("cp.key.v"))), tostring(old), tostring(words(el("cp.newkey.v"))), tostring(new))
    end)
    picture("cat-detail-bad")
    openTab("browse", "re-keyed")
    step("catalogs: re-keyed not offered", function()
        local g, a = browseRows(GAUGE), browseRows(ALPHA)
        check(#g == 1 and g[1].diff == "-" and g[1].mark ~= up(A_NAME), "CATNOTOFFERED the re-keyed catalog's %s is not offered (%s)", GAUGE, marks(g))
        check(#a <= 1 and (not a[1] or up(a[1].state) ~= "NOT INSTALLED"), "CATNOTOFFERED2 nothing of it can be installed")
    end)
    openTab("installed", "re-keyed")
    step("catalogs: unreachable mark", function()
        local r = installedRow()
        check(r ~= nil and up(r.state) == "CATALOG UNREACHABLE", "CATUNREACHABLE %s reads %s", ALPHA, tostring(r and r.state))
    end)
    hoverRow(ALPHA, function() return bwRowNamed(ALPHA) end)
    picture("cat-installed-unreachable")

    openTab("catalogs", "to remove")
    selectRow("cr.a1")
    clickOn("REMOVE", function() return el("cp.rm") end)
    waitFor("the remove confirm", function() return screenOf("#confirm") ~= nil end, 15)
    settle(2)
    step("catalogs: the remove confirm", function()
        local _, c = screenOf("#confirm")
        local body = c and textOf(childTagged(c, "#confirm:body")) or ""
        check(body:find("1 mod", 1, true) ~= nil, "CATREMOVETEXT it counts the mod from it (%s)", body)
        local keep = confirmBtn("cancel")
        check(keep ~= nil and hasKeyFocus(keep) and up(labelOf(keep)) == "KEEP IT", "CATKEEPFOCUS KEEP IT has the focus (%s)", tostring(keep and labelOf(keep)))
    end)
    picture("cat-remove")
    clickOn("the confirm's REMOVE", function() return confirmBtn("ok") end)
    waitLog(DONE .. "CATALOG remove ok", "the catalog removed", 30)
    settle(3)
    step("catalogs: removed", function()
        check(up(words(el("cr.a1.nm"))) == up(B_NAME) and not seen("cr.a2"), "CATGONE only %s is left (%s)", B_NAME, tostring(words(el("cr.a1.nm"))))
    end)
    openTab("installed", "removed")
    hoverRow(ALPHA, function() return bwRowNamed(ALPHA) end)
    step("catalogs: removed mark", function()
        local r = installedRow()
        check(r ~= nil and up(r.state) == "CATALOG REMOVED" and r.mark == "NO CATALOG", "CATREMOVED %s reads %s, marked %s", ALPHA, tostring(r and r.state), tostring(r and r.mark))
        check(seen("dp.from") and shownW(dpAct("dp.un")), "CATUNINSTALL the panel says where it came from and has UNINSTALL")
    end)
    picture("cat-removed")
    clickOn("UNINSTALL", function() return dpAct("dp.un") end)
    waitFor("the uninstall confirm", CONF.isOpen, 15)
    settle(2)
    step("catalogs: the uninstall confirm", function() CONF.look("CATUNCONF", "UNINSTALL") end)
    clickOn("the confirm's UNINSTALL", function() return CONF.btn("ok") end)
    waitLog(DONE .. "UNINSTALL done ", "UNINSTALL done", 300)
    step("catalogs: uninstall staged", function()
        check((logCount(DONE .. "UNINSTALL done outcome=ok ") or 0) == 1, "CATUNDONE %s's uninstall staged", ALPHA)
    end)
    -- last: the names at core's limit
    openTab("catalogs", "for the names")
    openAdd("hostile name")
    checkUrl(C_URL)
    waitFor("the accept prompt of the hostile name", function() return screenOf("cataccept") ~= nil end, 90)
    settle(2)
    step("catalogs: the hostile prompt", function()
        local name = words(deep("cataccept", "cc.name.v"))
        check(up(name) == up(C_NAME), "CATHOSTILEPROMPT the prompt shows the name as text (%s)", tostring(name))
    end)
    picture("cat-hostile-accept")
    clickOn("ACCEPT AND ADD the hostile name", function() return deep("cataccept", "cc.accept") end)
    waitLog(DONE .. "CATALOG accept ok", "the hostile catalog accepted", 90)
    waitFor("the dialogs closed", function() return screenOf("cataccept") == nil and screenOf("catadd") == nil end, 15)
    settle(3)
    selectRow("cr.a2")
    step("catalogs: the hostile row", function()
        local cut = up(C_NAME:sub(1, 23) .. "\u{2026}")
        check(up(words(el("cr.a2.nm"))) == cut and up(words(el("cp.title"))) == cut, "CATHOSTILE the row and panel read the name cut (%s)",
            tostring(words(el("cr.a2.nm"))))
        -- nothing pushed out: the row's state word where the other row's is, the panel's key within the panel's buttons
        local mine, other, key, rm = absR(el("cr.a2.st")), absR(el("cr.a1.st")), absR(el("cp.key.v")), absR(el("cp.rm"))
        -- and the cut name itself ends before the row's state word, the panel's title within the panel's buttons
        local name, title = absR(el("cr.a2.nm")), absR(el("cp.title"))
        check(mine ~= nil and other ~= nil and seen("cr.a2.st") and mine.r <= other.r + 1 and key ~= nil and rm ~= nil and seen("cp.key.v")
            and key.r <= rm.r + 1 and name ~= nil and name.r <= mine.l + 1 and title ~= nil and title.r <= rm.r + 1,
            "CATHOSTILEFITS the name, the state word, the title and the key stay in view (%s, %s, %s, %s, %s, %s)", tostring(mine and mine.r),
            tostring(other and other.r), tostring(key and key.r), tostring(rm and rm.r), tostring(name and name.r), tostring(title and title.r))
    end)
    picture("cat-hostile-list")
    openTab("browse", "the hostile name")
    step("catalogs: the hostile mark", function()
        local want = up(string.rep("W", 11) .. "\u{2026}")
        local found, all = false, {}
        for _, x in ipairs(browseRows(ALPHA)) do
            all[#all + 1] = x.mark
            if x.mark == want then found = true end
        end
        check(found, "CATHOSTILEMARK the mark is the name cut at 12 (%s)", table.concat(all, ", "))
    end)
    picture("cat-hostile-browse")
    openTab("catalogs", "for the long name")
    openAdd("long name")
    checkUrl(D_URL)
    waitFor("the long name refused", function() local t = words(deep("catadd", "ca.err")) return t ~= nil and up(t):find("CATALOG", 1, true) ~= nil end, 90)
    settle(2)
    step("catalogs: the long name", function()
        local t = words(deep("catadd", "ca.err"))
        check(screenOf("cataccept") == nil and up(t):find("ISN'T A MOD CATALOG", 1, true) ~= nil, "CATLONGNAME a 65-character name is refused (%s)", tostring(t))
    end)
    picture("cat-long-refused")
    clickOn("CANCEL the long name", function() return deep("catadd", "ca.cancel") end)
    waitFor("the add dialog closed again", function() return screenOf("catadd") == nil end, 15)
    step("catalogs: end", function() finish() end)
end

local build = ({ screen = buildScreen, restart = buildRestart, apply = buildApply, browse = buildBrowse, keys = buildKeys, hints = buildHints, install = buildInstall, update = buildUpdate,
    layout = buildLayout, icons = buildIcons, pause = buildPause, catalogs = buildCatalogs, ["no-core"] = buildNoEntry, ["old-core"] = buildNoEntry, alert = buildAlert })[SCENARIO]
if not build then
    say("END result=FAIL checks=0 failures=1 reason=unknown-scenario %s", SCENARIO)
    return
end
build()
-- A game-thread loop (never LoopAsync + ExecuteInGameThread: the pinned UE4SS can lose those callbacks).
local runner
local okL, res = pcall(LoopInGameThreadWithDelay, 250, function()
    tick()
    if finished and runner then pcall(CancelDelayedAction, runner); runner = nil end
end)
if okL then runner = res else say("END result=FAIL checks=0 failures=1 reason=loop %s", tostring(res)) end
say("LOADED %d steps", #steps)
