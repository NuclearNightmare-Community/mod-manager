-- Unit tests for Scripts/browse.lua against a fake core.ui (test/unit/fakeui.lua): the install (and update) and
-- uninstall confirm windows (v2 stories 5 and 6; story 9 moved browsing into manager.lua): their texts, ALSO INSTALLS
-- with at most 8 lines and AND <n> MORE, DOWNLOAD, the button's label (INSTALL or UPDATE), the buttons disabled while a
-- job runs, the deferred clicks, elements made once.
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

do -- The install confirm: title, ALSO INSTALLS (8 lines, AND n MORE), DOWNLOAD, INSTALL; made once; UPDATE's label.
    local U = FakeUi.new()
    local b = Browse.new(U, S)
    local w = b:openInstall{ title = "Install X 1.0.0?", also = { "A 1.0.0 (NEW)", "B 2.0.0 (UPDATE FROM 1.0.0)" }, size = "DOWNLOAD 9 KB" }
    eq(w.id, "install", "the window's id")
    eq(U.byId["in.title"].text, "Install X 1.0.0?", "the title")
    ok(U.byId["in.also"].visible and U.byId["in.also"].text == "Also installs:", "Also installs:")
    eq(U.byId["in.l2"].text, "B 2.0.0 (UPDATE FROM 1.0.0)", "line 2")
    ok(not U.byId["in.l3"].visible and not U.byId["in.more"].visible, "two lines, no AND MORE")
    eq(U.byId["in.size"].text, "DOWNLOAD 9 KB", "DOWNLOAD")
    eq(U.byId["in.ok"].label, "INSTALL", "INSTALL")
    local creates = U.count("text.create")
    b:openInstall{ title = "UPDATE X 1.0.0 → 1.1.0?", also = {}, more = 3, size = "DOWNLOAD 1 KB", okLabel = "UPDATE" }
    eq(U.count("text.create"), creates, "a second open creates no text")
    eq(U.byId["in.ok"].label, "UPDATE", "UPDATE's label")
    ok(not U.byId["in.also"].visible and not U.byId["in.l1"].visible, "no ALSO INSTALLS")
    ok(U.byId["in.more"].visible and U.byId["in.more"].text == "And 3 more", "And 3 more")
    ok(not U.byId["in.note"].visible, "no note unless asked")
    b:openInstall{ title = "Install X 1.0.0?", note = "X was made for game V8.3.5 and is not verified on this game.", size = "S" }
    ok(U.byId["in.note"].visible and U.byId["in.note"].text == "X was made for game V8.3.5 and is not verified on this game.", "V8.3.6 story 4: the note line")
    b:openInstall{ title = "Install X 1.0.0?", size = "S" }
    ok(not U.byId["in.note"].visible, "the note goes away on the next open")
    -- the click: deferred through defer, then onInstallConfirm
    local q, n = {}, 0
    b.defer = function(_, fn) q[#q + 1] = fn end
    b.onInstallConfirm = function() n = n + 1 end
    U.click("in.ok")
    eq(n, 0, "the click: nothing inside the hook")
    q[1]()
    eq(n, 1, "after the hook: onInstallConfirm")
    -- disabled while a job runs
    b:setInstalling(true)
    eq(U.byId["in.ok"].enabled, false, "disabled while a job runs")
    b:setInstalling(false)
    eq(U.byId["in.ok"].enabled, true, "enabled after it")
    b:closeInstall()
    ok(not U.open.install, "closeInstall")
end

do -- The uninstall confirm: its title, its line, UNINSTALL; deferred click; disabled while a job runs.
    local U = FakeUi.new()
    local b = Browse.new(U, S)
    local w = b:openUninstall{ title = "Uninstall X 1.0.0?" }
    eq(w.id, "uninstall", "the window's id")
    eq(U.byId["un.title"].text, "Uninstall X 1.0.0?", "the title")
    eq(U.byId["un.line"].text, "Removes its files and its mods.txt line", "the line")
    eq(U.byId["un.ok"].label, "UNINSTALL", "UNINSTALL")
    local n = 0
    b.onUninstallConfirm = function() n = n + 1 end
    U.click("un.ok")
    eq(n, 1, "no defer: at once")
    b:setInstalling(true)
    eq(U.byId["un.ok"].enabled, false, "disabled while a job runs")
    b:openUninstall{ title = string.rep("x", 300) }
    eq(#U.byId["un.title"].text, 256, "a long title cut at 256")
    eq(U.byId["un.ok"].enabled, false, "still disabled on a second open while the job runs")
    b:closeUninstall()
    ok(not U.open.uninstall, "closeUninstall")
end

do -- Story 27 (bound actions): each confirm's button is bound to the ask it was opened for; a replaced or cancelled ask is refused.
    local U = FakeUi.new()
    local b = Browse.new(U, S)
    local pending, got = 1, {}
    b.checkInstall = function(a) return a == pending end
    b.checkUninstall = function(a) return a == pending end
    b.onInstallConfirm = function(a) got[#got + 1] = "in:" .. tostring(a) end
    b.onUninstallConfirm = function(a) got[#got + 1] = "un:" .. tostring(a) end
    b:openInstall{ title = "Install X?", size = "S", ask = 1 }
    eq(U.byId["in.ok"].target, 1, "story 27: INSTALL is bound to the ask")
    ok(U.click("in.ok"), "story 27: a click on the pending ask runs")
    eq(table.concat(got, ","), "in:1", "story 27: the handler gets the ask")
    -- a second ask replaces the first: the button follows it, and a click that belongs to the first is refused
    pending = 2
    local ok1 = U.byId["in.ok"].check
    b:openInstall{ title = "Install Y?", size = "S", ask = 2 }
    eq(U.byId["in.ok"].target, 2, "story 27: a second ask rebinds the button")
    ok(U.click("in.ok"), "story 27: the new ask runs")
    eq(got[#got], "in:2", "story 27: with its own number")
    ok(ok1(1) == false, "story 27: the first ask's check is false once replaced")
    pending = nil
    ok(not U.click("in.ok"), "story 27: a cancelled ask: the click is refused")
    eq(#got, 2, "story 27: nothing ran")
    eq(#U.refused, 1, "story 27: one refusal")
    b:setInstalling(true)
    b:openInstall{ title = "Install Z?", size = "S", ask = 3 }
    eq(U.byId["in.ok"].enabled, false, "story 27: a rebind while a job runs keeps the button disabled")
    b:setInstalling(false)
    eq(U.byId["in.ok"].enabled, true, "story 27: and enabled after it")
    -- the uninstall confirm
    pending = 5
    b:openUninstall{ title = "Uninstall X?", ask = 5 }
    eq(U.byId["un.ok"].target, 5, "story 27: UNINSTALL is bound to the ask")
    ok(U.click("un.ok"), "story 27: the pending uninstall runs")
    eq(got[#got], "un:5", "story 27: with its number")
    pending = 6
    ok(not U.click("un.ok"), "story 27: another ask pending: refused")
    eq(#U.refused, 2, "story 27: the second refusal")
    -- without an ask number the button is unbound (as before)
    b:openUninstall{ title = "Uninstall Y?" }
    eq(U.byId["un.ok"].target, nil, "story 27: no ask, no target")
end

io.stdout:write(("browse_test: %d passed, %d failed\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
