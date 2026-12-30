-- Unit tests for Scripts/manager.lua (v2 story 9, layout D) against a fake core.ui (test/unit/fakeui.lua): the one
-- window's elements (title, tabs, the filter row, the age and status lines, the list, the details panel, the footer and
-- the prompt row), one row per mod (tile, the vertical text panel, the warning image, exactly one button), rows made
-- lazily and hidden past the count, the panel following onFocus (keys, hover, core.ui.focus), Right into the panel and
-- Left back, X / Y / LB / RB, the tabs, the filters (reset on open, kept across tabs, FOR on BROWSE only), the status
-- and age lines per catalog state, the 120 cap, empty results, a stale click (Mod list changed), DETAILS (the panel and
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
    -- what inventory.lua reads from their mod.json
    invRows[1].gameVersion, invRows[2].gameVersion = "V8.2.3", "V8.2.3"
    invRows[2].deps = { { id = "nuclearnightmare-community.nucleus", need = ">=0.1.0" } }
    local pkgs = {
        pkg("nucleus", { fullId = "nuclearnightmare-community.nucleus", folder = "Nucleus", displayName = "Nucleus", version = "0.2.0", categories = { "library" }, repo = "NuclearNightmare-Community/nucleus" }),
        pkg("hud-clock", { folder = "HudClock", displayName = "HUD Clock", version = "0.2.0", categories = { "ui", "qol" }, scope = "client",
            deps = { { id = "nuclearnightmare-community.nucleus", version = ">=0.1.0" } }, repo = o.repo }),
        pkg("waypoints", { folder = "Waypoints", displayName = "Waypoints", description = "Marks the map.", categories = { "qol" }, scope = "host" }),
        pkg("old", { folder = "Old", displayName = "Old", versions = { { version = "1.0.0", game = { version = "V1", build = "1" }, sha256 = string.rep("b", 64) } } }),
    }
    return data(invRows, pkgs, o)
end

do -- The window and its elements (v2 story 13: core's tabs and hints, the state column and the flag; UI design system
    -- story 4: core's standard panel in the polar-night theme).
    local U, m, L = new()
    local w = m:open(standard(), "en", SIZE)
    eq(w.id, "main", "the window's id")
    local open = U.calls[1]
    ok(open.name == "screen.open" and open.args[1].close == true, "screen.open{ id = 'main', close = true }")
    ok(open.args[1].size == nil, "story 4: no size (the panel's default card, 1500 x 876)")
    ok(open.args[1].theme == "polar-night" and open.args[1].title == "Mod Manager" and open.args[1].eyebrow == "FIELD TERMINAL MODIFICATIONS",
        "story 4: a panel in nucleus, titled Mod Manager under FIELD TERMINAL MODIFICATIONS")
    local acts = U.actions.main
    ok(acts and type(acts.x) == "function" and acts.details == nil and type(acts.y) == "function" and type(acts.search) == "function" and acts.lb == nil and acts.rb == nil,
        "actions x (v2 story 18: SAVE REPORT), y, search (story 16: no F2; LB/RB are core's tab keys)")
    ok(U.byId.title == nil, "story 4: no title text in the body (the panel's title block)")
    -- tabs: core's tab bar
    local bar = U.byId.tabs
    eq(bar.kind, "tabbar", "the tabs: core's tab bar")
    ok(bar.place.screen.id == "main" and bar.place.area == "tabs" and bar.place.corner == nil, "story 4: the tabs in the panel's top bar (area tabs)")
    ok(#bar.tabs == 2 and bar.tabs[1].id == "installed" and bar.tabs[1].label == "INSTALLED" and bar.tabs[2].id == "browse" and bar.tabs[2].label == "BROWSE", "INSTALLED, BROWSE")
    eq(bar.tabs[1].badge, "(1)", "INSTALLED (n): Nucleus's update")
    ok(not bar.tabs[2].disabled, "BROWSE enabled with core.catalog")
    eq(bar.sel, "installed", "INSTALLED selected")
    ok(bar.keysOn, "LB/RB and Q/E on")
    ok(U.byId["tab.updates"] == nil and U.byId["tab.installed"] == nil, "no tab buttons")
    -- the filter row: one line, the search box, SHOW, CATEGORY, UPDATE ALL; SCOPE and FOR hidden on INSTALLED (v2 story
    -- 14: core's drop-downs, each option with its count; no count text: the filter line under the row says it)
    for _, id in ipairs({ "q", "f.show", "f.show.l", "f.cat", "f.scope", "f.for", "f.cat.l", "f.scope.l", "f.for.l", "upall" }) do ok(U.byId[id].place.row == U.byId.flt.handle, id .. " in the filter row") end
    for _, k in ipairs({ "show", "cat", "scope", "for" }) do
        eq(U.byId["f." .. k].kind, "dropdown", "v2 story 14: " .. k .. " is core's drop-down")
        eq(U.byId["f." .. k].width, Manager.DD_W[k], k .. "'s width")
    end
    eq(table.concat(U.optTexts("f.show"), "|"), "All|On|Off|Updates|Problems", "Show")
    eq(table.concat(U.optCounts("f.show"), ","), "3,2,1,1,0", "SHOW's counts: ALL 3, ON 2 (Nucleus always on, the pak), OFF 1, UPDATES 1, PROBLEMS 0")
    eq(U.byId["f.show.l"].text, "Show", "SHOW's label")
    eq(#U.byId["f.cat"].options, 15, "CATEGORY: ALL + 14")
    eq(U.optCounts("f.cat")[1], 3, "CATEGORY ALL: 3")
    eq(U.optCounts("f.cat")[9], 1, "CATEGORY Libraries & Frameworks: Nucleus")
    eq(U.optCounts("f.cat")[15], 0, "CATEGORY MAPS: 0 (core dims it)")
    eq(table.concat(U.optTexts("f.scope"), "|"), "All|Just You|Host Only|Host, Players Optional|Host and Players", "SCOPE: ALL + 4")
    eq(table.concat(U.optTexts("f.for"), "|"), "This Game|Ready to Run|All Builds", "FOR")
    ok(not U.byId["f.for"].visible and not U.byId["f.for.l"].visible and not U.byId["f.scope"].visible and not U.byId["f.scope.l"].visible, "SCOPE and FOR hidden on INSTALLED")
    ok(U.byId["f.show"].visible and U.byId["f.cat"].visible, "SHOW and CATEGORY on INSTALLED")
    ok(U.byId.upall.visible and U.byId.upall.label == "UPDATE ALL (1)", "UPDATE ALL (n)")
    ok(U.byId.count == nil, "v2 story 14: no count text")
    -- v2 story 14: core's filter line under the row: SHOWING 3 OF 3, no plate (so no CLEAR)
    local fl = U.byId.fline
    ok(fl and fl.kind == "filterline" and fl.place.screen.id == "main" and fl.place.corner == "top-left" and fl.place.gap == "tight", "the filter line under the row (the top-left stack)")
    ok(fl.shown == 3 and fl.total == 3 and #fl.filters == 0 and type(fl.onClear) == "function", "SHOWING 3 OF 3, no plate")
    eq(count(L, "^FILTERS tab=installed shown=3 total=3 active=%-$"), 1, "FILTERS tab=installed shown=3 total=3 active=-")
    eq(count(L, "^COUNTS show 3,2,1,1,0$"), 1, "COUNTS show")
    eq(count(L, "^COUNTS cat 3,"), 1, "COUNTS cat")
    eq(count(L, "^COUNTS scope "), 0, "no COUNTS for BROWSE's drop-downs on INSTALLED")
    -- placement: the stacks and the fixed boxes
    local bx = Manager.boxes(SIZE, false)
    eq(U.byId.list.place.corner, "top-left", "the list top-left")
    eq(U.byId.dp.place.absolute.anchor, "top-right", "the panel top-right (absolute: core's hug never adds it to the filter row)")
    eq(U.byId.dp.place.absolute.y, bx.panelTop, "the panel down at the list's top")
    eq(bx.panelTop, Manager.INSET + Manager.FLT_H + Manager.GAP + Manager.LINE_H + Manager.GAP, "the list's top: the filter row's inset, its height, the filter line and the list's gap")
    eq(Manager.boxes(SIZE, false, true).panelTop, Manager.INSET + Manager.FLT_H + Manager.GAP, "no filter line (an older core): the list starts higher")
    eq(U.byId.flt.place.gap, "normal", "the filter row: the body's normal inset")
    eq(U.byId.list.place.gap, "tight", "the list: a tight gap under the filter row")
    eq(U.byId.dp.place.absolute.x, -Manager.INSET, "the panel the inset in from the right")
    eq(U.focused, "m1.nm", "the first row has the focus after the open")
    eq(U.byId.list.side, U.byId.dp.handle, "the list's side panel is dp")
    -- direction A (v2 story 16): one selection, rows 38 units, hover only lights (the list's own fill is not the light's),
    -- the entry is the panel's first button (Nucleus: its CONFIGURE: always on, no TURN OFF; UPDATE comes first)
    eq(U.byId.list.rowHeight, Manager.ROW_H, "story 16: the list's rows are 38 units")
    eq(Manager.ROW_H, 38, "story 16: 38")
    ok(U.byId.list.style and U.byId.list.style.background == "dark", "story 16: a list background that shows the hover light")
    eq(U.byId.list.entry, U.byId["dp.inst"].handle, "story 16: the entry is the panel's first button (UPDATE)")
    eq(type(U.byId.list.onFocus), "function", "the list has onFocus")
    eq(U.byId.list.size.w, bx.list.w, "the list's box with the panel")
    eq(U.byId.list.size.h, bx.list.h, "the list's height")
    eq(bx.list.w, 1452 - 48 - Manager.PANEL_W - 24, "the list's width: the body's width less the insets and the panel's box")
    eq(bx.inner.w, 1500 - 48, "story 4: the body's width: the card less its padding")
    eq(bx.inner.h, 876 - 48 - 79 - 52, "story 4: the body's height: the card less its padding, the top bar and the footer")
    eq(bx.list.h, 876 - 48 - 79 - 52 - Manager.HEAD_H - Manager.FOOT_H, "the list's height: the body less the filter row and the bottom")
    eq(U.byId.msg.place.corner, "bottom-left", "the message line bottom-left")
    eq(U.byId.foot.place.corner, "bottom-right", "the footer bottom-right")
    ok(U.byId.msg.visible and U.byId.msg.text == " ", "the message line always takes its space")
    ok(U.byId.info == nil and U.byId.age == nil and U.byId.status == nil, "story 4: no info row (no strip under the search box)")
    ok(U.byId.pz.kind == "notice" and not U.byId.pz.visible, "not paused: the notice hidden")
    ok(U.byId.pz.place.area == "banner" and U.byId.pz.level == "warn" and U.byId.pz.text == "Mods paused: only Nucleus and Mod Manager run."
        and U.byId.pz.action.label == "RESUME MODS", "story 4: the paused notice: warn, in the banner area, its action RESUME MODS")
    -- story 4 (MM 4, 5): button groups are plain rows (no like, label or background); the search box is core's text box
    for _, id in ipairs({ "flt", "foot", "dp.acts" }) do
        local r = U.byId[id]
        ok(r.kind == "row" and r.like == nil and r.label == nil and (r.style == nil or r.style.background == nil), id .. ": a plain row")
    end
    eq(U.byId.q.kind, "textbox", "the search box: core's text box")
    -- story 4: every text on a type-scale role
    eq(U.byId.msg.style.font, "body", "the message line: body")
    for _, id in ipairs({ "prompt", "pr.a", "pr.count", "banner", "pb", "tab.installed" }) do ok(U.byId[id] == nil, "gone: " .. id) end
    -- the key hints: core's bar, A <action>, X, Y SEARCH, LB/RB TABS, B BACK by core
    local hb = U.byId.hints
    ok(hb and hb.kind == "hintbar" and hb.place.screen.id == "main" and hb.back == true, "core's hint bar with B BACK")
    local hs = {}
    for _, x in ipairs(hb.items) do hs[#hs + 1] = x.key .. "=" .. x.label end
    eq(table.concat(hs, ","), "a=ACTIONS,y=SEARCH,kb=FULL TEXT,lbrb=TABS,x=SAVE REPORT", "the hints: A ACTIONS, Y SEARCH, F1, LB/RB, X SAVE REPORT (v2 story 18; no F2)")
    -- rows: one per installed mod; the state column, the tile, the name, the flag, the button
    eq(visibleRows(U), 3, "INSTALLED: one row per inventory row")
    local r1 = U.byId["m1"]
    eq(r1.place.list, U.byId.list.handle, "m1 in the list")
    eq(U.byId["m1.ic"].text, "N", "tile: the first letter")
    eq(U.byId["m1.ic"].style.minWidth, Manager.ROW_ICON, "story 16: the row's tile fits a 38-unit row")
    eq(U.byId["m1.tx"].place.fill, 1, "m1.tx fill 1")
    eq(U.byId["m1.sp"].place.fill, 1, "story 4: the spacer fills")
    eq(U.byId["m1.nm"].label, "Nucleus", "story 16: the name is the row's one stop (a button with no face)")
    eq(U.byId["m1.vr"].text, "0.1.0", "story 4: the version, its own text")
    ok(U.byId["m1.nm"].kind == "button" and U.byId["m1.vr"].style.font == "meta" and U.byId["m1.nm"].place.fill == nil,
        "the name hugs (a button), the version meta")
    ok(not U.byId["m1.tx"].visible and U.byId["m1.sp"].visible and not U.byId["m1.w"].visible, "INSTALLED: no description panel (the spacer), no warning image")
    ok(U.byId["m1.sm"].visible and U.byId["m1.sm"].image.icon == "lock", "Nucleus: the lock")
    eq(U.byId["m1.sw"].text, "Always on", "Nucleus: ALWAYS ON")
    eq(U.byId["m1.sw"].style.minWidth, 108, "story 4 (MM 1): the state word: 108 units")
    eq(U.byId["m1.sw"].style.font, "caption", "story 4: the state word a caption")
    eq(U.byId["m1.ft"].style.font, "caption", "story 4: the flag's word a caption")
    eq(U.byId["m1.sm"].tooltip, "Always on: other mods need it. Remove it with the installer.", "the lock's tooltip")
    ok(U.byId["m1.fi"].visible and U.byId["m1.fi"].image.icon == "restart" and U.byId["m1.ft"].text == "Update", "Nucleus: the UPDATE flag")
    eq(U.byId["m1.fi"].tooltip, "Update available: 0.1.0 → 0.2.0.", "the flag's tooltip: the sentence")
    ok(U.byId["m2.sm"].image.icon == "checkbox-off" and U.byId["m2.sw"].text == "Off", "HudClock: OFF")
    ok(not U.byId["m2.fi"].visible and not U.byId["m2.ft"].visible, "HudClock: no flag")
    ok(U.byId["m3.sm"].image.icon == "checkbox-on" and U.byId["m3.sw"].text == "On", "the pak: ON")
    ok(U.byId["m3.nm"].label == "ModManagerPak" and U.byId["m3.vr"].text == "Unmanaged", "the pak: UNMANAGED")
    -- the row's children, in order
    local order, seen = {}, {}
    for _, c in ipairs(U.calls) do
        local id = c.args[1] and type(c.args[1]) == "table" and c.args[1].id
        if c.name:find("%.create$") and c.args[1].place and c.args[1].place.row == r1.handle and not seen[id] then seen[id] = true order[#order + 1] = id end
    end
    eq(table.concat(order, ","), "m1.sm,m1.cb,m1.sw,m1.ic,m1.im,m1.nm,m1.vr,m1.sp,m1.tx,m1.fi,m1.ft,m1.w",
        "the row: state column (mark, checkbox, word), tile, name, version, spacer, flag; no action button")
    -- no action button in a row: the only button is the name's stop
    local buttons = 0
    for _, e in pairs(U.byId) do if e.kind == "button" and e.place and e.place.row == r1.handle then buttons = buttons + 1 end end
    eq(buttons, 1, "story 16: one button in a row, the name's stop (no action)")
    for n = 1, 3 do ok(U.byId["m" .. n .. ".act"] == nil, "story 16: no m" .. n .. ".act") end
    eq(U.byId["m1.cb"].focusable, nil, "story 16: the row's box is a focus stop (not mouse-only)")
    -- the panel's buttons: every action, the first TURN ON / OFF, INSTALL, UPDATE, then CONFIGURE; UNINSTALL apart
    eq(U.byId["dp.inst"].label, "UPDATE", "Nucleus: UPDATE in the panel")
    ok(U.byId["dp.inst"].visible and U.byId["dp.cfg"].visible and U.byId["dp.cfg"].label == "CONFIGURE", "Nucleus: UPDATE, CONFIGURE")
    ok(U.byId["dp.un"].place.row == U.byId["dp.acts2"].handle and U.byId["dp.acts2"].place.panel == U.byId.dp.handle, "story 16: UNINSTALL in a row of its own")
    -- the panel: the first row
    eq(U.byId["dp.title"].text, "Nucleus", "the panel shows row 1")
    eq(U.byId["dp.title"].style.minWidth, Manager.PANEL_W - 24 - Manager.ICON_PX - Manager.GAP, "the panel title's minWidth fixes its box")
    eq(U.byId["dp.ver"].text, "0.1.0 · For game V8.2.3 · Always on", "story 4: <version> · FOR GAME · the state word (no VERSION)")
    -- story 4 (MM 3): the hierarchy: the name rowTitle and the version line meta beside the tile, the description body,
    -- caption / value pairs (separate texts), the actions a plain row
    ok(U.byId["dp.title"].style.font == "heading" and U.byId["dp.ver"].style.font == "meta" and U.byId["dp.title"].place.panel == U.byId["dp.hx"].handle
        and U.byId["dp.ver"].place.panel == U.byId["dp.hx"].handle and U.byId["dp.hx"].place.row == U.byId["dp.hd"].handle, "story 4: the head: tile, then the name over the version line")
    ok(U.byId["dp.d1"].style.font == "body", "story 4: the description body")
    ok(U.byId["dp.cat.c"].text == "Category" and U.byId["dp.cat.c"].style.font == "caption" and U.byId["dp.cat.c"].style.minWidth == 144
        and U.byId["dp.cat.v"].text == "Libraries & Frameworks" and U.byId["dp.cat.v"].style.font == "body", "story 4: CATEGORY caption (144) and its value")
    ok(U.byId["dp.who.c"].text == "Who Needs It" and U.byId["dp.who.v"].text == "Just You - Works on its own, whether you host or join", "story 4: WHO NEEDS IT caption and its value")
    ok(U.byId["dp.nh"].visible and U.byId["dp.nh.c"].text == "Needs" and U.byId["dp.nh.v"].text == "Nothing else" and not U.byId["dp.n1"].visible,
        "story 4: NEEDS caption, NOTHING ELSE")
    for _, id in ipairs({ "dp.src", "dp.st1", "dp.lock", "dp.none" }) do eq(U.byId[id].style.font, "body", "story 4: " .. id .. " body") end
    eq(U.byId["dp.lock"].text, "Always on: other mods need it. Remove it with the installer.", "Nucleus: the always-on line")
    ok(not U.byId["dp.tog"].visible and not U.byId["dp.un"].visible, "Nucleus: no TURN OFF, no UNINSTALL")
    ok(not U.byId["dp.none"].visible, "no NO MOD SELECTED")
    -- footer: nothing pending; REFRESH with the catalog
    ok(U.byId.quit == nil and not U.byId.restart.visible and U.byId.refresh.visible and U.byId.foot.visible, "footer: REFRESH (the catalog) only")
    -- logs
    eq(count(L, "^TAB installed shown=3 total=3$"), 1, "TAB line")
    eq(count(L, "^SHOW all shown=3 total=3$"), 1, "SHOW line")
    eq(count(L, "^MROW installed nuclearnightmare%-community%.nucleus state=always flag=update act=update$"), 1, "MROW Nucleus")
    eq(count(L, "^MROW installed x%.hud%-clock state=off flag=none act=configure$"), 1, "MROW HudClock")
    eq(count(L, "^MROW installed pak:modmanagerpak state=on flag=none act=configure$"), 1, "MROW the pak")
    eq(count(L, "^PANEL nuclearnightmare%-community%.nucleus visible=1$"), 1, "PANEL line")
end

do -- UI design system story 4: the first row takes the focus again a moment after the open (a panel may still put it
    -- on its tab bar as it settles); not when another row has it by then, nor after a later open.
    local U, m = new()
    local timers = {}
    m.after = function(ms, _, fn) timers[#timers + 1] = { ms = ms, fn = fn } end
    m:open(standard(), "en", SIZE)
    eq(#timers, 1, "one re-focus timer")
    eq(timers[1].ms, Manager.REFOCUS_MS, "about 300 ms later")
    U.focused = "tabs"
    timers[1].fn()
    eq(U.focused, "m1.nm", "the first row has the focus again")
    m:open(standard(), "en", SIZE)
    U.selectRow("m2")
    timers[2].fn()
    eq(U.focused, "m2.nm", "another row took it meanwhile: left there (core: the row's first focusable, its button; the checkbox is mouse-only)")
    U.back("main")
    m:open(standard(), "en", SIZE)
    U.focused = "tabs"
    timers[2].fn()
    eq(U.focused, "tabs", "an earlier open's timer does nothing")
end

do -- Tabs: BROWSE (offered rows, SCOPE, FOR); LB / RB with wrap (core's keys); the first row focused after a switch;
    -- filters kept across tabs.
    local U, m, L = new()
    local tabs = {}
    m.onTab = function(t) tabs[#tabs + 1] = t end
    m:open(standard(), "en", SIZE)
    ok(U.tabKey("rb"), "RB")
    eq(m.tab, "browse", "RB: BROWSE")
    eq(U.byId.tabs.sel, "browse", "BROWSE selected")
    ok(U.byId["f.for"].visible and U.byId["f.for.l"].visible and U.byId["f.scope"].visible, "SCOPE and FOR shown on BROWSE")
    ok(not U.byId["f.show"].visible and not U.byId["f.show.l"].visible and not U.byId.upall.visible, "no SHOW, no UPDATE ALL on BROWSE")
    eq(visibleRows(U), 3, "BROWSE: the offered rows (Old is another build)")
    ok(U.byId["m1.nm"].label == "HUD Clock" and U.byId["m1.vr"].text == "0.2.0", "sorted by name (story 4: the name and the version split)")
    U.selectRow("m3")
    eq(U.byId["dp.inst"].label, "INSTALL", "Waypoints: INSTALL is in the panel")
    ok(U.byId["dp.inst"].visible and not U.byId["dp.tog"].visible and U.byId.list.entry == U.byId["dp.inst"].handle, "story 16: INSTALL is the panel's first button and the list's entry")
    U.selectRow("m1")
    eq(U.byId["m3.sub"].text, "Not installed · Quality of Life", "NOT INSTALLED")
    ok(U.byId["m3.tx"].visible and not U.byId["m3.sp"].visible and not U.byId["m3.sm"].visible and not U.byId["m3.sw"].visible and not U.byId["m3.fi"].visible,
        "BROWSE: the description and state line in the spacer's place, no state column, no flag")
    ok(U.byId["m3.ds"].style.font == "meta" and U.byId["m3.sub"].style.font == "meta", "story 4: BROWSE's description and state line meta")
    ok(U.byId["m3.ds"].visible == false and U.byId["m3.sub"].visible ~= false, "story 16: a BROWSE row is one line (38 units): the description is the panel's, only state and category show")
    for n = 1, 3 do
        eq(U.byId["m" .. n .. ".ic"].style.padding, "none", "story 16: row " .. n .. "'s tile has no padding (a background alone makes core pad it: 57-unit rows)")
        eq(U.byId["m" .. n .. ".nm"].style.padding, "none", "story 16: row " .. n .. "'s name button has no padding")
    end
    for n = 1, 3 do ok(U.byId["m" .. n .. ".ic"].style.minWidth <= Manager.ROW_H and U.byId["m" .. n .. ".im"].size <= Manager.ROW_H, "story 16: row " .. n .. "'s tile and icon fit 38 units") end
    eq(U.focused, "m1.nm", "focus on the first row after a switch")
    ok(U.byId.refresh.visible and U.byId.foot.visible, "REFRESH on BROWSE")
    ok(U.byId.msg.text:find("^Catalog updated 2 hours ago"), "story 4: the age line on BROWSE, on the message line", U.byId.msg.text)
    local fl = U.byId.fline
    ok(fl.shown == 3 and fl.total == 3 and #fl.filters == 0, "v2 story 14: FOR THIS GAME is the base set: SHOWING 3 OF 3, no plate (Old another build)")
    eq(table.concat(U.optCounts("f.for"), ","), "3,3,4", "FOR's counts: THIS GAME 3, READY TO RUN 3, ALL BUILDS 4")
    eq(count(L, "^FILTERS tab=browse shown=3 total=3 active=%-$"), 1, "FILTERS on BROWSE")
    eq(count(L, "^TAB browse shown=3 total=4$"), 1, "TAB browse")
    eq(count(L, "^MROW browse x%.waypoints state=available flag=none act=install$"), 1, "MROW Waypoints")
    ok(U.tabKey("rb"), "RB again")
    eq(m.tab, "installed", "RB on the last tab: wraps to INSTALLED")
    U.tabKey("lb")
    eq(m.tab, "browse", "LB on the first tab: wraps to BROWSE")
    U.tabKey("lb")
    eq(m.tab, "installed", "LB: INSTALLED")
    eq(table.concat(tabs, ","), "browse,installed,browse,installed", "onTab after each switch")
    -- FOR: ALL BUILDS shows Old on BROWSE only; a click on a tab
    m:switchTab("browse")
    U.pick("f.for", 3)
    eq(visibleRows(U), 4, "ALL BUILDS: Old too")
    ok(U.byId.fline.shown == 4 and U.byId.fline.total == 4 and table.concat(U.byId.fline.filters, "|") == "For: All Builds",
        "ALL BUILDS: SHOWING 4 OF 4, the plate FOR: ALL BUILDS")
    eq(U.byId["m3.sub"].text, "Other build · User Interface", "OTHER BUILD")
    U.selectRow("m3")
    ok(U.byId["dp.det"].visible and U.byId["dp.det"].label == "DETAILS" and not U.byId["dp.inst"].visible, "other build: DETAILS in the panel")
    U.tabClick(U.byId.tabs.handle, "installed")
    eq(visibleRows(U), 3, "FOR doesn't apply on INSTALLED")
    eq(#U.byId.fline.filters, 0, "nor gets a plate there (only the current tab's filters)")
    -- search and category persist across tabs
    U.pick("f.cat", 7) -- QUALITY OF LIFE
    eq(visibleRows(U), 1, "INSTALLED, QUALITY OF LIFE: HUD Clock (a row without categories matches only ALL)")
    ok(U.byId.fline.shown == 1 and U.byId.fline.total == 3 and table.concat(U.byId.fline.filters, "|") == "Category: Quality of Life",
        "the line while a filter hides some: SHOWING 1 OF 3, CATEGORY: QUALITY OF LIFE")
    U.tabClick(U.byId.tabs.handle, "browse")
    eq(m.filters.cat, "qol", "the category kept across tabs")
    eq(visibleRows(U), 2, "BROWSE, QUALITY OF LIFE: HUD Clock and Waypoints")
    -- reset on each open
    U.back("main")
    m:open(standard(), "en", SIZE)
    eq(m.tab, "installed", "a new open: INSTALLED")
    eq(U.byId.tabs.sel, "installed", "a new open: the INSTALLED tab selected")
    ok(m.filters.cat == nil and m.filters.q == "" and m.filters["for"] == "game" and m.filters.show == "all", "a new open: filters reset")
    eq(U.byId["f.cat"].index, 1, "CATEGORY back to ALL")
end

do -- SHOW: ON / OFF / UPDATES / PROBLEMS, the count, the SHOW log line; revoked first under ALL.
    local U, m, L = new()
    m:open(standard(), "en", SIZE)
    local function names() local t = {} for _, it in ipairs(m.shown) do t[#t + 1] = it.name end return table.concat(t, ",") end
    U.pick("f.show", 2)
    eq(names(), "Nucleus,ModManagerPak", "SHOW ON: always and on")
    ok(U.byId.fline.shown == 2 and U.byId.fline.total == 3 and table.concat(U.byId.fline.filters, "|") == "Show: On", "SHOWING 2 OF 3, SHOW: ON")
    eq(table.concat(U.optCounts("f.cat"), ","):sub(1, 6), "2,0,0,", "CATEGORY's counts within SHOW ON (ALL 2)")
    eq(count(L, "^SHOW on shown=2 total=3$"), 1, "SHOW on line")
    U.pick("f.show", 3)
    eq(names(), "HUD Clock", "SHOW OFF")
    U.pick("f.show", 4)
    eq(names(), "Nucleus", "SHOW UPDATES")
    eq(count(L, "^SHOW updates shown=1 total=3$"), 1, "SHOW updates line")
    U.pick("f.show", 5)
    eq(names(), "", "SHOW PROBLEMS: none")
    ok(U.byId.nomatch.visible and U.byId.msg.text == " ", "PROBLEMS, none: NO MODS MATCH in the list, the corner blank")
    U.pick("f.show", 1)
    eq(names(), "Nucleus,HUD Clock,ModManagerPak", "SHOW ALL")
    -- without the catalog SHOW has no UPDATES
    local U2, m2 = new()
    m2:open(standard{ catalog = false }, "en", SIZE)
    eq(table.concat(U2.optTexts("f.show"), "|"), "All|On|Off|Problems", "no catalog: SHOW keeps ALL, ON, OFF, PROBLEMS")
    ok(U2.byId.tabs.tabs[2].disabled, "no catalog: BROWSE disabled")
    U2.pick("f.show", 4)
    eq(m2.filters.show, "problems", "the 4th value is PROBLEMS")
end

do -- Focus already on row m1: a tab switch fires no onFocus (the same row), and the panel still shows the new tab's first mod.
    local U, m = new()
    m:open(standard(), "en", SIZE)
    U.selectRow("m1")
    eq(U.focused, "m1.nm", "focus on m1")
    local before = U.byId["dp.title"].text
    ok(U.tabKey("rb"), "E (RB)")
    eq(U.focused, "m1.nm", "still on m1 (no onFocus)")
    eq(U.byId["dp.title"].text, U.byId["m1.nm"].label, "the panel shows BROWSE's first mod")
    ok(U.byId["dp.title"].text ~= before and m.panelKey == m.shown[1].key, "the panel moved with the tab", before)
end

do -- A refill puts another mod into the row that last held focus: core keeps that row (no onFocus on return), so the
    -- panel and A's caption follow the row's new mod, not the old one (which is still shown, one row up).
    local U, m = new{ queue = true }
    m:open(standard(), "en", SIZE)
    drain(m)
    U.selectRow("m2")
    drain(m)
    eq(U.byId["dp.title"].text, "HUD Clock", "focus on m2: HUD Clock")
    eq(m.focusRow, 2, "the focused row recorded")
    U.typeText("q", "k") -- drops Nucleus: m1 HUD Clock, m2 ModManagerPak
    drain(m)
    eq(U.byId["m2.nm"].label, "ModManagerPak", "m2 now holds the pak")
    eq(U.byId["dp.title"].text, "ModManagerPak", "the panel follows row m2's new mod")
    ok(U.hints.items(U.byId.hints.handle)[1].key ~= "a", "the pak has no usable button: no A ACTIONS")
    eq(U.byId.list.entry, nil, "the entry follows the mod: the pak's disabled TURN OFF is none")
    eq(m.panelKey, m.shown[2].key, "panelKey is m2's item")
    -- a fresh open forgets the row, as core does
    U.back("main")
    m:open(standard(), "en", SIZE)
    eq(m.focusRow, 1, "a fresh open forgets the focused row: the first row again")
end

do -- Game update V8.3.6 story 11: after a refill the focus goes to the row the details panel shows (A acts on the mod
    -- the panel names); the first row when that mod is gone; never out of the search box while the player types.
    local U, m = new{ queue = true }
    m:open(standard(), "en", SIZE)
    drain(m)
    U.selectRow("m2") -- the pointer on row 2: the panel follows it, the keyboard focus stays where it was
    drain(m)
    eq(m.panelKey, m.shown[2].key, "the panel shows row 2")
    U.focused = "m1.nm" -- the focus box is elsewhere (what the screenshot showed)
    local key2 = m.shown[2].key
    m:update(standard())
    drain(m)
    eq(m.panelKey, key2, "an update keeps the panel's mod")
    eq(U.focused, "m2.nm", "an update: the focus is on the panel's row")
    eq(m.focusRow, 2, "focusRow follows")
    eq(m.focusKey, key2, "focusKey follows")
    -- a drop-down filter that drops Nucleus: the panel's mod moves up to row 1 and takes the focus
    U.focused = "tabs"
    m:onChoice("show", 3) -- OFF: only HUD Clock
    drain(m)
    eq(m.panelKey, m.shown[1].key, "SHOW OFF: the panel follows to the first row")
    eq(U.focused, "m1.nm", "a filter change: focus on the panel's row")
    -- the panel's mod filtered out: panel and focus on the first row
    m:onChoice("show", 1)
    drain(m)
    U.selectRow("m3")
    drain(m)
    U.focused = "tabs"
    m:onChoice("show", 3)
    drain(m)
    eq(m.panelKey, m.shown[1].key, "the panel's mod is gone: the first row")
    eq(U.focused, "m1.nm", "the first row has the focus")
    -- typing: the focus stays in the search box
    m:onChoice("show", 1)
    drain(m)
    U.focused = "q"
    U.typeText("q", "h")
    drain(m)
    eq(U.focused, "q", "typing: focus stays in the search box")
    m:update(standard())
    eq(U.focused, "q", "an update while typing: focus stays in the search box")
    -- the keyboard focus is in the panel (DETAILS, or a click on a panel action): a refill leaves it there
    m:onChoice("show", 1)
    drain(m)
    U.click("dp.cfg"); drain(m)
    ok(m.inPanel, "a click on a panel button: the panel has the focus")
    U.setFocus("main", "dp.cfg")
    m:update(standard())
    eq(U.focused, "dp.cfg", "an update with the focus in the panel: it stays there")
    U.selectRow("m1")
    ok(not m.inPanel, "a row got the focus: not in the panel")
    -- a click on a panel action: its own refresh leaves the focus in the panel too
    m:focus(U.byId["m2.nm"].handle)
    ok(not m.inPanel, "focus on a row: not in the panel")
    U.click("dp.tog")
    ok(m.inPanel, "a click on a panel action: the panel has the focus")
    U.focused = "dp.tog"
    drain(m)
    m:update(standard())
    eq(U.focused, "dp.tog", "the refresh after a panel action: the focus stays on it")
    -- leaving the search box through a drop-down: the next refill focuses the panel's row again
    U.typeText("q", "hu")
    drain(m)
    ok(m.typing, "typing")
    m:onChoice("show", 1)
    ok(not m.typing, "a drop-down choice: no longer typing")
    -- no core.ui.focus: nothing happens, no error
    m.ui.focus = nil
    m:update(standard())
    ok(true, "no ui.focus: no error")
end

do -- No core.catalog: BROWSE disabled; LB / RB stay on INSTALLED; no UPDATE ALL.
    local U, m = new()
    m:open(standard{ catalog = false }, "en", SIZE)
    ok(U.tabOf(U.byId.tabs.handle, "browse").disabled, "BROWSE disabled")
    U.tabKey("rb")
    eq(m.tab, "installed", "RB: nowhere to go")
    eq(m:switchTab("browse"), false, "switchTab to a disabled tab: nothing")
    ok(not U.byId.upall.visible, "no catalog: no UPDATE ALL")
    ok(not U.byId.refresh.visible, "no catalog: no REFRESH")
end

do -- The panel follows onFocus (keys, hover, core.ui.focus), once per row change; Right into the panel, Left back.
    local U, m, L = new{ queue = true }
    m:open(standard(), "en", SIZE)
    drain(m)
    local P = U.pad("main")
    eq(P.at(), "m1.nm", "the pad starts on row 1")
    local panels = count(L, "^PANEL ")
    ok(P.down():match("^m2%."), "DOWN: row 2 (its box or its name: core picks the nearest column)")
    eq(#U.hookCalls, 0, "onFocus does no ui work inside the hook")
    drain(m)
    eq(U.byId["dp.title"].text, "HUD Clock", "the panel follows DOWN")
    eq(count(L, "^PANEL ") - panels, 1, "one PANEL line")
    eq(U.hints.items(U.byId.hints.handle)[1].label, "ACTIONS", "A ACTIONS")
    -- the same row again: no event
    local fires = 0
    local real = U.byId.list.onFocus
    U.byId.list.onFocus = function(...) fires = fires + 1 return real(...) end
    U.selectRow("m2")
    eq(fires, 0, "hover on the focused row: no onFocus")
    U.selectRow("m3")
    eq(fires, 1, "hover on another row: onFocus once")
    drain(m)
    eq(U.byId["dp.title"].text, "ModManagerPak", "the panel follows the hover")
    -- core.ui.focus onto row 1
    ok(m:focus(U.byId.m1.handle), "core.ui.focus(m1)")
    drain(m)
    eq(U.byId["dp.title"].text, "Nucleus", "the panel follows core.ui.focus")
    -- Right: the panel's first action; Left: back to the row
    P = U.pad("main")
    eq(P.at(), "m1.nm", "on row 1")
    eq(P.right(), "dp.inst", "RIGHT: the panel's first action (UPDATE)")
    eq(U.byId["dp.inst"].label, "UPDATE", "the panel's UPDATE")
    eq(P.right(), "dp.inst", "RIGHT: the disabled CONFIGURE (Nucleus has no settings) is skipped (v2 story 27)")
    local d = standard()
    d.inv[1].settings = true
    m.d = d
    m:fill(); drain(m)
    P = U.pad("main")
    eq(P.right(), "dp.cfg", "RIGHT within the actions: CONFIGURE (with settings)")
    eq(P.left(), "dp.inst", "LEFT within the actions")
    eq(P.left(), "m1.nm", "LEFT on the first action: back to the row")
end

do -- Story 16 (direction A): the panel is always shown: no X, no F2, no hint; the list is made once with the panel's box; the
    -- panel's DETAILS button (Old, other build, on BROWSE ALL BUILDS) runs onDetails.
    local U, m, L = new()
    m:open(standard(), "en", SIZE)
    local bx = Manager.boxes(SIZE, false)
    ok(U.key("x") == true, "X is bound (SAVE REPORT, v2 story 18); with no onReport it does nothing")
    ok(not U.key("details"), "no action on F2 (the keyboard's details)")
    ok(U.byId.dp.visible and m.panelShown == nil and m.togglePanel == nil and m.setPanel == nil, "the panel stays shown: no toggle exists")
    eq(U.byId.list.size.w, bx.list.w, "the list keeps the panel's box")
    for _, x in ipairs(U.byId.hints.items) do ok(x.kb ~= "f2" and (x.key ~= "x" or x.kb == "f3"), "no F2 hint item; the X hint is SAVE REPORT (F3)") end
    local details = {}
    m.onDetails = function(it, n) details[#details + 1] = it.id .. ":" .. n end
    m:switchTab("browse")
    U.pick("f.for", 3)
    U.selectRow("m3")
    ok(U.byId["dp.det"].visible, "the other-build row: DETAILS in the panel")
    U.click("dp.det")
    eq(U.byId["dp.title"].text, "Old", "the panel shows the row")
    eq(details[1], "x.old:1", "onDetails")
    eq(count(L, "^ACTION details x%.old$"), 1, "ACTION details")
end

do -- Story 16 (direction A): hover only lights a row (no selection, no panel change); a click selects; the row's box is a stop
    -- reached with Left from the name, and A on it toggles; B from the panel returns to the same row; an empty list has
    -- no entry and no A hint.
    local U, m, L = new{ queue = true }
    local toggled = {}
    m.onToggle = function(k) toggled[#toggled + 1] = k end
    m:open(standard(), "en", SIZE)
    drain(m)
    local key1 = m.panelKey
    local fills = count(L, "^PANEL ")
    ok(U.hover("m2"), "the pointer into row 2")
    drain(m)
    eq(U.lit, "m2", "hover: row 2 lit")
    eq(m.panelKey, key1, "hover: the panel keeps its mod")
    eq(U.byId["dp.title"].text, "Nucleus", "hover: the panel is unchanged")
    eq(count(L, "^PANEL ") - fills, 0, "hover: no PANEL change")
    U.selectRow("m2"); drain(m)
    eq(U.byId["dp.title"].text, "HUD Clock", "a click on the row selects it: the panel follows")
    eq(U.byId.list.entry, U.byId["dp.tog"].handle, "HUD Clock: the entry is TURN ON (the first button)")
    eq(U.byId["dp.tog"].label, "TURN ON", "TURN ON")
    local P = U.pad("main")
    eq(P.at(), "m2.nm", "focus on the row's name")
    eq(P.left(), "m2.cb", "Left from the name: the row's box")
    ok(P.accept(), "A on the box")
    drain(m)
    eq(#toggled, 1, "A on the box toggles the mod")
    eq(m.panelKey, m.shown[2].key, "toggling never moves the selection")
    P = U.pad("main")
    P.right() -- from the box to the name
    P.accept() drain(m)
    eq(P.at(), "dp.tog", "A on the name: focus on the panel's first button")
    ok(P.back(), "B: back")
    eq(P.at(), "m2.cb", "B returns to the same row, on its first focusable (the box)")
    -- a pak-fixed mod's TURN OFF stays disabled when the panel moves to it from another mod (the button is created again)
    local U3, m3 = new{ queue = true }
    m3:open(standard(), "en", SIZE)
    drain(m3)
    U3.selectRow("m3"); drain(m3) -- the pak: switch fixed
    eq(U3.byId["dp.tog"].enabled, false, "pak: TURN OFF disabled")
    U3.selectRow("m2"); drain(m3)
    eq(U3.byId["dp.tog"].enabled, true, "HUD Clock: enabled again")
    U3.selectRow("m3"); drain(m3)
    eq(U3.byId["dp.tog"].enabled, false, "the pak again: disabled after the button was created again")
    -- no mod, no entry, no A hint
    local U2, m2 = new()
    m2:open({ inv = {}, cat = {}, rev = {}, state = "none", pending = {} }, "en", SIZE)
    eq(U2.byId.list.entry, nil, "no mod: no entry")
end

do -- Story 16: the entry (A / Right's target) skips a disabled or dimmed button: a pak-fixed or paused mod's TURN ON / OFF and a
    -- CONFIGURE without settings (disabled); with none usable there is no entry and no A ACTIONS, and the hint bar follows the panel.
    local U, m = new{ queue = true }
    m:open(standard(), "en", SIZE)
    drain(m)
    local function hintA() local it = U.hints.items(U.byId.hints.handle)[1] return it and it.key == "a" and it.label or nil end
    U.selectRow("m2"); drain(m)
    eq(U.byId.list.entry, U.byId["dp.tog"].handle, "HUD Clock: TURN ON is the entry")
    eq(hintA(), "ACTIONS", "HUD Clock: A ACTIONS")
    U.selectRow("m3"); drain(m) -- the pak: TURN OFF disabled (switch fixed), CONFIGURE disabled (no settings)
    eq(U.byId["dp.tog"].enabled, false, "the pak: TURN OFF is disabled")
    eq(U.byId.list.entry, nil, "the pak: no usable button, no entry")
    eq(m.entryId, nil, "the pak: entryId nil")
    eq(hintA(), nil, "the pak: the hint bar dropped A ACTIONS (moved from a mod with buttons to one without)")
    U.selectRow("m2"); drain(m)
    eq(hintA(), "ACTIONS", "back on HUD Clock: A ACTIONS again")
    -- paused: TURN ON disabled; CONFIGURE (HUD Clock has settings) is the entry
    local dp = standard()
    dp.isPaused, dp.paused = true, { hudclock = true }
    m.d = dp
    m:fill(); drain(m)
    eq(U.byId["dp.tog"].enabled, false, "paused: TURN ON disabled")
    eq(U.byId.list.entry, U.byId["dp.cfg"].handle, "paused: the entry skips the disabled TURN ON, to CONFIGURE")
    -- CONFIGURE without settings: Base-like mod, always-on lock with no settings has UPDATE first, so use the pak's row
    -- of a mod that switches but has no settings: its TURN ON / OFF is the entry, its disabled CONFIGURE never is
    local d2 = standard()
    d2.inv[2].settings = nil
    m.d = d2
    m:fill(); drain(m)
    eq(U.byId["dp.cfg"].enabled, false, "CONFIGURE without settings is disabled")
    ok(U.byId.list.entry ~= U.byId["dp.cfg"].handle, "a disabled CONFIGURE is never the entry")
end

do -- Story 16 (ds 16): the row checkbox: for a mod that switches only; it is a focus stop; a click runs onToggle with the item's
   -- key; a refusal reverts the box; a paused row and BROWSE rows show none, INSTALLED shows it again.
    local U, m, L = new{ queue = true }
    local got = {}
    m.onToggle = function(k) got[#got + 1] = k end
    m:open(standard(), "en", SIZE)
    drain(m)
    ok(not U.byId["m1.cb"].visible and U.byId["m1.sm"].visible and U.byId["m1.sm"].image.icon == "lock", "story 16: the lock row keeps its image")
    ok(U.byId["m2.cb"].visible and not U.byId["m2.sm"].visible and U.byId["m2.cb"].checked == false, "story 16: an off mod shows an unticked checkbox")
    ok(not U.byId["m3.cb"].visible and U.byId["m3.sm"].visible, "story 16: a pak-fixed row keeps its image, no box")
    ok(U.toggle("m2.cb"), "story 16: a click on the box")
    eq(#got, 0, "story 16: nothing runs inside the hook")
    drain(m)
    eq(table.concat(got, ","), "hudclock", "story 16: onToggle(inv.key) with the item at the click")
    eq(count(L, "^ACTION toggle x%.hud%-clock$"), 1, "story 16: ACTION toggle logged")
    -- paused: the image, not the box
    local dp = standard()
    dp.isPaused, dp.paused = true, { hudclock = true }
    m.d = dp
    m:fill()
    ok(not U.byId["m2.cb"].visible and U.byId["m2.sm"].visible, "story 16: a paused row shows no box and keeps its image")
    m.d = standard()
    m:fill(); drain(m)
    ok(U.byId["m2.cb"].visible, "story 16: the box is back after resume")
    -- BROWSE reuses the row cells: no row checkbox there, and it is back on INSTALLED
    m:switchTab("browse"); drain(m)
    ok(not U.byId["m1.cb"].visible and not U.byId["m2.cb"].visible and not U.byId["m3.cb"].visible, "story 16: BROWSE rows show no checkbox")
    for _, l in ipairs(U.lines("main")) do for _, id in ipairs(l) do ok(not id:match("%.cb$"), "story 16: no stale box is a focus stop on BROWSE (" .. id .. ")") end end
    m:switchTab("installed"); drain(m)
    ok(U.byId["m2.cb"].visible, "story 16: INSTALLED shows the box again after BROWSE")
end

do -- Y focuses the search box; typing filters; a commit focuses the first row; Empty: NO MODS MATCH, a blank panel, 0 OF n.
    local U, m = new()
    m:open(standard(), "en", SIZE)
    U.key("y")
    eq(U.focused, "q", "Y: the search box")
    U.typeText("q", "zzz")
    eq(visibleRows(U), 0, "no match: no rows")
    ok(U.byId.nomatch.visible and U.byId.nomatch.text == "No mods match" and U.byId.msg.text == " ", "No mods match in the list, not the corner")
    ok(not U.byId["dp.none"].visible, "no NO MOD SELECTED with no match")
    ok(not U.byId["dp.title"].visible and not U.byId["dp.acts"].visible and not U.byId["dp.cat"].visible, "nothing else in the panel")
    ok(U.byId.fline.shown == 0 and U.byId.fline.total == 3 and table.concat(U.byId.fline.filters, "|") == "Search: zzz", "SHOWING 0 OF 3, the plate SEARCH: zzz")
    eq(table.concat(U.optCounts("f.show"), ","), "0,0,0,0,0", "v2 story 14: the counts follow the search (setOptions on the fill)")
    U.typeText("q", "clock")
    U.commit("q")
    eq(visibleRows(U), 1, "clock: HUD Clock")
    eq(U.focused, "m1.nm", "a commit: the first row focused")
    ok(not U.byId["dp.none"].visible and U.byId["dp.title"].text == "HUD Clock", "the panel shows it")
end

do -- map mods v1 story 1: a map mod's panel shows its Map marker and shown name, and its credits in the description lines.
    local U, m = new()
    local bunker = inv("Bunker", { id = "x.bunker", name = "Bunker", version = "0.1.0", state = "off", scope = "both" })
    bunker.map = { name = "The Bunker", credits = "CREDITS.md", creditsText = "The Bunker by Someone. Assets: Fab, Standard License." }
    local bare = inv("Bare", { id = "x.bare", name = "Bare", version = "0.1.0", state = "off", scope = "both" })
    bare.map = { name = "Bare Map", credits = "CREDITS.md" }
    local plain = inv("Plain", { id = "x.plain", name = "Plain", version = "1.0.0", state = "on", scope = "client" })
    m:open(data({ bare, bunker, plain }, {}), "en", SIZE)
    -- rows are listed by name: Bare, Bunker, Plain
    m:focus(U.byId.m2.handle)
    eq(U.byId["dp.title"].text, "Bunker", "map: the panel shows the map mod")
    eq(U.byId["dp.cat.v"].text, "Map: The Bunker", "map: the Map marker and the shown name")
    ok(U.byId["dp.cat"].visible, "map: the category row shows")
    eq(U.byId["dp.d1"].text .. " " .. U.byId["dp.d2"].text, "Credits: The Bunker by Someone. Assets: Fab, Standard License.", "map: the credits in the description lines")
    ok(U.byId["dp.tog"].visible and U.byId["dp.tog"].label == "TURN ON" and U.byId["dp.tog"].enabled ~= false, "map: TURN ON works for the map row")
    m:focus(U.byId.m1.handle)
    eq(U.byId["dp.cat.v"].text, "Map: Bare Map", "map: a map without credits text: still a Map row")
    eq(U.byId["dp.d1"].text, "Credits: not available", "map: the credits line says they are not available")
    m:focus(U.byId.m3.handle)
    eq(U.byId["dp.cat.v"].text, "-", "map: a plain mod has no Map marker")
end

do -- story 17: a map mod's ...more follows its own description lines, not its credits lines.
    local function openMap(desc, creditsText)
        local U, m = new()
        m.hasFilterKinds = false -- 9 panel lines
        m.ui.confirm = { open = function() return true end }
        local row = inv("Mapm", { id = "x.mapm", name = "Mapm", version = "0.1.0", state = "off", scope = "both" })
        row.map = { name = "M", credits = "CREDITS.md", creditsText = creditsText }
        m:open(data({ row }, { pkg("mapm", { fullId = "x.mapm", folder = "Mapm", displayName = "Mapm", description = desc, version = "0.1.0" }) }), "en", SIZE)
        return U, m
    end
    local U = openMap(string.rep("word ", 46), "Someone.")
    ok(U.byId["dp.more"].visible, "story 17: a map mod with a description of 3+ lines shows ...more")
    U = openMap("Short.", string.rep("credit ", 40))
    ok(not U.byId["dp.more"].visible, "story 17: a map mod with a short description and long credits: no ...more")
    -- the budget removing credits lines (descOwn = the description's own lines) is not a cut description
    local l = Manager.panelBudget({ desc = { "1", "2", "c1", "c2" }, descOwn = 2, needs = { { text = "a" } }, st = {}, cat = "c", who = "w" }, 5)
    ok(#l.desc < 4 and not l.descCut, "story 17: only credits lines removed: not cut")
    -- fullText with a key never falls back to another mod
    local U2, m2 = new()
    local opened = {}
    m2.ui.confirm = { open = function(o) opened[#opened + 1] = o return true end }
    m2:open(data({ inv("One", { id = "x.one", name = "One", version = "1.0.0" }) }, {}), "en", SIZE)
    m2:focus(U2.byId.m1.handle)
    ok(m2:fullText("no such key") == false and #opened == 0, "story 17: fullText with an unknown key opens nothing")
    ok(m2:fullText() == true and #opened == 1, "story 17: fullText without a key uses the focused mod")
    ok(opened[1].cancel == false and opened[1].confirm == "CLOSE" and opened[1].onCancel == nil,
        "story 20: the full-description box is core's one-button confirm: cancel = false, labelled CLOSE, no cancel callback")
end

do -- The panel's content and actions: CONFIGURE enabled or not, TURN OFF / ON, locked, pak-fixed, UNINSTALL, NEEDS, SOURCE.
    local U, m = new()
    local got = {}
    m.onToggle = function(k) got[#got + 1] = "toggle:" .. k end
    m.onConfigure = function(k) got[#got + 1] = "cfg:" .. k end
    m.onUninstall = function(id) got[#got + 1] = "un:" .. id end
    m.onInstall = function(id) got[#got + 1] = "in:" .. id end
    m:open(standard(), "en", SIZE)
    -- Nucleus (locked): no TURN OFF; no UNINSTALL but the always-on line; UPDATE
    ok(not U.byId["dp.tog"].visible and not U.byId["dp.un"].visible and U.byId["dp.inst"].visible, "Nucleus: UPDATE, no toggle, no uninstall")
    ok(U.byId["dp.lock"].visible, "Nucleus: the always-on line")
    eq(U.byId["dp.ver"].text, "0.1.0 · For game V8.2.3 · Always on", "the version line")
    eq(U.byId["dp.cat.v"].text, "Libraries & Frameworks", "CATEGORY")
    eq(U.byId["dp.who.v"].text, "Just You - Works on its own, whether you host or join", "WHO NEEDS IT")
    ok(U.byId["dp.nh"].visible and U.byId["dp.nh.v"].text == "Nothing else", "NEEDS nothing")
    ok(not U.byId["dp.n1"].visible, "no need lines")
    U.click("dp.inst")
    eq(got[1], "in:nuclearnightmare-community.nucleus", "the panel's UPDATE")
    -- HudClock: off, settings, uninstallable
    m:focus(U.byId.m2.handle)
    eq(U.byId["dp.title"].text, "HUD Clock", "HudClock in the panel")
    ok(U.byId["dp.tog"].visible and U.byId["dp.tog"].label == "TURN ON" and U.byId["dp.tog"].enabled ~= false, "TURN ON for an off row")
    ok(U.byId["dp.cfg"].visible and U.byId["dp.cfg"].enabled == true and not U.byId["dp.cfg"].dimmed, "CONFIGURE enabled")
    ok(U.byId["dp.un"].visible, "UNINSTALL")
    ok(not U.byId["dp.inst"].visible, "no INSTALL")
    ok(not U.byId["dp.lock"].visible, "HudClock: no always-on line")
    ok(not U.byId["dp.nh"].visible and U.byId["dp.n1.c"].text == "Needs", "the NEEDS caption on the first need's row")
    eq(U.byId["dp.n1.v"].text, "Nucleus 0.1.0 or later · you have 0.1.0", "a need in words")
    eq(U.byId["dp.n1.i"].visible, false, "met: words only, no icon")
    ok(not U.byId["dp.src"].visible, "no repo: no SOURCE")
    eq(U.byId["dp.d1"].text, "About hud-clock.", "the description")
    U.click("dp.tog"); U.click("dp.cfg"); U.click("dp.un")
    eq(table.concat(got, ","), "in:nuclearnightmare-community.nucleus,toggle:hudclock,cfg:hudclock,un:x.hud-clock", "the panel's actions by key or id")
    -- the pak: TURN OFF disabled with the pakFixed tooltip, CONFIGURE disabled, no UNINSTALL
    m:focus(U.byId.m3.handle)
    ok(U.byId["dp.tog"].visible and U.byId["dp.tog"].enabled == false and U.byId["dp.tog"].tooltip == "Blueprint mods can't be switched from the game yet", "pak: TURN OFF disabled, its tooltip")
    ok(U.byId["dp.cfg"].visible and U.byId["dp.cfg"].enabled == false and not U.byId["dp.cfg"].dimmed and U.byId["dp.cfg"].tooltip == nil, "pak: CONFIGURE disabled, no dimmed, no tooltip")
    ok(not U.byId["dp.un"].visible, "pak: no UNINSTALL")
    -- game update V8.3.3 story 58: FORGET MY ANSWER only on a row with a remembered answer
    ok(not U.byId["dp.fg"].visible, "story 58: no FORGET MY ANSWER without an answer")
    m.onForget = function(k) got[#got + 1] = "forget:" .. k end
    m.shown[2].inv.answered = true
    m:focus(U.byId.m2.handle)
    ok(U.byId["dp.fg"].visible and U.byId["dp.fg"].label == "FORGET MY ANSWER", "story 58: FORGET MY ANSWER on an answered row")
    U.click("dp.fg")
    eq(got[#got], "forget:hudclock", "story 58: the click gives the row's key")
    m.shown[2].inv.answered = nil
    m:focus(U.byId.m3.handle); m:focus(U.byId.m2.handle)
    ok(not U.byId["dp.fg"].visible, "story 58: gone when the answer is")
    got[#got] = nil
    -- installing: INSTALL / UPDATE / UNINSTALL disabled
    m:focus(U.byId.m1.handle)
    m:setInstalling(true)
    eq(U.byId["dp.inst"].enabled, false, "UPDATE disabled while a job runs")
    m:setInstalling(false)
    eq(U.byId["dp.inst"].enabled, true, "and enabled after")
    -- a click after the list changed: Mod list changed, nothing runs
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
    eq(U.byId.msg.text, "Mod list changed", "stale: Mod list changed")
end

do -- v2 story 27 (R10): CONFIGURE of a mod without settings is a disabled button: a click runs nothing, the keys and the pad
    -- skip it, and the state follows the shown mod through every switch and re-create (a new bound mod or a new label).
    local U, m, L = new{ queue = true }
    local got = {}
    m.onConfigure = function(k) got[#got + 1] = k end
    local d = standard()
    d.inv[3].settings = false
    m:open(d, "en", SIZE)
    drain(m)
    local function show(row) m:focus(U.byId[row].handle); drain(m) end
    local function cfg() return U.byId["dp.cfg"] end
    -- rows: m1 Nucleus (none), m2 HUD Clock (settings), m3 the pak (none)
    for i, c in ipairs({ { "m1", false }, { "m2", true }, { "m3", false }, { "m1", false }, { "m3", false }, { "m2", true }, { "m1", false } }) do
        show(c[1])
        ok(cfg().visible and cfg().enabled == c[2], "switch " .. i .. " (" .. c[1] .. "): CONFIGURE enabled = " .. tostring(c[2]), tostring(cfg().enabled))
        eq(cfg().target, m.panelKey, "switch " .. i .. ": bound to the shown mod")
    end
    -- click: a disabled button runs nothing
    local n = count(L, "^ACTION configure ")
    eq(U.click("dp.cfg"), false, "no settings: the click is refused")
    drain(m)
    eq(#got, 0, "no settings: onConfigure not called")
    eq(count(L, "^ACTION configure "), n, "no settings: no ACTION configure")
    -- keys and pad: never a stop, never the entry
    ok(m:focus(U.byId["dp.cfg"].handle) ~= true, "no settings: core.ui.focus refuses it")
    local P = U.pad("main")
    for _, id in ipairs(P.items()) do ok(id ~= "dp.cfg", "no settings: the pad never stops on CONFIGURE") end
    ok(U.byId.list.entry ~= cfg().handle, "no settings: not the list's entry")
    -- a new label (CONFIGURE's own) re-creates the button, which core makes enabled: it is disabled again
    local made = cfg().updates
    m.p.cfgSpec.label = "stale"
    m:fill(); drain(m)
    ok(cfg().updates > made and cfg().label == "CONFIGURE", "the button was created again")
    eq(cfg().enabled, false, "re-created on a no-settings mod: disabled again")
    -- the same mod gains settings (a new scan), then loses them
    d.inv[1].settings = true
    m:fill(); drain(m)
    eq(cfg().enabled, true, "settings appear: enabled")
    U.click("dp.cfg"); drain(m)
    eq(#got, 1, "with settings: the click opens Configure")
    d.inv[1].settings = false
    m:fill(); drain(m)
    eq(cfg().enabled, false, "settings gone: disabled")
    -- with settings the keys and the pad reach it and Enter / A opens Configure
    show("m2")
    ok(m:focus(cfg().handle) == true, "with settings: focusable")
    P = U.pad("main")
    eq(P.at(), "dp.cfg", "with settings: the pad stops on CONFIGURE")
    P.accept(); drain(m)
    eq(#got, 2, "with settings: Enter / A opens Configure")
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

do -- The panel's buttons: UPDATE / CONFIGURE on the mod the panel shows; a stale click: Mod list changed.
    local U, m, L = new{ queue = true }
    local got = {}
    m.onInstall = function(id) got[#got + 1] = "in:" .. id end
    m.onConfigure = function(k) got[#got + 1] = "cfg:" .. k end
    m:open(standard(), "en", SIZE)
    drain(m)
    U.click("dp.inst"); drain(m)
    U.selectRow("m2"); drain(m)
    U.click("dp.cfg"); drain(m)
    eq(table.concat(got, ","), "in:nuclearnightmare-community.nucleus,cfg:hudclock", "UPDATE, CONFIGURE")
    eq(count(L, "^ACTION update nuclearnightmare%-community%.nucleus$"), 1, "ACTION update")
    eq(count(L, "^ACTION configure x%.hud%-clock$"), 1, "ACTION configure")
    -- stale: the panel's mod is gone at the deferred run
    U.click("dp.cfg")
    local d = standard()
    table.remove(d.inv, 2)
    m.d = d
    m:fill()
    drain(m)
    eq(#got, 2, "stale: nothing ran")
    eq(U.byId.msg.text, "Mod list changed", "stale: the message")
end

do -- A revoked row: REVOKED in red, the red warning image; with a fix UPDATE, without DETAILS -> the revoked window.
    local revoked = { revoked = { { id = "x.hud-clock", version = "0.2.0", sha256 = string.rep("a", 64), reason = "Broken.", action = "disable" } } }
    local invRows = { inv("HudClock", { id = "x.hud-clock", name = "HUD Clock", version = "0.2.0", settings = true }) }
    local d = data(invRows, { pkg("hud-clock", { folder = "HudClock", displayName = "HUD Clock", version = "0.2.0" }) }, { revoked = revoked })
    local U, m = new()
    local rv = {}
    m.onRevoked = function(id) rv[#rv + 1] = id end
    m:open(d, "en", SIZE)
    ok(U.byId["m1.fi"].visible and U.byId["m1.fi"].image.icon == "warning" and U.byId["m1.fi"].style.tint.r == Manager.COLOUR.red.r, "the REVOKED flag: a red warning")
    eq(U.byId["m1.ft"].text, "Revoked", "the flag's word")
    eq(U.byId["m1.fi"].tooltip, "Revoked: Broken.", "its tooltip")
    ok(U.byId["dp.det"].visible and U.byId["dp.det"].label == "DETAILS", "no fix: DETAILS in the panel (the revoked window)")
    eq(U.byId.tabs.tabs[1].badge, "(1)", "a revoked mod counts in the badge")
    U.pick("f.show", 5)
    eq(visibleRows(U), 1, "SHOW PROBLEMS lists it")
    U.pick("f.show", 4)
    eq(visibleRows(U), 1, "SHOW UPDATES lists it")
    U.click("dp.det")
    eq(rv[1], "x.hud-clock", "DETAILS on a revoked row: the revoked window")
    -- staged: the AFTER RESTART flag, no badge
    d.pending = { ["x.hud-clock"] = true }
    m:update(d)
    U.pick("f.show", 1)
    ok(U.byId["m1.fi"].image.icon == "restart" and U.byId["m1.ft"].text == "After restart", "staged: the AFTER RESTART flag over REVOKED")
    eq(U.byId["m1.fi"].tooltip, "A staged install, update or uninstall applies after a restart.", "staged: its sentence")
    eq(U.byId.tabs.tabs[1].badge, nil, "staged: not counted (no badge at 0)")
end

do -- Catalog states on BROWSE and UPDATES (INSTALLED unaffected); checking, refused, unavailable, error, copy, build unknown.
    local cases = {
        { { state = "checking" }, "Checking catalog..." },
        { { state = "unavailable" }, "Catalog unavailable. Check your connection and press REFRESH." },
        { { state = "refused", outcome = "bad-signature" }, "Catalog refused (bad-signature)" },
        { { state = "refused", outcome = "schema-too-new" }, "Catalog needs a newer Mod Manager" },
        { { state = "error" }, "Catalog error" },
        { { build = false }, "Game build unknown" },
    }
    for _, c in ipairs(cases) do
        local U, m = new()
        m:open(standard(c[1]), "en", SIZE)
        ok(U.byId.msg.text ~= c[2], c[2] .. ": not on INSTALLED")
        m:switchTab("browse")
        eq(U.byId.msg.text, c[2], c[2] .. ": on BROWSE (story 4: the message line)")
    end
    local U, m = new()
    m:open(standard{ state = "copy" }, "en", SIZE)
    m:switchTab("browse")
    ok(U.byId.msg.text:find("^Offline: saved catalog %- Catalog updated"), "copy: OFFLINE and the ages")
    -- story 4: the message line: a message first, then the pending text, then the status, then the age
    m:setPending(1)
    eq(U.byId.msg.text, "Changes apply after a restart. Quit from the game's menu, then start the game again.", "story 4: the pending text over the age")
    m:setMessage("HELLO")
    eq(U.byId.msg.text, "HELLO", "story 4: a message over the pending text")
    m:setMessage(nil)
    m:setPending(0)
    ok(U.byId.msg.text:find("^Offline"), "story 4: the age again")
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
    ok(U.byId.fline.shown == 120 and U.byId.fline.total == 300, "v2 story 14: SHOWING 120 OF 300 (the rows listed)")
    eq(U.optCounts("f.cat")[1], 300, "a count is before the 120-row cap")
    m:switchTab("installed")
    eq(visibleRows(U), 200, "back: 200 rows (never removed, shown again)")
    ok(U.byId.m201 == nil, "no row past the largest count")
end

do -- The footer: RESTART NOW while pending and restartable; the message line (always its space: the message, the pending text).
    local U, m = new()
    local got = {}
    m.onRestart = function() got[#got + 1] = "restart" end
    m.onRefresh = function() got[#got + 1] = "refresh" end
    m:open(standard(), "en", SIZE)
    m:setPending(1)
    local QUIT = "Changes apply after a restart. Quit from the game's menu, then start the game again."
    ok(U.byId.quit == nil and U.byId.foot.visible and not U.byId.restart.visible, "pending: no footer button for it")
    ok(U.byId.msg.visible and U.byId.msg.text == QUIT, "pending, not restartable: the text says how to restart")
    m:setRestartable(true)
    ok(U.byId.restart.visible and U.byId.quit == nil, "restartable: RESTART NOW, no QUIT GAME")
    ok(U.byId.msg.text == "Changes apply after a restart.", "restartable: the plain pending text")
    m:setMessage("HELLO")
    ok(U.byId.msg.visible and U.byId.msg.text == "HELLO", "the message line")
    m:setMessage(nil)
    ok(U.byId.msg.visible and U.byId.msg.text == "Changes apply after a restart.", "cleared: the pending text again")
    m:setPending(0)
    ok(U.byId.msg.visible and U.byId.msg.text == " ", "nothing pending: a blank line that keeps its space")
    ok(not U.byId.restart.visible, "nothing pending: no RESTART NOW")
    m:setPending(1)
    U.click("restart")
    m:switchTab("browse")
    U.click("refresh")
    eq(table.concat(got, ","), "restart,refresh", "the footer's buttons")
end

do -- v2 story 18: SAVE PROBLEM REPORT: a footer button beside REFRESH on every tab, the pad's X, the F3 hint; each runs onReport once
    local U, m = new()
    local n = 0
    m.onReport = function() n = n + 1 end
    m:open(standard(), "en", SIZE)
    ok(U.byId.report and U.byId.report.visible and U.byId.report.label == "SAVE PROBLEM REPORT", "story 18: the footer button, shown on INSTALLED with nothing pending")
    ok(U.byId.foot.visible, "story 18: the footer row is shown for it alone")
    eq(U.byId.report.place.row, U.byId.refresh.place.row, "story 18: in the same footer row as REFRESH")
    U.click("report")
    eq(n, 1, "story 18: a click runs onReport once")
    m:switchTab("browse")
    ok(U.byId.report.visible, "story 18: shown on BROWSE too")
    U.click("report")
    eq(n, 2, "story 18: and works there")
    ok(U.key("x"), "story 18: the pad's X is an action")
    eq(n, 3, "story 18: X runs onReport")
    local hint
    for _, x in ipairs(U.hints.items(U.byId.hints.handle)) do if x.key == "x" then hint = x end end
    ok(hint and hint.kb == "f3" and hint.label == "SAVE REPORT" and not hint.disabled, "story 18: the hint is X with the F3 chip, enabled")
    ok(U.hintClick("f3"), "story 18: the hint is clickable")
    eq(n, 4, "story 18: a click on the hint runs onReport")
    eq(m:saveReport(), true, "story 18: saveReport (the F3 key's entry) runs it")
    eq(n, 5, "story 18: once")
    -- not open, or no handler: nothing, no raise
    m.onReport = nil
    eq(m:saveReport(), false, "story 18: no onReport: nothing")
    U.click("report")
    eq(n, 5, "story 18: a click without onReport does nothing")
    m.onReport = function() n = n + 1 end
    -- the label again in another open (relabel keeps the button)
    m.reportSpec.label = "X"
    m:open(standard(), "en", SIZE)
    eq(m.reportSpec.label, "SAVE PROBLEM REPORT", "story 18: relabel puts the label back")
end

do -- Inside core's hook: no ui call (clicks, choices, keys, focus, typing go through defer).
    local U, m = new{ queue = true }
    m:open(standard(), "en", SIZE)
    drain(m)
    U.hookCalls = {}
    U.tabKey("rb"); U.key("y"); U.pick("f.cat", 2); U.typeText("q", "a"); U.click("dp.inst"); U.selectRow("m2"); U.hintClick("y")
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
    ok(im and im.kind == "image" and im.size == Manager.ROW_ICON and im.place.row == U.byId.m1.handle, "m1.im: a 32 image in the row (38-unit rows)")
    ok(not im.visible and U.byId["m1.ic"].visible, "m1.im hidden, the tile shown (no icon ready)")
    local order = {}
    local seen = {}
    for _, c in ipairs(U.calls) do
        local id = c.args[1] and c.args[1].id
        if c.name:find("%.create$") and c.args[1].place and c.args[1].place.row == U.byId.m1.handle and not seen[id] then seen[id] = true order[#order + 1] = id end
    end
    eq(table.concat(order, ","), "m1.sm,m1.cb,m1.sw,m1.ic,m1.im,m1.nm,m1.vr,m1.sp,m1.tx,m1.fi,m1.ft,m1.w", "the row's children: the tile, then the icon")
    local pOrder = {}
    for _, c in ipairs(U.calls) do if c.name:find("%.create$") and c.args[1].place and c.args[1].place.panel == U.byId.dp.handle then pOrder[#pOrder + 1] = c.args[1].id end end
    eq(table.concat(pOrder, ",", 1, 2), "dp.hd,dp.d1", "the panel: a row dp.hd above the description")
    ok(U.byId["dp.hx"].place.row == U.byId["dp.hd"].handle and U.byId["dp.title"].place.panel == U.byId["dp.hx"].handle, "story 4: the name beside the tile, in dp.hd")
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
    U.selectRow("m" .. n)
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
    U.selectRow("m1")
    ok(U.byId["dp.tile"].visible and not U.byId["dp.im"].visible and U.byId["dp.tile"].text == "N", "the panel: Nucleus's tile")
end

do -- Not shown: no ui.image.file / status (images false), the sha not ready; no match: neither.
    local U, m = new()
    m:open(iconData{ images = false, ready = { [SHA_HC] = true } }, "en", SIZE)
    local n = rowN(m, "x.hud-clock")
    ok(U.byId["m" .. n .. ".ic"].visible and not U.byId["m" .. n .. ".im"].visible, "images false: the tile")
    eq(U.count("image.set"), 0, "images false: no image set")
    m:update(iconData{ ready = {} })
    ok(U.byId["m" .. n .. ".ic"].visible and not U.byId["m" .. n .. ".im"].visible, "not ready: the tile")
    U.typeText("q", "nothing matches this")
    ok(not U.byId["dp.tile"].visible and not U.byId["dp.im"].visible and not U.byId["dp.hd"].visible and not U.byId["dp.none"].visible, "no match: neither tile nor icon")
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
    U.selectRow("m" .. n)
    ok(U.byId["dp.tile"].visible and not U.byId["dp.im"].visible, "failed: the panel shows the tile too")
    m:update(iconData{ ready = { [SHA_HC] = true } })
    eq(count(L, "^ICON failed "), 1, "ICON failed once")
end

do -- pending, then failed ~600 ms later: read again once (m.after), then the tile.
    local U, m, L = new()
    local timers = {}
    m.after = function(ms, _, fn) if ms ~= Manager.REFOCUS_MS then timers[#timers + 1] = { ms = ms, fn = fn } end end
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
    m2.after = function(ms, _, fn) if ms ~= Manager.REFOCUS_MS then t2[#t2 + 1] = fn end end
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


do -- v2 story 11, worded by v2 story 13: PAUSE MODS in the footer (only while nothing is paused); the notice with the
    -- one RESUME MODS (only when paused at the open, fixed while open; UI design system story 4: core's notice in the
    -- panel's banner area, level warn); paused rows (PAUSED, TURN ON disabled).
    local U, m = new()
    local got = {}
    m.onPause = function() got[#got + 1] = "pause" end
    m.onEnable = function() got[#got + 1] = "enable" end
    local d = standard()
    m:open(d, "en", SIZE)
    ok(not U.byId.pause.visible and not U.byId.pz.visible, "no core.pause: no PAUSE MODS, no notice slot")
    d.pauseOn = true
    m:update(d)
    ok(U.byId.pause.visible and U.byId.pause.label == "PAUSE MODS" and U.byId.foot.visible and not U.byId.pz.visible, "core.pause: PAUSE MODS in the footer")
    eq(U.byId.pause.place.row, U.byId.foot.handle, "PAUSE MODS in the footer row")
    U.click("pause")
    eq(table.concat(got, ","), "pause", "PAUSE MODS: onPause")
    -- the pause staged and applied while open: the slot never appears while the window is open
    d.isPaused, d.paused = true, { hudclock = true, modmanagerpak = true }
    m:update(d)
    ok(not U.byId.pz.visible, "paused while open: no notice slot until the next open")
    eq(U.byId.list.size.h, Manager.boxes(SIZE, false).list.h, "the list keeps its box")
    -- paused at the open: HudClock and the pak in the record
    U.back("main")
    m:open(d, "en", SIZE)
    ok(U.byId.pz.visible and U.byId.pz.text == "Mods paused: only Nucleus and Mod Manager run." and U.byId.pz.action.label == "RESUME MODS",
        "paused at the open: the notice and its RESUME MODS")
    ok(U.byId.pz.kind == "notice" and U.byId.pz.level == "warn" and U.byId.pz.place.area == "banner" and U.byId.pz.place.screen.id == "main",
        "story 4 (MM 6): core's warn notice in the panel's banner area (it spans the card)")
    ok(not U.byId.pause.visible, "paused: no PAUSE MODS")
    local resumes = 0
    for _, e in pairs(U.byId) do if e.kind == "button" and e.visible and not e.removed and (e.label == "RESUME MODS" or e.label == "ENABLE MODS") then resumes = resumes + 1 end end
    eq(resumes, 0, "no RESUME MODS button of our own (the notice's action)")
    local bp = Manager.boxes(SIZE, true)
    eq(U.byId.list.size.h, bp.list.h, "the banner takes its height from the list (fixed at the open)")
    eq(bp.list.h, Manager.boxes(SIZE, false).list.h - 40, "story 4: the banner area: 40 units off the body")
    eq(U.byId.dp.place.absolute.y, bp.panelTop, "the panel at the list's top (the banner sits above the body)")
    U.hookCalls = {}
    ok(U.noticeClick("pz"), "RESUME MODS clicked")
    eq(#U.hookCalls, 0, "no ui work inside the notice's hook")
    eq(table.concat(got, ","), "pause,enable", "RESUME MODS: onEnable")
    ok(U.byId["m2.sm"].image.file == Manager.PAUSED_IMAGE and U.byId["m2.sw"].text == "Paused", "a paused row: our two bars and PAUSED (not OFF)")
    eq(U.byId["m2.sm"].style.tint, Manager.COLOUR.yellow, "the paused mark in yellow")
    eq(U.byId["m3.sw"].text, "Paused", "the paused pak: PAUSED")
    eq(U.byId["m1.sw"].text, "Always on", "Nucleus: never paused")
    m:focus(U.byId.m2.handle)
    ok(U.byId["dp.tog"].visible and U.byId["dp.tog"].enabled == false and U.byId["dp.tog"].tooltip == "Paused: RESUME MODS turns it back on.", "a paused row: TURN ON disabled, its tooltip")
    eq(U.byId["dp.ver"].text:match("· (%a+)$"), "Paused", "the panel's state word")
    -- resumed (the record gone), at the next open
    d.isPaused, d.paused = false, {}
    U.back("main")
    m:open(d, "en", SIZE)
    m:focus(U.byId.m1.handle)
    m:focus(U.byId.m2.handle)
    ok(U.byId.pause.label == "PAUSE MODS" and U.byId.pause.visible and not U.byId.pz.visible and U.byId["dp.tog"].enabled ~= false and U.byId["m2.sw"].text == "Off",
        "not paused: PAUSE MODS, no slot, the toggle back")
end

-- ---------------------------------------------------------------- v2 story 13
do -- The boxes (UI design system story 4): the panel's body as core works it out (the card less its padding, the top bar,
    -- the footer and the banner), clamped across on a narrow viewport; the list and the panel side by side.
    local inner = Manager.cardInner({ w = 1920, h = 1080 })
    ok(inner.w == 1452 and inner.h == 697, "1500 x 876 less the padding, the top bar (79) and the footer (52)", inner.w .. "x" .. inner.h)
    eq(Manager.cardInner({ w = 1920, h = 1080 }, true).h, 657, "with the banner: 40 less")
    local narrow = Manager.cardInner({ w = 1280, h = 1080 })
    ok(narrow.w == 1280 - 64 - 48 and narrow.h == 697, "clamped across to the viewport less the margin", narrow.w .. "x" .. narrow.h)
    eq(Manager.cardInner(nil).w, 1452, "no viewport: 1920 x 1080")
    local b, bn = Manager.boxes({ w = 1920, h = 1080 }, false), Manager.boxes({ w = 1920, h = 1080 }, true)
    eq(b.list.h - bn.list.h, Manager.BANNER_H, "the banner takes its height from the list")
    eq(bn.panelTop, b.panelTop, "the panel stays at the list's top")
    -- the body's content fits it (no scrollbar): the top stack (inset, filter row, gap, list) and the bottom one
    -- (core's stack gap, the footer row, its inset) within the body, with and without the banner
    for _, x in ipairs({ { b, false }, { bn, true } }) do
        local bx = x[1]
        ok(Manager.HEAD_H + bx.list.h + Manager.FOOT_H <= bx.inner.h, "the body holds the filter row, the list and the footer row (banner " .. tostring(x[2]) .. ")")
    end
    eq(b.list.w + Manager.PANEL_W + Manager.INSET, b.inner.w - 2 * Manager.INSET, "the list and the panel's box fill the width")
    ok(b.lines >= 4, "the panel fits a few lines", b.lines)
    local tiny = Manager.boxes({ w = 640, h = 480 }, true)
    ok(tiny.list.w >= Manager.LIST_MIN.w and tiny.list.h >= Manager.LIST_MIN.h and tiny.lines >= 1, "a tiny viewport: the minimums")
end

do -- Fixed card: focus over 12 rows, SHOW changes, the tick: never another screen.open, the list's box only
    -- switches between its two sizes, the panel keeps its place.
    local invRows = {}
    for i = 1, 12 do invRows[i] = inv(string.format("Mod%02d", i), { version = "1.0.0", state = i % 3 == 0 and "off" or "on" }) end
    local U, m = new{ queue = true }
    m:open(data(invRows, {}), "en", SIZE)
    drain(m)
    local opens, place = U.count("screen.open"), U.byId.dp.place
    local P = U.pad("main")
    for _ = 1, 11 do P.down() drain(m) end
    for i = 1, 5 do U.pick("f.show", i % 5 + 1); drain(m) end
    m:update(data(invRows, {})) -- the 500 ms tick's kind of refill
    eq(U.count("screen.open"), opens, "no second screen.open: the card is never resized")
    local sizes = {}
    for _, c in ipairs(U.calls) do if c.name == "list.create" then sizes[c.args[1].size.w .. "x" .. c.args[1].size.h] = true end end
    local n = 0 for _ in pairs(sizes) do n = n + 1 end
    eq(n, 1, "the list only ever has its one box (the panel is always shown)")
    eq(U.byId.dp.place, place, "the panel's place unchanged")
    eq(U.byId.list.size.w, Manager.boxes(SIZE, false).list.w, "the list back in its box")
end

do -- State words in the window: ON AFTER RESTART (yellow), OFF AFTER RESTART; UNDO in the panel goes back.
    local invRows = {
        inv("Nucleus", { id = "nuclearnightmare-community.nucleus", version = "0.36.0", state = "locked" }),
        inv("ModManager", { id = "nuclearnightmare-community.mod-manager", name = "Mod Manager", version = "0.12.0", state = "locked" }),
        inv("Later", { version = "1.0.0", st = { kinds = { "restart" }, tips = { restart = "TURNS ON AFTER A RESTART" }, lines = { "TURNS ON AFTER A RESTART" }, pending = "on" } }),
        inv("Gone", { version = "1.0.0", state = "off", st = { kinds = { "restart" }, tips = {}, lines = {}, pending = "off" } }),
    }
    local U, m, L = new()
    local got = {}
    m.onToggle = function(k) got[#got + 1] = k end
    m:open(data(invRows, {}), "en", SIZE)
    eq(U.byId["m2.sw"].text, "Always on", "the Mod Manager: ALWAYS ON")
    eq(U.byId["m2.sm"].tooltip, "Always on: it runs this window. Remove it with the installer.", "the lock's tooltip")
    ok(U.byId["m3.sw"].text == "On after restart" and U.byId["m3.sm"].image.icon == "checkbox-on" and U.byId["m3.sm"].style.tint == Manager.COLOUR.yellow, "ON AFTER RESTART: the tick in yellow")
    ok(U.byId["m4.sw"].text == "Off after restart" and U.byId["m4.sm"].image.icon == "checkbox-off", "OFF AFTER RESTART")
    ok(not U.byId["m3.fi"].visible, "a pending on/off is the state column's, not a flag")
    eq(count(L, "^MROW installed Later state=onAfter flag=none act=configure$"), 1, "MROW onAfter")
    m:focus(U.byId.m2.handle)
    eq(U.byId["dp.lock"].text, "Always on: it runs this window. Remove it with the installer.", "the Mod Manager's always-on line")
    m:focus(U.byId.m3.handle)
    eq(U.byId["dp.tog"].label, "UNDO", "ON AFTER RESTART: UNDO")
    eq(U.byId["dp.ver"].text, "1.0.0 · On after restart", "the panel's state word")
    U.click("dp.tog")
    eq(got[1], "later", "UNDO toggles back")
    m:focus(U.byId.m4.handle)
    eq(U.byId["dp.tog"].label, "UNDO", "OFF AFTER RESTART: UNDO")
    -- after the undo the row reads its baseline again
    invRows[3].st = { kinds = {}, tips = {}, lines = {} }
    invRows[3].state = "off"
    m:update(data(invRows, {}))
    eq(U.byId["m3.sw"].text, "Off", "undone: OFF, no pending")
    m:focus(U.byId.m3.handle)
    eq(U.byId["dp.tog"].label, "TURN ON", "undone: TURN ON again")
end

do -- The panel's NEEDS: a heading, each need in words with an icon (met / not met), NEEDTEXT lines once per text.
    local invRows = {
        inv("Nucleus", { id = "nuclearnightmare-community.nucleus", name = "Nucleus (Mod Core)", version = "0.28.0", state = "locked" }),
        inv("Mine", { id = "x.mine", version = "1.0.0", deps = { { id = "nuclearnightmare-community.nucleus", need = "^0.31.0" }, { id = "x.gone", need = ">=1.0.0" } } }),
    }
    local U, m, L = new()
    m:open(data(invRows, {}), "en", SIZE)
    m:focus(U.byId.m2.handle)
    ok(not U.byId["dp.nh"].visible and U.byId["dp.n1.c"].text == "Needs" and U.byId["dp.n2.c"].text == " ", "the caption on the first need's row only")
    ok(U.byId["dp.n1.c"].style.minWidth == 144 and U.byId["dp.n2.c"].style.minWidth == 144, "story 4: every need's caption column 144 (the values line up)")
    eq(U.byId["dp.n1.v"].text, "Nucleus (Mod Core) 0.31.0 or later · you have 0.28.0", "too old, in words")
    eq(U.byId["dp.n1.i"].image.icon, "warning", "not met: core's warning icon")
    ok(U.byId["dp.n1.i"].visible == true, "not met: the icon shows")
    eq(U.byId["dp.n1.i"].style and U.byId["dp.n1.i"].style.tint, Manager.COLOUR.yellow, "not met at the first fill: the warning tinted yellow")
    eq(U.byId["dp.n2.v"].text, "x.gone 1.0.0 or later · not installed", "missing")
    ok(not U.byId["dp.n3"].visible, "two lines only")
    eq(count(L, "^NEEDTEXT x%.mine 1 Nucleus %(Mod Core%) 0%.31%.0 or later · you have 0%.28%.0$"), 1, "NEEDTEXT line 1")
    eq(count(L, "^NEEDTEXT x%.mine 2 "), 1, "NEEDTEXT line 2")
    for _, l in ipairs(L) do
        if l:find("^NEEDTEXT") then ok(not l:find("^", 10, true) and not l:find(">=", 1, true) and not l:find("MET", 1, true), "no raw need or MET: " .. l) end
    end
    m:focus(U.byId.m1.handle); m:focus(U.byId.m2.handle)
    eq(count(L, "^NEEDTEXT x%.mine 1 "), 1, "logged once per text")
end

do -- A met need: words only, no icon.
    local invRows = {
        inv("Nucleus", { id = "nuclearnightmare-community.nucleus", name = "Nucleus (Mod Core)", version = "0.34.0", state = "locked" }),
        inv("Mine", { id = "x.mine", version = "1.0.0", deps = { { id = "nuclearnightmare-community.nucleus", need = "^0.31.0" } } }),
    }
    local U, m = new()
    m:open(data(invRows, {}), "en", SIZE)
    m:focus(U.byId.m2.handle)
    eq(U.byId["dp.n1.v"].text, "Nucleus (Mod Core) 0.31.0 or later · you have 0.34.0", "met, in words")
    eq(U.byId["dp.n1.i"].visible, false, "met: words only, no icon")
    -- the same line turns unmet: the icon comes back
    invRows[1].version = "0.28.0"
    m:open(data(invRows, {}), "en", SIZE)
    m:focus(U.byId.m2.handle)
    ok(U.byId["dp.n1.i"].visible == true, "met, then not met: the icon shows again")
end

do -- Long name and description: the row's name in one line with an ellipsis, the panel's description 4 lines, SOURCE
    -- dropped first when the panel runs out of height.
    local long = string.rep("N", 64)
    local U, m = new()
    m.ui.confirm = { open = function() return true end }
    local d = data({ inv("Long", { id = "x.long", name = long, version = "1.0.0" }) },
        { pkg("long", { fullId = "x.long", folder = "Long", displayName = long, description = string.rep("word ", 800), repo = "o/r", version = "1.0.0" }) })
    m:open(d, "en", SIZE)
    eq(U.byId["m1.nm"].label, string.rep("N", Manager.ROW_NAME_CHARS - 1) .. "\u{2026}", "story 4: the row's name cut with an ellipsis")
    eq(U.byId["m1.vr"].text, "1.0.0", "story 4: the version still shows")
    eq(m.boxes.lines, 7, "v2 story 14: the filter line takes LINE_H and a gap: 7 panel lines")
    ok(U.byId["dp.d2"].visible and not U.byId["dp.d3"].visible and not U.byId["dp.src"].visible and U.byId["dp.d5"] == nil and U.byId["dp.more"].visible,
        "7 lines (WHO NEEDS IT wraps to 2): SOURCE dropped, the description down to 2 and the more button (story 17)")
    -- an older core (no filter line): 9 lines, the description's 4
    local U2, m2 = new()
    m2.hasFilterKinds = false
    m2:open(d, "en", SIZE)
    eq(m2.boxes.lines, 9, "no filter line: 9 panel lines")
    ok(U2.byId["dp.d4"].visible and U2.byId["dp.d4"].text:find("%.%.%.$") and U2.byId["dp.d5"] == nil, "the description: 4 lines, the last ends in ...")
    local l = Manager.panelBudget({ desc = { "1", "2", "3", "4" }, needs = { { text = "a" }, { text = "b" } }, st = { "s1", "s2" }, cat = "c", who = "w", src = "s" }, 9) -- (story 4: the needs' rows hold the NEEDS caption; story 17: a cut description's button counts a line)
    ok(l.src == nil and #l.desc == 2 and #l.st == 2, "the budget: SOURCE first, then the description down to 2")
    l = Manager.panelBudget({ desc = { "1", "2", "3", "4" }, needs = { { text = "a" } }, st = {}, cat = "c", who = "w", src = "s" }, 99)
    ok(l.src == "s" and #l.desc == 4, "room: nothing dropped")
    do -- catalogs by URL: an official or no-catalog "Installed from" line gives way to WHO NEEDS IT; an added catalog's stays
        local function one(plain) return Manager.panelBudget({ desc = { "1", "2" }, needs = {}, st = {}, who = "w", from = "f", fromPlain = plain, lock = "Always on" }, 5) end
        local a, b = one(true), one(false)
        ok(a.from == nil and a.who == "w", "panelBudget: the plain Installed from line goes before WHO NEEDS IT")
        ok(b.from == "f" and b.who == nil, "panelBudget: an added catalog's Installed from stays")
    end
    l = Manager.panelBudget({ desc = { "1", "2", "3" }, needs = {}, st = {}, cat = "c", who = "w", src = "s", lock = "Always on" }, 7)
    ok(l.src == nil and #l.desc == 3, "the always-on line counts: SOURCE goes for it")
    l = Manager.panelBudget({ desc = { "1", "2" }, needs = { { text = "a" }, { text = "b" }, { text = "c" } }, st = { "s1", "s2" }, cat = "c", who = "w" }, 5)
    ok(#l.st == 1 and l.cat == nil and #l.needs == 1 and l.more and l.hidden == 2, "then the status lines, CATEGORY, the needs (AND n MORE)")
    -- the notice slot's budget (n = 5): two needs and a status line still end within n, the description dropped last
    l = Manager.panelBudget({ desc = { "1", "2" }, needs = { { text = "a" }, { text = "b" } }, st = { "s1" }, who = "w" }, 5)
    local used = #l.desc + (#l.needs == 0 and 1 or 0) + #l.needs + #l.st + (l.who and 1 or 0) + (l.more and 1 or 0) + (l.cat and 1 or 0)
    ok(used <= 5 and l.who == nil and #l.needs == 1 and l.more and #l.st == 1, "n = 5: the panel ends within its box (" .. used .. " lines)")
    -- v2 story 18: a hand-installed mod with three needs keeps WHO NEEDS IT; the hand line goes first (the ModManagerFixture row)
    l = Manager.panelBudget({ desc = {}, needs = { { text = "a" }, { text = "b" }, { text = "c" } }, st = { "s1" }, cat = "c", who = "w", lock = "hand", lockHand = true }, 4)
    ok(l.who == "w" and l.lock == nil, "budget: the hand line is dropped before WHO NEEDS IT")
    l = Manager.panelBudget({ desc = {}, needs = { { text = "a" }, { text = "b" }, { text = "c" } }, st = { "s1" }, cat = "c", who = "w", lock = "Always on" }, 4)
    ok(l.lock == "Always on", "budget: the always-on line is never dropped")
    l = Manager.panelBudget({ desc = {}, needs = { { text = "a" } }, st = {}, who = "w", lock = "hand", lockHand = true }, 99)
    ok(l.lock == "hand" and l.who == "w", "budget: room enough, both stay")
end

do -- Story 17: a description the panel cuts shows ...more, which opens the whole text in core's confirm.
    local function open(desc, lines)
        local U, m = new()
        m.opened = {}
        m.ui.confirm = { open = function(o) m.opened[#m.opened + 1] = o return true end }
        if lines == 9 then m.hasFilterKinds = false end
        m:open(data({ inv("Wordy", { id = "x.wordy", name = "Wordy", version = "1.0.0" }) },
            { pkg("wordy", { fullId = "x.wordy", folder = "Wordy", displayName = "Wordy", description = desc, version = "1.0.0" }) }), "en", SIZE)
        return U, m
    end
    -- cut by the wrap's 4 lines (9 panel lines)
    local whole = string.rep("word ", 800)
    local U, m = open(whole, 9)
    ok(U.byId["dp.more"] and U.byId["dp.more"].visible and U.byId["dp.mr"].visible and U.byId["dp.more"].label == "\u{2026}more", "story 17: a description cut by the wrap shows ...more")
    local opened = m.opened
    drain(m)
    U.click("dp.more"); drain(m)
    ok(#opened == 1 and opened[1].title == "Wordy" and #opened[1].text > 4 * Manager.DESC_WIDTH and opened[1].text:sub(1, 9) == "word word",
        "story 17: ...more opens the confirm with the description's whole text", #opened)
    -- cut by the budget (7 panel lines: the description goes down to 2 lines)
    local U2, m2 = open(string.rep("word ", 46), 7)
    ok(U2.byId["dp.d2"].visible and not U2.byId["dp.d3"].visible and U2.byId["dp.more"].visible, "story 17: a description cut by the budget shows ...more")
    -- not cut: a short description (and a 4-line one with room) has no button
    local U3 = open("A short one.", 9)
    ok(not U3.byId["dp.more"].visible and not U3.byId["dp.mr"].visible, "story 17: a short description: no ...more")
    local U4 = open(string.rep("word ", 46), 9)
    ok(U4.byId["dp.d4"].visible and not U4.byId["dp.more"].visible, "story 17: a description that fits whole: no ...more")
    -- the budget sets descCut only when it removes a description line
    local l = Manager.panelBudget({ desc = { "1", "2", "3", "4" }, needs = { { text = "a" } }, st = {}, cat = "c", who = "w" }, 99)
    ok(not l.descCut, "story 17: room: not cut")
    l = Manager.panelBudget({ desc = { "1", "2", "3", "4" }, needs = { { text = "a" } }, st = {}, cat = "c", who = "w" }, 5)
    ok(l.descCut and #l.desc < 4, "story 17: the budget removes a description line: cut")
    l = Manager.panelBudget({ desc = { "1", "2" }, needs = {}, st = {}, descCut = true }, 99)
    eq(#l.desc, 2, "story 17: a cut one keeps its lines when there is room")
end

do -- UPDATE ALL: the updates of mods that are on (the off one skipped), its log line, onUpdateAll(ids) after the hook.
    local invRows = {
        inv("Nucleus", { id = "nuclearnightmare-community.nucleus", version = "0.1.0", state = "locked" }),
        inv("HudClock", { id = "x.hud-clock", name = "HUD Clock", version = "0.1.0" }),
        inv("Whistle", { id = "x.whistle", version = "0.1.0", state = "off" }),
        inv("Way", { id = "x.way", version = "0.1.0" }),
    }
    local pkgs = { pkg("nucleus", { fullId = "nuclearnightmare-community.nucleus", folder = "Nucleus", version = "0.2.0" }),
        pkg("hud-clock", { folder = "HudClock", version = "0.2.0" }), pkg("whistle", { folder = "Whistle", version = "0.2.0" }),
        pkg("way", { folder = "Way", version = "0.2.0" }) }
    local U, m, L = new{ queue = true }
    local asked
    m.onUpdateAll = function(ids) asked = table.concat(ids, ",") end
    local d = data(invRows, pkgs, { pending = { ["x.way"] = true } })
    m:open(d, "en", SIZE)
    drain(m)
    eq(U.byId.upall.label, "UPDATE ALL (2)", "UPDATE ALL (n): the on ones, not the staged one")
    eq(U.byId.tabs.tabs[1].badge, "(3)", "the badge counts the off one too")
    U.hookCalls = {}
    U.click("upall")
    eq(#U.hookCalls, 0, "no ui work inside the hook")
    eq(asked, nil, "nothing before the tick")
    drain(m)
    eq(asked, "nuclearnightmare-community.nucleus,x.hud-clock", "onUpdateAll: Nucleus (always on) and HUD Clock")
    eq(count(L, "^UPDATEALL n=2 skipped=x%.whistle$"), 1, "UPDATEALL n=2 skipped=<the off id>")
    -- nothing left: the button goes
    d.pending = { ["x.way"] = true, ["nuclearnightmare-community.nucleus"] = true, ["x.hud-clock"] = true }
    m:update(d)
    ok(not U.byId.upall.visible, "nothing to update: no UPDATE ALL")
end
-- ---------------------------------------------------------------- v2 story 14: drop-downs, counts, the filter line
-- Six installed mods, two in ui (the matrix's set): Nucleus (library), HUD Clock (ui, qol), Ui2 (ui), Way (qol, host),
-- Snd (audio, off) and Lone (no catalog row, no category).
local function six()
    local invRows = {
        inv("Nucleus", { id = "nuclearnightmare-community.nucleus", version = "0.2.0", state = "locked" }),
        inv("HudClock", { id = "x.hud-clock", name = "HUD Clock", version = "0.2.0" }),
        inv("Ui2", { id = "x.ui2", version = "0.2.0" }),
        inv("Way", { id = "x.way", version = "0.2.0" }),
        inv("Snd", { id = "x.snd", version = "0.2.0", state = "off" }),
        inv("Lone", { version = "1.0.0" }),
    }
    local pkgs = {
        pkg("nucleus", { fullId = "nuclearnightmare-community.nucleus", folder = "Nucleus", version = "0.2.0", categories = { "library" } }),
        pkg("hud-clock", { folder = "HudClock", displayName = "HUD Clock", version = "0.2.0", categories = { "ui", "qol" } }),
        pkg("ui2", { folder = "Ui2", version = "0.2.0", categories = { "ui" } }),
        pkg("way", { folder = "Way", version = "0.2.0", categories = { "qol" }, scope = "host" }),
        pkg("snd", { folder = "Snd", version = "0.2.0", categories = { "audio" } }),
    }
    return data(invRows, pkgs)
end
local CAT_UI, CAT_MAPS = 6, 15 -- ALL, then Catalog.CATEGORIES (ui the 5th, maps the 14th)

do -- Pick a category: 2 rows, SHOWING 2 OF 6, the plate, SHOW's counts within it; the empty choice (MAPS, 0, still choosable).
    local U, m, L = new()
    m:open(six(), "en", SIZE)
    eq(table.concat(U.optCounts("f.show"), ","), "6,5,1,0,0", "SHOW: ALL 6, ON 5, OFF 1, UPDATES 0, PROBLEMS 0")
    eq(U.optCounts("f.cat")[CAT_UI], 2, "CATEGORY USER INTERFACE: 2")
    eq(U.optCounts("f.cat")[CAT_MAPS], 0, "CATEGORY MAPS: 0 (core dims it)")
    local opts0 = U.count("dropdown.setOptions")
    U.pickDropdown("f.cat", CAT_UI)
    eq(m.filters.cat, "ui", "CATEGORY: ui")
    eq(visibleRows(U), 2, "2 rows listed")
    local fl = U.byId.fline
    ok(fl.shown == 2 and fl.total == 6 and table.concat(fl.filters, "|") == "Category: User Interface", "SHOWING 2 OF 6, the plate CATEGORY: USER INTERFACE (CLEAR shows: a filter)")
    eq(table.concat(U.optCounts("f.show"), ","), "2,2,0,0,0", "SHOW's counts recomputed within USER INTERFACE")
    eq(U.optCounts("f.cat")[CAT_UI], 2, "CATEGORY's own counts don't narrow by its own choice")
    eq(U.byId["f.cat"].index, CAT_UI, "setOptions kept the selection")
    ok(U.count("dropdown.setOptions") > opts0, "the counts set again through setOptions")
    eq(count(L, "^FILTERS tab=installed shown=2 total=6 active=Category: User Interface$"), 1, "FILTERS line with the plate")
    eq(count(L, "^COUNTS show 2,2,0,0,0$"), 1, "COUNTS show changed")
    -- the empty choice
    U.pickDropdown("f.cat", CAT_MAPS)
    eq(m.filters.cat, "maps", "MAPS (count 0) is still choosable")
    eq(visibleRows(U), 0, "it lists 0 rows")
    ok(U.byId.fline.shown == 0 and U.byId.fline.total == 6 and U.byId.fline.filters[1] == "Category: Maps", "SHOWING 0 OF 6")
    -- a choice that leaves a drop-down's counts as they were logs no COUNTS line for it
    local nCat = count(L, "^COUNTS cat ")
    U.pickDropdown("f.cat", 1)
    eq(count(L, "^COUNTS cat "), nCat, "CATEGORY's counts unchanged: no COUNTS cat line")
end

do -- setOptions after a search: the counts follow the search; two filters and a search on the line, in order.
    local U, m, L = new()
    m:open(six(), "en", SIZE)
    U.typeText("q", "clock")
    eq(table.concat(U.optCounts("f.show"), ","), "1,1,0,0,0", "SHOW's counts within the search")
    eq(U.optCounts("f.cat")[CAT_UI], 1, "CATEGORY UI within the search")
    U.pick("f.show", 2)
    U.pick("f.cat", CAT_UI)
    eq(table.concat(U.byId.fline.filters, "|"), "Search: clock|Show: On|Category: User Interface", "the plates: the search, then the tab's drop-downs")
    eq(count(L, "^FILTERS tab=installed shown=1 total=6 active=Search: clock | Show: On | Category: User Interface$"), 1, "FILTERS joins the plates with ' | '")
end

do -- Clear by R: two filters and the search, focus on a row; R resets all, SHOWING 6 OF 6, no plate, focus stays.
    local U, m, L = new()
    m.focusedId = function() return U.focused end
    m:open(six(), "en", SIZE)
    U.pick("f.show", 2)
    U.pick("f.cat", CAT_UI)
    U.typeText("q", "u")
    eq(#U.byId.fline.filters, 3, "three plates")
    m:focus(U.byId["m2.nm"].handle)
    eq(U.focused, "m2.nm", "focus on row 2")
    ok(U.clearKey(), "R: core's NavKey 5 runs CLEAR")
    ok(m.filters.show == "all" and m.filters.cat == nil and m.filters.q == "" and m.filters["for"] == "game", "every filter and the search back to its default")
    ok(U.byId["f.show"].index == 1 and U.byId["f.cat"].index == 1 and U.byId.q.text == "", "the drop-downs and the box show it")
    ok(U.byId.fline.shown == 6 and U.byId.fline.total == 6 and #U.byId.fline.filters == 0, "SHOWING 6 OF 6, no plates (so no CLEAR)")
    eq(U.focused, "m2.nm", "focus stays on its row")
    eq(count(L, "^CLEAR tab=installed$"), 1, "CLEAR logged")
    ok(count(L, "^FILTERS tab=installed shown=6 total=6 active=%-$") >= 1, "FILTERS after the clear: active=-")
    ok(not U.clearKey(), "R with no filter: nothing (core shows no CLEAR)")
end

do -- CLEAR focused (a click or A on it): focus to the first row; the list empty: the search box. No focus query: stays.
    local U, m = new()
    m.focusedId = function() return U.focused end
    m:open(six(), "en", SIZE)
    U.pick("f.cat", CAT_UI)
    ok(U.clear("fline"), "a click on CLEAR")
    eq(m.filters.cat, nil, "cleared")
    eq(U.focused, "m1.nm", "focus was on CLEAR: the first row")
    -- an empty list after the clear: the search box
    local U2, m2 = new()
    m2.focusedId = function() return U2.focused end
    m2:open(data({}, {}), "en", SIZE)
    U2.typeText("q", "x")
    ok(U2.clear("fline"), "CLEAR with an empty list")
    eq(U2.focused, "q", "the list empty: the search box")
    -- without focusedId (core has no focus query): focus left alone
    local U3, m3 = new()
    m3:open(six(), "en", SIZE)
    U3.pick("f.cat", CAT_UI)
    local f0 = U3.count("focus")
    U3.clear("fline")
    eq(U3.count("focus"), f0, "no focusedId: the Mod Manager moves no focus")
end

do -- FOR base: 7 packages, 5 for this build: SHOWING 5 OF 5, no plate; ALL BUILDS: 7 OF 7 and the plate FOR: ALL BUILDS.
    local pkgs = {}
    for i = 1, 7 do
        local id = "p" .. i
        if i <= 5 then pkgs[i] = pkg(id) else pkgs[i] = pkg(id, { versions = { { version = "1.0.0", game = { version = "V1", build = "1" }, sha256 = string.rep("b", 64) } } }) end
    end
    local U, m, L = new()
    m:open(data({}, pkgs), "en", SIZE)
    m:switchTab("browse")
    ok(U.byId.fline.shown == 5 and U.byId.fline.total == 5 and #U.byId.fline.filters == 0, "SHOWING 5 OF 5, no plate")
    U.pick("f.for", 3)
    ok(U.byId.fline.shown == 7 and U.byId.fline.total == 7 and table.concat(U.byId.fline.filters, "|") == "For: All Builds", "ALL BUILDS: SHOWING 7 OF 7, FOR: ALL BUILDS")
    eq(count(L, "^COUNTS for 5,5,7$"), 1, "COUNTS for")
    -- the quirk: a SCOPE picked on BROWSE no longer filters INSTALLED, and gets no plate there
    local U2, m2 = new()
    m2:open(six(), "en", SIZE)
    m2:switchTab("browse")
    U2.pick("f.scope", 3) -- HOST ONLY
    eq(visibleRows(U2), 1, "BROWSE, HOST ONLY: Way")
    eq(table.concat(U2.byId.fline.filters, "|"), "Scope: Host Only", "the plate Scope: Host Only")
    m2:switchTab("installed")
    eq(visibleRows(U2), 6, "INSTALLED ignores SCOPE (the old quirk filtered it)")
    eq(#U2.byId.fline.filters, 0, "and shows no SCOPE plate")
    eq(m2.filters.scope, "host", "the value persists across tabs")
    m2:switchTab("browse")
    eq(visibleRows(U2), 1, "back on BROWSE: HOST ONLY still applies")
end

do -- A search of spaces only filters nothing: no SEARCH plate, no CLEAR; a padded one's plate is trimmed.
    local U, m = new()
    m:open(six(), "en", SIZE)
    U.typeText("q", "   ")
    ok(U.byId.fline.shown == 6 and U.byId.fline.total == 6 and #U.byId.fline.filters == 0, "spaces only: SHOWING 6 OF 6, no plate (so no CLEAR)")
    ok(not U.clearKey(), "spaces only: R finds no CLEAR")
    U.typeText("q", "  clock  ")
    eq(table.concat(U.byId.fline.filters, "|"), "Search: clock", "a padded search: the plate trimmed")
end

do -- Long search: the plate is cut to 64 characters ending in an ellipsis.
    local U, m = new()
    m:open(six(), "en", SIZE)
    U.typeText("q", string.rep("q", 64))
    local p = U.byId.fline.filters[1]
    eq(utf8.len(p), 64, "the plate: 64 characters")
    eq(p, "Search: " .. string.rep("q", 55) .. "\u{2026}", "SEARCH: then the text, cut, ending in the ellipsis")
    eq(m:plate("Search", "a\tb"), "Search: a b", "a control character as a space")
end

do -- No catalog: SHOW has no UPDATES option, BROWSE disabled.
    local U, m = new()
    m:open(data({ inv("A", { version = "1.0.0" }) }, {}, { catalog = false }), "en", SIZE)
    eq(table.concat(U.optTexts("f.show"), "|"), "All|On|Off|Problems", "SHOW without UPDATES")
    ok(U.byId.tabs.tabs[2].disabled, "BROWSE disabled")
end

do -- An older core (no ui.dropdown / ui.filterline): one WARN, no drop-downs, no labels, no line; the list and the search work.
    local U, m, L = new()
    local W = {}
    m.warn = function(f, ...) W[#W + 1] = string.format(f, ...) end
    m.hasFilterKinds = false
    m:open(six(), "en", SIZE)
    eq(#W, 1, "one WARN")
    ok(W[1] and W[1]:find("no filter drop-downs and no filter line", 1, true), "it says so", W[1])
    for _, id in ipairs({ "f.show", "f.cat", "f.scope", "f.for", "f.show.l", "f.cat.l", "fline", "count" }) do ok(U.byId[id] == nil, "none: " .. id) end
    eq(U.count("dropdown.setOptions") + U.count("filterline.set"), 0, "no drop-down or line call")
    eq(visibleRows(U), 6, "the list")
    U.typeText("q", "clock")
    eq(visibleRows(U), 1, "the search works")
    eq(count(L, "^FILTERS tab=installed shown=1 total=6 active=Search: clock$"), 1, "FILTERS still logged")
    U.back("main")
    m:open(six(), "en", SIZE)
    eq(#W, 1, "still one WARN after another open")
    m:switchTab("browse")
    eq(m.tab, "browse", "BROWSE works without the filters")
    -- core.ui without the modules and no answer from main.lua: the same
    local U2, m2 = new()
    U2.dropdown, U2.filterline = nil, nil
    m2:open(six(), "en", SIZE)
    ok(U2.byId["f.cat"] == nil and U2.byId.fline == nil, "no modules: no drop-downs, no line")
end

do -- A stale window: a choice or CLEAR after the window closed does nothing; inside the hook no ui work.
    local U, m = new{ queue = true }
    m:open(six(), "en", SIZE)
    drain(m)
    U.hookCalls = {}
    U.pickDropdown("f.cat", CAT_UI)
    eq(#U.hookCalls, 0, "a drop-down's onChange does no ui work inside the hook")
    local fills = U.count("filterline.set")
    U.back("main")
    drain(m)
    eq(U.count("filterline.set"), fills, "closed before the run: no fill")
    m:open(six(), "en", SIZE)
    drain(m)
    U.pickDropdown("f.cat", CAT_UI)
    drain(m)
    eq(m.filters.cat, "ui", "open: the choice applies after the hook")
    U.hookCalls = {}
    U.clearKey()
    eq(#U.hookCalls, 0, "CLEAR does no ui work inside the hook")
    U.back("main")
    local sets = U.count("filterline.set")
    drain(m)
    eq(U.count("filterline.set"), sets, "closed before the run: CLEAR did nothing")
    eq(m.filters.cat, "ui", "and the filter is as it was")
end

do -- Language change: the labels relabel at the next open, the options with the next fill (their texts change).
    local U, m = new()
    S.TABLES.xx = { showFilter = "ZEIGE", category = "KATEGORIE", all = "ALLE" }
    m:open(six(), "en", SIZE)
    U.back("main")
    m:open(six(), "xx", SIZE)
    eq(U.byId["f.show.l"].text, "ZEIGE", "SHOW's label relabelled")
    eq(U.byId["f.cat.l"].text, "KATEGORIE", "CATEGORY's label relabelled")
    eq(U.optTexts("f.cat")[1], "ALLE", "CATEGORY's options in the language")
    S.TABLES.xx = nil
end

do -- Story 27 (bound actions): a row's button and checkbox are bound to the mod the slot was filled for; a click on a
   -- recycled slot is refused by core's gate (the check), shows Mod list changed and runs nothing.
    local U, m, L = new{ queue = true }
    local got = {}
    m.onInstall = function(id) got[#got + 1] = "in:" .. id end
    m.onToggle = function(k) got[#got + 1] = "toggle:" .. k end
    m:open(standard(), "en", SIZE)
    drain(m)
    eq(U.byId["m2.cb"].target, m.shown[2].key, "story 27: m2's checkbox is bound to its item key")
    ok(type(U.byId["m2.cb"].check) == "function", "story 27: a check function")
    ok(U.byId["m2.nm"].target == nil, "story 16: the name's stop acts on nothing, so it is bound to nothing")
    -- normal: the click runs the handler with the target
    ok(U.toggle("m2.cb"), "story 27: a matching click on the box"); drain(m)
    eq(table.concat(got, ","), "toggle:hudclock", "story 27: a matching click acts on the bound mod")
    eq(#U.refused, 0, "story 27: nothing refused")
    -- recycled slot: m2 now shows another mod but was not rebound (a refill still pending): refused, message, nothing runs
    local keep = m.shown[2]
    m.shown[2] = m.shown[3]
    got = {}
    ok(not U.toggle("m2.cb"), "story 27: a recycled slot: the checkbox click is refused"); drain(m)
    eq(#got, 0, "story 27: nothing toggled")
    eq(#U.refused, 1, "story 27: one refusal")
    eq(U.refused[1].id .. "|" .. tostring(U.refused[1].target), "m2.cb|" .. keep.key, "story 27: the refusal names the control and its target")
    eq(U.byId.msg.text, "Mod list changed", "story 27: the existing message")
    eq(count(L, "^ACTION stale "), 1, "story 27: one ACTION stale line")
    m.shown[2] = keep
    -- the list changed and refilled: the bindings follow the slot
    local d = standard()
    table.remove(d.inv, 1)
    m.d = d
    m:fill(); drain(m)
    eq(U.byId["m1.cb"].target, m.shown[1].key, "story 27: after a refill m1's checkbox is bound to the mod it now shows")
    ok(U.byId["m1.cb"].target ~= "i:nucleus", "story 27: and not to the old one")
    local before = #U.refused
    ok(U.toggle("m1.cb")); drain(m)
    eq(#U.refused, before, "story 27: a click after the refill passes the check")
end

do -- Story 26 (bound actions): the panel's buttons are bound to the mod the panel was drawn for, never to panelKey at the
   -- click; a click on a stale panel is refused (Mod list changed, one ACTION stale); the list freezes under a window.
    local U, m, L = new{ queue = true }
    local got = {}
    m.onConfigure = function(k) got[#got + 1] = "cfg:" .. k end
    m.onInstall = function(id) got[#got + 1] = "in:" .. id end
    m.onToggle = function(k) got[#got + 1] = "toggle:" .. k end
    m:open(standard(), "en", SIZE)
    drain(m)
    ok(U.byId["m1"] ~= nil and U.byId["list"].freezeWhenCovered == true, "story 26: the list is created with freezeWhenCovered")
    local a, b = m.shown[1], m.shown[2]
    eq(m.panelKey, a.key, "story 26: the panel shows the first mod")
    eq(U.byId["dp.inst"].target, a.key, "story 26: UPDATE is bound to the mod the panel shows")
    ok(type(U.byId["dp.inst"].check) == "function", "story 26: with a check")
    -- the panel follows to b (hover): the buttons are redrawn for b
    m:focus(U.byId.m2.handle); drain(m)
    eq(U.byId["dp.cfg"].target, b.key, "story 26: after the panel moved CONFIGURE is bound to the new mod")
    eq(U.byId["dp.tog"].target, b.key, "story 26: TURN ON too")
    eq(U.byId["dp.un"].target, b.key, "story 26: UNINSTALL too")
    U.click("dp.cfg"); drain(m)
    eq(table.concat(got, ","), "cfg:hudclock", "story 26: a click acts on the mod the button was drawn for")
    eq(#U.refused, 0, "story 26: nothing refused")
    -- panelKey moves (a refill, hover) without the buttons being redrawn yet: a click on the button drawn for b is refused
    got = {}
    m.panelKey = a.key
    U.click("dp.cfg"); U.click("dp.tog"); drain(m)
    eq(#got, 0, "story 26: a click on a stale panel runs nothing (not on a either)")
    eq(#U.refused, 2, "story 26: core's gate refused both")
    eq(U.refused[1].id .. "|" .. U.refused[1].target, "dp.cfg|" .. b.key, "story 26: the refusal names the button and its target")
    eq(U.byId.msg.text, "Mod list changed", "story 26: the existing message")
    eq(count(L, "^ACTION stale "), 2, "story 26: one ACTION stale line per refused click")
    -- the mod is gone from the list: refused too
    m.panelKey = b.key
    local gone = m.shown[2]
    table.remove(m.shown, 2)
    local before = #U.refused
    U.click("dp.cfg"); drain(m)
    eq(#U.refused, before + 1, "story 26: a mod gone from the list: refused")
    eq(#got, 0, "story 26: and nothing ran")
    table.insert(m.shown, 2, gone)
    m:fill(); drain(m)
end

do -- Story 26: while a window is above the list (Configure) fill() keeps the panel's mod; after it closes the panel follows.
    local U, m = new{ queue = true }
    m:open(standard(), "en", SIZE)
    drain(m)
    local a, b, c = m.shown[1], m.shown[2], m.shown[3]
    m:focus(U.byId.m2.handle); drain(m)
    eq(m.panelKey, b.key, "story 26: the panel shows b")
    U.covered = true
    ok(U.list.isFrozen(U.byId["list"].handle), "story 26: the list is frozen under a window")
    m.focusRow = 3 -- a refill or a focus move while covered
    m:fill(); drain(m)
    eq(m.panelKey, b.key, "story 26: covered: the panel keeps its mod")
    eq(U.byId["dp.title"].text, "HUD Clock", "story 26: covered: the panel's text is unchanged")
    eq(U.byId["dp.cfg"].target, b.key, "story 26: covered: the buttons keep their mod")
    -- the frozen mod leaves the list: the panel falls back as before
    local gone = m.shown[2]
    local d = standard()
    table.remove(d.inv, 2)
    m.d = d
    m.focusRow = 1
    m:fill(); drain(m)
    ok(m.panelKey ~= b.key, "story 26: covered, the mod is gone: the panel moves to a mod that exists")
    -- thawed: the panel follows the focused row again
    U.covered = false
    m.d = standard()
    m.focusRow = 3
    m:fill(); drain(m)
    eq(m.panelKey, m.shown[3].key, "story 26: thawed: the panel follows the focus row")
    ok(a ~= nil and c ~= nil and gone ~= nil, "story 26: fixtures")
end

do -- UI design system story 39 (one keyboard map): Ctrl+F and F1 are window actions, the hints show their chips, and
    -- the printable X and Y are no actions of the keyboard (the pad's actions.y stays). Story 16: no F2 and no X.
    local U, m = new()
    m:open(standard(), "en", SIZE)
    local a = U.actions.main
    ok(type(a.search) == "function" and type(a.fulltext) == "function" and a.details == nil and type(a.x) == "function" and type(a.y) == "function",
        "39: the window's actions: search, fulltext, the pad's y and x (story 16: no details; v2 story 18: x saves the report)")
    local items = U.hints.items(U.byId.hints.handle)
    local kb = {}
    for _, x in ipairs(items) do kb[#kb + 1] = x.key .. ":" .. tostring(x.kb) end
    eq(table.concat(kb, ","), "a:nil,y:ctrlf,kb:f1,lbrb:nil,x:f3", "39: the hints name Ctrl+F, F1 and F3 for the keyboard (no F2)")
    ok(items[3].disabled == false, "39: F1 FULL TEXT is enabled while a mod shows")
    ok(not U.key("details"), "story 16: F2 does nothing")
    -- Ctrl+F focuses the search box, as Y
    local focused = {}
    local f0 = m.focus
    m.focus = function(self, h) focused[#focused + 1] = h f0(self, h) end
    U.key("search")
    ok(focused[#focused] == m.q, "39 CTRLF: the search box takes focus", tostring(focused[#focused]))
    -- F1: the focused mod's whole description in core's confirm
    local opened = {}
    m.ui.confirm = { open = function(o) opened[#opened + 1] = o return true end }
    U.key("fulltext")
    ok(#opened == 1 and #opened[1].text >= 1 and #opened[1].text <= 400 and #opened[1].title >= 1, "39 F1: the confirm shows the title and the text", #opened)
    -- a click on the F1 hint does the same; an older core without a confirm: nothing, no raise
    U.hintClick("kb")
    eq(#opened, 2, "39 F1 hint: a click shows the full text")
    m.ui.confirm = nil
    ok(pcall(function() U.key("fulltext") end), "39 F1 without ui.confirm: no raise")
    -- no mod shown: F1 is greyed, never hidden
    local U2, m2 = new()
    m2:open({ inv = {}, cat = {}, rev = {}, state = "none", pending = {} }, "en", SIZE)
    local items2 = U2.hints.items(U2.byId.hints.handle)
    local last = items2[#items2 - 2]
    ok(not items2[1] or items2[1].key ~= "a", "story 16: no mod shown: no A ACTIONS")
    ok(last and last.key == "kb" and last.disabled == true, "39: no mod shown: F1 FULL TEXT greyed, not hidden")
    ok(U2.hintClick("kb") == false, "39: a click on the greyed item runs nothing")
end

do -- game update V8.3.6 story 4: an unverified-allow row is marked and installable; DETAILS says why a row has nothing to install.
    local OB = "27253792"
    local function v(build, unv) return { { version = "1.0.0", game = { version = "V8.3.5", build = build, unverified = unv }, scope = "client", dependsOn = {}, sha256 = string.rep("d", 64) } } end
    local pk = { pkg("un", { folder = "Un", displayName = "Un", versions = v(OB, "allow") }), pkg("blk", { folder = "Blk", displayName = "Blk", versions = v(OB, "allow") }),
        pkg("old", { folder = "Old", displayName = "Old", versions = v(OB) }) }
    local d = data({}, pk)
    local U, m = new()
    m:open(d, "en", SIZE)
    m:switchTab("browse")
    local it = assert(m:itemOf("c:x.un"), "no item c:x.un in " .. #m.shown)
    ok(it and it.cat.offered and it.cat.unverified, "unverified: the model row is offered and marked")
    local l = m:panelLines(it)
    eq(l.ver, "1.0.0 · For game V8.3.5 · Not verified here", "unverified: the panel's version line says not verified here")
    eq(m:stateText(it), "Not verified here", "unverified: the row's state word")
    -- Block: DETAILS says why
    local rows = Catalog.model({ packages = pk }, nil, {}, "1.0.0", B, { policy = "block" })
    for _, r in ipairs(rows) do r.runVersion, r.runBuild = "V8.3.6", "27286658" end -- as main.lua's buildModel sets them
    local d2 = data({}, pk)
    d2.cat = rows
    local U2, m2 = new()
    m2:open(d2, "en", SIZE)
    m2:switchTab("browse")
    U2.pick("f.for", 3)
    local lb = m2:panelLines(assert(m2:itemOf("c:x.blk"), "no item c:x.blk in " .. #m2.shown))
    eq(lb.lock, "Not offered: made for V8.3.5 (27253792); this game is V8.3.6 (27286658). The setting is Block.", "unverified: Block -> the panel says the setting blocks it")
    local lo = m2:panelLines(assert(m2:itemOf("c:x.old"), "no item c:x.old in " .. #m2.shown))
    eq(lo.lock, "Not offered: made for V8.3.5 (27253792); this game is V8.3.6 (27286658). It doesn't allow running on another version.", "unverified: another build without allow -> the panel says so")
    -- unmet dependency
    local pk3 = { pkg("dd", { folder = "Dd", versions = { { version = "1.0.0", game = { version = "V8.3.5", build = OB, unverified = "allow" }, dependsOn = { { id = "x.gone", version = ">=1.0.0" } }, sha256 = string.rep("e", 64) } } }) }
    local U3, m3 = new()
    m3:open(data({}, pk3), "en", SIZE)
    m3:switchTab("browse")
    U3.pick("f.for", 3)
    local ld = m3:panelLines(assert(m3:itemOf("c:x.dd"), "no item c:x.dd in " .. #m3.shown))
    ok(ld.lock and ld.lock:find("a mod it needs", 1, true), "unverified: an unmet dependency -> the panel says so", ld.lock)
    local li = m:panelLines(assert(m:itemOf("c:x.un"), "no item c:x.un in " .. #m.shown))
    ok(li.lock == nil, "unverified: an offered row has no reason line")
end

do -- v2 story 19: an installed mod the verified catalog does not list: UNINSTALL when core's installed.txt has records for its
    -- folder, else the line that says why; Nucleus, the Mod Manager, a pak and an id-less folder get neither.
    local function build(o)
        o = o or {}
        local rows = {
            inv("Gone", { id = "x.gone", name = "Gone", version = "1.0.0", scope = "client" }),
            inv("Hand", { id = "x.hand", name = "Hand", version = "2.0.0", scope = "client" }),
            inv("Hand3", { id = "x.hand3", name = "Hand3", version = "2.0.0", scope = "client",
                deps = { { id = "x.m1", need = ">=1.0.0" }, { id = "x.m2", need = ">=1.0.0" }, { id = "x.m3", need = ">=1.0.0" } } }),
            inv("Nucleus", { id = "nuclearnightmare-community.nucleus", version = "0.1.0", state = "locked", scope = "client" }),
            inv("ModManager", { id = "nuclearnightmare-community.mod-manager", version = "0.1.0", state = "locked", scope = "client" }),
            inv("NoId", { version = "1.0.0" }),
            inv("SomePak", { pakOnly = true, paks = { "SomePak_P.pak" } }),
            inv("Listed", { id = "x.listed", name = "Listed", version = "0.2.0", scope = "client" }),
        }
        local d = data(rows, { pkg("listed", { folder = "Listed", displayName = "Listed", version = "0.2.0" }) }, { state = o.state })
        d.recorded = o.recorded
        return d
    end
    local function panel(m, name)
        local it, n
        for i, x in ipairs(m.shown) do if x.name == name then it, n = x, i end end
        assert(it, "no item " .. name)
        m:focus(m.ui.byId["m" .. n].handle)
        return m:panelLines(it), it
    end
    local U, m = new()
    m:open(build{ recorded = { gone = true, listed = true } }, "en", SIZE)
    local l, it = panel(m, "Gone")
    ok(it.cat == nil and m:orphanOf(it) ~= nil and m:orphanOf(it).id == "x.gone" and m:orphanOf(it).installedVersion == "1.0.0", "orphan: the row shaped for the unstage call")
    ok(U.byId["dp.un"].visible and l.lock == nil, "orphan with a record: UNINSTALL, no line")
    l = panel(m, "Hand")
    ok(not U.byId["dp.un"].visible, "hand-installed: no UNINSTALL")
    eq(l.lock, "Not installed by Nucleus, so it can't be uninstalled here. Remove its folder yourself.", "hand-installed: the line says why")
    ok(U.byId["dp.lock"].visible, "hand-installed: the line is shown")
    ok(l.lockHand == true, "hand-installed: the line is flagged lockHand")
    l = panel(m, "Nucleus")
    ok(not U.byId["dp.un"].visible and l.lock:find("Always on", 1, true) == 1, "Nucleus: no UNINSTALL, its own line")
    ok(l.lockHand == nil, "Nucleus: the always-on line is not lockHand (never dropped)")
    -- v2 story 18: three needs and the hand line in a tight box: WHO NEEDS IT stays, the hand line goes (through panelLines)
    local _, it3 = panel(m, "Hand3")
    local lines0 = m.boxes.lines
    m.boxes.lines = 4
    l = m:panelLines(it3)
    m.boxes.lines = lines0
    ok(l.who ~= nil and l.lock == nil, "hand-installed with 3 needs in a tight box: WHO NEEDS IT kept, the hand line dropped", tostring(l.who) .. "/" .. tostring(l.lock))
    l = m:panelLines(it3)
    ok(l.who ~= nil, "hand-installed with 3 needs at the real box height: WHO NEEDS IT kept")
    l = panel(m, "ModManager")
    ok(not U.byId["dp.un"].visible and l.lock:find("Always on", 1, true) == 1, "Mod Manager: no UNINSTALL, its own line")
    l = panel(m, "NoId")
    ok(not U.byId["dp.un"].visible and l.lock == nil, "no mod.json id: no UNINSTALL, no line")
    l = panel(m, "SomePak")
    ok(not U.byId["dp.un"].visible and l.lock == nil, "a pak: no UNINSTALL, no line")
    l = panel(m, "Listed")
    ok(U.byId["dp.un"].visible and l.lock == nil, "a catalog row keeps its UNINSTALL whatever installed.txt says")
    -- installed.txt unreadable: nothing is offered, no wrong line
    local U2, m2 = new()
    m2:open(build{ recorded = nil }, "en", SIZE)
    l = panel(m2, "Gone")
    ok(not U2.byId["dp.un"].visible and l.lock == nil, "installed.txt unreadable: no UNINSTALL, no line")
    l = panel(m2, "Hand")
    ok(not U2.byId["dp.un"].visible and l.lock == nil, "installed.txt unreadable: no line for a hand-installed mod either")
    -- no verified catalog (every installed mod lacks a row): nothing is an orphan
    local U3, m3 = new()
    m3:open(build{ recorded = { gone = true }, state = "unavailable" }, "en", SIZE)
    l = panel(m3, "Gone")
    ok(not U3.byId["dp.un"].visible and l.lock == nil, "no verified catalog: no UNINSTALL for a catalog-less row")
    -- an older core without unstage
    local U4, m4 = new()
    local d4 = build{ recorded = { gone = true } }
    d4.canUninstall = false
    m4:open(d4, "en", SIZE)
    l = panel(m4, "Gone")
    ok(not U4.byId["dp.un"].visible and panel(m4, "Hand").lock == nil, "no core unstage: no UNINSTALL, no line")
    -- a staged uninstall hides it
    local U5, m5 = new()
    local d5 = build{ recorded = { gone = true } }
    d5.pending = { ["x.gone"] = true }
    m5:open(d5, "en", SIZE)
    panel(m5, "Gone")
    ok(not U5.byId["dp.un"].visible, "staged this session: no UNINSTALL")
end

do -- v2 story 25 (R10): a search or filter that hides every row shows NO MODS MATCH in the middle of the list, a blank
    -- corner and a blank panel, on INSTALLED and BROWSE.
    local function blankPanel(U, name)
        local n = 0
        local function inPanel(e)
            local up = e
            for _ = 1, 6 do
                local pl = up.place
                local h = pl and (pl.panel or pl.row)
                if not h then return false end
                up = U.els[h]
                if up.id == "dp" then return true end
                if not up.visible then return false end
            end
            return false
        end
        for _, e in pairs(U.byId) do if e.visible and not e.removed and inPanel(e) then n = n + 1; io.stdout:write("  visible in the panel: " .. e.id .. "\n") end end
        eq(n, 0, name .. ": nothing visible in the panel")
    end
    local function centred(U, m, name)
        local ls = m.boxes.list
        local e = U.byId.nomatch
        local mw = math.min(ls.w, 1024)
        ok(e.place.screen.id == "main" and e.place.corner == nil and e.place.absolute.anchor == "top-left", name .. ": on the window, absolute from the top left")
        eq(e.style.minWidth, mw, name .. ": as wide as the list")
        ok(e.style.align == "center" and e.style.font == "body", name .. ": centred body text")
        eq(e.place.absolute.x + mw / 2, Manager.GAP + ls.w / 2, name .. ": its middle across is the list's")
        ok(math.abs(e.place.absolute.y + Manager.NOMATCH_H / 2 - (m.boxes.panelTop + ls.h / 2)) <= 1, name .. ": its middle down is the list's")
        eq(U.byId.list.size.w, ls.w, name .. ": (the list's own box)")
    end
    for _, tab in ipairs({ "installed", "browse" }) do
        for _, state in ipairs(tab == "browse" and { "ok", "copy" } or { "ok" }) do
            local U, m = new()
            m:open(standard{ state = state }, "en", SIZE)
            if tab == "browse" then m:switchTab("browse") end
            local name = "R10 " .. tab .. " " .. state
            local age = tab == "browse" and U.byId.msg.text or nil
            if age then ok(age:find("Catalog updated", 1, true) ~= nil, name .. ": the age line first", age) end
            local first = m.panelKey
            ok(U.byId.nomatch.visible == false, name .. ": rows: no centred text")
            ok(U.byId.dp.visible == true, name .. ": rows: the panel shown")
            U.typeText("q", "qzqzqz")
            eq(visibleRows(U), 0, name .. ": no rows")
            ok(U.byId.nomatch.visible and U.byId.nomatch.text == "No mods match", name .. ": the centred text")
            centred(U, m, name)
            eq(U.byId.msg.text, " ", name .. ": the corner blank (no age line)")
            ok(not U.byId["dp.none"].visible, name .. ": no No mod selected")
            blankPanel(U, name)
            ok(U.byId.dp.visible == false, name .. ": the panel itself hidden")
            -- a staged change: the corner keeps the pending banner; a message stays too
            m:setPending(1)
            eq(U.byId.msg.text, "Changes apply after a restart. Quit from the game's menu, then start the game again.", name .. ": the pending banner stays in the corner")
            ok(U.byId.nomatch.visible, name .. ": and the centred text with it")
            m:setMessage("HELLO")
            eq(U.byId.msg.text, "HELLO", name .. ": a message stays in the corner")
            m:setMessage(nil); m:setPending(0)
            eq(U.byId.msg.text, " ", name .. ": blank again")
            m:setInstalling(true); m:setInstalling(false)
            ok(not U.byId["dp.none"].visible and U.byId.dp.visible == false, name .. ": a panel refill keeps it blank and hidden")
            U.typeText("q", "")
            ok(not U.byId.nomatch.visible, name .. " cleared: the centred text hidden")
            ok(visibleRows(U) > 0, name .. " cleared: rows back")
            eq(m.panelKey, first, name .. " cleared: the selection back")
            ok(U.byId["dp.title"].visible and not U.byId["dp.none"].visible, name .. " cleared: its details")
            ok(U.byId.dp.visible == true, name .. " cleared: the panel shown again")
            eq(U.byId.msg.text, age or " ", name .. " cleared: the age line back on BROWSE")
        end
    end
    -- a filter alone, not only the search
    local U, m = new()
    m:open(standard(), "en", SIZE)
    U.pick("f.show", 5)
    ok(U.byId.nomatch.visible and U.byId.msg.text == " " and not U.byId["dp.none"].visible, "R10: a filter alone does the same")
    -- another viewport and the paused notice: placed again from the new boxes
    local d = standard()
    d.pauseOn, d.isPaused, d.paused = true, true, { hudclock = true }
    m:open(d, "en", { w = 1280, h = 960 })
    U.typeText("q", "qzqzqz")
    centred(U, m, "R10 reopened, paused, narrow")
    -- an unknown build keeps its corner status, the centred text with it
    local U3, m3 = new()
    m3:open(standard{ build = false }, "en", SIZE)
    m3:switchTab("browse")
    U3.typeText("q", "qzqzqz")
    ok(U3.byId.msg.text == "Game build unknown" and U3.byId.nomatch.visible, "R10: the build unknown status stays in the corner")
    -- BROWSE with no rows at all: the corner status and NO MOD SELECTED, no centred text
    for _, state in ipairs({ "unavailable", "checking", "refused", "error" }) do
        local U4, m4 = new()
        m4:open(standard{ state = state, outcome = "bad-signature" }, "en", SIZE)
        m4:switchTab("browse")
        ok(U4.byId.dp.visible == true, "R10 total 0 (" .. state .. "): the panel shown")
        ok(m4.total == 0 and not U4.byId.nomatch.visible and U4.byId["dp.none"].visible and U4.byId["dp.none"].text == "No mod selected"
            and U4.byId.msg.text ~= " ", "R10 total 0 (" .. state .. "): status and No mod selected, no centred text")
        U4.typeText("q", "qzqzqz")
        ok(not U4.byId.nomatch.visible and U4.byId["dp.none"].visible, "R10 total 0 (" .. state .. "): the same with a search")
    end
end

do -- R10: an installed mod's panel reads the installed mod.json (version, game version, needs); "Not offered" only for a
    -- newer catalog version held back, worded about that update; BROWSE's not-installed items as before.
    local RB, OB = "27286658", "27253792" -- the running build, another one
    local NUC = "nuclearnightmare-community.nucleus"
    local function ver(v, gv, build, o)
        o = o or {}
        return { version = v, game = { version = gv, build = build, unverified = o.unverified }, scope = "client",
            dependsOn = o.deps or { { id = NUC, version = ">=0.53.0" } }, sha256 = string.rep("f", 64) }
    end
    local function panel(o)
        local rows = { inv("Nucleus", { id = NUC, name = "Nucleus (Mod Core)", version = "0.57.0", state = "locked" }),
            inv("Mine", { id = "x.mine", name = "Mine", version = o.have or "0.9.0", deps = o.deps or { { id = NUC, need = ">=0.57.0" } } }) }
        rows[2].gameVersion = o.gv
        local pk = { pkg("mine", { folder = "Mine", displayName = "Mine", versions = o.versions }) }
        local cat = Catalog.model({ packages = pk }, o.revoked, rows, "0.57.0", o.build or RB, { policy = o.policy })
        for _, r in ipairs(cat) do r.runVersion, r.runBuild = "V8.3.8", o.build or RB end
        local d = data(rows, pk)
        d.cat, d.rev = cat, cat
        local U, m = new()
        m:open(d, "en", SIZE)
        local it, n
        for i, x in ipairs(m.shown) do if x.name == "Mine" then it, n = x, i end end
        assert(it and it.cat, "no joined item Mine")
        m:focus(U.byId["m" .. n].handle)
        return m:panelLines(it), U, it
    end
    local function installed(l, U, what, have)
        ok(l.ver:find("^" .. (have or "0%.9%.0") .. " \u{B7} For game V8%.3%.8 \u{B7} ") ~= nil, what .. ": the installed version and game version", l.ver)
        eq(U.byId["dp.n1.v"].text, "Nucleus (Mod Core) 0.57.0 or later \u{B7} you have 0.57.0", what .. ": the installed need")
        ok(not U.byId["dp.n2"].visible, what .. ": one need")
    end
    -- newer than the catalog, not offered
    local l, U, it = panel{ gv = "V8.3.8", versions = { ver("0.8.0", "V8.3.6", OB) } }
    ok(it.cat.offered == nil and it.cat.why == "build", "newer: the catalog's release is not offered", it.cat.why)
    installed(l, U, "newer than the catalog")
    ok(l.lock == nil and not U.byId["dp.lock"].visible, "newer than the catalog: no Not offered line", l.lock)
    -- equal, not offered
    l, U, it = panel{ gv = "V8.3.8", versions = { ver("0.9.0", "V8.3.6", OB) } }
    ok(it.cat.offered == nil, "equal: not offered")
    installed(l, U, "equal to the catalog")
    ok(l.lock == nil and not U.byId["dp.lock"].visible, "equal to the catalog: no Not offered line", l.lock)
    -- older, update offered
    l, U, it = panel{ gv = "V8.3.8", versions = { ver("1.0.0", "V8.3.9", RB) } }
    ok(it.cat.offered and it.cat.state == "update", "older: an update is offered")
    installed(l, U, "update offered")
    ok(l.lock == nil, "update offered: no line", l.lock)
    eq(U.byId["dp.inst"].label, "UPDATE", "update offered: UPDATE as before")
    -- older, held back: build, block, dep, revoked
    local function held(o, why, want, what)
        o.gv = "V8.3.8"
        local hl, hu, hit = panel(o)
        ok(hit.cat.offered == nil and hit.cat.why == why, what .. ": why " .. why, hit.cat.why)
        installed(hl, hu, what)
        eq(hl.lock, want, what .. ": the line is about the update")
        ok(hu.byId["dp.lock"].visible, what .. ": the line is shown")
    end
    held({ versions = { ver("1.0.0", "V8.3.6", OB), ver("0.9.0", "V8.3.5", OB) } }, "build",
        "Update 1.0.0 not offered: made for V8.3.6 (27253792); this game is V8.3.8 (27286658). It allows no other version.", "held back (build)")
    held({ policy = "block", versions = { ver("1.0.0", "V8.3.6", OB, { unverified = "allow" }) } }, "block",
        "Update 1.0.0 not offered: made for V8.3.6 (27253792); this game is V8.3.8 (27286658). The setting is Block.", "held back (block)")
    held({ versions = { ver("1.0.0", "V8.3.8", RB, { deps = { { id = "x.gone", version = ">=1.0.0" } } }) } }, "dep",
        "Update 1.0.0 not offered: a mod it needs can't be installed for this game.", "held back (dep)")
    held({ versions = { ver("1.0.0", "V8.3.8", RB) }, revoked = { revoked = { { id = "x.mine", version = "1.0.0", sha256 = string.rep("f", 64), reason = "bad", action = "disable" } } } },
        "revoked", "Update 1.0.0 not offered: it has been revoked.", "held back (revoked)")
    -- an older listed version with another reason: the line gives the named version's own
    held({ versions = { ver("1.0.0", "V8.3.6", OB), ver("0.8.0", "V8.3.8", RB, { deps = { { id = "x.gone", version = ">=1.0.0" } } }) } }, "dep",
        "Update 1.0.0 not offered: made for V8.3.6 (27253792); this game is V8.3.8 (27286658). It allows no other version.", "held back (older version's reason differs)")
    -- no game version and no needs in mod.json: never the catalog's
    l, U = panel{ deps = {}, versions = { ver("1.0.0", "V8.3.9", RB) } }
    ok(l.ver:find("For game", 1, true) == nil and l.ver:find("^0%.9%.0 ") ~= nil, "no game version in mod.json: no For game part", l.ver)
    ok(U.byId["dp.nh"].visible and U.byId["dp.nh.v"].text == "Nothing else" and not U.byId["dp.n1"].visible, "no needs in mod.json: Nothing else")
    -- not installed: the catalog's values and the line as before
    local pk = { pkg("mine", { folder = "Mine", displayName = "Mine", versions = { ver("0.8.0", "V8.3.6", OB) } }) }
    local cat = Catalog.model({ packages = pk }, nil, {}, "0.57.0", RB)
    for _, r in ipairs(cat) do r.runVersion, r.runBuild = "V8.3.8", RB end
    local d = data({}, pk)
    d.cat, d.rev = cat, cat
    local U2, m2 = new()
    m2:open(d, "en", SIZE)
    m2:switchTab("browse")
    U2.pick("f.for", 3)
    local lb = m2:panelLines(assert(m2:itemOf("c:x.mine"), "no item c:x.mine"))
    ok(lb.ver:find("^0%.8%.0 \u{B7} For game V8%.3%.6 \u{B7} ") ~= nil, "not installed: the catalog's version and game version", lb.ver)
    ok(lb.needs[1] and lb.needs[1].text:find("0.53.0 or later", 1, true) ~= nil, "not installed: the catalog's needs", lb.needs[1] and lb.needs[1].text)
    eq(lb.lock, "Not offered: made for V8.3.6 (27253792); this game is V8.3.8 (27286658). It doesn't allow running on another version.", "not installed: the Not offered line as before")
end

io.stdout:write(("manager_test: %d passed, %d failed\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
