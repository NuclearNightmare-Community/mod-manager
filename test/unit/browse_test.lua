-- Unit tests for Scripts/browse.lua against a fake core.ui (test/unit/fakeui.lua): the install (and update) and
-- uninstall confirms (v2 stories 5 and 6, core's confirm since story 23): their texts, ALSO INSTALLS
-- with at most 8 lines and AND <n> MORE within core's limits, the size, the button's label (INSTALL or UPDATE), a
-- cancel, the deferred clicks.
-- Run from the repo root:  texlua test/unit/browse_test.lua
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]test[/\\]unit[/\\][^/\\]+$") or "."
package.path = ROOT .. "/Scripts/?.lua;" .. ROOT .. "/test/unit/?.lua;" .. package.path
dofile(ROOT .. "/test/unit/nucleus_pkg.lua")(ROOT)
local Browse = require("browse")
local S = require("strings")
local FakeUi = require("fakeui")

local passed, failed = 0, 0
local function ok(cond, name, detail)
    if cond then passed = passed + 1 else failed = failed + 1; io.stdout:write("FAIL " .. name .. (detail ~= nil and (" -- " .. tostring(detail)) or "") .. "\n") end
end
local function eq(got, want, name) ok(got == want, name, "got " .. tostring(got) .. ", want " .. tostring(want)) end

local Screen = require("screen")
local function new()
    local U = FakeUi.confirm(FakeUi.new())
    return U, Browse.new(U, S)
end

do -- The install confirm (v2 story 23: core's): title, the body, the button's label, the deferred click, the cancel.
    local U, b = new()
    local rv = U.screen.open{ id = "revoked", theme = "polar-night" }
    local spec = { title = "Install X 1.0.0?", also = { "A 1.0.0 (new)", "B 2.0.0 (update from 1.0.0)" }, size = "Download 9 KB", ask = 1, screen = rv }
    ok(b:openInstall(spec), "the confirm opens")
    local d = U.dialog()
    eq(d.title, "Install X 1.0.0?", "the title")
    eq(d.text, "Also installs:\nA 1.0.0 (new)\nB 2.0.0 (update from 1.0.0)\n\nDownload 9 KB", "the body: the lines, the size")
    eq(d.confirm, "INSTALL", "INSTALL")
    ok(d.screen == rv and d.cancel == nil, "over its window, core's CANCEL")
    local q, got = {}, {}
    b.defer = function(_, fn) q[#q + 1] = fn end
    b.onInstallConfirm = function(a) got[#got + 1] = "ok" .. a end
    b.onInstallCancel = function(a) got[#got + 1] = "cancel" .. a end
    U.accept()
    eq(#got, 0, "the click: nothing inside the hook")
    q[1]()
    eq(table.concat(got, ","), "ok1", "after the hook: onInstallConfirm with the ask")
    b:openInstall{ title = "Update X 1.0.0 → 1.1.0?", size = "Download 1 KB", okLabel = "UPDATE", ask = 2 }
    eq(U.dialog().confirm, "UPDATE", "UPDATE's label")
    eq(U.dialog().text, "Download 1 KB", "no dependencies, no note: the size alone")
    U.back("#confirm")
    eq(got[#got], "cancel2", "a cancel carries its ask, at once")
    b:openInstall{ title = "Install X 1.0.0?", note = "X was made for game V8.3.5 and is not verified on this game.", size = "S", ask = 3 }
    eq(U.dialog().text, "X was made for game V8.3.5 and is not verified on this game.\n\nS", "V8.3.6 story 4: the note line")
end

do -- The body: at most 8 lines and And n more; over 400 characters fewer lines and a larger n, the note and size stay.
    local _, b = new()
    local also = {}
    for i = 1, 8 do also[i] = "Dep" .. i .. " 1.0.0 (new)" end
    local t = b:installText{ also = also, more = 2, size = "Download 1 KB" }
    ok(t:find("\nDep8 1.0.0 (new)\nAnd 2 more\n\nDownload 1 KB", 1, true) ~= nil, "8 lines, And 2 more", t)
    for i = 1, 8 do also[i] = i .. string.rep("é", 60) .. " 1.0.0 (new)" end
    local note = string.rep("n", 64) .. " was made for game V8.3.5 and is not verified on this game."
    t = b:installText{ also = also, more = 2, note = note, size = "Download 12.5 MB" }
    local shown = 0
    for _ in t:gmatch("%(new%)") do shown = shown + 1 end
    ok(utf8.len(t) <= 400 and shown >= 1 and shown < 8, "long lines: fewer of them, within 400", utf8.len(t))
    ok(t:find("\nAnd " .. (10 - shown) .. " more\n", 1, true) ~= nil, "a larger And n more", t)
    ok(t:find(note .. "\n\nDownload 12.5 MB", 1, true) ~= nil, "the note and the size are never cut", t)
    for i = 1, 8 do also[i] = string.rep("x", 450) end
    t = b:installText{ also = also, size = "S" }
    eq(t, "Also installs:\nAnd 8 more\n\nS", "not one line fits: the heading and And 8 more")
    ok(utf8.len(b:installText{ also = { "\255" }, size = "S" }) ~= nil, "a bad byte doesn't break the body")
    ok(b:openInstall{ title = "Install " .. string.rep("é", 100) .. "?", also = also, size = "S" }, "a long title and set still open")
end

do -- INST1: the added catalog's line leads the body and stays while dependency lines are dropped to fit.
    local _, b = new()
    local from = 'From "' .. string.rep("é", 64) .. '", a catalog you added.'
    local also = {}
    for i = 1, 8 do also[i] = i .. string.rep("é", 60) .. " 1.0.0 (new)" end
    local note = string.rep("n", 64) .. " was made for game V8.3.5 and is not verified on this game."
    local t = b:installText{ from = from, also = also, more = 2, note = note, size = "Download 12.5 MB" }
    ok(t:sub(1, #from + 2) == from .. "\n\n", "the line leads", t)
    ok(utf8.len(t) <= 400 and t:find("\nAnd %d+ more\n") ~= nil and t:find(note .. "\n\nDownload 12.5 MB", 1, true) ~= nil,
        "lines dropped, the note and the size kept", utf8.len(t))
    eq(b:installText{ size = "Download 1 KB" }, "Download 1 KB", "INST2: without it the body is as before")
    eq(b:installText{ from = "F.", size = "Download 1 KB" }, "F.\n\nDownload 1 KB", "without dependencies")
end

do -- The uninstall confirm: its title, its line, UNINSTALL; deferred click; cancel.
    local U, b = new()
    ok(b:openUninstall{ title = "Uninstall X 1.0.0?", ask = 5 }, "the confirm opens")
    local d = U.dialog()
    eq(d.title, "Uninstall X 1.0.0?", "the title")
    eq(d.text, "Removes its files and its mods.txt line.", "the line")
    eq(d.confirm, "UNINSTALL", "UNINSTALL")
    local got = {}
    b.onUninstallConfirm = function(a) got[#got + 1] = "ok" .. a end
    b.onUninstallCancel = function(a) got[#got + 1] = "cancel" .. a end
    U.accept()
    eq(table.concat(got, ","), "ok5", "no defer: at once")
    b:openUninstall{ title = "Uninstall " .. string.rep("x", 300) .. "?", ask = 6 }
    eq(utf8.len(U.dialog().title), Screen.CONFIRM_TITLE, "a long title fits core's 64")
    local okO, errO = b:openUninstall{ title = "Uninstall Y?", ask = 7 }
    ok(okO == false and errO ~= nil, "a second open fails")
    U.back("#confirm")
    eq(table.concat(got, ","), "ok5,cancel6", "the first stays the open one")
end

io.stdout:write(("browse_test: %d passed, %d failed\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
