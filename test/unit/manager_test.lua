-- Unit tests for Scripts/manager.lua (v2 story 9, layout D) against a fake core.ui (test/unit/fakeui.lua): the one
-- window's elements (title, tabs, the filter row, the age and status lines, the list, the details panel, the footer and
-- the prompt row), one row per mod (tile, the vertical text panel, the warning image, exactly one button), rows made
-- lazily and hidden past the count, the panel following onFocus (keys, hover, core.ui.focus), Right into the panel and
-- Left back, X / Y / LB / RB, the tabs, the filters (reset on open, kept across tabs, FOR on BROWSE only), the status
-- and age lines per catalog state, the 120 cap, empty results, a stale click (MOD LIST CHANGED), DETAILS (the panel and
-- its first action; a revoked row: the revoked window), the panel's actions (INSTALL / UPDATE, CONFIGURE, TURN OFF / ON,
-- UNINSTALL), the SOURCE line's repo rule, and the TAB / MROW / PANEL / ACTION log lines.
-- Run from the repo root:  texlua test/unit/manager_test.lua
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]test[/\\]unit[/\\][^/\\]+$") or "."
package.path = ROOT .. "/Scripts/?.lua;" .. ROOT .. "/test/unit/?.lua;" .. package.path
dofile(ROOT .. "/test/unit/nucleus_pkg.lua")(ROOT)
local Manager = require("manager")
local Catalog = require("catalog")
local S = require("strings")
local FakeUi = require("fakeui")

local passed, failed = 0, 0
local function ok(cond, name, detail)
    if cond then passed = passed + 1 else failed = failed + 1; io.stdout:write("FAIL " .. name .. (detail ~= nil and (" -- " .. tostring(detail)) or "") .. "\n") end
end
local function eq(got, want, name) ok(got == want, name, "got " .. tostring(got) .. ", want " .. tostring(want)) end

local SIZE = { w = 1920, h = 1080 }
local B = "26601774"
local function pkg(id, o)
    o = o or {}
    return { id = o.fullId or ("x." .. id), name = o.folder or id, kind = "mod", displayName = o.displayName or id, description = o.description or ("About " .. id .. "."),
        categories = o.categories or { "ui" }, publisher = "Pub", license = "MIT", repo = o.repo,
        versions = o.versions or { { version = o.version or "0.2.0", game = { version = "V8.2.3", build = B }, scope = o.scope or "client",
            dependsOn = o.deps or {}, sha256 = string.rep("a", 64) } } }
end
local function inv(key, o)
    o = o or {}
    return { key = key:lower(), folder = (not o.pakOnly) and key or nil, name = o.name or key, version = o.version, state = o.state or "on",
        pakOnly = o.pakOnly, paks = o.paks or {}, settings = o.settings or false, id = o.id, deps = o.deps or {}, scope = o.scope or "unknown",
        st = o.st or { kinds = {}, tips = {}, lines = {} }, revoked = o.revoked }
end
-- data: the window's input; installed rows in inventory order, the catalog model from packages.
local function data(invRows, pkgs, o)
    o = o or {}
    local rows, _, _, orphans = Catalog.model({ packages = pkgs or {} }, o.revoked, invRows, "1.0.0", o.build == false and nil or B)
    local rev = {}
    for _, r in ipairs(rows) do rev[#rev + 1] = r end
    for _, r in ipairs(orphans or {}) do rev[#rev + 1] = r end
    return { inv = invRows, cat = (o.state == nil or o.state == "ok" or o.state == "copy") and rows or {}, rev = rev, state = o.state or "ok",
        outcome = o.outcome, buildKnown = o.build ~= false, indexIssued = "2026-11-21T00:59:08Z", revokedIssued = "2026-11-21T00:59:08Z",
        now = Catalog.epoch("2026-11-21T00:59:08Z") + 7200, pending = o.pending or {}, catalog = o.catalog ~= false, canUninstall = true }
end
local function new(o)
    o = o or {}
    local U = FakeUi.new()
    local m = Manager.new(U, S)
    local L = {}
    m.log = function(f, ...) L[#L + 1] = string.format(f, ...) end
    if o.queue then
        m.Q = {}
        m.defer = function(_, fn) m.Q[#m.Q + 1] = fn end
    end
    return U, m, L
end
local function drain(m) while m.Q and #m.Q > 0 do table.remove(m.Q, 1)() end end
local function count(L, pat) local n = 0 for _, l in ipairs(L) do if l:find(pat) then n = n + 1 end end return n end
local function visibleRows(U) local n = 0 for k = 1, 400 do local r = U.byId["m" .. k] if not r then break end if r.visible then n = n + 1 end end return n end

-- The standard set: three installed (Nucleus locked with an update, HudClock off with settings, a pak) and a catalog
-- with Nucleus, HUD Clock, Waypoints (available) and Old (another build).
local function standard(o)
    o = o or {}
    local invRows = {
        inv("Nucleus", { id = "nuclearnightmare-community.nucleus", version = "0.1.0", state = "locked", scope = "client" }),
        inv("HudClock", { id = "x.hud-clock", name = "HUD Clock", version = "0.2.0", state = "off", settings = true, scope = "client" }),
        inv("ModManagerPak", { pakOnly = true, paks = { "ModManagerPak_P.pak" } }),
    }
    local pkgs = {
        pkg("nucleus", { fullId = "nuclearnightmare-community.nucleus", folder = "Nucleus", displayName = "Nucleus", version = "0.2.0", categories = { "library" }, repo = "NuclearNightmare-Community/nucleus" }),
        pkg("hud-clock", { folder = "HudClock", displayName = "HUD Clock", version = "0.2.0", categories = { "ui", "qol" }, scope = "client",
            deps = { { id = "nuclearnightmare-community.nucleus", version = ">=0.1.0" } }, repo = o.repo }),
        pkg("waypoints", { folder = "Waypoints", displayName = "Waypoints", description = "Marks the map.", categories = { "qol" }, scope = "host" }),
        pkg("old", { folder = "Old", displayName = "Old", versions = { { version = "1.0.0", game = { version = "V1", build = "1" }, sha256 = string.rep("b", 64) } } }),
    }
    return data(invRows, pkgs, o)
end

do -- The window and its elements.
    local U, m, L = new()
    local w = m:open(standard(), "en", SIZE)
    eq(w.id, "main", "the window's id")
    local open = U.calls[1]
    ok(open.name == "screen.open" and open.args[1].close == true, "screen.open{ id = 'main', close = true }")
    local acts = U.actions.main
    ok(acts and type(acts.x) == "function" and type(acts.y) == "function" and type(acts.lb) == "function" and type(acts.rb) == "function", "actions x, y, lb, rb")
    eq(U.byId.title.text, "MOD MANAGER", "the title")
    -- tabs
    for _, t in ipairs({ "installed", "browse", "updates" }) do ok(U.byId["tab." .. t].place.row == U.byId.tabs.handle, "tab " .. t .. " in the tab row") end
    eq(U.byId["tab.installed"].label, "INSTALLED", "INSTALLED")
    eq(U.byId["tab.browse"].label, "BROWSE", "BROWSE")
    eq(U.byId["tab.updates"].label, "UPDATES (1)", "UPDATES (<n>): Nucleus's update")
    ok(U.byId["tab.installed"].selected == true and not U.byId["tab.browse"].selected, "INSTALLED selected")
    -- the filter row: one line, the search box and three choices
    for _, id in ipairs({ "q", "f.cat", "f.scope", "f.for", "f.cat.l", "f.scope.l", "f.for.l" }) do ok(U.byId[id].place.row == U.byId.flt.handle, id .. " in the filter row") end
    eq(#U.byId["f.cat"].options, 15, "CATEGORY: ALL + 14")
    eq(table.concat(U.byId["f.scope"].options, "|"), "ALL|JUST YOU|HOST ONLY|HOST, PLAYERS OPTIONAL|HOST AND PLAYERS", "SCOPE: ALL + 4")
    eq(table.concat(U.byId["f.for"].options, "|"), "THIS GAME|READY TO RUN|ALL BUILDS", "FOR")
    ok(not U.byId["f.for"].visible and not U.byId["f.for.l"].visible, "FOR hidden on INSTALLED")
    -- placement: the stacks
    eq(U.byId.list.place.corner, "top-left", "the list top-left")
    eq(U.byId.dp.place.corner, "top-right", "the panel top-right")
    eq(U.byId.list.side, U.byId.dp.handle, "the list's side panel is dp")
    eq(type(U.byId.list.onFocus), "function", "the list has onFocus")
    eq(U.byId.list.size.w, 1920 - Manager.RESERVE_W - Manager.PANEL_RESERVE, "the list's width with the panel")
    for _, id in ipairs({ "prompt", "foot", "banner", "msg" }) do eq(U.byId[id].place.corner, "bottom-right", id .. " bottom-right") end
    -- rows: one per installed mod
    eq(visibleRows(U), 3, "INSTALLED: one row per inventory row")
    local r1 = U.byId["m1"]
    eq(r1.place.list, U.byId.list.handle, "m1 in the list")
    eq(U.byId["m1.ic"].text, "N", "tile: the first letter")
    eq(U.byId["m1.ic"].style.minWidth, 56, "tile: minWidth 56")
    eq(U.byId["m1.ic"].style.align, "center", "tile: centred")
    eq(U.byId["m1.ic"].style.font, "heading", "tile: heading font")
    ok(type(U.byId["m1.ic"].style.background) == "table", "tile: a background colour")
    eq(U.byId["m1.tx"].kind, "panel", "m1.tx a panel")
    eq(U.byId["m1.tx"].layout, "vertical", "m1.tx vertical")
    eq(U.byId["m1.tx"].place.row, r1.handle, "m1.tx in the row")
    eq(U.byId["m1.tx"].place.fill, 1, "m1.tx fill 1")
    for _, t in ipairs({ "nm", "ds", "sub" }) do eq(U.byId["m1." .. t].place.panel, U.byId["m1.tx"].handle, "m1." .. t .. " in m1.tx") end
    eq(U.byId["m1.ds"].style.font, "small", "description small")
    eq(U.byId["m1.ds"].style.overflow, "ellipsis", "description ellipsis")
    eq(U.byId["m1.nm"].text, "Nucleus  0.1.0", "name and version")
    eq(U.byId["m1.sub"].text, "UPDATE 0.1.0 → 0.2.0 · LIBRARIES & FRAMEWORKS", "state · category")
    -- exactly one button per row
    local buttons = 0
    for _, e in pairs(U.byId) do if e.kind == "button" and e.place and e.place.row == r1.handle then buttons = buttons + 1 end end
    eq(buttons, 1, "exactly one button in a row")
    eq(U.byId["m1.act"].label, "UPDATE", "Nucleus: UPDATE")
    eq(U.byId["m2.act"].label, "CONFIGURE", "HudClock installed: CONFIGURE")
    eq(U.byId["m2.act"].dimmed, false, "HudClock has settings: not dimmed")
    eq(U.byId["m3.act"].label, "CONFIGURE", "the pak: CONFIGURE")
    eq(U.byId["m3.act"].dimmed, true, "the pak: dimmed")
    eq(U.byId["m2.sub"].text, "OFF · USER INTERFACE", "HudClock off")
    eq(U.byId["m3.nm"].text, "ModManagerPak  UNMANAGED", "the pak: UNMANAGED")
    eq(U.byId["m3.sub"].text, "INSTALLED", "a row without a category: its state only")
    for n = 1, 3 do ok(U.byId["m" .. n .. ".act"].enabled ~= false and U.byId["m" .. n .. ".act"].visible, "row " .. n .. ": an enabled button") end
    -- the panel: the first row
    eq(U.byId["dp.title"].text, "Nucleus", "the panel shows row 1")
    eq(U.byId["dp.title"].style.minWidth, Manager.PANEL_W, "the panel title's minWidth")
    eq(U.byId["dp.src"].text, "SOURCE: NuclearNightmare-Community/nucleus", "SOURCE")
    ok(not U.byId["dp.none"].visible, "no NO MOD SELECTED")
    -- the prompt
    eq(U.byId["pr.a"].text, "A", "glyph A")
    eq(U.byId["pr.a"].style.minWidth, Manager.GLYPH, "glyph minWidth")
    eq(U.byId["pr.a.t"].text, "UPDATE", "A's caption: the row's action")
    eq(U.byId["pr.x.t"].text, "HIDE DETAILS", "X's caption")
    eq(U.byId["pr.lb"].text, "LB/RB", "LB/RB glyph")
    eq(U.byId["pr.b.t"].text, "BACK", "B's caption")
    eq(U.byId["pr.count"].text, "3 OF 3 MODS", "the count")
    -- footer: nothing pending; REFRESH only on catalog tabs
    ok(not U.byId.quit.visible and not U.byId.restart.visible and not U.byId.refresh.visible and not U.byId.foot.visible, "footer hidden")
    -- logs
    eq(count(L, "^TAB installed shown=3 total=3$"), 1, "TAB line")
    eq(count(L, "^MROW installed 1 id=nuclearnightmare%-community%.nucleus act=update state=update$"), 1, "MROW Nucleus")
    eq(count(L, "^MROW installed 2 id=x%.hud%-clock act=configure state=off$"), 1, "MROW HudClock")
    eq(count(L, "^MROW installed 3 id=pak:modmanagerpak act=configure state=installed$"), 1, "MROW the pak")
    eq(count(L, "^PANEL nuclearnightmare%-community%.nucleus visible=1$"), 1, "PANEL line")
end

do -- Tabs: BROWSE (offered rows, FOR), UPDATES; LB / RB; the first row focused after a switch; filters kept across tabs.
    local U, m, L = new()
    local tabs = {}
    m.onTab = function(t) tabs[#tabs + 1] = t end
    m:open(standard(), "en", SIZE)
    ok(U.key("rb"), "RB")
    eq(m.tab, "browse", "RB: BROWSE")
    ok(U.byId["tab.browse"].selected and not U.byId["tab.installed"].selected, "BROWSE selected")
    ok(U.byId["f.for"].visible and U.byId["f.for.l"].visible, "FOR shown on BROWSE")
    eq(visibleRows(U), 3, "BROWSE: the offered rows (Old is another build)")
    eq(U.byId["m1.nm"].text, "HUD Clock  0.2.0", "sorted by name")
    eq(U.byId["m3.act"].label, "INSTALL", "Waypoints: INSTALL")
    eq(U.byId["m3.sub"].text, "NOT INSTALLED · QUALITY OF LIFE", "NOT INSTALLED")
    eq(U.focused, "m1.act", "focus on the first row after a switch")
    ok(U.byId.refresh.visible and U.byId.foot.visible, "REFRESH on BROWSE")
    ok(U.byId.age.visible and U.byId.age.text:find("^CATALOG UPDATED 2 HOURS AGO"), "the age line on BROWSE")
    eq(count(L, "^TAB browse shown=3 total=4$"), 1, "TAB browse")
    eq(count(L, "^MROW browse 3 id=x%.waypoints act=install state=available$"), 1, "MROW Waypoints")
    ok(U.key("rb"), "RB again")
    eq(m.tab, "updates", "UPDATES")
    eq(visibleRows(U), 1, "UPDATES: Nucleus")
    ok(not U.byId["f.for"].visible, "FOR hidden on UPDATES")
    U.key("rb")
    eq(m.tab, "updates", "RB on the last tab: no wrap")
    U.key("lb"); U.key("lb"); U.key("lb")
    eq(m.tab, "installed", "LB twice: INSTALLED; again: no wrap")
    eq(table.concat(tabs, ","), "browse,updates,browse,installed", "onTab after each switch")
    -- FOR: ALL BUILDS shows Old on BROWSE only; a click on a tab
    m:switchTab("browse")
    U.pick("f.for", 3)
    eq(visibleRows(U), 4, "ALL BUILDS: Old too")
    eq(U.byId["m3.sub"].text, "OTHER BUILD · USER INTERFACE", "OTHER BUILD")
    eq(U.byId["m3.act"].label, "DETAILS", "other build: DETAILS")
    U.click("tab.installed")
    eq(visibleRows(U), 3, "FOR doesn't apply on INSTALLED")
    -- search and category persist across tabs
    U.pick("f.cat", 7) -- QUALITY OF LIFE
    eq(visibleRows(U), 1, "INSTALLED, QUALITY OF LIFE: HUD Clock (a row without categories matches only ALL)")
    U.click("tab.browse")
    eq(m.filters.cat, "qol", "the category kept across tabs")
    eq(visibleRows(U), 2, "BROWSE, QUALITY OF LIFE: HUD Clock and Waypoints")
    -- reset on each open
    U.back("main")
    m:open(standard(), "en", SIZE)
    eq(m.tab, "installed", "a new open: INSTALLED")
    ok(m.filters.cat == nil and m.filters.q == "" and m.filters["for"] == "game", "a new open: filters reset")
    eq(U.byId["f.cat"].index, 1, "CATEGORY back to ALL")
end

do -- Focus already on row m1: a tab switch fires no onFocus (the same row), and the panel still shows the new tab's first mod.
    local U, m = new()
    m:open(standard(), "en", SIZE)
    U.hover("m1")
    eq(U.focused, "m1.act", "focus on m1")
    local before = U.byId["dp.title"].text
    ok(U.key("rb"), "E (RB)")
    eq(U.focused, "m1.act", "still on m1 (no onFocus)")
    eq(U.byId["dp.title"].text, U.byId["m1.nm"].text:match("^(.-)  "), "the panel shows BROWSE's first mod")
    ok(U.byId["dp.title"].text ~= before and m.panelKey == m.shown[1].key, "the panel moved with the tab", before)
end

do -- A refill puts another mod into the row that last held focus: core keeps that row (no onFocus on return), so the
    -- panel and A's caption follow the row's new mod, not the old one (which is still shown, one row up).
    local U, m = new{ queue = true }
    m:open(standard(), "en", SIZE)
    drain(m)
    U.hover("m2")
    drain(m)
    eq(U.byId["dp.title"].text, "HUD Clock", "focus on m2: HUD Clock")
    eq(m.focusRow, 2, "the focused row recorded")
    U.typeText("q", "k") -- drops Nucleus: m1 HUD Clock, m2 ModManagerPak
    drain(m)
    eq(U.byId["m2.nm"].text:match("^(.-)  ") or U.byId["m2.nm"].text, "ModManagerPak", "m2 now holds the pak")
    eq(U.byId["dp.title"].text, "ModManagerPak", "the panel follows row m2's new mod")
    eq(U.byId["pr.a.t"].text, "CONFIGURE", "A's caption follows it")
    eq(m.panelKey, m.shown[2].key, "panelKey is m2's item")
    -- a fresh open forgets the row, as core does
    U.back("main")
    m:open(standard(), "en", SIZE)
    eq(m.focusRow, nil, "a fresh open forgets the focused row")
end

do -- No core.catalog: BROWSE and UPDATES hidden; LB / RB stay on INSTALLED.
    local U, m = new()
    m:open(standard{ catalog = false }, "en", SIZE)
    ok(not U.byId["tab.browse"].visible and not U.byId["tab.updates"].visible, "BROWSE and UPDATES hidden")
    U.key("rb")
    eq(m.tab, "installed", "RB: nowhere to go")
    eq(m:switchTab("browse"), false, "switchTab to a hidden tab: nothing")
end

do -- The panel follows onFocus (keys, hover, core.ui.focus), once per row change; Right into the panel, Left back.
    local U, m, L = new{ queue = true }
    m:open(standard(), "en", SIZE)
    drain(m)
    local P = U.pad("main")
    eq(P.at(), "m1.act", "the pad starts on row 1")
    local panels = count(L, "^PANEL ")
    eq(P.down(), "m2.act", "DOWN: row 2")
    eq(#U.hookCalls, 0, "onFocus does no ui work inside the hook")
    drain(m)
    eq(U.byId["dp.title"].text, "HUD Clock", "the panel follows DOWN")
    eq(count(L, "^PANEL ") - panels, 1, "one PANEL line")
    eq(U.byId["pr.a.t"].text, "CONFIGURE", "A's caption follows")
    -- the same row again: no event
    local fires = 0
    local real = U.byId.list.onFocus
    U.byId.list.onFocus = function(...) fires = fires + 1 return real(...) end
    U.hover("m2")
    eq(fires, 0, "hover on the focused row: no onFocus")
    U.hover("m3")
    eq(fires, 1, "hover on another row: onFocus once")
    drain(m)
    eq(U.byId["dp.title"].text, "ModManagerPak", "the panel follows the hover")
    -- core.ui.focus onto row 1
    ok(m:focus(U.byId.m1.handle), "core.ui.focus(m1)")
    drain(m)
    eq(U.byId["dp.title"].text, "Nucleus", "the panel follows core.ui.focus")
    -- Right: the panel's first action; Left: back to the row
    P = U.pad("main")
    eq(P.at(), "m1.act", "on row 1")
    eq(P.right(), "dp.inst", "RIGHT: the panel's first action (UPDATE)")
    eq(U.byId["dp.inst"].label, "UPDATE", "the panel's UPDATE")
    eq(P.right(), "dp.cfg", "RIGHT within the actions: CONFIGURE")
    eq(P.left(), "dp.inst", "LEFT within the actions")
    eq(P.left(), "m1.act", "LEFT on the first action: back to the row")
end

do -- X: the panel hidden, the list wider (the same id), shown again; DETAILS shows it and focuses its first action.
    local U, m, L = new()
    m:open(standard(), "en", SIZE)
    local lists = U.count("list.create")
    ok(U.key("x"), "X")
    ok(not U.byId.dp.visible, "the panel hidden")
    eq(U.byId.list.size.w, 1920 - Manager.RESERVE_W, "the list wider")
    eq(U.count("list.create"), lists + 1, "the list re-created (same id)")
    eq(U.byId["pr.x.t"].text, "SHOW DETAILS", "X's caption")
    eq(count(L, "^PANEL nuclearnightmare%-community%.nucleus visible=0$"), 1, "PANEL visible=0")
    U.key("x")
    ok(U.byId.dp.visible, "X again: shown")
    eq(U.byId.list.size.w, 1920 - Manager.RESERVE_W - Manager.PANEL_RESERVE, "the list narrower again")
    eq(count(L, "^PANEL nuclearnightmare%-community%.nucleus visible=1$"), 2, "PANEL visible=1 again")
    -- the session remembers it
    U.key("x")
    U.back("main")
    m:open(standard(), "en", SIZE)
    ok(not U.byId.dp.visible and not m.panelShown, "a later open keeps it hidden")
    -- DETAILS (Old, other build, on BROWSE ALL BUILDS) shows the panel
    local details = {}
    m.onDetails = function(it, n) details[#details + 1] = it.id .. ":" .. n end
    m:switchTab("browse")
    U.pick("f.for", 3)
    U.click("m3.act")
    ok(U.byId.dp.visible and m.panelShown, "DETAILS shows the panel")
    eq(U.byId["dp.title"].text, "Old", "the panel shows the row")
    eq(details[1], "x.old:1", "onDetails")
    eq(count(L, "^ACTION details x%.old$"), 1, "ACTION details")
end

do -- Y focuses the search box; typing filters; a commit focuses the first row; Empty: NO MODS MATCH, NO MOD SELECTED, 0 OF n.
    local U, m = new()
    m:open(standard(), "en", SIZE)
    U.key("y")
    eq(U.focused, "q", "Y: the search box")
    U.typeText("q", "zzz")
    eq(visibleRows(U), 0, "no match: no rows")
    ok(U.byId.status.visible and U.byId.status.text == "NO MODS MATCH", "the noMatch line")
    ok(U.byId["dp.none"].visible and U.byId["dp.none"].text == "NO MOD SELECTED", "NO MOD SELECTED")
    ok(not U.byId["dp.title"].visible and not U.byId["dp.acts"].visible and not U.byId["dp.cat"].visible, "nothing else in the panel")
    eq(U.byId["pr.count"].text, "0 OF 3 MODS", "0 OF n")
    U.typeText("q", "clock")
    U.commit("q")
    eq(visibleRows(U), 1, "clock: HUD Clock")
    eq(U.focused, "m1.act", "a commit: the first row focused")
    ok(not U.byId["dp.none"].visible and U.byId["dp.title"].text == "HUD Clock", "the panel shows it")
end

do -- The panel's content and actions: CONFIGURE dimmed or not, TURN OFF / ON, locked, pak-fixed, UNINSTALL, NEEDS, SOURCE.
    local U, m = new()
    local got = {}
    m.onToggle = function(k) got[#got + 1] = "toggle:" .. k end
    m.onConfigure = function(k) got[#got + 1] = "cfg:" .. k end
    m.onUninstall = function(id) got[#got + 1] = "un:" .. id end
    m.onInstall = function(id) got[#got + 1] = "in:" .. id end
    m:open(standard(), "en", SIZE)
    -- Nucleus (locked): no TURN OFF; no UNINSTALL; UPDATE
    ok(not U.byId["dp.tog"].visible and not U.byId["dp.un"].visible and U.byId["dp.inst"].visible, "Nucleus: UPDATE, no toggle, no uninstall")
    eq(U.byId["dp.ver"].text, "VERSION 0.2.0 · FOR V8.2.3 · INSTALLED 0.1.0", "the version line")
    eq(U.byId["dp.cat"].text, "CATEGORY: LIBRARIES & FRAMEWORKS", "CATEGORY")
    eq(U.byId["dp.who"].text, "WHO NEEDS IT: JUST YOU - WORKS ON ITS OWN, WHETHER YOU HOST OR JOIN", "WHO NEEDS IT")
    eq(U.byId["dp.n1"].text, "NEEDS NOTHING ELSE", "NEEDS nothing")
    U.click("dp.inst")
    eq(got[1], "in:nuclearnightmare-community.nucleus", "the panel's UPDATE")
    -- HudClock: off, settings, uninstallable
    m:focus(U.byId.m2.handle)
    eq(U.byId["dp.title"].text, "HUD Clock", "HudClock in the panel")
    ok(U.byId["dp.tog"].visible and U.byId["dp.tog"].label == "TURN ON" and U.byId["dp.tog"].enabled ~= false, "TURN ON for an off row")
    ok(U.byId["dp.cfg"].visible and not U.byId["dp.cfg"].dimmed, "CONFIGURE lit")
    ok(U.byId["dp.un"].visible, "UNINSTALL")
    ok(not U.byId["dp.inst"].visible, "no INSTALL")
    eq(U.byId["dp.n1"].text, "NEEDS Nucleus >=0.1.0: MET", "NEEDS with met")
    ok(not U.byId["dp.src"].visible, "no repo: no SOURCE")
    eq(U.byId["dp.d1"].text, "About hud-clock.", "the description")
    U.click("dp.tog"); U.click("dp.cfg"); U.click("dp.un")
    eq(table.concat(got, ","), "in:nuclearnightmare-community.nucleus,toggle:hudclock,cfg:hudclock,un:x.hud-clock", "the panel's actions by key or id")
    -- the pak: TURN OFF disabled with the pakFixed tooltip, CONFIGURE dimmed, no UNINSTALL
    m:focus(U.byId.m3.handle)
    ok(U.byId["dp.tog"].visible and U.byId["dp.tog"].enabled == false and U.byId["dp.tog"].tooltip == "BLUEPRINT MODS CAN'T BE SWITCHED FROM THE GAME YET", "pak: TURN OFF disabled, its tooltip")
    ok(U.byId["dp.cfg"].dimmed == true, "pak: CONFIGURE dimmed")
    ok(not U.byId["dp.un"].visible, "pak: no UNINSTALL")
    -- installing: INSTALL / UPDATE / UNINSTALL disabled
    m:focus(U.byId.m1.handle)
    m:setInstalling(true)
    eq(U.byId["dp.inst"].enabled, false, "UPDATE disabled while a job runs")
    m:setInstalling(false)
    eq(U.byId["dp.inst"].enabled, true, "and enabled after")
    -- a click after the list changed: MOD LIST CHANGED, nothing runs
    local n = #got
    local d = standard()
    table.remove(d.inv, 1)
    m.Q = {}
    m.defer = function(_, fn) m.Q[#m.Q + 1] = fn end
    U.click("dp.inst")
    m.defer = nil
    m:update(d)
    drain(m)
    eq(#got, n, "stale: nothing ran")
    eq(U.byId.msg.text, "MOD LIST CHANGED", "stale: MOD LIST CHANGED")
end

do -- SOURCE: only a plain owner/name repo, display text only.
    for _, c in ipairs({ { "../x", nil }, { string.rep("a", 60) .. "/" .. string.rep("b", 60), nil }, { 7, nil }, { "a/b/c", nil },
        { "x/..", nil }, { ".x/y", nil }, { "Owner-1/mod.name_2", "Owner-1/mod.name_2" } }) do
        eq(Catalog.repoText(c[1]), c[2], "repoText " .. tostring(c[1]))
    end
    local U, m = new()
    m:open(standard{ repo = "../x" }, "en", SIZE)
    m:focus(U.byId.m2.handle)
    ok(not U.byId["dp.src"].visible, "a bad repo: no SOURCE line")
end

do -- A row's button: INSTALL / UPDATE / CONFIGURE / DETAILS by the item at the click; a stale click: MOD LIST CHANGED.
    local U, m, L = new{ queue = true }
    local got = {}
    m.onInstall = function(id) got[#got + 1] = "in:" .. id end
    m.onConfigure = function(k) got[#got + 1] = "cfg:" .. k end
    m:open(standard(), "en", SIZE)
    drain(m)
    U.click("m1.act"); drain(m)
    U.click("m2.act"); drain(m)
    eq(table.concat(got, ","), "in:nuclearnightmare-community.nucleus,cfg:hudclock", "UPDATE, CONFIGURE")
    eq(count(L, "^ACTION update nuclearnightmare%-community%.nucleus$"), 1, "ACTION update")
    eq(count(L, "^ACTION configure x%.hud%-clock$"), 1, "ACTION configure")
    -- stale: the row's mod is gone at the deferred run
    U.click("m1.act")
    local d = standard()
    table.remove(d.inv, 1)
    m.d = d
    m:fill()
    drain(m)
    eq(#got, 2, "stale: nothing ran")
    eq(U.byId.msg.text, "MOD LIST CHANGED", "stale: the message")
end

do -- A revoked row: REVOKED in red, the red warning image; with a fix UPDATE, without DETAILS -> the revoked window.
    local revoked = { revoked = { { id = "x.hud-clock", version = "0.2.0", sha256 = string.rep("a", 64), reason = "Broken.", action = "disable" } } }
    local invRows = { inv("HudClock", { id = "x.hud-clock", name = "HUD Clock", version = "0.2.0", settings = true }) }
    local d = data(invRows, { pkg("hud-clock", { folder = "HudClock", displayName = "HUD Clock", version = "0.2.0" }) }, { revoked = revoked })
    local U, m = new()
    local rv = {}
    m.onRevoked = function(id) rv[#rv + 1] = id end
    m:open(d, "en", SIZE)
    eq(U.byId["m1.sub"].text, "REVOKED · USER INTERFACE", "REVOKED")
    ok(U.byId["m1.sub"].style.background ~= nil, "the red background")
    ok(U.byId["m1.w"].image and U.byId["m1.w"].image.icon == "warning" and U.byId["m1.w"].style.tint.r == 0.85, "the red warning image")
    eq(U.byId["m1.w"].tooltip, "REVOKED: Broken.", "its tooltip")
    eq(U.byId["m1.act"].label, "DETAILS", "no fix: DETAILS (the revoked window)")
    eq(U.byId["tab.updates"].label, "UPDATES (1)", "a revoked mod counts in UPDATES")
    m:switchTab("updates")
    eq(visibleRows(U), 1, "UPDATES lists it")
    U.click("m1.act")
    eq(rv[1], "x.hud-clock", "DETAILS on a revoked row: the revoked window")
    -- staged: PENDING RESTART, no badge, not counted
    d.pending = { ["x.hud-clock"] = true }
    m:update(d)
    eq(U.byId["m1.sub"].text, "PENDING RESTART · USER INTERFACE", "staged: PENDING RESTART")
    ok(U.byId["m1.sub"].style.background == nil and U.byId["m1.w"].image == nil, "staged: no red")
    eq(U.byId["tab.updates"].label, "UPDATES (0)", "staged: not counted")
end

do -- Catalog states on BROWSE and UPDATES (INSTALLED unaffected); checking, refused, unavailable, error, copy, build unknown.
    local cases = {
        { { state = "checking" }, "CHECKING CATALOG..." },
        { { state = "unavailable" }, "CATALOG UNAVAILABLE. CHECK YOUR CONNECTION AND PRESS REFRESH." },
        { { state = "refused", outcome = "bad-signature" }, "CATALOG REFUSED (bad-signature)" },
        { { state = "refused", outcome = "schema-too-new" }, "CATALOG NEEDS A NEWER MOD MANAGER" },
        { { state = "error" }, "CATALOG ERROR" },
        { { build = false }, "GAME BUILD UNKNOWN" },
    }
    for _, c in ipairs(cases) do
        local U, m = new()
        m:open(standard(c[1]), "en", SIZE)
        ok(not U.byId.status.visible, c[2] .. ": not on INSTALLED")
        m:switchTab("browse")
        ok(U.byId.status.visible and U.byId.status.text == c[2], c[2] .. ": on BROWSE", U.byId.status.text)
        m:switchTab("updates")
        ok(U.byId.status.visible and U.byId.status.text == c[2], c[2] .. ": on UPDATES")
    end
    local U, m = new()
    m:open(standard{ state = "copy" }, "en", SIZE)
    m:switchTab("browse")
    ok(U.byId.age.visible and U.byId.age.text:find("^OFFLINE: SAVED CATALOG %- CATALOG UPDATED"), "copy: OFFLINE and the ages")
    ok(not U.byId.status.visible, "copy: no status line")
end

do -- 200 installed and 300 catalog packages: 200 rows; BROWSE capped at 120 with its count line.
    local invRows, pkgs = {}, {}
    for i = 1, 200 do invRows[i] = inv(string.format("Mod%03d", i), { version = "1.0.0" }) end
    for i = 1, 300 do pkgs[i] = pkg(string.format("p%03d", i)) end
    local U, m = new()
    m:open(data(invRows, pkgs), "en", SIZE)
    eq(visibleRows(U), 200, "200 rows")
    m:switchTab("browse")
    eq(visibleRows(U), 120, "BROWSE: 120 shown")
    eq(U.byId["pr.count"].text, "300 OF 300 MODS - SHOWING THE FIRST 120", "the count line says so")
    m:switchTab("installed")
    eq(visibleRows(U), 200, "back: 200 rows (never removed, shown again)")
    ok(U.byId.m201 == nil, "no row past the largest count")
end

do -- The footer: QUIT GAME, RESTART NOW and the banner while pending; the message line.
    local U, m = new()
    local got = {}
    m.onQuit = function() got[#got + 1] = "quit" end
    m.onRestart = function() got[#got + 1] = "restart" end
    m.onRefresh = function() got[#got + 1] = "refresh" end
    m:open(standard(), "en", SIZE)
    m:setPending(1)
    ok(U.byId.quit.visible and U.byId.banner.visible and U.byId.foot.visible and not U.byId.restart.visible, "pending: QUIT GAME and the banner")
    m:setRestartable(true)
    ok(U.byId.restart.visible, "restartable: RESTART NOW")
    m:setMessage("HELLO")
    ok(U.byId.msg.visible and U.byId.msg.text == "HELLO", "the message line")
    m:setMessage(nil)
    ok(not U.byId.msg.visible, "cleared")
    U.click("quit"); U.click("restart")
    m:switchTab("browse")
    U.click("refresh")
    eq(table.concat(got, ","), "quit,restart,refresh", "the footer's buttons")
end

do -- Inside core's hook: no ui call (clicks, choices, keys, focus, typing go through defer).
    local U, m = new{ queue = true }
    m:open(standard(), "en", SIZE)
    drain(m)
    U.hookCalls = {}
    U.key("x"); U.key("rb"); U.key("y"); U.pick("f.cat", 2); U.typeText("q", "a"); U.click("m1.act"); U.hover("m2")
    eq(#U.hookCalls, 0, "no ui call inside a hook")
    drain(m)
    eq(m.tab, "browse", "after the tick: the switch ran")
end

do -- The panel's lines are cut in characters (a 64-character name clamped the card in the VM): the title at 30, lines at 72.
    local long = string.rep("L", 64)
    eq(Manager._fit(long, Manager.PANEL_TITLE_CHARS), string.rep("L", 27) .. "...", "a 64-character title: 27 characters and ...")
    eq(Manager._fit("SHORT", 30), "SHORT", "a short line: whole")
    eq(Manager._fit("é" .. string.rep("x", 40), 30), "é" .. string.rep("x", 26) .. "...", "cut in characters, not bytes")
end

-- ---------------------------------------------------------------- v2 story 12: icons
local SHA_HC, SHA_WP = string.rep("ab", 32), string.rep("cd", 32)
-- The standard set with icons on HUD Clock and Waypoints; o.images, o.ready (sha -> true).
local function iconData(o)
    o = o or {}
    local d = standard()
    for _, r in ipairs(d.cat) do
        if r.id == "x.hud-clock" then r.icon = { sha256 = SHA_HC, size = 100 } end
        if r.id == "x.waypoints" then r.icon = { sha256 = SHA_WP, size = 100 } end
    end
    d.images = o.images ~= false
    d.iconReady = o.ready or {}
    return d
end
local function rowN(m, id) for n, it in ipairs(m.shown) do if it.id == id then return n end end end
local function oneShows(U, n) return (U.byId["m" .. n .. ".ic"].visible and 1 or 0) + (U.byId["m" .. n .. ".im"].visible and 1 or 0) == 1 end

do -- The elements: m<n>.im next to the tile (hidden), dp.tile and dp.im above dp.title.
    local U, m = new()
    m:open(iconData{ ready = {} }, "en", SIZE)
    local im = U.byId["m1.im"]
    ok(im and im.kind == "image" and im.size == Manager.ICON_PX and im.place.row == U.byId.m1.handle, "m1.im: a 56 image in the row")
    ok(not im.visible and U.byId["m1.ic"].visible, "m1.im hidden, the tile shown (no icon ready)")
    local order = {}
    local seen = {}
    for _, c in ipairs(U.calls) do
        local id = c.args[1] and c.args[1].id
        if c.name:find("%.create$") and c.args[1].place and c.args[1].place.row == U.byId.m1.handle and not seen[id] then seen[id] = true order[#order + 1] = id end
    end
    eq(table.concat(order, ","), "m1.ic,m1.im,m1.tx,m1.w,m1.act", "the row's children: the tile, then the icon")
    local pOrder = {}
    for _, c in ipairs(U.calls) do if c.name:find("%.create$") and c.args[1].place and c.args[1].place.panel == U.byId.dp.handle then pOrder[#pOrder + 1] = c.args[1].id end end
    eq(table.concat(pOrder, ",", 1, 2), "dp.hd,dp.title", "the panel: a row dp.hd above dp.title")
    ok(U.byId["dp.tile"].place.row == U.byId["dp.hd"].handle and U.byId["dp.im"].place.row == U.byId["dp.hd"].handle, "dp.tile and dp.im in dp.hd (they keep their size)")
    eq(U.byId["dp.tile"].style.minWidth, Manager.TILE, "dp.tile: the row tile's style")
    eq(U.byId["dp.tile"].text, "N", "dp.tile: the panel mod's letter")
    eq(U.byId["dp.im"].size, Manager.ICON_PX, "dp.im: 56")
    ok(U.byId["dp.tile"].visible and not U.byId["dp.im"].visible, "the panel: the tile while no icon is ready")
    for n = 1, 3 do ok(oneShows(U, n), "row " .. n .. ": exactly one of tile and icon") end
    eq(U.count("image.status"), 0, "no icon: no status read")
end

do -- A ready icon shows in the row and the panel; the letter tile elsewhere; ICON show lines on change only.
    local U, m, L = new()
    m:open(iconData{ ready = { [SHA_HC] = true } }, "en", SIZE)
    local n = rowN(m, "x.hud-clock")
    ok(U.byId["m" .. n .. ".im"].visible and not U.byId["m" .. n .. ".ic"].visible, "HUD Clock's row: the icon")
    eq(U.byId["m" .. n .. ".im"].image and U.byId["m" .. n .. ".im"].image.cache, SHA_HC, "the icon: { cache = <sha256> }")
    ok(U.byId["m1.ic"].visible and not U.byId["m1.im"].visible, "Nucleus (no icon): the tile")
    for k = 1, 3 do ok(oneShows(U, k), "row " .. k .. ": exactly one") end
    eq(count(L, "^ICON show row x%.hud%-clock as=icon$"), 1, "ICON show row ... as=icon")
    eq(count(L, "^ICON show row nuclearnightmare%-community%.nucleus as=letter$"), 1, "ICON show row ... as=letter")
    eq(count(L, "^ICON show panel nuclearnightmare%-community%.nucleus as=letter$"), 1, "ICON show panel ... as=letter")
    -- the panel on HUD Clock: its icon
    U.hover("m" .. n)
    ok(U.byId["dp.im"].visible and not U.byId["dp.tile"].visible and U.byId["dp.im"].image.cache == SHA_HC, "the panel: HUD Clock's icon")
    eq(count(L, "^ICON show panel x%.hud%-clock as=icon$"), 1, "ICON show panel ... as=icon")
    -- unchanged cells: no UI calls (a refill of the same data)
    local c0 = #U.calls
    m:update(iconData{ ready = { [SHA_HC] = true } })
    local n2 = 0
    for k = c0 + 1, #U.calls do local c = U.calls[k] if c.name:find("^image%.") or (c.name == "text.setVisible") or c.name == "text.create" then n2 = n2 + 1 end end
    eq(n2, 0, "a refill of the same data: no image or tile call")
    eq(count(L, "^ICON show row x%.hud%-clock "), 1, "no second ICON show line")
    -- the panel back on a mod without an icon: the tile
    U.hover("m1")
    ok(U.byId["dp.tile"].visible and not U.byId["dp.im"].visible and U.byId["dp.tile"].text == "N", "the panel: Nucleus's tile")
end

do -- Not shown: no ui.image.file / status (images false), the sha not ready; NO MOD SELECTED: neither.
    local U, m = new()
    m:open(iconData{ images = false, ready = { [SHA_HC] = true } }, "en", SIZE)
    local n = rowN(m, "x.hud-clock")
    ok(U.byId["m" .. n .. ".ic"].visible and not U.byId["m" .. n .. ".im"].visible, "images false: the tile")
    eq(U.count("image.set"), 0, "images false: no image set")
    m:update(iconData{ ready = {} })
    ok(U.byId["m" .. n .. ".ic"].visible and not U.byId["m" .. n .. ".im"].visible, "not ready: the tile")
    U.typeText("q", "nothing matches this")
    ok(not U.byId["dp.tile"].visible and not U.byId["dp.im"].visible and not U.byId["dp.hd"].visible and U.byId["dp.none"].visible, "NO MOD SELECTED: neither tile nor icon")
end

do -- An icon becomes ready while the window is open: refreshIcons switches only the slots.
    local U, m, L = new()
    local d = iconData{ ready = {} }
    m:open(d, "en", SIZE)
    m:switchTab("browse")
    local n = rowN(m, "x.waypoints")
    ok(U.byId["m" .. n .. ".ic"].visible, "Waypoints: the tile before")
    local t0 = count(L, "^TAB ")
    d.iconReady[SHA_WP] = true
    m:refreshIcons()
    ok(U.byId["m" .. n .. ".im"].visible and not U.byId["m" .. n .. ".ic"].visible, "refreshIcons: Waypoints' icon")
    eq(count(L, "^TAB "), t0, "refreshIcons logs no TAB / MROW lines")
end

do -- image.status failed at once: the sha bad for the session, the tile, ICON failed; every element showing it.
    local U, m, L = new()
    U.iconFail[SHA_HC] = "not a PNG of 64 to 512 pixels"
    m:open(iconData{ ready = { [SHA_HC] = true } }, "en", SIZE)
    local n = rowN(m, "x.hud-clock")
    ok(U.byId["m" .. n .. ".ic"].visible and not U.byId["m" .. n .. ".im"].visible, "failed: the row shows the tile")
    ok(m.iconBad[SHA_HC] == true, "failed: the sha marked bad")
    eq(count(L, "^ICON failed x%.hud%-clock not%-a%-PNG%-of%-64%-to%-512%-pixels$"), 1, "ICON failed <id> <reason>")
    eq(count(L, "^ICON show row x%.hud%-clock as=letter$"), 1, "ICON show ... as=letter")
    eq(count(L, "^ICON show row x%.hud%-clock as=icon$"), 0, "never logged as an icon")
    U.hover("m" .. n)
    ok(U.byId["dp.tile"].visible and not U.byId["dp.im"].visible, "failed: the panel shows the tile too")
    m:update(iconData{ ready = { [SHA_HC] = true } })
    eq(count(L, "^ICON failed "), 1, "ICON failed once")
end

do -- pending, then failed ~600 ms later: read again once (m.after), then the tile.
    local U, m, L = new()
    local timers = {}
    m.after = function(ms, _, fn) timers[#timers + 1] = { ms = ms, fn = fn } end
    U.iconPending[SHA_HC] = 1
    U.iconFail[SHA_HC] = "the engine could not decode it"
    m:open(iconData{ ready = { [SHA_HC] = true } }, "en", SIZE)
    local n = rowN(m, "x.hud-clock")
    ok(U.byId["m" .. n .. ".im"].visible, "pending: the icon shows meanwhile")
    eq(#timers, 1, "pending: one re-check")
    eq(timers[1] and timers[1].ms, Manager.ICON_RECHECK_MS, "the re-check about 600 ms later")
    timers[1].fn()
    ok(U.byId["m" .. n .. ".ic"].visible and not U.byId["m" .. n .. ".im"].visible, "failed on the re-check: the tile")
    eq(count(L, "^ICON failed x%.hud%-clock the%-engine%-could%-not%-decode%-it$"), 1, "ICON failed after the re-check")
    -- pending, then ok: nothing changes; pending twice: read only twice in all
    local U2, m2 = new()
    local t2 = {}
    m2.after = function(_, _, fn) t2[#t2 + 1] = fn end
    U2.iconPending[SHA_HC] = 5
    m2:open(iconData{ ready = { [SHA_HC] = true } }, "en", SIZE)
    for _, f in ipairs(t2) do f() end
    eq(U2.count("image.status"), 2, "still pending: read after the set and once again only")
    ok(U2.byId["m" .. rowN(m2, "x.hud-clock") .. ".im"].visible and not m2.iconBad[SHA_HC], "still pending: the icon stays")
end

do -- An older core: no image.status: an icon may be set (images says true) but nothing raises; images false: letters.
    local U, m = new()
    U.image.status = nil
    m:open(iconData{ images = false, ready = { [SHA_HC] = true } }, "en", SIZE)
    for k = 1, 3 do ok(U.byId["m" .. k .. ".ic"].visible and not U.byId["m" .. k .. ".im"].visible, "old core: row " .. k .. " a letter tile") end
end


do -- v2 story 11: DISABLE MODS / ENABLE MODS in the footer, the paused banner and its ENABLE MODS, paused rows (PAUSED, TURN ON disabled).
    local U, m = new()
    local got = {}
    m.onPause = function() got[#got + 1] = "pause" end
    m.onEnable = function() got[#got + 1] = "enable" end
    local d = standard()
    m:open(d, "en", SIZE)
    ok(not U.byId.pause.visible and not U.byId.pb.visible, "no core.pause: no DISABLE MODS, no paused banner")
    d.pauseOn = true
    m:update(d)
    ok(U.byId.pause.visible and U.byId.pause.label == "DISABLE MODS" and U.byId.foot.visible and not U.byId.pb.visible, "core.pause: DISABLE MODS in the footer")
    eq(U.byId.pause.place.row, U.byId.foot.handle, "DISABLE MODS in the footer row")
    U.click("pause")
    eq(table.concat(got, ","), "pause", "DISABLE MODS: onPause")
    -- paused: HudClock and the pak in the record
    d.isPaused, d.paused = true, { hudclock = true, modmanagerpak = true }
    m:update(d)
    ok(U.byId.pause.label == "ENABLE MODS" and U.byId.pb.visible and U.byId["pb.t"].text == "MODS ARE PAUSED: ONLY NUCLEUS AND THE MOD MANAGER RUN."
        and U.byId["pb.en"].label == "ENABLE MODS", "paused: ENABLE MODS in the footer, the paused banner with its ENABLE MODS")
    eq(U.byId.pb.place.corner, "bottom-right", "the paused banner bottom-right")
    U.click("pause"); U.click("pb.en")
    eq(table.concat(got, ","), "pause,enable,enable", "paused: both ENABLE MODS call onEnable")
    eq(U.byId["m2.sub"].text, "PAUSED · USER INTERFACE", "a paused row: PAUSED (not OFF)")
    eq(U.byId["m3.sub"].text, "PAUSED", "the paused pak: PAUSED")
    eq(U.byId["m1.sub"].text, "UPDATE 0.1.0 → 0.2.0 · LIBRARIES & FRAMEWORKS", "Nucleus: never paused")
    m:focus(U.byId.m2.handle)
    ok(U.byId["dp.tog"].visible and U.byId["dp.tog"].enabled == false and U.byId["dp.tog"].tooltip == "PAUSED: ENABLE MODS TURNS IT BACK ON", "a paused row: TURN ON disabled, its tooltip")
    -- enabled again (the record gone)
    d.isPaused, d.paused = false, {}
    m:update(d)
    m:focus(U.byId.m1.handle)
    m:focus(U.byId.m2.handle)
    ok(U.byId.pause.label == "DISABLE MODS" and not U.byId.pb.visible and U.byId["dp.tog"].enabled ~= false and U.byId["m2.sub"].text == "OFF · USER INTERFACE",
        "not paused: DISABLE MODS, no banner, the toggle back")
end
io.stdout:write(("manager_test: %d passed, %d failed\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
