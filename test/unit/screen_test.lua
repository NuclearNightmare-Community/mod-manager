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
do -- Story 6: the confirm and alert windows.
    local U = FakeUi.new()
    local v = Screen.new(U, S)
    v.data, v.size = ROWS, SIZE
    local cw = v:openConfirm("TURN OFF X? Y NEED IT.")
    eq(cw.id, "confirm", "the confirm window's id")
    ok(U.byId["confirm.text"].text == "TURN OFF X? Y NEED IT." and U.byId["confirm.ok"].label == "TURN OFF", "its text and TURN OFF")
    ok(U.byId["confirm.text"].place.screen == cw and U.byId["confirm.ok"].place.screen == cw, "both on the confirm window")
    local n = 0
    v.onConfirm = function() n = n + 1 end
    U.byId["confirm.ok"].onClick()
    eq(n, 1, "TURN OFF calls onConfirm")
    v:closeConfirm()
    ok(not U.open.confirm, "closeConfirm closes it")
    local creates = U.count("text.create")
    v:openConfirm(string.rep("x", 300))
    eq(U.count("text.create"), creates, "a second confirm creates nothing")
    eq(#U.byId["confirm.text"].text, 256, "a long text is cut at 256 (core never warns)")
    local aw = v:openAlert("NUCLEUS 1 WAS MADE FOR GAME V1. THIS GAME IS V2. MODS MAY NOT WORK UNTIL NUCLEUS IS UPDATED.")
    ok(aw.id == "alert" and U.byId["alert.text"].text:find("^NUCLEUS 1 WAS MADE") ~= nil, "the alert window and its text")
end

do -- v2 story 13: Configure's NUCLEUS line when core's compat floor refuses the need.
    local v = Screen.new(FakeUi.new(), S)
    local core = row{ folder = "Nucleus", name = "Nucleus", version = "0.36.0", state = "locked" }
    core.floor = "0.5.0"
    v.data, v.size = { core }, SIZE
    eq(v:configureLines(row{ folder = "Old", name = "Old", version = "1.0.0", need = ">=0.1.0" }).need,
        "NEEDS MADE FOR AN OLDER NUCLEUS: THIS MOD NEEDS AN UPDATE", "the floor refuses it")
end

do -- The Configure window: heading and three lines; created once; Close is core's.
    local U = FakeUi.new()
    local v = Screen.new(U, S)
    v.data, v.size = ROWS, SIZE
    local w = v:openConfigure(3, {})
    eq(w.id, "configure", "the Configure window's id")
    ok(U.byId["cfg.title"].text == "ModManagerFixture" and U.byId["cfg.title"].place.screen == w, "heading: the shown name")
    eq(U.byId["cfg.ver"].text, "VERSION 9.9.9", "VERSION line")
    eq(U.byId["cfg.need"].text, "NEEDS NUCLEUS 0.1.0 OR LATER · YOU HAVE 0.8.0", "NUCLEUS line: the need in words (v2 story 13)")
    eq(U.byId["cfg.build"].text, "GAME BUILD V0.0.0 1", "GAME BUILD line")
    eq(U.byId["cfg.scope"].text, "RUNS ON: HOST ONLY - ONLY THE HOST NEEDS IT; PLAYERS WHO JOIN DON'T", "story 12: RUNS ON line")
    ok(U.byId["cfg.none"].visible and U.byId["cfg.none"].text == "NO SETTINGS" and not U.byId["cfg.list"].visible, "no settings: NO SETTINGS, the list hidden")
    local creates = U.count("text.create")
    v:openConfigure(1, {})
    eq(U.count("text.create"), creates, "a second Configure creates nothing")
    ok(U.byId["cfg.title"].text == "Nucleus" and U.byId["cfg.need"].text == "NUCLEUS -" and U.byId["cfg.build"].text == "GAME BUILD V8.2.3 26601774", "Nucleus: NUCLEUS -")
    eq(U.byId["cfg.scope"].text, "RUNS ON: JUST YOU - WORKS ON ITS OWN, WHETHER YOU HOST OR JOIN", "story 12: Nucleus's RUNS ON line (client)")
    v:openConfigure(5, {})
    ok(U.byId["cfg.ver"].text == "VERSION UNMANAGED" and U.byId["cfg.need"].text == "NUCLEUS -" and U.byId["cfg.build"].text == "GAME BUILD -", "a pak-only mod: UNMANAGED, -, -")
    eq(U.byId["cfg.scope"].text, "RUNS ON: UNKNOWN - THIS MOD DOESN'T SAY WHERE IT RUNS", "story 12: a pak-only mod's RUNS ON line")
    eq(v:openConfigure(99, {}), nil, "no such row: nothing opens")
    -- the Configure window has no button of its own (BACK is core's)
    for id, el in pairs(U.byId) do
        if el.onClick then ok(false, "no button in a Configure without settings: " .. id) end
    end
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
    for k = 1, 3 do ok(U.byId["cfg.p" .. k].visible and U.byId["cfg.p" .. k].text == fx.st.lines[k], "problem line " .. k) end
    ok(not U.byId["cfg.p4"].visible, "unused problem lines hidden")
    eq(U.byId["cfg.list"].size.h, 1080 - Screen.CFG_RESERVE - 3 * Screen.PROBLEM_H, "the settings list leaves room for the problem lines")
    eq(U.byId["cfg.list"].size.w, 1920 - Screen.SIDE_RESERVE, "the settings list as wide as the main list")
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
    eq(shown(2), "sl", "int 1-9: a slider")
    ok(U.byId["s2.sl"].min == 1 and U.byId["s2.sl"].max == 9 and U.byId["s2.sl"].step == 1 and U.byId["s2.sl"].value == 1 and U.byId["s2.sl"].defaultValue == 1, "int slider: range, step 1, value, default")
    eq(shown(3), "sl", "number 0-1 step 0.1: a slider"); eq(U.byId["s3.sl"].step, 0.1, "its declared step")
    eq(shown(4), "ch", "enum: a choice")
    ok(table.concat(U.byId["s4.ch"].options, ",") == "one,two,three" and U.byId["s4.ch"].index == 2, "choice: the values, the current one selected")
    local rs5 = U.byId["s5.rs"]
    ok(rs5.image and rs5.image.icon == "restart" and rs5.tooltip == "APPLIES AFTER A RESTART" and rs5.dimmed == true, "restart setting: the restart mark (dimmed until pending)")
    ok(U.byId["s1.rs"].image == nil and U.byId["s1.rs"].tooltip == nil, "other settings: an empty spacer")
    eq(shown(6), "ro", "source: a text"); eq(U.byId["s6.ro"].text, "SET BY PRESETS", "SET BY PRESETS")
    eq(shown(7), "ro", "int without bounds: a text"); eq(U.byId["s7.ro"].text, "5", "its value")
    eq(U.byId["s7.lbl"].text, "free", "an empty label shows the key")
    eq(shown(8), "cb", "lobby bool: a checkbox")
    ok(U.byId["s8.cb"].enabled == false and U.byId["s8.cb"].tooltip == "CAN ONLY BE CHANGED IN A LOBBY", "lobby: disabled, its tooltip")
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
    -- the message line; new values with a pending restart: the mark undimmed
    v:setCfgMessage("NOT SAVED (write-failed)")
    ok(U.byId["cfg.msg"].visible and U.byId["cfg.msg"].text == "NOT SAVED (write-failed)", "Configure's message line")
    SET[5].pendingRestart = true; SET[5].saved = true
    v:fillSettings(SET)
    ok(not U.byId["s5.rs"].dimmed, "a pending restart setting: its mark undimmed")
    v:setConfigureProblems({ "A SETTING APPLIES AFTER A RESTART" })
    ok(U.byId["cfg.p1"].text == "A SETTING APPLIES AFTER A RESTART" and not U.byId["cfg.p2"].visible, "problem lines refreshed")
    eq(U.byId["cfg.list"].size.h, 1080 - Screen.CFG_RESERVE - Screen.PROBLEM_H, "the list grows back")
    -- another mod with fewer settings: rows past the count hidden; a mod with none: NO SETTINGS
    v:openConfigure(1, { SET[2] })
    ok(U.byId.s1.visible and not U.byId.s2.visible and not U.byId.s9.visible, "one setting: rows 2-9 hidden")
    ok(shown(1) == "sl" and not U.byId["cfg.msg"].visible, "row 1 now a slider; the message cleared on open")
    v:openConfigure(1, {})
    ok(U.byId["cfg.none"].visible and not U.byId["cfg.list"].visible, "none: NO SETTINGS")
    -- at most 64 settings, 8 problem lines
    local many, lines = {}, {}
    for i = 1, 70 do many[i] = { key = "k" .. i, type = "bool", value = false, label = "K" .. i, changeable = "anytime" } end
    for i = 1, 12 do lines[i] = "L" .. i end
    fx.st.lines = lines
    v:openConfigure(1, many)
    ok(U.byId.s64 ~= nil and U.byId.s65 == nil, "at most 64 setting rows")
    ok(U.byId["cfg.p8"].visible and U.byId["cfg.p9"] == nil, "at most 8 problem lines")
    ok(U.byId["cfg.list"].size.h >= Screen.CFG_LIST_MIN, "the list never below its minimum")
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
    eq(U.byId["rv.title"].text, "REVOKED MODS", "revoked: the title")
    eq(U.byId["rv.r1.name"].text, "Alpha", "revoked: row 1 name")
    eq(U.byId["rv.d1.why"].text, string.rep("x", 120), "revoked: the reason cut to 120 characters")
    eq(U.byId["rv.r1.upd"].label, "UPDATE TO 0.3.1", "revoked: UPDATE TO <fix>")
    eq(U.byId["rv.r2.upd"].visible, false, "revoked: no fix, no UPDATE TO")
    eq(U.byId["rv.r2.un"].visible, true, "revoked: UNINSTALL always")
    eq(U.byId["rv.d2.why"].text, "NO REASON GIVEN", "revoked: an empty reason")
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
io.stdout:write(("screen_test: %d passed, %d failed\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
