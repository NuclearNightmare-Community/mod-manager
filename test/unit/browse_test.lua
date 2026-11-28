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

io.stdout:write(("browse_test: %d passed, %d failed\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
