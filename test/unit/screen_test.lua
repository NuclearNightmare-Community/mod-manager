-- Unit tests for Scripts/screen.lua against a fake core.ui (test/unit/fakeui.lua): the dialogs (v2 story 9 moved the
-- main window to manager.lua, tested in manager_test.lua): story 6's confirm and alert windows, the Configure window
-- (its lines, problem lines and settings controls), v2 story 6's revoked window, and the pure helpers.
-- Run from the repo root:  texlua test/unit/screen_test.lua
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]test[/\\]unit[/\\][^/\\]+$") or "."
package.path = ROOT .. "/Scripts/?.lua;" .. ROOT .. "/test/unit/?.lua;" .. package.path
dofile(ROOT .. "/test/unit/nucleus_pkg.lua")(ROOT) -- v2 story 13: Configure's NUCLEUS line (rows.lua) needs core's pure modules
local Screen = require("screen")
local S = require("strings")
local FakeUi = require("fakeui")

local passed, failed = 0, 0
local function ok(cond, name, detail)
    if cond then passed = passed + 1 else failed = failed + 1; io.stdout:write("FAIL " .. name .. (detail ~= nil and (" -- " .. tostring(detail)) or "") .. "\n") end
end
local function eq(got, want, name) ok(got == want, name, "got " .. tostring(got) .. ", want " .. tostring(want)) end

local SIZE = { w = 1920, h = 1080 }
local function row(t)
    local r = { key = (t.folder or t.name):lower(), folder = t.folder, name = t.name, version = t.version, pakOnly = t.pakOnly or false,
        state = t.state or "off", settings = t.settings or false, need = t.need, build = t.build, paks = t.paks or {}, st = t.st,
        scope = t.scope }
    return r
end
local ROWS = {
    row{ folder = "Nucleus", name = "Nucleus", version = "0.8.0", state = "locked", build = "V8.2.3 26601774", paks = { "Nucleus.pak" }, scope = "client" },
    row{ folder = "ModManager", name = "Mod Manager", version = "0.1.0", state = "locked", need = ">=0.8.0", build = "V8.2.3 26601774", scope = "client" },
    row{ folder = "ModManagerFixture", name = "ModManagerFixture", version = "9.9.9", state = "off", settings = true, need = ">=0.1.0", build = "V0.0.0 1", scope = "host" },
    row{ folder = "ModManagerDriver", name = "ModManagerDriver", state = "on" },
    row{ name = "ModManagerPak", pakOnly = true, state = "on", paks = { "ModManagerPak_P.pak" }, scope = "unknown" },
}
-- Story 12: each row's expected scope icon key.
local SCOPES = { "client", "client", "host", "unknown", "unknown" }
do -- Story 6 and v2 story 23: the confirm (core's) and the alert window.
    local U = FakeUi.confirm(FakeUi.new())
    local v = Screen.new(U, S)
    v.data, v.size = ROWS, SIZE
    local main = U.screen.open{ id = "main", theme = "polar-night" }
    local got = {}
    v.onConfirm = function(a) got[#got + 1] = "ok" .. a end
    v.onConfirmCancel = function(a) got[#got + 1] = "cancel" .. a end
    ok(v:openConfirm("Turn off X?", "Y needs it.", 1, main), "the confirm opens")
    local d = U.dialog()
    ok(d and d.title == "Turn off X?" and d.text == "Y needs it." and d.confirm == "TURN OFF" and d.cancel == nil and d.screen == main,
        "v2 story 23: title, body, TURN OFF, core's CANCEL, over the window it was opened from")
    eq(U.count("text.create") + U.count("button.create"), 0, "v2 story 23: no window of its own")
    ok(U.accept() and got[1] == "ok1" and #got == 1, "TURN OFF calls onConfirm with the ask, and no cancel")
    for n, close in ipairs({ function() U.back("#confirm") end, function() U.back("main") end }) do
        v:openConfirm("Turn off X?", "Y needs it.", n + 1, main)
        close()
        eq(got[#got], "cancel" .. (n + 1), "v2 story 23: any other close is a cancel with the ask")
    end
    -- the window it was opened from is gone: the confirm still opens, over the title menu
    ok(v:openConfirm("Turn off X?", "Y needs it.", 4, main) and U.dialog().screen == nil, "v2 story 23: a closed window is not passed on")
    local okO, errO = v:openConfirm("Turn off Z?", "B.", 5)
    ok(okO == false and tostring(errO):find("already open", 1, true), "v2 story 23: a second confirm fails, the error comes back", tostring(errO))
    U.back("#confirm")
    U.failConfirm = true
    okO, errO = v:openConfirm("Turn off Z?", "B.", 6)
    ok(okO == false and tostring(errO):find("boom", 1, true) and not U.dialog(), "v2 story 23: a raising open is caught")
    U.failConfirm = false
    ok(Screen.confirm(FakeUi.new(), { title = "T?", text = "b" }) == false, "v2 story 23: a core without confirm: false, no raise")
    -- core's limits, in characters
    eq(Screen.fitTitle("Turn off X?"), "Turn off X?", "v2 story 23: a short title as it is")
    local long = Screen.fitTitle("Turn off " .. string.rep("é", 80) .. "?")
    ok(utf8.len(long) == 64 and long:sub(-4) == "…?" and long:find("^Turn off é"), "v2 story 23: a long title is 64 characters, ends in ?, no split character", long)
    eq(utf8.len(Screen.fitTitle(string.rep("x", 63) .. "?")), 64, "v2 story 23: exactly 64 stays")
    ok(utf8.len(Screen.fitTitle("Turn off \255\nX?")) ~= nil and not Screen.fitTitle("a\nb?"):find("\n"), "v2 story 23: bad bytes and newlines cleaned")
    ok(v:openConfirm("Turn off X?", string.rep("é", 500), 7) and utf8.len(U.dialog().text) == 400, "v2 story 23: the body is at most 400 characters")
    U.back("#confirm")
        local aw = v:openAlert{ outdated = false, have = { nucleus = "1.0.0", game = "V1" }, need = { state = "unknown", game = "V2" } }
    ok(aw.id == "alert" and U.byId["alert.heading"].text == "Nucleus isn't ready for this game version", "the alert window and its heading")
    -- UI design system story 4: the dialogs open in the polar-night theme and stay plain windows (no title)
    for _, id in ipairs({ "alert" }) do
        ok(U.themes[id] == "polar-night" and not U.titled[id], id .. ": nucleus, a plain window")
    end
end

do -- v2 story 29: the alert: heading, a table of old and new versions, message, OKAY, key hints (no BACK button).
    local U = FakeUi.new()
    local v = Screen.new(U, S)
    v.data, v.size = ROWS, SIZE
    local function text(id) return U.byId[id].text end
    local function cells(col) return text("alert." .. col .. 1) .. "|" .. text("alert." .. col .. 2) .. "|" .. text("alert." .. col .. 3) end
    local outdated = { outdated = true, have = { nucleus = "0.57.0", game = "V8.1.0" }, need = { state = "offered", nucleus = "0.58.0", game = "V8.3.8" } }
    local w = v:openAlert(outdated)
    eq(text("alert.heading"), "Nucleus is out of date", "offered: heading")
    eq(text("alert.message"), "Some mods may not work until you update Nucleus.", "offered: message")
    eq(cells("what"), " |Nucleus|Made for game", "the row labels")
    eq(cells("have"), "Installed|0.57.0|V8.1.0", "Installed")
    eq(cells("need"), "Needed|0.58.0|V8.3.8", "Needed")
    eq(U.byId["alert.ok"].label, "OKAY", "OKAY")
    eq(U.byId["alert.heading"].wrap, Screen.ALERT_WRAP, "the heading wraps at a fixed width")
    eq(U.byId["alert.message"].wrap, Screen.ALERT_WRAP, "the message wraps at a fixed width")
    ok(Screen.ALERT_WRAP < 960, "narrower than half the 1920-unit screen")
    ok(U.byId["alert.table"].place.screen == w and U.byId["alert.ok"].place.screen == w, "table and OKAY on the window")
    for _, col in ipairs({ "what", "have", "need" }) do
        local p = U.byId["alert." .. col]
        ok(p.kind == "panel" and p.layout == "vertical" and p.place.row == U.byId["alert.table"].handle, col .. ": a column in the row")
    end
    local hb = U.byId["alert.hints"]
    ok(hb.back == true and #hb.items == 0, "the hint bar with back = true: core draws no BACK button")
    eq(U.focused, "alert.ok", "OKAY holds focus")
    ok(U.themes.alert == "polar-night" and not U.titled.alert, "polar night, no title")
    -- not ready: none out, unknown, builds, missing values
    local creates = U.count("text.create")
    v:fillAlert{ outdated = false, have = { nucleus = "0.58.0", game = "V8.3.8", build = "1" }, need = { state = "none", game = "V8.3.8", build = "2" } }
    eq(text("alert.heading"), "Nucleus isn't ready for this game version", "none: heading")
    eq(text("alert.message"), "Some mods may not work until Nucleus is updated.", "none: message")
    eq(cells("have"), "Installed|0.58.0|V8.3.8 (build 1)", "a build with the version")
    eq(cells("need"), "Needed|Not out yet|V8.3.8 (build 2)", "Not out yet")
    v:fillAlert{ outdated = false, have = {}, need = { state = "unknown" } }
    eq(cells("have"), "Installed|Unknown|Unknown", "missing values")
    eq(cells("need"), "Needed|Unknown|Unknown", "Unknown")
    eq(U.count("text.create"), creates, "filling creates nothing")
    v:closeAlert()
    ok(not v:isAlertOpen(), "closeAlert")
    U.focused = nil
    v:openAlert(outdated)
    eq(U.count("text.create"), creates, "a second alert creates nothing")
    eq(cells("need"), "Needed|0.58.0|V8.3.8", "and shows the new content")
    eq(U.focused, "alert.ok", "OKAY holds focus again")
    U.click("alert.ok")
    ok(not U.open.alert, "OKAY without a callback closes it")
    v:openAlert(outdated)
    local n = 0
    v.onAlertOk = function() n = n + 1 end
    U.click("alert.ok")
    ok(n == 1 and U.open.alert, "OKAY calls onAlertOk")
    U.back("alert")
    ok(not U.open.alert, "Back closes it")
end

do -- UI design system story 4 (MM 7): the Configure panel: titled with the mod's name under CONFIGURE, 900 x 660, the
    -- nucleus theme; no detail or problem lines; NO SETTINGS; the note line; the key hints; created once.
    local U = FakeUi.new()
    local v = Screen.new(U, S)
    v.data, v.size = ROWS, SIZE
    local w = v:openConfigure(3, {})
    eq(w.id, "configure", "the Configure window's id")
    local o = U.calls[1].args[1]
    ok(U.calls[1].name == "screen.open" and o.theme == "polar-night" and o.title == "ModManagerFixture" and o.eyebrow == "CONFIGURE"
        and o.size.w == 900 and o.size.h == 660, "a 900 x 660 nucleus panel titled with the mod's name under CONFIGURE")
    ok(type(o.actions.x) == "function" and type(o.actions.y) == "function", "X and Y: RESET ALL and RESET ROW")
    for _, id in ipairs({ "cfg.title", "cfg.ver", "cfg.need", "cfg.build", "cfg.scope", "cfg.p1" }) do ok(U.byId[id] == nil, "no " .. id .. " (the details panel's)") end
    ok(U.byId["cfg.none"].visible and U.byId["cfg.none"].text == "No settings" and not U.byId["cfg.list"].visible, "no settings: NO SETTINGS, the list hidden")
    ok(U.byId["cfg.note"].visible and U.byId["cfg.note"].text == "Changes apply at once." and U.byId["cfg.note"].style.font == "meta"
        and U.byId["cfg.note"].place.corner == "bottom-left" and not U.byId["cfg.msg"].visible, "the note line (meta), under the list")
    local hb = U.byId["cfg.hints"]
    local hs = {}
    for _, x in ipairs(hb.items) do hs[#hs + 1] = x.key .. "=" .. x.label end
    ok(hb.back == true and hb.place.screen == w and table.concat(hs, ",") == "a=CHANGE,y=RESET ROW,x=RESET ALL", "the hints: A CHANGE, Y RESET ROW, X RESET ALL, B BACK", table.concat(hs, ","))
    -- no settings: Y and X do nothing
    local got = {}
    v.onSetting = function(i, val) got[#got + 1] = i .. "=" .. tostring(val) end
    ok(U.key("y") and U.key("x") and #got == 0, "no settings: Y and X set nothing")
    local creates = U.count("text.create")
    U.back("configure")
    v:openConfigure(1, {})
    eq(U.count("text.create"), creates, "a second Configure creates nothing")
    eq(U.titles.configure.title, "Nucleus", "the title follows the mod (a fresh open)")
    v:openConfigure(5, {})
    eq(v:openConfigure(99, {}), nil, "no such row: nothing opens")
    -- a long name: the title cut to 64 bytes; a nameless row: its folder
    U.back("configure")
    v.data = { row{ folder = "Longish", name = string.rep("\u{e9}", 45) }, row{ folder = "Bare", name = "" } }
    v:openConfigure(1, {})
    ok(#U.titles.configure.title <= 64 and #U.titles.configure.title == 64 and utf8.len(U.titles.configure.title) == 32, "a long name: the title cut to 64 bytes on a character boundary")
    U.back("configure")
    v:openConfigure(2, {})
    eq(U.titles.configure.title, "Bare", "no name: the folder")
    eq(Screen.cfgTitle({ name = string.rep("A", 90) }), string.rep("A", 64), "a 90-character name: 64 bytes")
end

do -- Story 17: a choice shows core's label for the value (labels[value]), else its value in Title Case.
    local U = FakeUi.new()
    local v = Screen.new(U, S)
    local fx = row{ folder = "ModManagerFixture", name = "ModManagerFixture", version = "9.9.9", settings = true }
    v.data, v.size = { fx }, SIZE
    local function opts(labels, values)
        local s = { { key = "t", type = "enum", value = values[1], default = values[1], values = values, labels = labels, label = "Theme", changeable = "anytime" } }
        v:openConfigure(1, s)
        return table.concat(U.byId["s1.ch"].options, "|")
    end
    eq(opts({ auto = "Auto", ["polar-night"] = "Polar Night" }, { "auto", "polar-night", "midnight" }), "Auto|Polar Night|Midnight", "story 17: a label is used, a value without one is in Title Case")
    eq(opts({ ["polar-night"] = "Polar Night" }, { "polar-night" }), "Polar Night", "story 17: labels[value]")
    eq(opts(nil, { "polar-night" }), "Polar-night", "story 17: no labels: the value in Title Case")
    eq(opts({ a = 5, b = "", c = "  ", d = true }, { "a", "b", "c", "d" }), "A|B|C|D", "story 17: a non-string or empty label falls back")
    eq(opts({ a = "X\1Y" }, { "a" }), "X Y", "story 17: control characters in a label are spaces")
    eq(opts({ a = string.rep("z", 65) }, { "a" }), "A", "story 17: a 65-byte label falls back to the value in Title Case")
    eq(opts({ a = string.rep("z", 64) }, { "a" }), string.rep("z", 64), "story 17: a 64-byte label is used")
    eq(opts("not a table", { "a" }), "A", "story 17: labels that is not a table is ignored")
end

do -- Story 6: Configure's problem lines and settings controls.
    local U = FakeUi.new()
    local v = Screen.new(U, S)
    local fx = row{ folder = "ModManagerFixture", name = "ModManagerFixture", version = "9.9.9", settings = true,
        st = { kinds = { "build", "dep" }, lines = { "MADE FOR GAME V0.0.0 (BUILD 1). THIS GAME: V8.2.3 (BUILD -).", "NEEDS a.b (NOT INSTALLED)", "NEEDS Mod Manager Base >=2.0.0 (INSTALLED: 1.0.0)" } } }
    v.data, v.size = { fx }, SIZE
    local SET = {
        { key = "flag", type = "bool", value = false, default = false, label = "Flag", help = "A test\nswitch.", changeable = "anytime" },
        { key = "example", type = "int", value = 1, default = 1, min = 1, max = 9, label = "Example", changeable = "anytime" },
        { key = "ratio", type = "number", value = 0.5, default = 0.5, min = 0, max = 1, step = 0.1, label = "Ratio", changeable = "anytime" },
        { key = "mode", type = "enum", value = "two", default = "one", values = { "one", "two", "three" }, label = "Mode", changeable = "anytime" },
        { key = "later", type = "bool", value = false, default = false, label = "Restart flag", changeable = "restart", restart = true, pendingRestart = false },
        { key = "preset", type = "number", label = "Preset value", source = "presets", readOnly = true, changeable = "anytime" },
        { key = "free", type = "int", value = 5, default = 5, label = "", changeable = "anytime" },
        { key = "lob", type = "bool", value = true, default = true, label = "Lobby\1thing", changeable = "lobby" },
        { key = "many", type = "int", value = 0, default = 0, min = 0, max = 20001, label = "Many", changeable = "anytime" },
    }
    local w = v:openConfigure(1, SET)
    ok(U.byId["cfg.p1"] == nil, "story 4: no problem lines (the details panel's)")
    eq(U.byId["cfg.list"].size.w, 852, "story 4: the settings list the body's width (900 - 2 x 24)")
    eq(U.byId["cfg.list"].size.h, 660 - 48 - 52 - Screen.CFG_NOTE_H, "story 4: the body's height less the note line")
    ok(U.byId["cfg.list"].place.absolute and U.byId["cfg.list"].place.absolute.x == 0 and U.byId["cfg.list"].place.absolute.y == 0, "story 4: at the body's top left")
    eq(type(U.byId["cfg.list"].onFocus), "function", "story 4: the list tracks the focused setting")
    ok(U.byId["cfg.list"].visible and not U.byId["cfg.none"].visible, "settings: the list, no NO SETTINGS")
    eq(U.byId["cfg.list"].place.screen, w, "the list on the Configure window")
    local function shown(i)
        local out = {}
        for _, k in ipairs({ "cb", "ch", "sl", "ro" }) do if U.byId["s" .. i .. "." .. k].visible then out[#out + 1] = k end end
        return table.concat(out, ",")
    end
    eq(shown(1), "cb", "bool: a checkbox"); eq(U.byId["s1.cb"].checked, false, "bool: its value")
    eq(U.byId["s1.lbl"].text, "Flag", "label"); eq(U.byId["s1.lbl"].tooltip, "A test switch.", "help as the label's tooltip (control characters as spaces)")
    eq(U.byId["s1.lbl"].place.fill, 3, "label fill 3"); eq(U.byId["s1.cb"].place.fill, 2, "control fill 2")
    eq(U.byId["s1.lbl"].style.font, "heading", "story 4: the label rowTitle")
    -- story 4: the custom marker: first in the row, 8 units, tinted custom; drawn only while the value differs
    local first
    for _, c in ipairs(U.calls) do if c.name:find("%.create$") and c.args[1].place and c.args[1].place.row == U.byId.s4.handle then first = c.args[1].id break end end
    eq(first, "s4.mk", "story 4: the marker first in the row")
    ok(U.byId["s4.mk"].size == 8 and U.byId["s4.mk"].style.tint == Screen.CUSTOM, "story 4: an 8-unit marker, tinted custom")
    ok(U.byId["s4.mk"].image and U.byId["s4.mk"].image.file == "img/custom.png", "story 4: Mode (two, default one): the marker")
    ok(U.byId["s1.mk"].image == nil and U.byId["s1.mk"].visible, "story 4: Flag at its default: no dot, the cell keeps its size")
    ok(U.byId["s6.mk"].image == nil and U.byId["s7.mk"].image == nil, "story 4: read-only and at-default settings: no dot")
    eq(shown(2), "sl", "int 1-9: a slider")
    ok(U.byId["s2.sl"].min == 1 and U.byId["s2.sl"].max == 9 and U.byId["s2.sl"].step == 1 and U.byId["s2.sl"].value == 1 and U.byId["s2.sl"].defaultValue == 1, "int slider: range, step 1, value, default")
    eq(shown(3), "sl", "number 0-1 step 0.1: a slider"); eq(U.byId["s3.sl"].step, 0.1, "its declared step")
    eq(shown(4), "ch", "enum: a choice")
    ok(table.concat(U.byId["s4.ch"].options, ",") == "One,Two,Three" and U.byId["s4.ch"].index == 2, "choice: the values, the current one selected")
    local rs5 = U.byId["s5.rs"]
    ok(rs5.image and rs5.image.icon == "restart" and rs5.tooltip == "Applies after a restart" and rs5.dimmed == true, "restart setting: the restart mark (dimmed until pending)")
    ok(U.byId["s1.rs"].image == nil and U.byId["s1.rs"].tooltip == nil, "other settings: an empty spacer")
    eq(shown(6), "ro", "source: a text"); eq(U.byId["s6.ro"].text, "Set by presets", "Set by presets")
    eq(shown(7), "ro", "int without bounds: a text"); eq(U.byId["s7.ro"].text, "5", "its value")
    eq(U.byId["s7.lbl"].text, "free", "an empty label shows the key")
    eq(shown(8), "cb", "lobby bool: a checkbox")
    ok(U.byId["s8.cb"].enabled == false and U.byId["s8.cb"].tooltip == "Can only be changed in a lobby", "lobby: disabled, its tooltip")
    eq(U.byId["s8.lbl"].text, "Lobby thing", "a control character in a label is a space")
    eq(shown(9), "ro", "over 10,000 steps: a text")
    -- callbacks: index and value; Default on a slider is the declared default
    local got = {}
    v.onSetting = function(i, val) got[#got + 1] = i .. "=" .. tostring(val) end
    U.toggle("s1.cb"); U.pick("s4.ch", 3); U.slide("s2.sl", 7); U.slide("s3.sl", nil)
    U.slide("s2.sl", 7.0)
    eq(table.concat(got, " "), "1=true 4=three 2=7 3=0.5", "onSetting: bool, enum (the value, not the shown text), int, Default -> the declared default")
    ok(math.type(tonumber(got[3]:match("=(.*)"))) == "integer", "an int slider's value is an integer")
    eq(U.toggle("s8.cb"), false, "a lobby setting takes no click")
    -- setControl puts a control back without a callback
    got = {}
    v:setControl(1, false); v:setControl(4, "two"); v:setControl(2, 1)
    ok(#got == 0 and U.byId["s1.cb"].checked == false and U.byId["s4.ch"].index == 2 and U.byId["s2.sl"].value == 1, "setControl: back, no callback")
    -- the message line in the note's place; new values with a pending restart: the mark undimmed
    v:setCfgMessage("Not saved (write-failed)")
    ok(U.byId["cfg.msg"].visible and U.byId["cfg.msg"].text == "Not saved (write-failed)" and not U.byId["cfg.note"].visible, "NOT SAVED in the note's place")
    v:setCfgMessage(nil)
    ok(not U.byId["cfg.msg"].visible and U.byId["cfg.note"].visible, "the note back")
    SET[5].pendingRestart = true; SET[5].saved = true
    v:fillSettings(SET)
    ok(not U.byId["s5.rs"].dimmed, "a pending restart setting: its mark undimmed")
    ok(U.byId["s5.mk"].image and U.byId["s5.mk"].image.file == "img/custom.png", "story 4: a restart setting saved off its default: the marker")
    -- story 4: RESET ROW (Y) on the focused setting; nothing for a setting at its default, read-only, lobby-only, without
    -- a default or with a text control; RESET ALL (X): every setting that differs, no confirm
    got = {}
    U.setFocus("configure", "s4.ch")
    eq(v.cfgFocus, 4, "the focused setting tracked (onFocus)")
    ok(U.key("y"), "Y")
    eq(table.concat(got, " "), "4=one", "RESET ROW: Mode back to its default, through onSetting")
    for _, c in ipairs({ { "s1.cb", "at its default" }, { "s8.cb", "lobby" } }) do
        got = {}
        U.setFocus("configure", c[1])
        U.key("y")
        eq(#got, 0, "RESET ROW: nothing for a setting " .. c[2])
    end
    SET[8].value = false -- a lobby setting off its default
    SET[6].value = 3     -- a read-only one (no default)
    v:fillSettings(SET)
    got = {}
    U.setFocus("configure", "s8.cb"); U.key("y")
    U.setFocus("configure", "s6.ro"); U.key("y")
    eq(#got, 0, "RESET ROW: nothing for a lobby or read-only setting")
    ok(U.byId["s8.mk"].image ~= nil, "a lobby setting off its default still shows the marker")
    got = {}
    U.key("x")
    eq(table.concat(got, " "), "4=one 5=false", "RESET ALL: Mode and the restart flag (saved true), nothing else")
    U.hintClick("x")
    eq(#got, 4, "the X hint's click is RESET ALL too")
    -- a reset set through: the marker goes on the next fill
    SET[4].value = "one"; SET[5].saved = nil; SET[5].pendingRestart = false
    v:fillSettings(SET)
    ok(U.byId["s4.mk"].image == nil and U.byId["s5.mk"].image == nil, "at the default again: the marker gone")
    ok(Screen.resettable({ type = "int", value = 2, default = 1, min = 0, max = 5, changeable = "anytime" }) and not Screen.resettable({ type = "int", value = 2, min = 0, max = 5 }),
        "resettable: needs a default")
    ok(not Screen.resettable({ type = "int", value = 5, default = 1, changeable = "anytime" }), "resettable: not a text control (no bounds)")
    -- another mod with fewer settings: rows past the count hidden; a mod with none: NO SETTINGS
    v:setCfgMessage("NOT SAVED (x)")
    v:openConfigure(1, { SET[2] })
    ok(U.byId.s1.visible and not U.byId.s2.visible and not U.byId.s9.visible, "one setting: rows 2-9 hidden")
    ok(shown(1) == "sl" and not U.byId["cfg.msg"].visible and U.byId["cfg.note"].visible, "row 1 now a slider; the message cleared on open")
    eq(v.cfgFocus, nil, "a fresh open forgets the focused setting")
    v:openConfigure(1, {})
    ok(U.byId["cfg.none"].visible and not U.byId["cfg.list"].visible, "none: NO SETTINGS")
    -- at most 64 settings
    local many = {}
    for i = 1, 70 do many[i] = { key = "k" .. i, type = "bool", value = true, default = false, label = "K" .. i, changeable = "anytime" } end
    v:openConfigure(1, many)
    ok(U.byId.s64 ~= nil and U.byId.s65 == nil, "at most 64 setting rows")
    got = {}
    U.key("x")
    eq(#got, 64, "RESET ALL: at most the 64 shown")
end

do -- toggleKind and controlOf (pure).
    eq(Screen.toggleKind({ state = "locked", paks = { "x" } }), "lock", "locked: the lock")
    eq(Screen.toggleKind({ state = "on", pakOnly = true, paks = { "x" } }), "fixed", "pak-only: fixed")
    eq(Screen.toggleKind({ state = "on", folder = "F", paks = { "F_P.pak" } }), "fixed", "folder with a joined pak: fixed")
    eq(Screen.toggleKind({ state = "off", folder = "F", paks = {} }), "box", "folder: a box")
    eq((Screen.controlOf({ type = "int", min = 0, max = 10000 })), "sl", "10,000 steps: a slider")
    eq((Screen.controlOf({ type = "int", min = 0, max = 10001 })), "ro", "10,001 steps: a text")
    eq(select(2, Screen.controlOf({ type = "number", min = 0, max = 2 })), 0.02, "number without step: (max-min)/100")
    eq((Screen.controlOf({ type = "number", min = 1, max = 1 })), "ro", "min = max: a text")
    eq((Screen.controlOf({ type = "enum", values = {} })), "ro", "enum without values: a text")
    eq((Screen.controlOf({ type = "bool", readOnly = true })), "ro", "readOnly: a text")
    eq(Screen.clean("a\tb" .. string.rep("x", 100), 10), "a bx" .. string.rep("x", 6), "clean: controls as spaces, cut")
    eq(Screen.cut("ab\226\130\172", 4), "ab", "cut on a UTF-8 boundary")
end

do -- v2 story 6: the revoked window: rows, UPDATE TO only with a fix, the reason cut to 120 characters, refill.
    local U = FakeUi.new()
    local v = Screen.new(U, S)
    local long = string.rep("x", 130)
    local list = { { id = "x.a", name = "Alpha", version = "0.4.0", reason = long, fix = "0.3.1" },
        { id = "x.b", name = "Bravo", version = "1.0.0", reason = "", fix = nil } }
    local w = v:openRevoked(list)
    eq(w.id, "revoked", "revoked: the window's id")
    eq(U.byId["rv.title"].text, "Revoked Mods", "revoked: the title")
    eq(U.byId["rv.r1.name"].text, "Alpha", "revoked: row 1 name")
    eq(U.byId["rv.d1.why"].text, string.rep("x", 120), "revoked: the reason cut to 120 characters")
    eq(U.byId["rv.r1.upd"].label, "UPDATE TO 0.3.1", "revoked: UPDATE TO <fix>")
    eq(U.byId["rv.r2.upd"].visible, false, "revoked: no fix, no UPDATE TO")
    eq(U.byId["rv.r2.un"].visible, true, "revoked: UNINSTALL always")
    eq(U.byId["rv.d2.why"].text, "No reason given", "revoked: an empty reason")
    for _, id in ipairs({ "rv.r1.upd", "rv.r1.un", "rv.r2.un" }) do eq(U.byId[id].kind, "button", id .. ": one of core's buttons (focusable: the keys and a gamepad)") end
    local got = {}
    v.onRevokedUpdate = function(id) got[#got + 1] = "upd:" .. id end
    v.onRevokedUninstall = function(id) got[#got + 1] = "un:" .. id end
    U.click("rv.r1.upd"); U.click("rv.r2.un")
    eq(table.concat(got, ","), "upd:x.a,un:x.b", "revoked: clicks give the row's id")
    v:fillRevoked({ list[2] })
    eq(U.byId["rv.r2"].visible, false, "revoked: a refill hides rows past the count")
    eq(U.byId["rv.r1.name"].text, "Bravo", "revoked: row 1 now Bravo")
    eq(U.byId["rv.r1.upd"].visible, false, "revoked: Bravo has no fix")
    v:setRevokedMessage("HELLO")
    ok(U.byId["rv.msg"].visible and U.byId["rv.msg"].text == "HELLO", "revoked: the message line")
    U.back("revoked")
    eq(v:isRevokedOpen(), false, "revoked: BACK (LATER) closes it")
end
do -- Game update V8.3.3 story 57: the ask window (RUN IT / KEEP IT OFF), both buttons bound to the ask
    local U = FakeUi.new()
    local v = Screen.new(U, S)
    local pending, got = 1, {}
    v.checkAsk = function(a) return a == pending end
    v.onAsk = function(answer, a) got[#got + 1] = answer .. a end
    v:openAsk("X was made for Y.", 1)
    ok(U.open.ask, "ask: the window opens")
    eq(U.byId["ask.run"].label, "RUN IT", "ask: RUN IT"); eq(U.byId["ask.off"].label, "KEEP IT OFF", "ask: KEEP IT OFF")
    ok(U.click("ask.run") and U.click("ask.off") and got[1] == "run1" and got[2] == "off1", "ask: both answer with the ask number")
    pending = 2
    ok(not U.click("ask.run") and not U.click("ask.off"), "ask: a gone ask is refused"); eq(#got, 2, "ask: nothing ran")
    v:openAsk("Z", 2)
    ok(U.click("ask.off") and got[3] == "off2" and U.byId["ask.text"].text == "Z", "ask: the next ask rebinds")
    v:closeAsk()
    ok(not U.open.ask, "ask: closed")
    v:openAsk(string.rep("x", 400), 3)
    ok(#U.byId["ask.text"].text <= Screen.MAX_TEXT, "ask: the text is cut to core's cap")
end

do -- Game update V8.3.3 story 58: the forget confirm (core's, v2 story 23)
    local U = FakeUi.confirm(FakeUi.new())
    local v = Screen.new(U, S)
    local got = {}
    v.onForget = function(a) got[#got + 1] = "ok" .. a end
    v.onForgetCancel = function(a) got[#got + 1] = "cancel" .. a end
    ok(v:openForget("Forget your answer for X?", "You are asked about it again.", 1), "forget: the confirm opens")
    local d = U.dialog()
    ok(d.title == "Forget your answer for X?" and d.text == "You are asked about it again." and d.confirm == "FORGET", "forget: title, body, FORGET")
    U.accept()
    eq(table.concat(got, ","), "ok1", "forget: the action carries the ask number")
    v:openForget("Z?", "B.", 2); U.back("#confirm")
    eq(table.concat(got, ","), "ok1,cancel2", "forget: a cancel carries its own")
end

do -- Story 27 (bound actions): the revoked window's buttons are bound to the mod id the row was filled for.
    local U = FakeUi.new()
    local v = Screen.new(U, S)
    local list = { { id = "x.a", name = "Alpha", version = "0.4.0", reason = "r", fix = "0.3.1" }, { id = "x.b", name = "Bravo", version = "1.0.0", reason = "r" } }
    v:openRevoked(list)
    eq(U.byId["rv.r1.upd"].target, "x.a", "story 27: UPDATE TO is bound to the row's mod id")
    eq(U.byId["rv.r1.un"].target, "x.a", "story 27: UNINSTALL is bound to it too")
    eq(U.byId["rv.r2.un"].target, "x.b", "story 27: row 2's own id")
    ok(type(U.byId["rv.r1.un"].check) == "function", "story 27: a check function")
    local got = {}
    v.onRevokedUpdate = function(id) got[#got + 1] = "upd:" .. id end
    v.onRevokedUninstall = function(id) got[#got + 1] = "un:" .. id end
    U.click("rv.r1.upd"); U.click("rv.r2.un")
    eq(table.concat(got, ","), "upd:x.a,un:x.b", "story 27: a matching click acts on the bound id")
    eq(#U.refused, 0, "story 27: nothing refused")
    -- the list under the window changed without the rows being refilled yet: the click is refused, nothing runs
    got = {}
    v.revList = { list[2] }
    ok(not U.click("rv.r1.un"), "story 27: a stale click on row 1 is refused")
    ok(not U.click("rv.r2.un"), "story 27: a click on a row past the list is refused")
    eq(#got, 0, "story 27: nothing ran")
    eq(#U.refused, 2, "story 27: two refusals")
    -- a refill rebinds the slot
    v:fillRevoked({ list[2] })
    eq(U.byId["rv.r1.un"].target, "x.b", "story 27: after a refill row 1 is bound to Bravo")
    eq(U.byId["rv.r1.upd"].target, "x.b", "story 27: UPDATE TO too")
    U.click("rv.r1.un")
    eq(table.concat(got, ","), "un:x.b", "story 27: and acts on it")
    eq(#U.refused, 2, "story 27: no new refusal")
end
do -- Story 26 (bound actions): Configure's controls act for the mod it was opened for.
    local U = FakeUi.new()
    local v = Screen.new(U, S)
    local fx = row{ folder = "ModManagerFixture", name = "ModManagerFixture", version = "9.9.9", settings = true }
    v.data, v.size = { fx }, SIZE
    local SET = {
        { key = "flag", type = "bool", value = false, default = false, label = "Flag", changeable = "anytime" },
        { key = "mode", type = "enum", value = "two", default = "one", values = { "one", "two", "three" }, label = "Mode", changeable = "anytime" },
        { key = "example", type = "int", value = 1, default = 1, min = 1, max = 9, label = "Example", changeable = "anytime" },
    }
    v:openConfigure(1, SET)
    eq(U.byId["s1.cb"].target, "modmanagerfixture", "story 26: the checkbox is bound to the mod Configure was opened for")
    ok(type(U.byId["s1.cb"].check) == "function", "story 26: with a check")
    local got = {}
    v.onSetting = function(i, val, key) got[#got + 1] = i .. "=" .. tostring(val) .. "@" .. tostring(key) end
    local open = true
    v.onCfgStill = function(key) return open and key == "modmanagerfixture" end
    U.toggle("s1.cb"); U.pick("s2.ch", 3); U.slide("s3.sl", 7)
    eq(table.concat(got, " "), "1=true@modmanagerfixture 2=three@modmanagerfixture 3=7@modmanagerfixture", "story 26: every control passes the bound key to onSetting")
    eq(#U.refused, 0, "story 26: nothing refused while Configure still shows its mod")
    got = {}
    open = false
    eq(U.toggle("s1.cb"), false, "story 26: a checkbox click after Configure changed is refused")
    eq(#got, 0, "story 26: nothing reached onSetting")
    eq(U.refused[1].id .. "|" .. U.refused[1].target, "s1.cb|modmanagerfixture", "story 26: the refusal names the control and its mod")
    -- a check that raises refuses; a row key core cannot bind (too long) leaves the control unbound
    v.onCfgStill = function() error("boom") end
    eq(U.toggle("s1.cb"), false, "story 26: a raising check refuses")
    v:setControl(1, false)
    local long = row{ folder = "Long", name = "Long", settings = true }
    long.key = string.rep("k", 129)
    v.data[2] = long
    v:openConfigure(2, SET)
    eq(U.byId["s1.cb"].target, nil, "story 26: a key over 128 bytes leaves the checkbox unbound")
end

do -- UI design system story 39 (one keyboard map): Configure's Delete (RESET ROW) and Shift+Delete (RESET ALL): window
    -- actions, hint chips, and the items greyed (never hidden) while there is nothing to reset.
    local U = FakeUi.new()
    local v = Screen.new(U, S)
    local fx = row{ folder = "KbFixture", name = "KbFixture", version = "1.0.0", settings = true }
    v.data, v.size = { fx }, SIZE
    local SET = {
        { key = "flag", type = "bool", value = true, default = false, label = "Flag", changeable = "anytime" },
        { key = "example", type = "int", value = 1, default = 1, min = 1, max = 9, label = "Example", changeable = "anytime" },
    }
    local got = {}
    v.onSetting = function(i, val) got[#got + 1] = i .. "=" .. tostring(val) end
    v:openConfigure(1, SET)
    local a = U.actions.configure
    ok(type(a.resetRow) == "function" and type(a.resetTab) == "function" and type(a.x) == "function" and type(a.y) == "function",
        "39: Configure's actions: resetRow and resetTab (Delete, Shift+Delete) beside the pad's x and y")
    local function items() return U.hints.items(U.byId["cfg.hints"].handle) end
    local function sum() local o = {} for _, x in ipairs(items()) do o[#o + 1] = x.key .. ":" .. tostring(x.kb) .. ":" .. tostring(x.disabled == true) end return table.concat(o, ",") end
    -- nothing focused: RESET ROW greyed, RESET ALL enabled (one setting differs)
    eq(sum(), "a:nil:false,y:del:true,x:shiftdel:false", "39: no setting focused: RESET ROW greyed, RESET ALL enabled; Del and Shift+Del chips")
    ok(U.hintClick("y") == false and #got == 0, "39: a click on the greyed RESET ROW runs nothing")
    -- the custom setting focused: RESET ROW enabled
    v:onSettingFocus({ id = "s1" })
    eq(sum(), "a:nil:false,y:del:false,x:shiftdel:false", "39: the custom setting focused: RESET ROW enabled")
    ok(U.key("resetRow") and got[#got] == "1=false", "39 DEL: Delete resets the focused setting", got[#got])
    -- a setting at its default focused: greyed again
    v:onSettingFocus({ id = "s2" })
    eq(sum(), "a:nil:false,y:del:true,x:shiftdel:false", "39: a setting at its default focused: RESET ROW greyed")
    local n0 = #got
    ok(U.key("resetRow") and #got == n0, "39 DEL: nothing to reset: the key sets nothing")
    -- Shift+Delete: every custom setting
    ok(U.key("resetTab") and got[#got] == "1=false", "39 SHIFTDEL: RESET ALL resets every custom setting", got[#got])
    -- nothing custom left: both greyed after the values come back
    SET[1].value = false
    v:fillSettings(SET)
    eq(sum(), "a:nil:false,y:del:true,x:shiftdel:true", "39: nothing custom: both reset items greyed, still shown")
    ok(U.hintClick("x") == false, "39: a click on the greyed RESET ALL runs nothing")
end

io.stdout:write(("screen_test: %d passed, %d failed\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
