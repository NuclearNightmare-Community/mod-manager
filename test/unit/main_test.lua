-- Unit tests for Scripts/main.lua outside the game: the bootstrap (Nucleus missing or older: only connect's one line),
-- the entry, the click (scan, open, warnings once per session, faults caught), the gear; story 6: every row of its I/O
-- matrix offline (the toggle and mods.txt's bytes, the confirm, enabled.txt, a failing write, the .mm-bak restore, the
-- status icons, the Nucleus alert once, Configure's settings, a corrupt state.json, RESTART NOW), and that writes go only to
-- the allowed paths. Against a fake core (client.connect, core.ui from test/unit/fakeui.lua, core.settings, core.log),
-- stubbed UE4SS globals and an in-memory file system behind io.open, os.rename and os.remove.
-- Run from the repo root:  texlua test/unit/main_test.lua
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]test[/\\]unit[/\\][^/\\]+$") or "."
local MAIN = ROOT .. "/Scripts/main.lua"
package.path = ROOT .. "/test/unit/?.lua;" .. package.path
dofile(ROOT .. "/test/unit/nucleus_pkg.lua")(ROOT) -- nucleus.modid and nucleus.semver from the Nucleus repo
local FakeUi = require("fakeui")
-- The core version main.lua passes to connect: Scripts/need.lua, generated from mod.json dependsOn (never a literal in main.lua).
local NEEDV = assert(assert(io.open(ROOT .. "/Scripts/need.lua", "rb")):read("a"):match('need%s*=%s*"([^"]+)"'))

local passed, failed = 0, 0
local function ok(cond, name, detail)
    if cond then passed = passed + 1 else failed = failed + 1; io.stdout:write("FAIL " .. name .. (detail ~= nil and (" -- " .. tostring(detail)) or "") .. "\n") end
end
local function eq(got, want, name) ok(got == want, name, "got " .. string.format("%q", tostring(got)) .. ", want " .. string.format("%q", tostring(want))) end

-- ---------------------------------------------------------------- fakes
local W
local realOpen, realRename, realRemove, realExecute, realPopen = io.open, os.rename, os.remove, os.execute, io.popen
local realPrint = print

-- A game tree for IterateGameDirectories and the files io.open may read and write.
local R = "C:\\nn\\copy\\NuclearNightmare"
local MODS = R .. "\\Binaries\\Win64\\ue4ss\\Mods"
local TXT = MODS .. "\\mods.txt"
local STATE = MODS .. "\\ModManager\\state.json"
local function dir(abs, children, files)
    local t = {}
    for k, v in pairs(children or {}) do t[k] = v end
    local f = {}
    for i, n in ipairs(files or {}) do f[i] = { __name = n } end
    return setmetatable(t, { __index = function(_, k)
        if k == "__absolute_path" then return abs end
        if k == "__files" then return f end
    end })
end
local function tree()
    local mods = {}
    for name, files in pairs(W.folders) do mods[name] = dir(MODS .. "\\" .. name, {}, files) end
    return { Game = dir(R, {
        Binaries = dir(R .. "\\Binaries", { Win64 = dir(R .. "\\Binaries\\Win64", { ue4ss = dir(R .. "\\Binaries\\Win64\\ue4ss", { Mods = dir(MODS, mods, { "mods.txt" }) }) }) }),
        Content = dir(R .. "\\Content", { Paks = dir(R .. "\\Content\\Paks", { LogicMods = dir(R .. "\\Content\\Paks\\LogicMods", {}, W.logicMods) }, W.paks) }),
    }) }
end

-- The paths the Mod Manager may write (story 6): mods.txt, Mods/<F>/enabled.txt(.disabled), its state.json, and their
-- .mm-tmp / .mm-bak.
local function allowed(p)
    local function under(base) return p == base or p == base .. ".mm-tmp" or p == base .. ".mm-bak" end
    if under(TXT) or under(STATE) or under(MODS .. "\\Nucleus\\unverified.txt") then return true end
    if p:match("\\ModManager\\catalog%-icons\\%x+%.png$") then return true end -- catalogs by URL: an icon's copy
    if p:match("\\NN%-problem%-report%-[%d%-]+%.txt$") then return true end -- v2 story 18: the problem report
    local f = p:match("^" .. MODS:gsub("%p", "%%%0") .. "\\([A-Za-z0-9_-]+)\\enabled%.txt$") or p:match("^" .. MODS:gsub("%p", "%%%0") .. "\\([A-Za-z0-9_-]+)\\enabled%.txt%.disabled$")
    return f ~= nil
end

local function stubGlobals()
    print = function(s) W.printed[#W.printed + 1] = (tostring(s):gsub("\n$", "")) end
    IterateGameDirectories = function() W.iterations = W.iterations + 1 if W.noTree then error("no tree") end return tree() end
    io.open = function(p, mode)
        W.opens[#W.opens + 1] = { path = p, mode = mode }
        if mode == "wb" then
            W.writes[#W.writes + 1] = p
            if W.failWrite and p:find(W.failWrite) then
                if (W.failWriteSkip or 0) > 0 then W.failWriteSkip = W.failWriteSkip - 1
                else W.failWrite = nil return nil, p .. ": Permission denied" end
            end
            local buf = {}
            return { write = function(self, s) buf[#buf + 1] = s return self end, flush = function(self) return self end,
                close = function() W.files[p] = table.concat(buf) return true end }
        end
        if mode ~= "rb" and mode ~= "r" then W.badModes = W.badModes + 1 return nil, "refused by the test" end
        local c = W.files[p]
        if not c then return nil, p .. ": No such file or directory" end
        local pos = 0
        return { seek = function(_, w, o) if w == "end" then pos = #c return #c end pos = o or 0 return pos end,
            read = function(_, n) if n == "a" or n == "*a" then return c end return c:sub(pos + 1, pos + n) end, close = function() end }
    end
    os.rename = function(a, b)
        W.writes[#W.writes + 1] = a; W.writes[#W.writes + 1] = b
        if W.failRename and a:find(W.failRename) then W.failRename = nil return nil, a .. ": Permission denied" end
        if W.files[a] == nil then return nil, a .. ": No such file or directory" end
        if W.files[b] ~= nil then return nil, b .. ": File exists" end
        W.files[b], W.files[a] = W.files[a], nil
        return true
    end
    os.remove = function(p)
        W.writes[#W.writes + 1] = p
        if W.files[p] == nil then return nil, p .. ": No such file or directory" end
        W.files[p] = nil
        return true
    end
    os.execute = function() W.shell = W.shell + 1 end
    io.popen = function() W.shell = W.shell + 1 end
    -- the menu's tree: WidgetSwitcher_1 -> CanvasPanel_17 -> { a logo, NN_MainFooter }
    local function widget(name, children, text)
        return { IsValid = function() return true end, GetFName = function() return { ToString = function() return name end } end,
            GetChildrenCount = function() if not children then error("not a panel") end return #children end,
            GetChildAt = function(_, i) return children[i + 1] end,
            GetText = function() return { ToString = function() return text() end } end }
    end
    local footer = widget("NN_MainFooter", nil, function() return W.footer end)
    local root = widget("WidgetSwitcher_1", { widget("CanvasPanel_17", { widget("Image_0"), footer }) })
    -- story 30: W.menuAlive = false is a menu FindAllOf still returns while the game destroys it: its address is valid,
    -- KismetSystemLibrary:IsValid (the UFunction) says not alive, and any member read counts in W.deadReads
    local liveMenu = { IsValid = function() return true end, IsInViewport = function() return W.menuUp end, WidgetTree = { RootWidget = root } }
    local menu = setmetatable({}, { __index = function(_, k)
        if k ~= "IsValid" and W.menuAlive == false then W.deadReads = (W.deadReads or 0) + 1 end
        return liveMenu[k]
    end })
    W.menuObj = menu
    FindAllOf = function(c) if c == "MainMenu_C" then return { menu } end return nil end
    -- KismetSystemLibrary:IsValid called as a UFunction (fn(cdo, o)); W.kslRaise: it raises; W.kslInHook: counted when
    -- called while W.inClick is set (the click hook)
    local kslCdo = { IsValid = function() return true end, QuitGame = function(_, world, p2, pref, ignore) W.quits[#W.quits + 1] = { world, p2, pref, ignore } end }
    local kslFn = setmetatable({ IsValid = function() return true end }, { __call = function(_, cdo, o)
        W.kslCalls = (W.kslCalls or 0) + 1
        if W.inClick then W.kslInClick = (W.kslInClick or 0) + 1 end
        if W.kslRaise then error("boom ksl") end
        if cdo ~= kslCdo then error("called on the wrong object") end
        if o == menu then return W.menuAlive ~= false end
        return true
    end })
    local pc = { IsValid = function() return true end, GetWorld = function() return "world" end }
    StaticFindObject = function(p)
        if p:find("KismetInternationalizationLibrary", 1, true) then
            return { IsValid = function() return true end, GetCurrentLanguage = function() return { ToString = function() return W.lang end } end }
        end
        if p:find("WidgetLayoutLibrary", 1, true) then
            return { IsValid = function() return true end, GetViewportSize = function() return { X = 1280, Y = 720 } end, GetViewportScale = function() return 2 / 3 end }
        end
        if p == "/Script/Engine.KismetSystemLibrary:IsValid" then return kslFn end
        if p:find("KismetSystemLibrary", 1, true) then return kslCdo end
        return nil
    end
    FindFirstOf = function(c) W.finds = W.finds + 1 return pc end
    LoopAsync = function() W.async = W.async + 1 end
    ExecuteInGameThread = function() W.async = W.async + 1 end
    -- runs at once here (the game runs it on the next game-thread tick); counted. W.queue (a table): queued instead, run
    -- by drain(), as the game would on its next tick (story 11).
    ExecuteInGameThreadWithDelay = function(ms, fn)
        W.delayed = W.delayed + 1
        if W.queue then W.queue[#W.queue + 1] = fn else fn() end
    end
end
-- The game's next tick: runs what was queued (and what that queues), in order.
local function drain()
    while W.queue and #W.queue > 0 do table.remove(W.queue, 1)() end
end
local function restore()
    print, io.open, os.rename, os.remove, os.execute, io.popen = realPrint, realOpen, realRename, realRemove, realExecute, realPopen
end

local function newLog(tag)
    local L = { debugEnabled = false }
    local function emit(level, fmt, ...) W.printed[#W.printed + 1] = "[" .. tag .. "] " .. level .. string.format(fmt, ...) end
    function L.info(f, ...) emit("", f, ...) end
    function L.warn(f, ...) emit("WARN ", f, ...) end
    function L.error(f, ...) emit("ERROR ", f, ...) end
    function L.debug(f, ...) if L.debugEnabled then emit("DEBUG ", f, ...) end end
    return L
end

local MJ = {
    Nucleus = '{"id":"nuclearnightmare-community.nucleus","version":"0.12.1","game":{"version":"V8.2.3","build":"26601774"},"dependsOn":[]}',
    ModManager = '{"id":"nuclearnightmare-community.mod-manager","name":"ModManager","displayName":"Mod Manager","version":"0.2.0","game":{"version":"V8.2.3","build":"26601774"},"dependsOn":[{"id":"nuclearnightmare-community.nucleus","version":">=0.12.0"}]}',
    ModManagerFixture = '{"id":"nuclearnightmare-community.mod-manager-fixture","version":"9.9.9","game":{"version":"V0.0.0","build":"1"},"dependsOn":[{"id":"nuclearnightmare-community.nucleus","version":">=0.1.0"},{"id":"nuclearnightmare-community.mod-manager-missing","version":">=1.0.0"},{"id":"nuclearnightmare-community.mod-manager-base","version":">=2.0.0"}],"settings":{"x":{}}}',
    ModManagerBase = '{"id":"nuclearnightmare-community.mod-manager-base","displayName":"Mod Manager Base","version":"1.0.0","game":{"version":"V8.2.3","build":"26601774"},"dependsOn":[{"id":"nuclearnightmare-community.nucleus","version":">=0.12.0"}]}',
    ModManagerDep = '{"id":"nuclearnightmare-community.mod-manager-dep","displayName":"Mod Manager Dep","version":"1.0.0","game":{"version":"V8.2.3","build":"26601774"},"dependsOn":[{"id":"nuclearnightmare-community.mod-manager-base","version":">=1.0.0"}]}',
}
local TXT0 = "\239\187\191Nucleus : 1\r\nModManager : 1\r\nModManagerFixture : 0\r\nModManagerBase : 1\r\nModManagerDep : 1\r\nKeybinds : 1\r\n"

-- Loads main.lua fresh as UE4SS would, from <MODS>\ModManager\Scripts\main.lua. opts.client = false: no core.
local function boot(opts)
    opts = opts or {}
    W = { printed = {}, connects = {}, opens = {}, writes = {}, badModes = 0, shell = 0, iterations = 0, finds = 0, async = 0, lang = "en",
        quits = {}, delayed = 0, menuUp = true, footer = "NUCLEAR NIGHTMARE EA V8.2.3",
        folders = { Nucleus = { "mod.json" }, ModManager = { "mod.json" }, ModManagerFixture = { "mod.json" }, ModManagerBase = { "mod.json" },
            ModManagerDep = { "mod.json" }, ModManagerBare = {}, Keybinds = {}, shared = {} },
        paks = { "NuclearNightmare-Windows.pak", "ModManagerPak_P.pak" }, logicMods = { "Nucleus.pak" },
        files = { [TXT] = TXT0, [MODS .. "\\ModManager\\img\\tick.png"] = "\137PNG\r\n\26\n" .. "tick" } }
    for f, j in pairs(MJ) do W.files[MODS .. "\\" .. f .. "\\mod.json"] = j end
    for f, j in pairs(opts.mods or {}) do W.folders[f] = { "mod.json" }; W.files[MODS .. "\\" .. f .. "\\mod.json"] = j end -- v2 story 6
    for k, v in pairs(opts.files or {}) do W.files[k] = v or nil end
    for _, m in ipairs({ "nucleus.client", "json", "nucleus.modid", "nucleus.semver", "nucleus.json", "inventory", "strings", "screen", "status", "modstxt", "files", "state", "catalog", "browse", "catalogs", "added", "catview", "catdialog", "manager", "rows" }) do package.loaded[m] = nil end
    -- client = false: not installed (LUA_PATH would otherwise find core's own lua/pkg/client.lua)
    package.preload["nucleus.client"] = function() error("module 'nucleus.client' not found") end
    if opts.client ~= false then
        package.preload["nucleus.client"] = function() return { connect = function(o) W.connects[#W.connects + 1] = o end } end
    end
    stubGlobals()
    local src = "@" .. MODS .. "\\ModManager\\Scripts\\main.lua"
    local text = assert(realOpen(MAIN, "rb")):read("a")
    local chunk = assert(load(text, src))
    package.path = ROOT .. "/Scripts/?.lua;" .. ROOT .. "/test/unit/?.lua;" .. (package.path:gsub("^.-/Scripts/%?%.lua;", ""))
    chunk()
end
local FIXTURE_SETTINGS = {
    { key = "flag", type = "bool", value = false, default = false, label = "Flag", changeable = "anytime" },
    { key = "example", type = "int", value = 1, default = 1, min = 1, max = 9, label = "Example", changeable = "anytime" },
    { key = "mode", type = "enum", value = "one", default = "one", values = { "one", "two", "three" }, label = "Mode", changeable = "anytime" },
    { key = "later", type = "bool", value = false, default = false, label = "Restart flag", changeable = "restart", restart = true, pendingRestart = false },
    { key = "preset", type = "number", label = "Preset value", source = "presets", readOnly = true, changeable = "anytime" },
}
local function newCore(o)
    o = o or {}
    local core = { name = "Nucleus", version = "0.12.1", log = newLog("ModManager"), clock = { micros = function() return 100 end } }
    if o.ui ~= false then core.ui = FakeUi.confirm(FakeUi.new()) end -- v2 story 23: every confirm is core's
    -- v2 story 14: core's drop-down and filter line (o.kinds = false: an older core without them)
    if o.kinds ~= false then core.has = function(n) return n == "ui.dropdown.create" or n == "ui.filterline.create" end end
    local settings = {}
    for i, e in ipairs(FIXTURE_SETTINGS) do local c = {} for k, v in pairs(e) do c[k] = v end settings[i] = c end
    core.settings = FakeUi.settings({ ModManagerFixture = { settings = settings } })
    -- v2 story 4: a core.catalog that is always busy (no job, no scan, nothing logged but one INFO line), so the
    -- earlier stories' tests see what they saw before; o.catalog = false: none; the Browse tests set their own.
    if o.catalog ~= false then core.catalog = o.catalog or { refresh = function() return nil, "busy" end, poll = function() return nil, "unknown job" end,
        stage = function() return nil, "busy" end, unstage = function() return nil, "busy" end } end
    return core
end
-- Story 8: core.restart. o.mode: what mode() answers ("direct" by default; false: nil, "unsupported launch");
-- o.starts: the answers start() gives in turn ({ { true } } by default; { false, why } for nil, why; { "raise" }).
local function fakeRestart(core, o)
    o = o or {}
    local R = { calls = { mode = 0, start = 0 }, starts = o.starts or { { true } } }
    core.restart = {
        mode = function() R.calls.mode = R.calls.mode + 1 if o.mode == false then return nil, "unsupported launch" end return o.mode or "direct" end,
        start = function()
            R.calls.start = R.calls.start + 1
            local a = R.starts[math.min(R.calls.start, #R.starts)]
            if a[1] == "raise" then error("boom start") end
            if a[1] == true then return true end
            return nil, a[2]
        end,
    }
    return R
end
-- UI design system story 30: MANAGE MODS's click only schedules the open for the next game-thread tick. Here the open
-- job it scheduled runs at once, before anything already queued (the tests expect the window right after the click, as
-- the game shows it on the next frame); the story 30 cases call the click as it is (rawOnClick).
local function connect(core)
    W.connects[1].onReady(core)
    for _, e in ipairs(core.ui and core.ui.entries or {}) do
        local raw = e.onClick
        e.rawOnClick = raw
        e.onClick = function(...)
            local n = W.queue and #W.queue
            local r = raw(...)
            if W.queue and #W.queue > n then table.remove(W.queue, n + 1)() end
            return r
        end
    end
end
local function lines(pat) local r = {} for _, l in ipairs(W.printed) do if l:find(pat) then r[#r + 1] = l end end return r end
-- v2 story 9: the one window's row m<n> whose name is name (UI design system story 4: the name m<n>.nm and the version
-- m<n>.vr are two texts).
local function rowOf(U, name)
    for n = 1, 256 do
        local el = U.byId["m" .. n .. ".nm"]
        if not el then return nil end
        if U.byId["m" .. n].visible and el.label == name then return n end
    end
end
local function nameVer(U, n) return U.byId["m" .. n .. ".nm"].label .. "  " .. U.byId["m" .. n .. ".vr"].text end
-- v2 story 13: row n's flag icon (needs, revoked: "warning"; staged, update: "restart"), else "restart" for a change
-- waiting for a restart (the state column's ON / Off after restart), else "".
local function icons(U, n)
    local fi = U.byId["m" .. n .. ".fi"]
    if fi and fi.visible and fi.image then return fi.image.icon end
    local sw = U.byId["m" .. n .. ".sw"]
    if sw and sw.visible and sw.text:find("after restart$") then return "restart" end
    return ""
end
-- v2 story 13: the message line shows the pending text (or a message) while changes are pending.
-- v2 story 26: without RESTART NOW the pending text says to quit from the game's menu (there is no quit button).
local BANNER = "Changes apply after a restart."
local BANNER_QUIT = "Changes apply after a restart. Quit from the game's menu, then start the game again."
local function pendingText(U) return U.byId.msg.text == BANNER or U.byId.msg.text == BANNER_QUIT end
-- changes pending: the pending text, or RESTART NOW beside a message that covers it
local function bannerOn(U) return pendingText(U) or (U.byId.restart.visible and U.byId.msg.text ~= " ") end
local function msgNone(U) return U.byId.msg.visible and (U.byId.msg.text == " " or pendingText(U)) end
local function toggle(U, name) pick(U, name) return U.click("dp.tog") end
-- The panel on row n (the pointer into it). With the queue on, the panel's fill after the hover runs first: a click
-- then finds the panel's buttons as shown.
local function focusRow(U, n)
    local h = #U.hookCalls
    U.focusRow = nil
    local q0 = W.queue and #W.queue
    U.selectRow("m" .. n, "main")
    if W.queue then -- only what the hover queued (the panel's fill), not a poll waiting for its tick
        while #W.queue > q0 do table.remove(W.queue, q0 + 1)() end
    end
    -- the panel's fill: with no queue the stub scheduler runs it inside the hover's hook; it stands for a panel that
    -- already shows this mod, so it doesn't count as the click's work
    while #U.hookCalls > h do table.remove(U.hookCalls) end
end
-- The details panel on the row named name (the pointer into it: core's onFocus), then a click on a panel button.
local function pick(U, name)
    local n = rowOf(U, name)
    assert(n, "no row " .. tostring(name))
    focusRow(U, n)
    return n
end
-- Direction A (v2 story 16): a row has no action button; the panel holds it. actBtn(U, n) selects row n and returns the
-- panel's button that was the row's: INSTALL / UPDATE, else DETAILS, else CONFIGURE (an invisible stand-in when none).
local function actBtn(U, n)
    focusRow(U, n)
    for _, id in ipairs({ "dp.inst", "dp.det", "dp.cfg" }) do
        local b = U.byId[id]
        if b and b.visible then return b, id end
    end
    return { visible = false, enabled = false }, nil
end
local function clickAct(U, rowId)
    local n = tonumber(rowId:match("^m(%d+)$"))
    local _, id = actBtn(U, n)
    assert(id, "no panel action on " .. rowId)
    return U.click(id)
end
-- TURN OFF / TURN ON and CONFIGURE in the panel for row n; whether row n is on (its state isn't OFF).
local function toggleN(U, n) focusRow(U, n) return U.click("dp.tog") end
local function cfgN(U, n) focusRow(U, n) return U.click("dp.cfg") end
local function isOn(U, n) local t = U.byId["m" .. n .. ".sw"].text return t == "On" or t == "On after restart" or t == "Always on" end
local function configure(U, name) pick(U, name) return U.click("dp.cfg") end
-- A tab of the one window (a click on it).
local function tab(U, t) return U.tabClick(U.byId.tabs.handle, t) end
-- v2 story 23: the open confirm is one of these (its action's label).
local function asks(U, a, b) local d = U.dialog() return d ~= nil and (d.confirm == a or d.confirm == b) end
local function asksInstall(U) return asks(U, "INSTALL", "UPDATE") end
local function asksUninstall(U) return asks(U, "UNINSTALL") end
local function asksForget(U) return asks(U, "FORGET") end
local function badWrites() local r = {} for _, p in ipairs(W.writes) do if not allowed(p) then r[#r + 1] = p end end return r end

-- ---------------------------------------------------------------- bootstrap
do -- Nucleus missing: exactly one [ModManager] line, the bootstrap's own.
    boot{ client = false }
    eq(#W.printed, 1, "no core: exactly one line")
    eq(W.printed[1], "[ModManager] Nucleus is not installed. ModManager will not run.", "no core: the line names the cause")
    eq(#W.connects, 0, "no core: no connect")
    restore()
end
do -- Nucleus present: connect{ mod = "ModManager", need = <need.lua's need> }, nothing logged before it answers.
    boot()
    eq(#W.connects, 1, "connect called once")
    local c = W.connects[1]
    ok(c.mod == "ModManager" and c.need == NEEDV, "connect{ mod = 'ModManager', need = need.lua's need }", tostring(c.mod) .. " " .. tostring(c.need))
    eq(#W.printed, 0, "nothing printed during main.lua")
    c.onFail("Nucleus 0.20.0 is older than ModManager needs (" .. NEEDV .. "). Update Nucleus.")
    eq(#W.printed, 0, "onFail adds no line (connect's is the only one)")
    eq(W.iterations, 0, "onFail scans nothing")
    eq(#W.writes, 0, "onFail writes nothing")
    restore()
end
do -- mod.json and main.lua: 0.14.1 installs with and needs Nucleus 0.52.3 (ds story 26: bound panel actions and freezeWhenCovered; story 27: bound actions; v2 story 14 needed the drop-down and filter line from core 0.51.1,
    -- with core.has as the honest gate).
    local mj = assert(realOpen(ROOT .. "/mod.json", "rb")):read("a")
    ok(mj:find('"version": "' .. NEEDV .. '"', 1, true) and mj:find('"id": "nuclearnightmare-community.nucleus"', 1, true), "mod.json dependsOn nuclearnightmare-community.nucleus matches need.lua's need")
    ok(mj:find("\n  \"version\": \"%d+%.%d+%.%d+\",\r?\n") ~= nil, "mod.json has a semver version")
    local src = assert(realOpen(MAIN, "rb")):read("a")
    ok(src:find('local NEED = require("need").need', 1, true) and not src:find('local CORE, NEED', 1, true), "main.lua reads NEED through require('need'), no literal")
    ok(NEEDV:match("^>=%d+%.%d+%.%d+$") ~= nil, "need.lua's need is >=X.Y.Z", NEEDV)
end

-- ---------------------------------------------------------------- start
do -- No UI helpers: one ERROR line, no entry.
    boot()
    connect(newCore{ ui = false })
    eq(#lines("^%[ModManager%] ERROR Nucleus's UI helpers lack menu, screen, list, row, image, text, button, checkbox, choice, slider, textbox, panel, tabs, hints%. ModManager will not run%.$"), 1, "no core.ui: one ERROR line")
    eq(#lines("READY"), 0, "no core.ui: no READY")
    restore()
end
do -- The entry fails: one ERROR line, no READY.
    boot()
    local core = newCore()
    core.ui.failEntry = true
    connect(core)
    eq(#lines("ERROR could not add the menu entry: nucleus%.ui%.menu%.entry: boom%. ModManager will not run%."), 1, "entry fails: one ERROR line")
    eq(#lines("READY"), 0, "entry fails: no READY")
    restore()
end

do -- v2 story 14: core.has answers ui.dropdown.create and ui.filterline.create: the drop-downs and the filter line, no WARN;
    -- an older core (core.has says no): one WARN, no drop-downs, no line, the search still filters, no error.
    boot()
    local core = newCore()
    local U = core.ui
    connect(core)
    U.entries[1].onClick()
    ok(U.byId["f.cat"] and U.byId["f.cat"].kind == "dropdown" and U.byId.fline and U.byId.fline.kind == "filterline", "core has the kinds: drop-downs and the filter line")
    eq(#lines("^%[ModManager%] FILTERS tab=installed shown=7 total=7 active=%-$"), 1, "FILTERS line at the open")
    eq(#lines("^%[ModManager%] COUNTS show 7,"), 1, "COUNTS show at the open")
    eq(#lines("WARN .*ui%.dropdown"), 0, "no WARN")
    restore()
    boot()
    core = newCore{ kinds = false }
    U = core.ui
    connect(core)
    U.entries[1].onClick()
    U.back("main")
    U.entries[1].onClick()
    eq(#lines("^%[ModManager%] WARN core has no ui%.dropdown or ui%.filterline %(an older Nucleus%): no filter drop%-downs and no filter line; the search still works$"), 1, "an older core: one WARN over two opens")
    ok(U.byId["f.cat"] == nil and U.byId.fline == nil and U.byId["f.show.l"] == nil, "no drop-downs, labels or line")
    U.typeText("q", "zzz")
    for _ = 1, 3 do local q = W.queue or {} W.queue = {} for _, f in ipairs(q) do f() end end
    eq(#lines("^%[ModManager%] FILTERS tab=installed shown=0 total=7 active=Search: zzz$"), 1, "the search still filters")
    eq(#lines("ERROR"), 0, "no ERROR")
    restore()
end

do -- The entry, READY, a click, the window, the gear, warnings once, faults once.
    boot()
    local core = newCore()
    local U = core.ui
    connect(core)
    eq(#U.entries, 1, "one menu entry")
    local e = U.entries[1]
    ok(e.id == "manage" and e.style == "options" and e.label.en == "MANAGE MODS" and type(e.onClick) == "function", "entry{ id = 'manage', label = { en = 'MANAGE MODS' }, style = 'options' }")
    eq(#lines("^%[ModManager%] READY entry=manage need=>=0%.58%.0$"), 1, "one READY line after onReady")
    eq(W.iterations, 1, "onReady scans once (the session baseline)")
    eq(U.count("screen.open"), 0, "no window before a click")
    eq(#W.writes, 0, "onReady writes nothing")

    e.onClick()
    eq(W.iterations, 2, "a click reads the game folder once (the running game and the rows)")
    eq(U.count("screen.open"), 1, "and opens the main window")
    eq(#lines("^%[ModManager%] OPEN rows=7 total=7 lang=en game=V8%.2%.3 build=%- us=0$"), 1, "OPEN line: rows, the running game (build unknown on a dev copy)")
    eq(nameVer(U, 1), "Nucleus  0.12.1", "row 1 Nucleus")
    eq(nameVer(U, 2), "Mod Manager  0.2.0", "row 2 Mod Manager")
    eq(U.byId.list.size.w, 1452 - 48 - 560 - 24, "1280x720 lays out at 1920 layout units: the panel body's list box")
    eq(#lines("^%[ModManager%] TAB installed shown=7 total=7$"), 1, "TAB installed")
    eq(#lines("^%[ModManager%] MROW installed %S+ state=%a+ flag=%a+ act=%a+$"), 7, "one MROW per row")
    eq(#lines("^%[ModManager%] MOD %d "), 7, "each mod's data logged")
    eq(#lines("^%[ModManager%] MOD %d ModManagerFixture | ModManagerFixture | 9%.9%.9 | off | settings=yes | need=>=0%.1%.0 | build=V0%.0%.0 1$"), 1, "the fixture's data line")
    -- STATUS lines, once per row
    eq(#lines("^%[ModManager%] STATUS "), 7, "one STATUS line per row")
    for _, f in ipairs({ "Nucleus", "ModManager", "ModManagerBase", "ModManagerDep", "ModManagerBare", "pak:modmanagerpak" }) do
        eq(#lines("^%[ModManager%] STATUS " .. f:gsub("%p", "%%%0") .. " none | $"), 1, f .. ": STATUS none")
    end
    eq(#lines("^%[ModManager%] STATUS ModManagerFixture build,dep | Made for game V0%.0%.0 %(build 1%)%. This game: V8%.2%.3 %(build %-%)%. / Needs nuclearnightmare%-community%.mod%-manager%-missing 1%.0%.0 or later · not installed / Needs Mod Manager Base 2%.0%.0 or later · you have 1%.0%.0$"), 1, "the fixture: build and dependency")
    local fx = rowOf(U, "ModManagerFixture")
    eq(icons(U, fx), "warning", "the fixture's flag: NEEDS (a warning)")
    eq(U.byId["m" .. fx .. ".ft"].text, "Needs", "the flag's word")
    ok(U.byId["m" .. fx .. ".fi"].tooltip:find("^Needs nuclearnightmare%-community%.mod%-manager%-missing 1%.0%.0 or later"), "its tooltip: the needs in words")
    eq(#lines("^%[ModManager%] MROW installed %S+ state=off flag=needs act=configure$"), 1, "MROW the fixture: off, NEEDS")
    eq(#lines("^%[ModManager%] MROW installed %S+ state=always flag=none act=configure$"), 2, "MROW Nucleus and the Mod Manager: always")
    pick(U, "ModManagerFixture")
    eq(U.byId["dp.st1"].text, "Made for game V0.0.0 (build 1). This game: V8.2.3 (build -).", "the panel's status lines (as many as its box holds)")
    eq(#lines("ALERT"), 0, "Nucleus made for this game: no alert")
    ok(U.byId.quit == nil and not bannerOn(U), "no QUIT GAME button; nothing pending: no banner")

    -- A second click: rescans, reopens, logs no data or STATUS line again (unchanged).
    U.open.main = nil
    e.onClick()
    eq(#lines("^%[ModManager%] MOD %d "), 7, "unchanged data is not logged again")
    eq(#lines("^%[ModManager%] STATUS "), 7, "unchanged statuses are not logged again")

    -- A bad mod.json appears: one WARN, however many clicks.
    W.folders.Broken = { "mod.json" }
    W.files[MODS .. "\\Broken\\mod.json"] = "{nope"
    e.onClick(); e.onClick(); e.onClick()
    eq(#lines("^%[ModManager%] WARN Broken/mod%.json is not valid JSON"), 1, "a broken mod.json: one WARN per session")

    -- v2 story 27: CONFIGURE of a mod without settings is disabled (a click runs nothing); with settings it opens Configure
    -- and logs it; the fixture's has problem lines and controls.
    local d0 = W.delayed
    eq(clickAct(U, "m1"), false, "Nucleus (no settings): its CONFIGURE is disabled")
    eq(#lines("^%[ModManager%] CONFIGURE "), 0, "no Configure")
    eq(#lines("^%[ModManager%] ACTION configure "), 0, "no ACTION configure")
    eq(W.delayed, d0, "nothing queued")
    ok(not U.open.configure, "no Configure window")
    pick(U, "ModManagerFixture")
    d0 = W.delayed
    U.click("dp.cfg")
    eq(#lines("^%[ModManager%] CONFIGURE %d+ ModManagerFixture$"), 1, "the fixture's CONFIGURE opens Configure")
    eq(#lines("^%[ModManager%] ACTION configure "), 1, "ACTION configure")
    eq(W.delayed, d0 + 1, "Configure is built on the next game-thread tick (outside the click hook)")
    ok(U.titles.configure.title == "ModManagerFixture" and U.titles.configure.eyebrow == "CONFIGURE", "the fixture's Configure panel: its name under CONFIGURE")
    ok(U.byId["cfg.need"] == nil and U.byId["cfg.build"] == nil and U.byId["cfg.p1"] == nil, "story 4: no need, build or problem lines in Configure (the details panel's)")

    -- A fault in a click: one WARN with context; the next click still works.
    U.noMenu = true
    e.onClick(); e.onClick()
    eq(#lines("^%[ModManager%] WARN the Mod Manager window failed: nucleus%.ui%.screen%.open: the title%-screen menu is not open"), 1, "a fault: one WARN with context")
    U.noMenu = false
    local opens = U.count("screen.open")
    U.open.main = nil
    e.onClick()
    eq(U.count("screen.open"), opens + 1, "after a fault the next click opens again")
    local realOpenC = U.screen.open
    U.screen.open = function(o) if o.id == "configure" then error("boom configure") end return realOpenC(o) end
    configure(U, "ModManagerFixture"); configure(U, "ModManagerFixture")
    eq(#lines("^%[ModManager%] WARN Configure failed: .*boom configure"), 1, "a CONFIGURE fault: one WARN")
    U.screen.open = realOpenC

    eq(#W.writes, 0, "opening, Configure and faults write nothing")
    eq(W.shell, 0, "no shell"); eq(W.badModes, 0, "no other open mode")
    eq(W.async, 0, "never LoopAsync or ExecuteInGameThread")
    eq(#lines("ERROR"), 0, "no ERROR line")
    restore()
end

-- ---------------------------------------------------------------- story 6: on/off
local function session(opts)
    boot(opts)
    local core = newCore()
    connect(core)
    core.ui.entries[1].onClick()
    return core, core.ui
end

do -- Off, no dependents; back on: mods.txt bytes, restart icon, banner, state.json.
    local core, U = session()
    local dep = rowOf(U, "Mod Manager Dep")
    pick(U, "Mod Manager Dep")
    ok(isOn(U, dep) and U.byId["dp.tog"].enabled and U.byId["dp.tog"].label == "TURN OFF", "Dep: TURN OFF, enabled")
    toggleN(U, dep)
    eq(W.files[TXT], TXT0:gsub("ModManagerDep : 1", "ModManagerDep : 0"), "Dep off: ': 0', every other byte kept (BOM, CRLF)")
    eq(#lines("^%[ModManager%] TOGGLE ModManagerDep off$"), 1, "TOGGLE ModManagerDep off")
    eq(U.count("screen.open"), 1, "no confirm (no dependents)")
    dep = rowOf(U, "Mod Manager Dep")
    eq(icons(U, dep), "restart", "Dep: a change waiting for a restart")
    eq(U.byId["m" .. dep .. ".sw"].text, "Off after restart", "the state column: Off after restart")
    eq(U.byId["m" .. dep .. ".sm"].image.icon, "checkbox-off", "its mark: the next state")
    ok(U.byId.msg.text == BANNER_QUIT and U.byId.quit == nil, "no core.restart: the banner says to quit from the game's menu")
    eq(W.files[STATE], '{"version":1,"off":["ModManagerDep"],"seen":[]}', "state.json: off has Dep")
    eq(#lines("^%[ModManager%] STATUS ModManagerDep restart | Turns off after a restart$"), 1, "STATUS line for the change")
    toggleN(U, dep)
    eq(W.files[TXT], TXT0, "back on: mods.txt's bytes equal the session start")
    eq(#lines("^%[ModManager%] TOGGLE ModManagerDep on$"), 1, "TOGGLE ModManagerDep on")
    eq(icons(U, rowOf(U, "Mod Manager Dep")), "", "no restart icon")
    ok(not bannerOn(U), "banner hidden")
    eq(W.files[STATE], '{"version":1,"off":[],"seen":[]}', "state.json: removed from off")
    eq(#badWrites(), 0, "writes only to the allowed paths", table.concat(badWrites(), ", "))
    for k in pairs(W.files) do ok(not k:find("%.mm%-tmp$") and not k:find("%.mm%-bak$"), "no leftover " .. k) end
    eq(#lines("WARN"), 0, "no WARN")
    restore()
end

do -- Off with dependents: the confirm; BACK -> still on, nothing written; TURN OFF -> ': 0', Dep's dependency icon.
    local core, U = session()
    local base = rowOf(U, "Mod Manager Base")
    toggleN(U, base)
    local d = U.dialog()
    ok(d and d.title == "Turn off Mod Manager Base?" and d.text == "Mod Manager Dep needs it." and d.confirm == "TURN OFF" and d.screen == U.windows.main,
        "the confirm names Mod Manager Dep, over the main window", d and (d.title .. " / " .. d.text))
    eq(#W.writes, 0, "nothing written while it asks")
    U.back("#confirm")
    ok(isOn(U, base) == true, "BACK: the box set back on")
    eq(#W.writes, 0, "BACK: nothing written")
    eq(#lines("^%[ModManager%] CONFIRM ModManagerBase cancelled$"), 1, "the cancel is logged")
    -- again, then TURN OFF
    toggleN(U, base)
    U.accept()
    ok(not U.dialog(), "TURN OFF closes the confirm")
    eq(W.files[TXT], TXT0:gsub("ModManagerBase : 1", "ModManagerBase : 0"), "TURN OFF: ': 0'")
    eq(#lines("^%[ModManager%] TOGGLE ModManagerBase off$"), 1, "TOGGLE ModManagerBase off")
    local dep = rowOf(U, "Mod Manager Dep")
    eq(icons(U, dep), "warning", "Dep: the NEEDS flag")
    eq(U.byId["m" .. dep .. ".fi"].tooltip, "Needs Mod Manager Base · turned off", "NEEDS ... · TURNED OFF")
    eq(isOn(U, dep), true, "Dep stays on: no cascade")
    eq(#lines("CONFIRM ModManagerBase cancelled"), 1, "the TURN OFF close is not a cancel")
    -- a parent closing (the main window) or the menu lost cancels too
    U.open.main = nil; U.entries[1].onClick()
    dep = rowOf(U, "Mod Manager Dep")
    -- Dep has no dependents; turn the fixture's dependency on... use Nucleus-free case: the main window closed under a confirm
    base = rowOf(U, "Mod Manager Base")
    toggleN(U, base) -- back on: no confirm
    eq(W.files[TXT], TXT0, "Base back on")
    toggleN(U, base)
    ok(U.dialog(), "asks again")
    U.back("main")
    ok(not U.dialog() and isOn(U, base) == true and W.files[TXT] == TXT0, "the main window closed under it: cancelled, nothing written")
    eq(#lines("CONFIRM ModManagerBase cancelled"), 2, "one more cancel")
    eq(#badWrites(), 0, "writes only to the allowed paths")
    eq(#lines("WARN"), 0, "no WARN")
    restore()
end

do -- No line: inserted above Keybinds; enabled.txt renamed on off.
    local core, U = session{ files = { [MODS .. "\\ModManagerBare\\enabled.txt"] = "" } }
    local bare = rowOf(U, "ModManagerBare")
    ok(isOn(U, bare), "Bare on by its enabled.txt")
    toggleN(U, bare)
    eq(W.files[TXT], TXT0, "off with no line: mods.txt untouched")
    ok(W.files[MODS .. "\\ModManagerBare\\enabled.txt"] == nil and W.files[MODS .. "\\ModManagerBare\\enabled.txt.disabled"] == "", "enabled.txt -> enabled.txt.disabled")
    bare = rowOf(U, "ModManagerBare")
    ok(isOn(U, bare) == false and icons(U, bare) == "restart", "the row off, pending")
    toggleN(U, bare)
    eq(W.files[TXT], TXT0:gsub("Keybinds : 1", "ModManagerBare : 1\r\nKeybinds : 1"), "on with no line: inserted above Keybinds, CRLF")
    ok(W.files[MODS .. "\\ModManagerBare\\enabled.txt.disabled"] == "" and W.files[MODS .. "\\ModManagerBare\\enabled.txt"] == nil, "on never touches enabled.txt")
    eq(icons(U, rowOf(U, "ModManagerBare")), "", "on again: not pending")
    eq(#badWrites(), 0, "writes only to the allowed paths")
    restore()
end

do -- A stale enabled.txt.disabled is removed first.
    local core, U = session{ files = { [MODS .. "\\ModManagerBare\\enabled.txt"] = "new", [MODS .. "\\ModManagerBare\\enabled.txt.disabled"] = "old" } }
    toggleN(U, rowOf(U, "ModManagerBare"))
    eq(W.files[MODS .. "\\ModManagerBare\\enabled.txt.disabled"], "new", "the stale copy replaced")
    restore()
end

do -- Write fails: previous file intact, box set back, COULD NOT SAVE THE CHANGE, one WARN.
    local core, U = session()
    local dep = rowOf(U, "Mod Manager Dep")
    W.failWrite = "mods%.txt%.mm%-tmp$"
    toggleN(U, dep)
    eq(W.files[TXT], TXT0, "tmp write failed: mods.txt intact")
    ok(isOn(U, dep) == true, "the box set back")
    ok(U.byId.msg.visible and U.byId.msg.text == "Could not save the change", "the message line")
    eq(#lines("^%[ModManager%] WARN could not turn ModManagerDep off: writing mods%.txt%.mm%-tmp"), 1, "one WARN")
    eq(#lines("TOGGLE"), 0, "no TOGGLE line")
    eq(W.files[STATE], nil, "state.json not written")
    W.failRename = "\\mods%.txt$"
    toggleN(U, dep)
    ok(W.files[TXT] == TXT0 and W.files[TXT .. ".mm-tmp"] == nil and W.files[TXT .. ".mm-bak"] == nil, "rename failed: intact, no leftovers")
    ok(isOn(U, dep) == true, "the box set back again")
    -- the enabled.txt rename failing puts mods.txt back
    W.files[MODS .. "\\ModManagerDep\\enabled.txt"] = ""
    U.open.main = nil; U.entries[1].onClick()
    dep = rowOf(U, "Mod Manager Dep")
    W.failRename = "enabled%.txt$"
    toggleN(U, dep)
    ok(W.files[TXT] == TXT0 and W.files[MODS .. "\\ModManagerDep\\enabled.txt"] == "", "enabled.txt rename failed: mods.txt put back, enabled.txt stays")
    ok(isOn(U, dep) == true, "the box set back")
    -- the rename fails and putting mods.txt back fails too: the WARN says so
    W.failRename = "enabled%.txt$"
    W.failWrite, W.failWriteSkip = "mods%.txt%.mm%-tmp$", 1 -- the toggle's own write passes, the rollback's fails
    toggleN(U, dep)
    eq(#lines("^%[ModManager%] WARN could not turn ModManagerDep off: renaming enabled%.txt: .*; mods%.txt could not be put back %(writing mods%.txt%.mm%-tmp: .*%)$"), 1,
        "rollback failed: the WARN names mods.txt not put back")
    ok(isOn(U, dep) == true and U.byId.msg.text == "Could not save the change", "the box set back, the message shown")
    W.files[TXT] = TXT0 -- (the failed rollback left Dep's 0 in place; back to the start for the next step)
    -- the next success clears the message
    toggleN(U, dep)
    ok(msgNone(U), "a success clears the message line")
    eq(#badWrites(), 0, "writes only to the allowed paths")
    restore()
end

do -- Crash between renames: mods.txt missing, .mm-bak present at start: restored before the first scan.
    boot{ files = { [TXT] = false, [TXT .. ".mm-bak"] = TXT0, [STATE .. ".mm-bak"] = '{"version":1,"off":["X"],"seen":[]}' } }
    local core = newCore()
    connect(core)
    eq(W.files[TXT], TXT0, "mods.txt restored from its .mm-bak")
    eq(W.files[TXT .. ".mm-bak"], nil, "no .mm-bak left")
    eq(W.files[STATE], '{"version":1,"off":["X"],"seen":[]}', "state.json restored too")
    eq(#lines("^%[ModManager%] RESTORED mods%.txt from mods%.txt%.mm%-bak$"), 1, "logged")
    core.ui.entries[1].onClick()
    eq(isOn(core.ui, rowOf(core.ui, "Mod Manager Dep")), true, "the scan read the restored file")
    restore()
end

do -- Locked and pak rows: nothing changes, no file changes.
    local core, U = session()
    pick(U, "Nucleus")
    ok(not U.byId["dp.tog"].visible, "Nucleus (locked): no TURN OFF")
    eq(toggleN(U, 1), false, "a click on it does nothing (hidden)")
    local pak = rowOf(U, "ModManagerPak")
    pick(U, "ModManagerPak")
    ok(U.byId["dp.tog"].visible and U.byId["dp.tog"].enabled == false, "the pak row's TURN OFF disabled")
    eq(U.byId["dp.tog"].tooltip, "Blueprint mods can't be switched from the game yet", "with its tooltip")
    eq(toggleN(U, pak), false, "a click on it does nothing")
    eq(#W.writes, 0, "no file changes")
    -- a callback reaching main.lua for a fixed row anyway: nothing written
    U.byId["dp.tog"].onClick()
    ok(isOn(U, pak) == true and #W.writes == 0, "a stray click on a fixed row: still on, nothing written")
    restore()
end

do -- Story 16 (ds): the row's checkbox: shown for a toggleable mod only, a click is TURN OFF / ON, a refusal reverts.
    local core, U = session()
    local dep, base, nuc, pak = rowOf(U, "Mod Manager Dep"), rowOf(U, "Mod Manager Base"), rowOf(U, "Nucleus"), rowOf(U, "ModManagerPak")
    local function cb(n) return U.byId["m" .. n .. ".cb"] end
    local function mark(n) return U.byId["m" .. n .. ".sm"] end
    ok(cb(dep).visible and cb(dep).checked == true and not mark(dep).visible, "story 16: a mod that switches shows a ticked checkbox, not the image")
    ok(not cb(nuc).visible and mark(nuc).visible and mark(nuc).image.icon == "lock", "story 16: the always-on row keeps its lock image")
    ok(not cb(pak).visible and mark(pak).visible, "story 16: a pak-fixed row keeps its image (no box)")
    ok(U.toggle("m" .. dep .. ".cb"), "story 16: a click on Dep's checkbox")
    eq(W.files[TXT], TXT0:gsub("ModManagerDep : 1", "ModManagerDep : 0"), "story 16: the click turned Dep off like TURN OFF")
    eq(#lines("^%[ModManager%] TOGGLE ModManagerDep off$"), 1, "story 16: TOGGLE logged once")
    eq(#lines("^%[ModManager%] ACTION toggle nuclearnightmare%-community%.mod%-manager%-dep$"), 1, "story 16: ACTION toggle logged")
    dep = rowOf(U, "Mod Manager Dep")
    ok(cb(dep).visible and cb(dep).checked == false and U.byId["m" .. dep .. ".sw"].text == "Off after restart", "story 16: the box shows the staged state (unticked)")
    ok(U.toggle("m" .. dep .. ".cb"), "story 16: a second click")
    eq(W.files[TXT], TXT0, "story 16: back on")
    dep = rowOf(U, "Mod Manager Dep")
    ok(cb(dep).checked == true, "story 16: ticked again")
    -- a toggle that asks first (Dep needs Base): the box is real again while the confirm waits, and after BACK
    local w0 = #W.writes
    ok(U.toggle("m" .. base .. ".cb") and U.dialog(), "story 16: Base has dependents: the confirm opens")
    ok(cb(base).checked == true and #W.writes == w0, "story 16: the box shows the real state (still on) while it asks")
    U.back("#confirm")
    ok(cb(base).checked == true, "story 16: BACK: still ticked")
    restore()
end

-- ---------------------------------------------------------------- story 11: no ui work inside core's hook
-- Core calls onChange / onClick inside a Blueprint hook; an asset load there (the first restart icon loads T_Restart)
-- stalls the engine. The work runs on the next tick (W.queue, drain()); the fake's hookCalls records any ui.* call
-- made while the hook flag is up.
local function hookNames(U) local r = {} for _, c in ipairs(U.hookCalls) do r[#r + 1] = c.name end return table.concat(r, ", ") end

do -- A toggle, queued: nothing on return; after the tick: ': 0', TOGGLE, STATUS, the restart icon.
    local core, U = session()
    pick(U, "Mod Manager Dep") -- the panel on Dep (its fill ran at once)
    W.queue = {}
    local dep = rowOf(U, "Mod Manager Dep")
    local calls, delayed = #U.calls, W.delayed
    toggleN(U, dep)
    eq(W.files[TXT], TXT0, "queued toggle: mods.txt unchanged on return")
    eq(#lines("TOGGLE"), 0, "queued toggle: no TOGGLE on return")
    eq(#U.calls, calls, "queued toggle: no ui call on return")
    eq(W.delayed, delayed + 1, "queued toggle: one ExecuteInGameThreadWithDelay")
    drain()
    local off = TXT0:gsub("ModManagerDep : 1", "ModManagerDep : 0")
    eq(W.files[TXT], off, "after the tick: ': 0'")
    eq(#lines("^%[ModManager%] TOGGLE ModManagerDep off$"), 1, "after the tick: TOGGLE")
    eq(#lines("^%[ModManager%] STATUS ModManagerDep restart | "), 1, "after the tick: STATUS")
    eq(icons(U, rowOf(U, "Mod Manager Dep")), "restart", "after the tick: the restart icon")
    ok(bannerOn(U), "after the tick: the banner")
    toggleN(U, rowOf(U, "Mod Manager Dep"))
    eq(W.files[TXT], off, "back on, queued: nothing written on return")
    drain()
    eq(W.files[TXT], TXT0, "back on after the tick: the start's bytes")
    ok(#U.hookCalls == 0, "no ui call inside the hook", hookNames(U))
    eq(#lines("WARN"), 0, "no WARN")
    restore()
end

do -- The list changed before the tick: the click is addressed by the mod's key. Moved: still that mod; gone: nothing
   -- written, Mod list changed.
    local core, U = session()
    W.queue = {}
    local dep = rowOf(U, "Mod Manager Dep")
    toggleN(U, dep)
    W.folders.AaaFirst = {} -- sorts first: every mod row after the fixed two moves down one
    U.open.main = nil; U.entries[1].onClick()
    ok(rowOf(U, "Mod Manager Dep") ~= dep, "Dep moved")
    drain()
    eq(W.files[TXT], (TXT0:gsub("ModManagerDep : 1", "ModManagerDep : 0")), "moved: Dep (its key) turned off")
    eq(#lines("^%[ModManager%] TOGGLE ModManagerDep off$"), 1, "moved: TOGGLE ModManagerDep")
    toggleN(U, rowOf(U, "Mod Manager Dep")) -- back on, queued
    W.folders.ModManagerDep = nil
    U.open.main = nil; U.entries[1].onClick()
    drain()
    eq(W.files[TXT], (TXT0:gsub("ModManagerDep : 1", "ModManagerDep : 0")), "gone: nothing written")
    eq(#lines("TOGGLE"), 1, "gone: no TOGGLE")
    eq(U.byId.msg.text, "Mod list changed", "gone: Mod list changed")
    ok(U.byId.msg.visible, "the message shows")
    eq(#lines("WARN"), 0, "no WARN")
    restore()
end

do -- The deferred body throws: box back, COULD NOT SAVE THE CHANGE, one WARN.
    local core, U = session()
    W.queue = {}
    local Status = package.loaded.status
    local realIsOn = Status.isOn
    Status.isOn = function() error("boom isOn") end
    local dep = rowOf(U, "Mod Manager Dep")
    toggleN(U, dep)
    drain()
    Status.isOn = realIsOn
    eq(isOn(U, dep), true, "a throw: the box back")
    ok(U.byId.msg.visible and U.byId.msg.text == "Could not save the change", "a throw: COULD NOT SAVE THE CHANGE")
    eq(#lines("^%[ModManager%] WARN the toggle failed: .*boom isOn"), 1, "one WARN 'the toggle failed'")
    eq(#lines("WARN"), 1, "only that WARN")
    eq(W.files[TXT], TXT0, "nothing written")
    restore()
end

do -- No scheduler, or one that raises: the work runs inline (as 0.2.0).
    local core, U = session()
    ExecuteInGameThreadWithDelay = nil
    toggleN(U, rowOf(U, "Mod Manager Dep"))
    eq(W.files[TXT], (TXT0:gsub("ModManagerDep : 1", "ModManagerDep : 0")), "no scheduler: written at once")
    ExecuteInGameThreadWithDelay = function() error("boom scheduler") end
    toggleN(U, rowOf(U, "Mod Manager Dep"))
    eq(W.files[TXT], TXT0, "a raising scheduler: written at once")
    eq(#lines("TOGGLE"), 2, "both toggles logged")
    eq(#lines("WARN"), 0, "no WARN")
    restore()
end

do -- A setting with no scheduler, or one that raises: saved inline.
    local core, U = session()
    cfgN(U, rowOf(U, "ModManagerFixture"))
    ok(U.open.configure, "Configure open")
    ExecuteInGameThreadWithDelay = nil
    U.toggle("s1.cb")
    eq(#core.settings.sets, 1, "no scheduler: setFor at once")
    eq(#lines("^%[ModManager%] SET ModManagerFixture flag=true$"), 1, "no scheduler: SET at once")
    ExecuteInGameThreadWithDelay = function() error("boom scheduler") end
    U.toggle("s1.cb")
    eq(#core.settings.sets, 2, "a raising scheduler: setFor at once")
    eq(#lines("^%[ModManager%] SET ModManagerFixture flag=false$"), 1, "a raising scheduler: SET at once")
    eq(#lines("WARN"), 0, "no WARN")
    restore()
end

do -- TURN OFF with no scheduler, or one that raises: written inline.
    for _, sched in ipairs({ "nil", "raises" }) do
        local core, U = session()
        local base = rowOf(U, "Mod Manager Base")
        toggleN(U, base)
        ok(U.dialog(), sched .. ": the confirm")
        if sched == "nil" then ExecuteInGameThreadWithDelay = nil else ExecuteInGameThreadWithDelay = function() error("boom scheduler") end end
        U.accept()
        eq(W.files[TXT], (TXT0:gsub("ModManagerBase : 1", "ModManagerBase : 0")), sched .. " scheduler: TURN OFF written at once")
        ok(not U.dialog(), sched .. " scheduler: the confirm closed")
        eq(#lines("^%[ModManager%] TOGGLE ModManagerBase off$"), 1, sched .. " scheduler: TOGGLE")
        eq(#lines("WARN"), 0, sched .. " scheduler: no WARN")
        restore()
    end
end

do -- Settings: queued; Configure changed before the tick; a throw after the save.
    -- (Base declares a setting too, so its Configure has a different key at index 1)
    boot{ files = { [MODS .. "\\ModManagerBase\\mod.json"] = (MJ.ModManagerBase:gsub('}$', ',"settings":{"other":{}}}')) } }
    local core = newCore()
    core.settings.decls.ModManagerBase = { settings = { { key = "other", type = "bool", value = true, default = true, label = "Other", changeable = "anytime" } } }
    connect(core)
    core.ui.entries[1].onClick()
    local U = core.ui
    W.queue = {}
    local fx = rowOf(U, "ModManagerFixture")
    cfgN(U, fx)
    eq(U.open.configure, nil, "the gear: queued too")
    drain()
    ok(U.open.configure and U.byId["s1.cb"].visible, "Configure open after the tick")
    U.toggle("s1.cb")
    eq(#core.settings.sets, 0, "queued setting: no setFor on return")
    eq(#lines("SET "), 0, "queued setting: no SET on return")
    drain()
    eq(#lines("^%[ModManager%] SET ModManagerFixture flag=true$"), 1, "after the tick: SET")
    -- Configure changed (another mod's) before the tick: nothing saved, control 1 shows its own entry's value
    U.toggle("s1.cb")
    local q = W.queue -- (the setting's work stays queued while Base's Configure opens at once)
    W.queue = nil; focusRow(U, rowOf(U, "Mod Manager Base")); U.click("dp.cfg"); W.queue = q
    U.hookCalls = {} -- (the opens ran inline inside the click, the queue being off: not what this block checks)
    eq(U.byId["s1.cb"].checked, true, "Base's Configure: control 1 is Base's 'other' (true)")
    U.byId["s1.cb"].checked = false -- as if the click had left it so
    drain()
    eq(#core.settings.sets, 1, "Configure changed: no setFor")
    eq(#lines("SET "), 1, "Configure changed: no new SET line")
    eq(U.byId["s1.cb"].checked, true, "Configure changed: control 1 shows its own entry's value")
    -- back on the fixture; describe breaks after the save: the value stands, guard's WARN only
    W.queue = nil; focusRow(U, fx); U.click("dp.cfg"); W.queue = {}
    U.hookCalls = {}
    eq(U.byId["s1.cb"].checked, true, "the fixture's flag still true")
    core.settings.describe = function() return setmetatable({}, { __index = function() error("boom describe") end }) end
    U.toggle("s1.cb")
    drain()
    eq(#lines("^%[ModManager%] SET ModManagerFixture flag=false$"), 1, "saved before the throw")
    eq(#lines("^%[ModManager%] WARN the setting failed: .*boom describe"), 1, "one WARN 'the setting failed'")
    eq(U.byId["s1.cb"].checked, false, "the value kept (not set back)")
    ok(not (U.byId["cfg.msg"].visible and tostring(U.byId["cfg.msg"].text):find("NOT SAVED")), "no NOT SAVED")
    eq(#lines("WARN"), 1, "only that WARN")
    ok(#U.hookCalls == 0, "no ui call inside the hook", hookNames(U))
    restore()
end

do -- A setting's deferred body throws before the save succeeded: the control back, Not saved (error), guard's WARN.
    local core, U = session()
    W.queue = {}
    cfgN(U, rowOf(U, "ModManagerFixture")); drain()
    U.slide("s2.sl", 5)
    core.settings.refuse = "write-failed disk full"
    local realSet = U.text.set
    U.text.set = function() U.text.set = realSet error("boom text") end -- the refusal's message raises once
    drain()
    eq(U.byId["s2.sl"].value, 1, "a throw before the save: the slider back")
    eq(U.byId["cfg.msg"].text, "Not saved (error)", "Not saved (error)")
    eq(#lines("^%[ModManager%] WARN the setting failed: .*boom text"), 1, "one WARN 'the setting failed'")
    restore()
end

do -- TURN OFF: queued; CANCEL writes nothing; a throw sets the box back; a confirm that can't open asks nothing.
    local core, U = session()
    W.queue = {}
    local base = rowOf(U, "Mod Manager Base")
    toggleN(U, base); drain()
    ok(U.dialog(), "the confirm (after the tick)")
    U.accept()
    eq(W.files[TXT], TXT0, "TURN OFF queued: nothing written on return")
    drain()
    eq(W.files[TXT], (TXT0:gsub("ModManagerBase : 1", "ModManagerBase : 0")), "TURN OFF after the tick: ': 0'")
    ok(#U.hookCalls == 0, "no ui call inside the hook", hookNames(U))
    restore()

    core, U = session()
    W.queue = {}
    base = rowOf(U, "Mod Manager Base")
    toggleN(U, base); drain()
    local first = U.confirmed
    U.back("#confirm")
    drain()
    eq(W.files[TXT], TXT0, "CANCEL: nothing written")
    eq(isOn(U, base), true, "CANCEL: the box on")
    eq(#lines("TOGGLE"), 0, "no TOGGLE")
    first.onConfirm(); drain()
    eq(W.files[TXT], TXT0, "v2 story 23: a cancelled ask's action does nothing")
    toggleN(U, base); drain()
    first.onConfirm(); first.onCancel(); drain()
    eq(W.files[TXT], TXT0, "v2 story 23: nor once a later ask is open")
    U.accept(); drain()
    eq(#lines("^%[ModManager%] TOGGLE ModManagerBase off$"), 1, "v2 story 23: and the later ask still runs")
    restore()

    core, U = session()
    W.queue = {}
    base = rowOf(U, "Mod Manager Base")
    toggleN(U, base); drain()
    U.accept()
    W.failWrite = "mods%.txt%.mm%-tmp$"
    drain()
    eq(isOn(U, base), true, "TURN OFF can't write: the box back on")
    ok(U.byId.msg.visible and U.byId.msg.text == "Could not save the change", "TURN OFF can't write: the message")
    restore()

    core, U = session()
    base = rowOf(U, "Mod Manager Base")
    U.failConfirm = true
    toggleN(U, base)
    ok(not U.dialog() and isOn(U, base) == true and W.files[TXT] == TXT0, "v2 story 23: a raising confirm.open: nothing done")
    ok(U.byId.msg.text == "Could not save the change", "v2 story 23: the message line says so")
    eq(#lines("^%[ModManager%] WARN TURN OFF: the confirm could not be opened: .*boom"), 1, "v2 story 23: one WARN")
    eq(#lines("CONFIRM "), 0, "v2 story 23: no CONFIRM line")
    toggleN(U, base)
    eq(#lines("the confirm could not be opened"), 1, "v2 story 23: once")
    U.failConfirm = false
    toggleN(U, base)
    ok(U.dialog(), "v2 story 23: and the next try asks")
    restore()
end

do -- The guard: every toggle, pick, slide and click with the queue on makes no ui call inside the hook.
    local core, U = session()
    W.queue = {}
    local function step(f) f(); drain() end
    step(function() toggleN(U, rowOf(U, "Mod Manager Dep")) end)   -- off: the first restart icon
    step(function() toggleN(U, rowOf(U, "Mod Manager Dep")) end)   -- on
    step(function() toggleN(U, rowOf(U, "Mod Manager Base")) end)  -- the confirm
    step(function() U.accept() end)                                               -- TURN OFF
    step(function() toggleN(U, rowOf(U, "Mod Manager Base")) end)  -- back on
    step(function() cfgN(U, 1) end)                                        -- a gear
    step(function() cfgN(U, rowOf(U, "ModManagerFixture")) end)
    step(function() U.toggle("s1.cb") end)
    step(function() U.pick("s3.ch", 3) end)
    step(function() U.slide("s2.sl", 4) end)
    step(function() U.toggle("s4.cb") end)                                        -- a restart setting
    eq(#lines("TOGGLE"), 4, "the toggles ran")
    eq(#lines("SET "), 4, "the settings ran")
    ok(#U.hookCalls == 0, "no ui call inside the hook", hookNames(U))
    eq(#lines("WARN"), 0, "no WARN")
    restore()
end

-- ---------------------------------------------------------------- the alert
do -- Nucleus made for another game: the alert once; not again once seen holds the key.
    boot()
    W.files[MODS .. "\\Nucleus\\mod.json"] = MJ.Nucleus:gsub("V8%.2%.3", "V8.1.0"):gsub("26601774", "26000000")
    local core = newCore()
    connect(core)
    W.footer = "NUCLEAR NIGHTMARE EA V8.2.3"
    core.ui.entries[1].onClick()
    eq(#lines("^%[ModManager%] ALERT nucleus%-build$"), 1, "ALERT nucleus-build")
    ok(core.ui.open.alert, "the alert is open")
    local function t(id) return core.ui.byId[id] and core.ui.byId[id].text end
    eq(t("alert.heading"), "Nucleus isn't ready for this game version", "v2 story 29: heading (no catalog answer yet)")
    eq(t("alert.message"), "Some mods may not work until Nucleus is updated.", "v2 story 29: message")
    eq(t("alert.have2") .. "|" .. t("alert.have3"), "0.12.1|V8.1.0", "v2 story 29: Installed")
    eq(t("alert.need2") .. "|" .. t("alert.need3"), "Unknown|V8.2.3", "v2 story 29: Needed")
    eq(W.files[STATE], '{"version":1,"off":[],"seen":["nucleus-build 0.12.1 V8.2.3"]}', "the key in seen")
    core.ui.back("alert"); core.ui.open.main = nil
    core.ui.entries[1].onClick()
    eq(#lines("ALERT"), 1, "not again this session")
    restore()
    -- an alert window that can't open: nothing recorded, so the next open shows it
    boot()
    W.files[MODS .. "\\Nucleus\\mod.json"] = MJ.Nucleus:gsub("V8%.2%.3", "V8.1.0"):gsub("26601774", "26000000")
    core = newCore()
    connect(core)
    local realOpenW = core.ui.screen.open
    core.ui.screen.open = function(o) if o.id == "alert" then error("boom alert") end return realOpenW(o) end
    core.ui.entries[1].onClick()
    ok(#lines("ALERT") == 0 and W.files[STATE] == nil, "the alert failed to open: no ALERT line, no key saved")
    core.ui.screen.open = realOpenW
    core.ui.open.main = nil
    core.ui.entries[1].onClick()
    ok(#lines("ALERT nucleus%-build") == 1 and core.ui.open.alert, "the next open shows it")
    restore()
    -- a new session with the same state: no alert
    boot{ files = { [STATE] = '{"version":1,"off":[],"seen":["nucleus-build 0.12.1 V8.2.3"]}' } }
    W.files[MODS .. "\\Nucleus\\mod.json"] = MJ.Nucleus:gsub("V8%.2%.3", "V8.1.0"):gsub("26601774", "26000000")
    core = newCore()
    connect(core)
    core.ui.entries[1].onClick()
    eq(#lines("ALERT"), 0, "seen: no alert in a new session")
    ok(not core.ui.open.alert, "no alert window")
    -- another running version: a new key, the alert again
    W.footer = "NUCLEAR NIGHTMARE EA V8.3.0"
    core.ui.open.main = nil
    core.ui.entries[1].onClick()
    eq(#lines("ALERT"), 1, "another running game: a new key, one alert")
    restore()
end

do -- The running build from Steam's appmanifest two folders above the install folder.
    boot()
    -- the game folder C:\nn\copy\NuclearNightmare: install folder C:\nn\copy, two folders above it C:\ (steamapps)
    W.files["C:\\appmanifest_2909110.acf"] = '"AppState"\n{\n\t"appid"\t\t"2909110"\n\t"buildid"\t\t"26601774"\n}\n'
    local core = newCore()
    connect(core)
    core.ui.entries[1].onClick()
    eq(#lines("OPEN rows=%d+ total=%d+ lang=en game=V8%.2%.3 build=26601774 "), 1, "build read from the manifest")
    eq(#lines("STATUS ModManagerFixture build,dep | Made for game V0%.0%.0 %(build 1%)%. This game: V8%.2%.3 %(build 26601774%)"), 1, "the build compare uses it")
    restore()
    boot()
    W.menuUp = false
    core = newCore()
    connect(core)
    core.ui.entries[1].onClick()
    eq(#lines("OPEN rows=%d+ total=%d+ lang=en game=%- build=%- "), 1, "no live menu: the version unknown")
    eq(#lines("STATUS ModManagerFixture dep | "), 1, "unknown running game: no build icon")
    restore()
    -- UI design system story 30: MANAGE MODS's click only schedules the open: the window, the menu read and every core
    -- call run on the next game-thread tick, outside the click hook (a channel call inside it is answered wrongly while
    -- core's own native pre-hook on HandleButtonClicked waits on core's hook thread)
    boot()
    W.queue = {}
    core = newCore()
    local describes, describesInClick = 0, 0
    local realDescribe = core.settings.describe
    core.settings.describe = function(...)
        describes = describes + 1
        if W.inClick then describesInClick = describesInClick + 1 end
        return realDescribe(...)
    end
    connect(core)
    local finds, realFind = 0, FindAllOf
    FindAllOf = function(c) if W.inClick then finds = finds + 1 end return realFind(c) end
    local opens0, delayed0, d0 = core.ui.count("screen.open"), W.delayed, describes
    W.inClick = true
    core.ui.entries[1].rawOnClick()
    W.inClick = false
    local U = core.ui
    eq(U.count("screen.open"), opens0, "story 30: the click opens nothing at once")
    eq(W.delayed, delayed0 + 1, "story 30: the click schedules the open once (ExecuteInGameThreadWithDelay)")
    ok(finds == 0 and (W.kslInClick or 0) == 0 and describes == d0, "story 30: inside the click no FindAllOf, no liveness call and no settings read")
    drain()
    eq(U.count("screen.open"), opens0 + 1, "story 30: the next tick opens the window")
    ok(describes > d0 and describesInClick == 0, "story 30: the settings are read on that tick", describes - d0)
    eq(#lines("OPEN rows=%d+ total=%d+ lang=en game=V8%.2%.3 build=%- "), 1, "story 30: on that tick the live menu's footer gives the version")
    ok((W.kslCalls or 0) >= 1, "story 30: the menu was proved alive (KismetSystemLibrary:IsValid as a UFunction) before it was read")
    FindAllOf = realFind
    restore()
    -- a menu in the list that the game is destroying (KismetSystemLibrary:IsValid false): nothing of it is read, the
    -- version is unknown, the window still opens
    boot()
    W.menuAlive, W.deadReads = false, 0
    core = newCore()
    connect(core)
    core.ui.entries[1].onClick()
    eq(W.deadReads, 0, "story 30: a dead menu: no member of it is read")
    eq(#lines("OPEN rows=%d+ total=%d+ lang=en game=%- build=%- "), 1, "story 30: a dead menu: the version unknown, the window opens")
    restore()
    -- the liveness call raising counts as not alive (nothing read, the window opens)
    boot()
    W.kslRaise, W.deadReads = true, 0
    core = newCore()
    connect(core)
    core.ui.entries[1].onClick()
    eq(#lines("OPEN rows=%d+ total=%d+ lang=en game=%- build=%- "), 1, "story 30: the liveness call raises: not alive, the version unknown")
    restore()
end

-- ---------------------------------------------------------------- settings
do -- Configure's controls; SET; a refusal; a raise; a restart setting.
    local core, U = session()
    local fx = rowOf(U, "ModManagerFixture")
    cfgN(U, fx)
    ok(U.byId["s1.cb"].visible and U.byId["s2.sl"].visible and U.byId["s3.ch"].visible and U.byId["s4.cb"].visible and U.byId["s5.ro"].visible, "bool, int, enum, restart bool, source")
    eq(U.byId["s5.ro"].text, "Set by presets", "Set by presets")
    U.toggle("s1.cb")
    eq(#lines("^%[ModManager%] SET ModManagerFixture flag=true$"), 1, "SET ModManagerFixture flag=true")
    eq(core.settings.sets[1].value, true, "setFor(ModManagerFixture, flag, true)")
    U.pick("s3.ch", 2)
    eq(#lines("^%[ModManager%] SET ModManagerFixture mode=two$"), 1, "SET mode=two")
    U.slide("s2.sl", 7)
    eq(#lines("^%[ModManager%] SET ModManagerFixture example=7$"), 1, "SET example=7")
    -- refused: the control back, NOT SAVED (write-failed), one WARN
    core.settings.refuse = "write-failed disk full"
    U.slide("s2.sl", 3)
    eq(U.byId["s2.sl"].value, 7, "refused: the slider back")
    ok(U.byId["cfg.msg"].visible and U.byId["cfg.msg"].text == "Not saved (write-failed)", "NOT SAVED (write-failed)")
    eq(#lines("^%[ModManager%] WARN SET ModManagerFixture example not saved: write%-failed disk full$"), 1, "one WARN")
    core.settings.raise = "nucleus.settings.setFor: bad value: must be from 1 to 9"
    U.toggle("s1.cb")
    ok(U.byId["s1.cb"].checked == true and U.byId["cfg.msg"].text == "Not saved (error)", "a raise: the box back, Not saved (error)")
    -- the restart setting: its row gets the restart icon, the banner shows
    U.toggle("s4.cb")
    eq(#lines("^%[ModManager%] SET ModManagerFixture later=true$"), 1, "SET later=true")
    ok(not U.byId["cfg.msg"].visible, "a success clears the message")
    fx = rowOf(U, "ModManagerFixture")
    eq(icons(U, fx), "warning", "the fixture: its first problem's icon")
    eq(#lines("^%[ModManager%] STATUS ModManagerFixture build,dep,restart | "), 1, "the fixture: build, dependency, restart")
    ok(U.byId["dp.st1"].visible and not U.byId["dp.st4"], "the panel: its first status lines (of four), as many as its box holds")
    ok(bannerOn(U), "the banner")

    ok(not U.byId["s4.rs"].dimmed, "the restart mark undimmed")
    -- a later open still sees it pending (describe at the open)
    U.back("configure"); U.open.main = nil; U.entries[1].onClick()
    eq(#lines("^%[ModManager%] STATUS ModManagerFixture build,dep,restart | "), 1, "pending after reopening (no new STATUS line)")
    ok(bannerOn(U), "pending after reopening: the banner")
    eq(#W.writes, 0, "settings never write a file of the Mod Manager's own (only through core.settings)")
    restore()
end

do -- UI design system story 4: Configure's custom markers, RESET ROW (Y) and RESET ALL (X) through the SET path; nothing
    -- for a setting without a default or a read-only one; a refused reset: NOT SAVED and the control back.
    local core, U = session()
    local fx = rowOf(U, "ModManagerFixture")
    cfgN(U, fx)
    ok(U.byId["s1.mk"].image == nil and U.byId["s3.mk"].image == nil, "every setting at its default: no marker")
    U.toggle("s1.cb"); U.pick("s3.ch", 2)
    ok(U.byId["s1.mk"].image and U.byId["s3.mk"].image, "two settings off their defaults: two markers")
    U.setFocus("configure", "s1.cb")
    ok(U.key("y"), "Y")
    eq(#lines("^%[ModManager%] SET ModManagerFixture flag=false$"), 1, "Y: SET flag=false (its default)")
    ok(U.byId["s1.mk"].image == nil and U.byId["s1.cb"].checked == false and U.byId["s3.mk"].image ~= nil, "Y: its marker gone, its box back; the other stays")
    U.toggle("s1.cb")
    local n0 = #core.settings.sets
    U.key("x")
    eq(#core.settings.sets - n0, 2, "X: two sets (RESET ALL, no confirm)")
    ok(#lines("^%[ModManager%] SET ModManagerFixture flag=false$") == 2 and #lines("^%[ModManager%] SET ModManagerFixture mode=one$") == 1, "X: SET flag=false and mode=one")
    ok(U.byId["s1.mk"].image == nil and U.byId["s3.mk"].image == nil, "X: every marker gone")
    n0 = #core.settings.sets
    U.setFocus("configure", "s5.ro"); U.key("y")
    U.setFocus("configure", "s2.sl"); U.key("y")
    U.key("x")
    eq(#core.settings.sets, n0, "nothing for a read-only setting, one at its default, or nothing custom")
    -- a refused reset
    U.pick("s3.ch", 3)
    core.settings.refuse = "write-failed disk full"
    U.setFocus("configure", "s3.ch"); U.key("y")
    ok(U.byId["cfg.msg"].visible and U.byId["cfg.msg"].text == "Not saved (write-failed)" and not U.byId["cfg.note"].visible, "refused: NOT SAVED (write-failed) in the note's place")
    ok(U.byId["s3.ch"].index == 3 and U.byId["s3.mk"].image ~= nil, "refused: the control put back, the marker stays")
    restore()
end

-- ---------------------------------------------------------------- state.json
do -- Corrupt state.json: empty, one WARN; rewritten on the next save.
    local core, U = session{ files = { [STATE] = '{"off":' } }
    eq(#lines("^%[ModManager%] WARN Mods/ModManager/state%.json is not valid"), 1, "corrupt: one WARN")
    toggleN(U, rowOf(U, "Mod Manager Dep"))
    eq(W.files[STATE], '{"version":1,"off":["ModManagerDep"],"seen":[]}', "rewritten on the next save")
    restore()
end
do -- A state.json that can't be saved: one WARN, the toggle stands (mods.txt is the truth).
    local core, U = session()
    W.failWrite = "state%.json%.mm%-tmp$"
    toggleN(U, rowOf(U, "Mod Manager Dep"))
    eq(W.files[TXT], TXT0:gsub("ModManagerDep : 1", "ModManagerDep : 0"), "mods.txt written")
    eq(#lines("^%[ModManager%] WARN Mods/ModManager/state%.json could not be saved"), 1, "one WARN")
    eq(#lines("TOGGLE ModManagerDep off"), 1, "TOGGLE logged")
    restore()
end

-- ---------------------------------------------------------------- Quit
-- ---------------------------------------------------------------- Restart now (story 8)
local function restartSession(o)
    boot()
    local core = newCore()
    local R = o ~= false and fakeRestart(core, o) or nil
    connect(core)
    core.ui.entries[1].onClick()
    return core, core.ui, R
end
do -- Nothing pending: RESTART NOW made, hidden; mode asked once per session, logged.
    local core, U, R = restartSession()
    ok(U.byId.restart and U.byId.restart.kind == "button" and U.byId.restart.label == "RESTART NOW", "RESTART NOW made")
    ok(not U.byId.restart.visible, "nothing pending: RESTART NOW hidden")
    eq(#lines("^%[ModManager%] RESTARTMODE direct$"), 1, "RESTARTMODE direct")
    core.ui.open.main = nil
    core.ui.entries[1].onClick()
    eq(R.calls.mode, 1, "mode asked once per session")
    restore()
end
do -- Pending, mode direct: RESTART NOW and no QUIT GAME; a click starts the helper, logs RESTART, quits.
    local core, U, R = restartSession()
    toggleN(U, rowOf(U, "Mod Manager Dep"))
    ok(U.byId.restart.visible and U.byId.quit == nil, "pending: RESTART NOW shown, no QUIT GAME button")
    eq(U.byId.msg.text, BANNER, "pending with RESTART NOW: the plain pending text")
    local finds = W.finds
    U.byId.restart.onClick()
    ok(W.finds > finds, "the PlayerController found fresh")
    eq(R.calls.start, 1, "start called once")
    eq(#lines("^%[ModManager%] RESTART mode=direct pending=1$"), 1, "RESTART mode=direct pending=1")
    eq(#W.quits, 1, "QuitGame called once")
    ok(W.quits[1] and W.quits[1][1] == "world" and W.quits[1][3] == 0 and W.quits[1][4] == false, "QuitGame(world, pc, 0 (Quit), false)")
    eq(#lines("WARN"), 0, "no WARN")
    restore()
end
do -- "already started" (a helper is already waiting): still RESTART and the quit; steam mode is logged as such.
    local core, U, R = restartSession{ mode = "steam", starts = { { false, "already started" } } }
    toggleN(U, rowOf(U, "Mod Manager Dep"))
    U.byId.restart.onClick()
    eq(#lines("^%[ModManager%] RESTART mode=steam pending=1$"), 1, "already started: RESTART mode=steam pending=1")
    eq(#W.quits, 1, "already started: QuitGame called")
    restore()
end
for _, why in ipairs({ "helper missing", "start failed: 5", "unsupported launch", "command line too long", "native part missing" }) do
    -- Any other answer: no quit, the message line, one WARN per reason (a second click adds none).
    local core, U, R = restartSession{ starts = { { false, why } } }
    toggleN(U, rowOf(U, "Mod Manager Dep"))
    U.byId.restart.onClick()
    U.byId.restart.onClick()
    eq(#W.quits, 0, why .. ": no quit")
    eq(#lines("RESTART mode"), 0, why .. ": no RESTART line")
    ok(U.byId.msg.visible and U.byId.msg.text == "Can't restart: quit from the game's menu and start the game again.", why .. ": the message line", U.byId.msg.text)
    eq(#lines("^%[ModManager%] WARN RESTART NOW could not restart the game %(" .. why:gsub("%p", "%%%0") .. "%); the game keeps running$"), 1, why .. ": one WARN")
    ok(U.byId.restart.visible, why .. ": RESTART NOW stays")
    restore()
end
do -- A QuitGame that raises: one WARN, the game keeps running.
    local core, U = restartSession()
    toggleN(U, rowOf(U, "Mod Manager Dep"))
    local realSFO = StaticFindObject
    StaticFindObject = function(p) if p:find("KismetSystemLibrary", 1, true) then return { IsValid = function() return true end, QuitGame = function() error("boom quit") end } end return realSFO(p) end
    U.byId.restart.onClick()
    eq(#W.quits, 0, "a failed quit: no quit")
    eq(#lines("^%[ModManager%] WARN RESTART NOW failed: .*boom quit"), 1, "one WARN")
    restore()
end
do -- start() raising: no quit, the message line, one WARN.
    local core, U, R = restartSession{ starts = { { "raise" } } }
    toggleN(U, rowOf(U, "Mod Manager Dep"))
    U.byId.restart.onClick()
    eq(#W.quits, 0, "raise: no quit")
    eq(#lines("^%[ModManager%] WARN RESTART NOW could not restart the game %(.*boom start.*%)"), 1, "raise: one WARN")
    ok(U.byId.msg.visible, "raise: the message line")
    restore()
end
do -- Neither a manifest nor steam_appid.txt (mode nil): no footer button while pending; the text says how to restart.
    local core, U, R = restartSession{ mode = false }
    eq(#lines("^%[ModManager%] RESTARTMODE none %(unsupported launch%)$"), 1, "RESTARTMODE none (unsupported launch)")
    toggleN(U, rowOf(U, "Mod Manager Dep"))
    eq(U.byId.msg.text, BANNER_QUIT, "mode nil: the pending text says to quit from the game's menu")
    ok(not U.byId.restart.visible and U.byId.quit == nil, "mode nil: no RESTART NOW, no QUIT GAME")
    eq(R.calls.start, 0, "mode nil: start never called")
    restore()
end
do -- An older core without core.restart: no RESTART NOW; the pending text says how to restart.
    local core, U = restartSession(false)
    eq(#lines("^%[ModManager%] RESTARTMODE none %(Nucleus has no core%.restart%)$"), 1, "no core.restart: RESTARTMODE none")
    toggleN(U, rowOf(U, "Mod Manager Dep"))
    ok(U.byId.msg.text == BANNER_QUIT and not U.byId.restart.visible, "no core.restart: the instruction, no RESTART NOW")
    restore()
end
do -- mode() raising: treated as none.
    boot()
    local core = newCore()
    core.restart = { mode = function() error("boom mode") end, start = function() return true end }
    connect(core)
    core.ui.entries[1].onClick()
    local U = core.ui
    toggleN(U, rowOf(U, "Mod Manager Dep"))
    ok(not U.byId.restart.visible, "mode raising: RESTART NOW absent")
    eq(#lines("^%[ModManager%] RESTARTMODE none %(.*boom mode"), 1, "mode raising: RESTARTMODE none (...)")
    restore()
end

-- ---------------------------------------------------------------- staged changes (v2 story 3)
-- core.apply: o.status is what status() answers (staged/result/...; a start() that succeeds turns pending or interrupted
-- into waiting); o.start: start()'s answer ({ true } by default, { false, why }, { "raise" }); o.statusRaises.
local TXN = "0123456789abcdef0123456789abcdef"
local function fakeApply(core, o)
    o = o or {}
    local A = { calls = { status = 0, start = 0, ack = 0 }, acked = {}, st = { staged = "none", result = "none", txn = "", reason = "", path = "", attempts = 0, changes = 0 } }
    for k, v in pairs(o.status or {}) do A.st[k] = v end
    core.apply = {
        status = function()
            A.calls.status = A.calls.status + 1
            if o.statusRaises then error("boom status") end
            local c = {} for k, v in pairs(A.st) do c[k] = v end
            return c
        end,
        start = function()
            A.calls.start = A.calls.start + 1
            local a = o.start or { true }
            if a[1] == "raise" then error("boom apply") end
            if a[1] == true then A.st.staged = "waiting" return true end
            return nil, a[2]
        end,
        ack = function(txn)
            A.calls.ack = A.calls.ack + 1
            A.acked[#A.acked + 1] = txn
            if txn ~= A.st.txn then return nil, "txn mismatch" end
            A.st.result = "none"
            return true
        end,
    }
    return A
end
local function applySession(o, restart)
    boot()
    local core = newCore()
    fakeRestart(core, restart)
    local A = o ~= false and fakeApply(core, o) or nil
    connect(core)
    return core, core.ui, A
end
local function reopen(core) core.ui.open.main = nil core.ui.entries[1].onClick() end

do -- A change staged at launch, no helper: start() at onReady; one pending change: RESTART NOW, the banner (AC 3).
    local core, U, A = applySession{ status = { staged = "pending", txn = TXN, changes = 2 } }
    eq(A.calls.start, 1, "pending: start() once at onReady")
    eq(#lines("^%[ModManager%] APPLY status staged=pending result=none changes=2 attempts=0$"), 1, "APPLY status line")
    eq(#lines("^%[ModManager%] APPLY start ok$"), 1, "APPLY start ok")
    core.ui.entries[1].onClick()
    ok(U.byId.restart.visible and bannerOn(U), "staged: RESTART NOW and the banner show")
    eq(#lines("^%[ModManager%] APPLY staged waiting$"), 1, "the status re-read at the open: waiting")
    ok(msgNone(U), "no result: no message")
    eq(A.calls.ack, 0, "no result: no ack")
    U.byId.restart.onClick()
    eq(#lines("^%[ModManager%] RESTART mode=direct pending=1$"), 1, "RESTART NOW: pending=1 (the staged change)")
    eq(#W.quits, 1, "RESTART NOW quits")
    eq(#badWrites(), 0, "nothing written outside the allowed paths")
    restore()
end
do -- Interrupted: start() too. waiting (a helper of this session already waits) and applying: no start, still pending.
    local core, U, A = applySession{ status = { staged = "interrupted", txn = TXN, changes = 1 } }
    eq(A.calls.start, 1, "interrupted: start() at onReady")
    restore()
    for _, st in ipairs({ "waiting", "applying" }) do
        core, U, A = applySession{ status = { staged = st, txn = TXN, changes = 1 } }
        eq(A.calls.start, 0, st .. ": no start()")
        core.ui.entries[1].onClick()
        ok(U.byId.restart.visible and bannerOn(U), st .. ": pending (RESTART NOW, the banner)")
        restore()
    end
end
do -- start() refused or raising: logged, the change still counts as pending.
    for _, a in ipairs({ { { false, "helper missing" }, "helper missing" }, { { "raise" }, ".*boom apply" } }) do
        local core, U, A = applySession{ status = { staged = "pending", txn = TXN, changes = 1 }, start = a[1] }
        eq(#lines("^%[ModManager%] APPLY start " .. a[2]), 1, "APPLY start " .. a[2])
        core.ui.entries[1].onClick()
        ok(U.byId.restart.visible and bannerOn(U), a[2] .. ": still pending")
        restore()
    end
end
do -- Nothing staged, no result: no start, nothing pending, no message.
    local core, U, A = applySession{}
    eq(A.calls.start, 0, "none: no start()")
    eq(#lines("^%[ModManager%] APPLY status staged=none result=none changes=0 attempts=0$"), 1, "none: the APPLY status line")
    core.ui.entries[1].onClick()
    ok(not U.byId.restart.visible and U.byId.msg.text == " ", "none: no button, banner or message")
    restore()
end
for _, c in ipairs({
    { result = "applied", reason = "", path = "", staged = "none", msg = "The staged change was applied.", line = "APPLY result applied reason=%- path=%- attempts=1$" },
    { result = "failed", reason = "locked", path = "NuclearNightmare\\Content\\Paks\\A_P.pak", staged = "pending",
        msg = "A staged change could not be applied (NuclearNightmare\\Content\\Paks\\A_P.pak). It is tried again at the next restart.",
        line = "APPLY result failed reason=locked path=NuclearNightmare\\Content\\Paks\\A_P%.pak attempts=1$" },
    { result = "failed", reason = "game-running", path = "", staged = "pending",
        msg = "A staged change could not be applied (game-running). It is tried again at the next restart.", line = "APPLY result failed reason=game%-running path=%- attempts=1$" },
    { result = "discarded", reason = "staged-file-mismatch", path = "x", staged = "none", msg = "A staged change could not be applied and was dropped.",
        line = "APPLY result discarded reason=staged%-file%-mismatch path=x attempts=1$" },
}) do -- A result: the message line on the first open only, then acked once with its txn (AC 3: the message appears once).
    local core, U, A = applySession{ status = { staged = c.staged, result = c.result, reason = c.reason, path = c.path, txn = TXN, attempts = 1, changes = c.staged == "none" and 0 or 1 } }
    eq(A.calls.ack, 0, c.result .. ": nothing acked before the window opens")
    core.ui.entries[1].onClick()
    ok(U.byId.msg.visible and U.byId.msg.text == c.msg, c.result .. ": the message line", U.byId.msg.text)
    eq(#lines("^%[ModManager%] " .. c.line), 1, c.result .. ": the APPLY result line")
    eq(A.calls.ack, 1, c.result .. ": acked once")
    eq(A.acked[1], TXN, c.result .. ": acked with its txn")
    eq(#lines("^%[ModManager%] APPLY ack ok$"), 1, c.result .. ": APPLY ack ok")
    ok(U.byId.restart.visible == (c.staged ~= "none"), c.result .. ": pending only while staged")
    reopen(core)
    ok(msgNone(U), c.result .. ": no message on the next open")
    eq(A.calls.ack, 1, c.result .. ": not acked again")
    eq(#lines("APPLY result"), 1, c.result .. ": one APPLY result line")
    restore()
end
do -- An ack refused (another result came in between): logged; the message still showed once.
    local core, U, A = applySession{ status = { result = "applied", txn = TXN, attempts = 1 } }
    A.st.txn = ("f"):rep(32)
    core.ui.entries[1].onClick()
    eq(#lines("^%[ModManager%] APPLY ack txn mismatch$"), 1, "APPLY ack txn mismatch")
    reopen(core)
    eq(A.calls.ack, 1, "a refused ack is not retried in the session")
    restore()
end
do -- An older core without core.apply: one line, the rest as before.
    local core, U = applySession(false)
    eq(#lines("^%[ModManager%] APPLY none %(Nucleus has no core%.apply%)$"), 1, "no core.apply: APPLY none")
    core.ui.entries[1].onClick()
    ok(not U.byId.restart.visible and msgNone(U), "no core.apply: nothing pending, no message")
    eq(#lines("WARN"), 0, "no core.apply: no WARN")
    restore()
end
do -- status() raising: one WARN per reason, nothing pending.
    local core, U, A = applySession{ statusRaises = true }
    core.ui.entries[1].onClick()
    reopen(core)
    eq(#lines("^%[ModManager%] WARN the staged change's status could not be read %(.*boom status.*%)$"), 1, "status raising: one WARN")
    ok(not U.byId.restart.visible, "status raising: nothing pending")
    restore()
end

do -- The game folder can't be read: one WARN, an empty list, the window still opens; a toggle can't be saved.
    boot()
    local core = newCore()
    connect(core)
    W.noTree = true
    core.ui.entries[1].onClick()
    core.ui.open.main = nil
    core.ui.entries[1].onClick()
    eq(#lines("^%[ModManager%] WARN the game folder could not be read %(IterateGameDirectories failed: .*%); the list is empty$"), 1, "no tree: one WARN")
    eq(core.ui.count("screen.open"), 2, "no tree: the window still opens")
    eq(#lines("OPEN rows=0 total=0"), 2, "no tree: empty")
    restore()
end

do -- Many distinct warnings: at most 64 lines plus one saying the rest are dropped.
    boot()
    local core = newCore()
    connect(core)
    for i = 1, 80 do
        local n = string.format("Bad%02d", i)
        W.folders[n] = { "mod.json" }
        W.files[MODS .. "\\" .. n .. "\\mod.json"] = "["
    end
    core.ui.entries[1].onClick()
    eq(#lines("^%[ModManager%] WARN Bad%d+/mod%.json"), 64, "64 warnings")
    eq(#lines("^%[ModManager%] WARN more than 64 different warnings"), 1, "then one line")
    restore()
end

do -- German: the entry label table carries every language; the window follows the game's language.
    boot()
    local core = newCore()
    connect(core)
    W.lang = "de-AT"
    core.ui.entries[1].onClick()
    eq(#lines("OPEN rows=%d+ total=%d+ lang=de%-AT"), 1, "the language read at the click")
    eq(core.ui.titles.main.title, "Mod Manager", "no de table shipped: English (the panel's title)")
    restore()
end

do -- The sources: no shell, no load of data; writes only through the adapter's three primitives.
    for _, f in ipairs({ "main", "screen", "status", "modstxt", "files", "state", "json", "strings", "catalog", "browse", "manager", "rows", "report" }) do
        local src = assert(realOpen(ROOT .. "/Scripts/" .. f .. ".lua", "rb")):read("a"):gsub("%-%-[^\n]*", "")
        ok(not src:find("popen") and not src:find("os%.execute") and not src:find("loadfile") and not src:find("[^%w_%.:]load%(")
            and not src:find("os%.rename") and not src:find("os%.remove") and not src:find('"wb"') and not src:find('"w"'),
            f .. ".lua: no shell, no load, no direct file write")
    end
end

-- ---------------------------------------------------------------- v2 story 4: the catalog and Browse
local POLLCAPS = { maxBytes = 9437184, maxDepth = 66, maxValues = 2000000, maxString = 4194304 } -- core.catalog.poll's
local function fixture(name)
    local t = assert(realOpen(ROOT .. "/test/unit/fixtures/" .. name, "rb")):read("a")
    return assert(require("nucleus.json").decode(t, POLLCAPS))
end
local NOW = 1795233548 -- 2026-11-21T03:59:08Z: the ok fixture's index is 3 hours old, its revoked list 21 days
local realTime = os.time
-- A fake core.catalog: refresh() gives jobs 1, 2, ... (or o.refresh(n)'s answer); poll(job) answers o.poll(n, job) for
-- the n-th poll.
local function fakeCatalog(o)
    local F = { refreshes = 0, polls = 0 }
    F.api = {
        refresh = function()
            F.refreshes = F.refreshes + 1
            if o.refresh then return o.refresh(F.refreshes) end
            return F.refreshes
        end,
        poll = function(job) F.polls = F.polls + 1 return o.poll(F.polls, job) end,
        -- catalogs by URL (story 5): core's pure resolve, the real one
        resolve = function(...) return require("nucleus.catalog").resolve(...) end,
        -- v2 story 5: stage(list) answers o.stage(n, list) (a job 101, 102, ... by default)
        stage = function(list) F.stages = (F.stages or 0) + 1 F.staged = list if o.stage then return o.stage(F.stages, list) end return 100 + F.stages end,
        -- v2 story 6: unstage(id, version) answers o.unstage(n, id, version) (a job 201, 202, ... by default)
        unstage = function(id, version, ...)
            assert(select("#", ...) == 0 and type(id) == "string" and type(version) == "string", "unstage(id, version)")
            F.unstages = (F.unstages or 0) + 1 F.unstaged = { id = id, version = version }
            if o.unstage then return o.unstage(F.unstages, id, version) end
            return 200 + F.unstages
        end,
    }
    return F
end
local function done(outcome, payload, message) return function() return "done", { outcome = outcome, message = message or "", payload = payload } end end
-- One game-thread tick: what was queued before it (a poll, a deferred click) runs; what that queues waits.
local function tick() local q = W.queue W.queue = {} for _, f in ipairs(q) do f() end end
-- A session with a fake catalog; W.queue on (nothing scheduled runs until tick). Returns core, U, F.
local function browseSession(o)
    boot()
    if o.footer then W.footer = o.footer end
    W.queue = {}
    os.time = function() return NOW end
    local F = fakeCatalog(o)
    local core = newCore{ catalog = F.api }
    connect(core)
    return core, core.ui, F
end
-- v2 story 9: MANAGE MODS, then the BROWSE tab (a click on it, run on the next tick).
local function openBrowse(core)
    local U = core.ui
    U.open.main = nil
    U.order = {}
    U.entries[1].onClick()
    ok(tab(U, "browse"), "the main window has the BROWSE tab")
    tick()
    return U
end
local function endSession() os.time = realTime restore() end
-- The names of the rows shown (the name line up to its two spaces).
local function names(U)
    local t = {}
    for n = 1, 256 do
        local el = U.byId["m" .. n]
        if not el then break end
        if el.visible then t[#t + 1] = U.byId["m" .. n .. ".nm"].label end
    end
    return table.concat(t, ",")
end
-- Row n's state text (the sub line up to its " · ").
local function stateOf(U, n) return (U.byId["m" .. n .. ".sub"].text:gsub(" · .*$", "")) end
-- v2 story 13: an INSTALLED row's flag word ("" for none) and its state column's word.
local function flagOf(U, n) local el = U.byId["m" .. n .. ".ft"] return (el and el.visible) and el.text or "" end

do -- v2 story 29: the catalog arrives while the alert is open: it is filled again in place; OKAY closes it.
    local OLD = MJ.Nucleus:gsub("V8%.2%.3", "V8.1.0"):gsub("26601774", "26000000")
    local ready = false
    local core, U = browseSession{ poll = function()
        if not ready then return "running" end
        return done("ok", fixture("catalog-ok.json"), "index serial 2 verified")()
    end }
    W.files[MODS .. "\\Nucleus\\mod.json"] = OLD
    local function t(id) return U.byId[id] and U.byId[id].text end
    U.entries[1].onClick()
    tick()
    ok(U.open.alert, "the alert while the refresh runs")
    eq(t("alert.need2"), "Unknown", "refresh running: Unknown")
    local state = W.files[STATE]
    ready = true
    tick()
    tick()
    eq(#lines("CATALOG done outcome=ok"), 1, "the catalog arrived")
    eq(t("alert.heading"), "Nucleus is out of date", "the open alert's heading changes")
    eq(t("alert.need2"), "0.22.0", "and its cell")
    eq(t("alert.message"), "Some mods may not work until you update Nucleus.", "and its message")
    eq(#lines("ALERT nucleus%-build"), 1, "no second ALERT line")
    eq(W.files[STATE], state, "no second state write")
    local hooks = #U.hookCalls
    U.click("alert.ok")
    eq(#U.hookCalls, hooks, "OKAY: no ui call inside the hook")
    tick()
    ok(not U.open.alert, "OKAY closes it")
    eq(#lines("WARN"), 0, "no WARN")
    endSession()
    -- a fault while filling: logged once, the alert stays
    ready = false
    core, U = browseSession{ poll = function()
        if not ready then return "running" end
        return done("ok", fixture("catalog-ok.json"), "index serial 2 verified")()
    end }
    W.files[MODS .. "\\Nucleus\\mod.json"] = OLD
    U.entries[1].onClick()
    tick()
    local real = U.text.set
    U.text.set = function(h, v) if tostring(v) == "Nucleus is out of date" then error("boom fill") end return real(h, v) end
    ready = true
    tick()
    tick()
    eq(#lines("WARN.*the alert couldn't be updated"), 1, "a fault is logged once")
    eq(#lines("CATALOG done outcome=ok"), 1, "and the refresh finishes")
    ok(U.open.alert, "the alert stays")
    endSession()
end

do -- Online: the startup refresh, polled every 250 ms from the game thread, then BROWSE.
    local core, U, F = browseSession{ poll = function(n) if n == 1 then return "running" end return done("ok", fixture("catalog-ok.json"), "index serial 2 verified")() end }
    eq(#lines("^%[ModManager%] CATALOG refresh job=1$"), 1, "online: the startup refresh")
    eq(F.polls, 0, "online: nothing polled inside onReady")
    eq(W.delayed, 1, "online: one poll scheduled")
    tick()
    eq(F.polls, 1, "online: first poll: running")
    eq(#lines("CATALOG done"), 0, "online: not done yet")
    tick()
    eq(#lines("^%[ModManager%] CATALOG done outcome=ok source=network packages=5 index_issued=2026%-11%-21T00:59:08Z$"), 1, "online: CATALOG done")
    eq(#lines("^%[ModManager%] BUILD 26601774 from=index$"), 1, "online: BUILD from the index (no appmanifest)")
    eq(#lines("^%[ModManager%] BROWSE pkg "), 5, "online: one BROWSE pkg line per package")
    eq(#lines("BROWSE pkg nuclearnightmare%-community%.base "), 0, "online: no base line")
    eq(#lines("BROWSE pkg nuclearnightmare%-community%.base%-installer"), 0, "online: no installer line")
    eq(#lines("^%[ModManager%] BROWSE pkg nuclearnightmare%-community%.hud%-clock v=0%.3%.0 cat=ui,qol scope=client state=available core=ok$"), 1, "online: HUD Clock's line")
    eq(#lines("^%[ModManager%] BROWSE pkg nuclearnightmare%-community%.mod%-manager v=0%.4%.0 cat=tools,ui scope=client state=update core=needs$"), 1, "online: Mod Manager (0.2.0 installed, core 0.12.1 < 0.21.0)")
    tick()
    eq(F.polls, 2, "online: the chain stopped at done")
    U = openBrowse(core)
    ok(U.open.main and U.byId.tabs.sel == "browse" and not U.open.browse, "online: the BROWSE tab of the one window (no second window)")
    eq(#lines("^%[ModManager%] BROWSE open shown=5 total=5 state=ok$"), 1, "online: BROWSE open")
    eq(#lines("^%[ModManager%] BROWSE filter cat=all show=all scope=all for=game q= shown=5 ids=nuclearnightmare%-community%.hud%-clock,nuclearnightmare%-community%.waypoints,nuclearnightmare%-community%.mod%-manager,nuclearnightmare%-community%.nucleus,nuclearnightmare%-community%.whistle%-mute$"), 1, "online: the filter line, sorted by name")
    eq(names(U), "HUD Clock,Map Waypoints+,Mod Manager,Nucleus (Mod Core),Whistle Emote Mute", "online: the rows")
    eq(U.byId.msg.text, "Catalog updated 3 hours ago - Revocations checked 21 days ago", "online: the age line")
    ok(U.byId.msg.text:find("^Catalog updated"), "online: no status line (story 4: the age on the message line)")
    ok(U.byId.fline.shown == 5 and U.byId.fline.total == 5 and #U.byId.fline.filters == 0, "online: the filter line SHOWING 5 OF 5 (v2 story 14)")
    -- a filter (inside core's hook: nothing done there), then after the hook
    local h0 = #U.hookCalls
    U.pick("f.cat", 5) -- AUDIO
    eq(#U.hookCalls, h0, "a filter's change does no ui work inside the hook")
    tick()
    eq(#lines("^%[ModManager%] BROWSE filter cat=audio show=all scope=all for=game q= shown=1 ids=nuclearnightmare%-community%.whistle%-mute$"), 1, "CATEGORY audio")
    U.pick("f.cat", 15) -- MAPS
    tick()
    eq(#lines("^%[ModManager%] BROWSE filter cat=maps show=all scope=all for=game q= shown=0 ids=%-$"), 1, "CATEGORY maps: none")
    ok(U.byId.nomatch.visible and U.byId.nomatch.text == "No mods match" and U.byId.msg.text == " ", "no match: NO MODS MATCH in the list, the corner blank")
    ok(not U.byId["dp.none"].visible, "no match: a blank panel")
    ok(U.byId.fline.shown == 0 and U.byId.fline.total == 5 and U.byId.fline.filters[1] == "Category: Maps", "no match: SHOWING 0 OF 5, CATEGORY: MAPS")
    U.pick("f.cat", 1); U.pick("f.for", 2) -- ALL; READY TO RUN: not Mod Manager (needs Nucleus 0.21.0)
    tick()
    eq(#lines("show=all scope=all for=ready q= shown=4 "), 1, "FOR READY TO RUN drops a mod that needs a newer Nucleus")
    U.pick("f.for", 1)
    tick()
    local h1 = #U.hookCalls
    U.typeText("q", "clock")
    eq(#U.hookCalls, h1, "typing does no ui work inside the hook")
    tick()
    eq(#lines("^%[ModManager%] BROWSE filter cat=all show=all scope=all for=game q=clock shown=1 ids=nuclearnightmare%-community%.hud%-clock$"), 1, "search clock")
    eq(names(U), "HUD Clock", "search clock: one row")
    U.commit("q") tick()
    eq(#lines("q=clock shown=1"), 2, "a commit fills again (Enter)")
    eq(U.focused, "m1.nm", "a commit: the first row focused")
    -- the needsCore warning on Mod Manager's row
    U.typeText("q", "manage") tick()
    eq(U.byId["m1.w"].image.icon, "warning", "needsCore: the warning icon")
    eq(U.byId["m1.w"].tooltip, "Needs Nucleus >=0.21.0", "needsCore: its tooltip")
    eq(stateOf(U, 1), "Update 0.2.0 → 0.4.0", "state text: update")
    -- the details panel follows the focused row
    eq(U.byId["dp.title"].text, "Mod Manager", "the panel: the title")
    eq(U.byId["dp.n1.v"].text, "Nucleus 0.12.0 or later · you have 0.12.1", "the panel: the installed mod.json's need (R10), not the update's")
    eq(U.byId["dp.n1.i"].visible, false, "the panel: met, no icon")
    ok(U.byId["dp.ver"].text:find("^0%.2%.0 · "), "the panel: the installed version", U.byId["dp.ver"].text)
    -- REFRESH: a second job, a second done
    U.click("refresh") tick()
    eq(#lines("^%[ModManager%] CATALOG refresh job=2$"), 1, "REFRESH: a second job")
    eq(U.byId.msg.text, "Checking catalog...", "REFRESH: checking")
    tick()
    eq(#lines("CATALOG done outcome=ok"), 2, "REFRESH: a second done")
    eq(#lines("^%[ModManager%] BROWSE pkg "), 5, "REFRESH: unchanged packages are not logged again")
    eq(#lines("WARN"), 0, "online: no WARN")
    eq(W.async, 0, "never LoopAsync or ExecuteInGameThread")
    endSession()
end

do -- Still running when Browse opens: CHECKING; the list fills in when done arrives; REFRESH meanwhile is busy.
    local release = false
    local core, U, F = browseSession{ poll = function() if not release then return "running" end return done("ok", fixture("catalog-ok.json"))() end }
    tick()
    U = openBrowse(core)
    eq(#lines("^%[ModManager%] BROWSE open shown=0 total=0 state=checking$"), 1, "running: BROWSE open state=checking")
    eq(U.byId.msg.text, "Checking catalog...", "running: Checking catalog...")
    U.click("refresh") tick()
    eq(F.refreshes, 1, "busy: no second job")
    eq(#lines("^%[ModManager%] CATALOG refresh busy$"), 1, "busy: logged")
    eq(U.byId.msg.text, "Catalog busy", "busy: CATALOG BUSY (the message line)")
    release = true
    tick()
    eq(#lines("CATALOG done outcome=ok"), 1, "running: done")
    eq(names(U), "HUD Clock,Map Waypoints+,Mod Manager,Nucleus (Mod Core),Whistle Emote Mute", "running: the open window filled in")
    eq(F.refreshes, 1, "busy: never retried by itself")
    endSession()
end

do -- core's "busy" answer at REFRESH: CATALOG BUSY, no retry.
    local core, U, F = browseSession{ refresh = function(n) if n == 1 then return 1 end return nil, "busy" end, poll = done("ok", fixture("catalog-ok.json")) }
    tick()
    U = openBrowse(core)
    U.click("refresh") tick()
    eq(#lines("^%[ModManager%] CATALOG refresh busy$"), 1, "core busy: logged")
    eq(U.byId.msg.text, "Catalog busy", "core busy: CATALOG BUSY (the message line)")
    tick() tick()
    eq(F.refreshes, 2, "core busy: not retried")
    endSession()
end

do -- Offline with a verified copy: the same list, OFFLINE: SAVED CATALOG and the copy's ages.
    local core, U = browseSession{ poll = done("ok", fixture("catalog-copy.json")) }
    tick()
    eq(#lines("^%[ModManager%] CATALOG done outcome=ok source=copy packages=5 "), 1, "copy: CATALOG done source=copy")
    U = openBrowse(core)
    eq(#lines("BROWSE open shown=5 total=5 state=copy$"), 1, "copy: state=copy")
    eq(U.byId.msg.text, "Offline: saved catalog - Catalog updated 3 hours ago - Revocations checked 21 days ago", "copy: OFFLINE and the ages")
    endSession()
end

do -- Offline without a copy: an empty list and the REFRESH hint.
    local core, U = browseSession{ poll = done("error", nil, "no endpoint reachable and no verified copy") }
    tick()
    eq(#lines("^%[ModManager%] CATALOG done outcome=error source=%- packages=0 index_issued=%-$"), 1, "unavailable: CATALOG done")
    U = openBrowse(core)
    eq(#lines("BROWSE open shown=0 total=0 state=unavailable$"), 1, "unavailable: state")
    eq(U.byId.msg.text, "Catalog unavailable. Check your connection and press REFRESH.", "unavailable: the hint")
    ok(not U.byId.msg.text:find("CATALOG UPDATED", 1, true), "unavailable: no age line")
    ok(U.byId.fline.shown == 0 and U.byId.fline.total == 0, "unavailable: SHOWING 0 OF 0")
    endSession()
end

do -- A rejection: the refusal only, never the copy; logged with its message.
    local core, U = browseSession{ poll = done("bad-signature", nil, "index.json: the signature does not verify") }
    tick()
    eq(#lines("^%[ModManager%] CATALOG message bad%-signature: index%.json: the signature does not verify$"), 1, "refused: logged with the message")
    U = openBrowse(core)
    eq(#lines("BROWSE open shown=0 total=0 state=refused$"), 1, "refused: state")
    eq(U.byId.msg.text, "Catalog refused (bad-signature)", "refused: the text")
    endSession()
end

do -- Too new: Catalog needs a newer Mod Manager.
    local core, U = browseSession{ poll = done("schema-too-new", nil, "update the manager") }
    tick()
    U = openBrowse(core)
    eq(#lines("BROWSE open shown=0 total=0 state=refused$"), 1, "too new: state=refused")
    eq(U.byId.msg.text, "Catalog needs a newer Mod Manager", "too new: the text")
    endSession()
end

do -- A payload that won't decode or has the wrong types: CATALOG ERROR, one WARN.
    local core, U = browseSession{ poll = done("ok", fixture("catalog-bad.json")) }
    tick()
    U = openBrowse(core)
    eq(#lines("BROWSE open shown=0 total=0 state=error$"), 1, "bad payload: state=error")
    eq(U.byId.msg.text, "Catalog error", "bad payload: CATALOG ERROR")
    eq(#lines("^%[ModManager%] WARN the catalog could not be read %(payload: index%.packages must be an array%)"), 1, "bad payload: one WARN")
    eq(#lines("WARN"), 1, "bad payload: only that WARN")
    U.click("refresh") tick() tick()
    eq(#lines("WARN"), 1, "bad payload: still one WARN after a second refresh")
    endSession()
    local core2, U2 = browseSession{ poll = function() return "done", { outcome = "ok", message = "", payloadError = "1:1 unexpected" } end }
    tick()
    U2 = openBrowse(core2)
    eq(U2.byId.msg.text, "Catalog error", "undecodable payload: CATALOG ERROR")
    eq(#lines("WARN the catalog could not be read"), 1, "undecodable payload: one WARN")
    endSession()
end

do -- Build unknown: no manifest, the footer's version not in game_builds.
    local core, U = browseSession{ footer = "NUCLEAR NIGHTMARE EA V9.9.9", poll = done("ok", fixture("catalog-ok.json")) }
    tick()
    eq(#lines("^%[ModManager%] BUILD %- from=none$"), 1, "build unknown: BUILD - from=none")
    U = openBrowse(core)
    eq(U.byId.msg.text, "Game build unknown", "build unknown: the status line")
    eq(#lines("BROWSE open shown=0 total=5 state=ok$"), 1, "build unknown: FOR THIS GAME is empty")
    U.pick("f.for", 3) tick()
    eq(#lines("for=all q= shown=5 "), 1, "build unknown: ALL BUILDS shows them")
    eq(stateOf(U, 1), "Other build", "build unknown: other-build rows")
    endSession()
end

do -- The poll chain stops on "unknown job" and after 10 minutes (error); a refresh that can't start is error.
    local core, U, F = browseSession{ poll = function() return nil, "unknown job" end }
    tick()
    eq(#lines("^%[ModManager%] CATALOG done outcome=error "), 1, "unknown job: done as error")
    tick()
    eq(F.polls, 1, "unknown job: the chain stopped")
    endSession()
    core, U, F = browseSession{ poll = function() return "running" end }
    for _ = 1, 2400 do tick() end
    eq(F.polls, 2400, "10 minutes of polls")
    eq(#lines("^%[ModManager%] CATALOG message error: no answer in 10 minutes$"), 1, "10 minutes: error")
    tick()
    eq(F.polls, 2400, "10 minutes: the chain stopped")
    U = openBrowse(core)
    eq(#lines("BROWSE open shown=0 total=0 state=error$"), 1, "10 minutes: state=error")
    endSession()
    core, U, F = browseSession{ refresh = function() return nil, "native part missing" end, poll = function() return "running" end }
    eq(#lines("^%[ModManager%] CATALOG refresh error native part missing$"), 1, "refresh refused: CATALOG refresh error")
    eq(W.delayed, 0, "refresh refused: nothing polled")
    endSession()
end

do -- Every other nil answer of core.catalog.poll ends the chain as error; a throwing poll too (one WARN).
    for _, why in ipairs({ "bad job", "poll: bad arguments", "bad-signature", "error: unexpected answer" }) do
        local core, U, F = browseSession{ poll = function() return nil, why end }
        tick()
        eq(#lines("^%[ModManager%] CATALOG message error: " .. why:gsub("%p", "%%%0") .. "$"), 1, "poll nil, " .. why .. ": done as error with its reason")
        eq(#lines("^%[ModManager%] CATALOG done outcome=error "), 1, "poll nil, " .. why .. ": one done")
        tick()
        eq(F.polls, 1, "poll nil, " .. why .. ": the chain stopped")
        U = openBrowse(core)
        eq(#lines("BROWSE open shown=0 total=0 state=error$"), 1, "poll nil, " .. why .. ": state=error, not CHECKING")
        endSession()
    end
    local core, U, F = browseSession{ poll = function() error("native gone") end }
    tick()
    eq(#lines("^%[ModManager%] WARN core%.catalog%.poll failed: .*native gone"), 1, "throwing poll: one WARN with the error")
    eq(#lines("^%[ModManager%] CATALOG done outcome=error "), 1, "throwing poll: done as error")
    tick()
    eq(F.polls, 1, "throwing poll: the chain stopped")
    U = openBrowse(core)
    eq(#lines("BROWSE open shown=0 total=0 state=error$"), 1, "throwing poll: state=error")
    U.click("refresh") tick()
    eq(#lines("^%[ModManager%] CATALOG refresh busy$"), 0, "throwing poll: REFRESH is not BUSY afterwards")
    endSession()
end

do -- core answers "busy" to the startup refresh: never CHECKING forever, Browse opens with state=error.
    local core = browseSession{ refresh = function() return nil, "busy" end, poll = function() return "running" end }
    local U = openBrowse(core)
    eq(#lines("^%[ModManager%] CATALOG refresh busy$"), 1, "startup busy: logged")
    eq(#lines("BROWSE open shown=0 total=0 state=error$"), 1, "startup busy: BROWSE open state=error")
    eq(U.byId.msg.text, "Catalog error", "startup busy: the status line")
    endSession()
end

do -- A row's button acts on the mod its row showed at the click, even when a refill ran before the deferred click.
    local core = browseSession{ poll = done("ok", fixture("catalog-ok.json")) }
    tick()
    local U = openBrowse(core)
    local second = nameVer(U, 2)
    U.typeText("q", "waypoints") -- the refill is queued first
    clickAct(U, "m2")              -- row 2 is still Map Waypoints+ at the click (INSTALL)
    tick()
    eq(names(U), "Map Waypoints+", "refill before the click: Waypoints is row 1 now")
    eq(second, "Map Waypoints+  0.3.1", "refill before the click: row 2 was Waypoints at the click")
    eq(#lines("^%[ModManager%] ACTION install nuclearnightmare%-community%.waypoints$"), 1, "refill before the click: the clicked package's action")
    tick()
    ok(asksInstall(U), "the install confirm for Waypoints")
    U.back("#confirm")
    U.typeText("q", "")
    tick()
    U.typeText("q", "whistle")   -- HUD Clock (row 1) is filtered away before the click runs
    clickAct(U, "m1")
    tick()
    eq(#lines("ACTION install nuclearnightmare%-community%.hud%-clock"), 0, "a row filtered away before its click ran: nothing")
    eq(U.byId.msg.text, "Mod list changed", "a row filtered away: Mod list changed")
    ok(not asksInstall(U), "a row filtered away: no confirm")
    endSession()
end

do -- No core.catalog: one WARN, no BROWSE button, no refresh.
    boot()
    local core = newCore{ catalog = false }
    connect(core)
    eq(#lines("^%[ModManager%] WARN Nucleus has no core%.catalog: the main window's BROWSE tab is disabled$"), 1, "no core.catalog: one WARN")
    core.ui.entries[1].onClick()
    core.ui.open.main = nil
    core.ui.entries[1].onClick()
    ok(core.ui.tabOf(core.ui.byId.tabs.handle, "browse").disabled and not core.ui.byId.upall.visible, "no core.catalog: BROWSE disabled, no UPDATE ALL")
    eq(#lines("WARN"), 1, "no core.catalog: only that WARN")
    eq(#lines("CATALOG"), 0, "no core.catalog: no refresh")
    restore()
end

-- ---------------------------------------------------------------- v2 story 5: INSTALL
local NNC = "nuclearnightmare-community."
-- A session for INSTALL: the startup refresh answers payload (catalog-ok.json unless o.payload), core.restart and
-- core.apply are there, W.queue on. o.stage(n, list) answers core.catalog.stage; o.stagePoll(n, job) the stage job's polls.
local function installSession(o)
    o = o or {}
    boot()
    W.queue = {}
    os.time = function() return NOW end
    local sp = 0
    local F = fakeCatalog{
        stage = o.stage,
        poll = function(_, job)
            if job < 100 then return done("ok", o.payload or fixture("catalog-ok.json"))() end -- refreshes; stage jobs are 101, 102, ...
            sp = sp + 1
            return o.stagePoll(sp, job)
        end,
    }
    local core = newCore{ catalog = F.api }
    if o.call then core.call = o.call end
    fakeRestart(core, o.restart)
    local A = fakeApply(core, o.apply)
    connect(core)
    tick() -- the refresh's done
    return core, core.ui, F, A
end
local function stageOk(owners, ops)
    return function()
        local list = {}
        for i, id in ipairs(owners) do list[i] = { id = id, version = "1.0.0", name = "N", files = 2, bytes = 10 } end
        return "done", { outcome = "ok", message = "staged", payload = { txn = "0123456789abcdef0123456789abcdef", owners = list, ops = ops or 4 } }
    end
end
local function rowNamed(U, name) return rowOf(U, name) end

-- game update V8.3.6 story 4: HUD Clock made for another build with unverified = allow
local function unverifiedPayload(flag)
    local p = fixture("catalog-ok.json")
    for _, pk in ipairs(p.index.packages) do
        if pk.id == NNC .. "hud-clock" then
            pk.versions[1].game = { version = "V8.3.5", build = "27253792", unverified = flag }
        end
    end
    return p
end
do
    local core, U, F = installSession{ payload = unverifiedPayload("allow"), call = function() return true, "unverified ask ask x" end,
        stagePoll = function() return stageOk({ NNC .. "hud-clock" })() end }
    U = openBrowse(core)
    local n = rowNamed(U, "HUD Clock")
    ok(n and actBtn(U, n).visible and actBtn(U, n).label == "INSTALL", "unverified: the row of another build with allow has INSTALL")
    clickAct(U, "m" .. n)
    tick()
    ok(asksInstall(U), "unverified: the confirm opens")
    ok(U.confirmed.text:find("HUD Clock was made for game V8.3.5 and is not verified on this game.\n\nDownload", 1, true), "unverified: the confirm's note", U.confirmed.text)
    U.accept()
    tick()
    eq(F.stages, 1, "unverified: INSTALL stages it")
    ok(F.staged and F.staged[1].id == NNC .. "hud-clock", "unverified: the staged id")
end
do
    local core, U = installSession{ payload = unverifiedPayload("allow"), call = function() return true, "unverified hold block x" end, stagePoll = function() return "running" end }
    U = openBrowse(core)
    ok(rowNamed(U, "HUD Clock") == nil, "unverified: Block -> not offered (no row for this game)")
end
do
    local core, U = installSession{ payload = unverifiedPayload("deny"), call = function() return true, "unverified ask ask x" end, stagePoll = function() return "running" end }
    U = openBrowse(core)
    ok(rowNamed(U, "HUD Clock") == nil, "unverified: not allow -> not offered")
end
do
    local core, U = installSession{ payload = unverifiedPayload("allow"), stagePoll = function() return "running" end }
    U = openBrowse(core)
    local n = rowNamed(U, "HUD Clock")
    ok(n and actBtn(U, n).label == "INSTALL", "unverified: no reply from core reads as Ask: offered")
end

do -- A plain install: HUD Clock (the installed Nucleus 0.12.1 meets >=0.9.0): the confirm, the stage, RESTART NOW.
    local core, U, F, A = installSession{ stagePoll = function(n) if n == 1 then return "running" end return stageOk({ NNC .. "hud-clock" })() end }
    U = openBrowse(core)
    local n = rowNamed(U, "HUD Clock")
    ok(n and actBtn(U, n).visible and actBtn(U, n).label == "INSTALL", "plain: an available row has INSTALL")
    local m = rowNamed(U, "Mod Manager")
    eq(actBtn(U, m).label, "UPDATE", "plain: an update row's slot reads UPDATE (story 6)")
    local h0 = #U.hookCalls
    ok(clickAct(U, "m" .. n), "plain: INSTALL clicked")
    eq(#U.hookCalls, h0, "plain: INSTALL does no ui work inside core's hook")
    tick()
    ok(asksInstall(U), "plain: the confirm window (id install) opens")
    eq(U.confirmed.title, "Install HUD Clock 0.3.0?", "plain: the title")
    eq(U.confirmed.text, "Download 1 KB", "plain: no ALSO INSTALLS, the download size")
    eq(U.confirmed.confirm, "INSTALL", "plain: its button")
    eq(#lines("^%[ModManager%] INSTALL ask nuclearnightmare%-community%.hud%-clock set=nuclearnightmare%-community%.hud%-clock@0%.3%.0$"), 1, "plain: INSTALL ask")
    eq(F.stages, nil, "plain: nothing staged before the confirm")
    U.accept()
    tick()
    ok(not asksInstall(U), "plain: the confirm closes")
    eq(F.stages, 1, "plain: one stage call")
    ok(F.staged and #F.staged == 1 and F.staged[1].id == NNC .. "hud-clock" and F.staged[1].version == "0.3.0", "plain: core.catalog.stage({ { id, version } })")
    eq(#lines("^%[ModManager%] INSTALL stage job=101$"), 1, "plain: INSTALL stage job")
    eq(U.byId.msg.text, "Downloading HUD Clock...", "plain: DOWNLOADING while it runs")
    pick(U, "HUD Clock")
    eq(U.byId["dp.inst"].enabled, false, "plain: the panel's INSTALL disabled while it runs")
    clickAct(U, "m" .. n)
    tick() -- the first poll: running
    eq(#lines("INSTALL ask"), 1, "plain: a disabled INSTALL asks nothing")
    eq(U.byId.msg.text, "Downloading HUD Clock...", "plain: still DOWNLOADING (the panel's disabled INSTALL runs nothing)")
    eq(#lines("INSTALL done"), 0, "plain: not done yet")
    tick() -- done
    eq(#lines("^%[ModManager%] INSTALL done outcome=ok txn=0123456789abcdef0123456789abcdef owners=1 ops=4$"), 1, "plain: INSTALL done")
    eq(A.calls.start, 1, "plain: core.apply.start()")
    eq(#lines("^%[ModManager%] APPLY start ok$"), 1, "plain: APPLY start ok")
    eq(U.byId.msg.text, "HUD Clock installs when the game restarts", "plain: the result message")
    eq(stateOf(U, n), "Pending restart", "plain: the row reads Pending restart")
    eq(actBtn(U, n).label, "DETAILS", "plain: and has no INSTALL (DETAILS)")
    ok(U.byId.restart.visible and U.byId.quit == nil, "plain: RESTART NOW shows (the staged change is pending)")
    eq(U.byId.msg.text, "HUD Clock installs when the game restarts", "plain: the main window's message line too")
    -- the panel of a staged row: no INSTALL
    clickAct(U, "m" .. n) tick()
    eq(#lines("^%[ModManager%] DETAILS nuclearnightmare%-community%.hud%-clock lines=1$"), 1, "plain: DETAILS on a staged row")
    eq(U.byId["dp.inst"].visible, false, "plain: the panel of a staged mod has no INSTALL")
    eq(W.async, 0, "plain: never LoopAsync or ExecuteInGameThread")
    eq(#lines("WARN"), 0, "plain: no WARN")
    endSession()
end

do -- Missing and too-old dependencies: Target needs Alpha (absent) and Nucleus >=0.22.0 (0.12.1 installed).
    local p = fixture("catalog-ok.json")
    local function ver(v, deps) return { version = v, scope = "client", game = { version = "V8.2.3", build = "26601774" }, ue4ss = "x", dependsOn = deps,
        url = "https://github.com/x/y/releases/download/v1/x.zip", sha256 = string.rep("d", 64), size = 3000000, published = "2026-11-20T00:00:00Z" } end
    local function pk(id, name, deps) return { id = id, name = name, kind = "mod", description = name .. " for tests.", categories = { "ui" }, publisher = "P",
        repo = "x/y", license = "MIT", versions = { ver("1.0.0", deps) } } end
    local pk1 = pk("x.alpha", "Alpha", {})
    local pk2 = pk("x.target", "Target", { { id = "x.alpha", version = ">=1.0.0" }, { id = NNC .. "nucleus", version = ">=0.22.0" } })
    local many = {}
    for i = 1, 10 do many[i] = { id = "x.dep" .. i, version = ">=1.0.0" } end
    local pk3 = pk("x.big", "Big", many)
    table.insert(p.index.packages, pk1); table.insert(p.index.packages, pk2); table.insert(p.index.packages, pk3)
    for i = 1, 10 do table.insert(p.index.packages, pk("x.dep" .. i, "Dep" .. i, {})) end
    local core, U, F = installSession{ payload = p, stagePoll = stageOk({ "x.alpha", NNC .. "nucleus", "x.target" }, 9) }
    U = openBrowse(core)
    U.typeText("q", "target") tick()
    clickAct(U, "m1") tick()
    eq(U.confirmed.title, "Install Target 1.0.0?", "deps: the title")
    eq(U.confirmed.text, "Also installs:\nAlpha 1.0.0 (new)\nNucleus (Mod Core) 0.22.0 (update from 0.12.1)\n\nDownload 5.7 MB",
        "deps: the missing one (new), the too old one (update from), the summed index sizes (3000000 + 100 + 3000000 bytes)")
    eq(#lines("^%[ModManager%] INSTALL ask x%.target set=x%.alpha@1%.0%.0,nuclearnightmare%-community%.nucleus@0%.22%.0,x%.target@1%.0%.0$"), 1, "deps: INSTALL ask, dependencies first")
    U.accept() tick()
    ok(#F.staged == 3 and F.staged[1].id == "x.alpha" and F.staged[2].id == NNC .. "nucleus" and F.staged[2].version == "0.22.0" and F.staged[3].id == "x.target",
        "deps: one stage of three, dependencies first")
    tick()
    eq(#lines("^%[ModManager%] INSTALL done outcome=ok txn=%x+ owners=3 ops=9$"), 1, "deps: done with three owners")
    -- ten dependencies: eight lines, then AND 2 MORE
    U.typeText("q", "big") tick()
    clickAct(U, "m1") tick()
    ok(U.confirmed.text:find("\nDep8 1.0.0 (new)\nAnd 2 more\n\n", 1, true), "many: the eighth line, then And 2 more", U.confirmed.text)
    U.back("#confirm") tick()
    eq(#lines("^%[ModManager%] INSTALL cancel x%.big$"), 1, "BACK: cancelled, logged")
    local stale = U.confirmed
    stale.onConfirm() tick()
    eq(F.stages, 1, "BACK: a stale confirm's action stages nothing")
    -- a second ask: the first one's action still does nothing
    U.typeText("q", "big") tick()
    clickAct(U, "m1") tick()
    stale.onConfirm() tick()
    eq(F.stages, 1, "v2 story 23: nor once a later ask is open")
    endSession()
end

do -- Refused by the resolver: no confirm, the message, INSTALL refuse.
    local p = fixture("catalog-ok.json")
    local function ver(deps) return { version = "1.0.0", scope = "client", game = { version = "V8.2.3", build = "26601774" }, dependsOn = deps, sha256 = string.rep("e", 64), size = 10 } end
    table.insert(p.index.packages, { id = "x.uses", name = "Uses", kind = "mod", description = "Uses a taken folder.", categories = { "ui" }, versions = { ver({ { id = "x.held", version = ">=1.0.0" } }) } })
    -- ModManagerBase's folder holds nuclearnightmare-community.mod-manager-base; x.held is named ModManagerBase: conflict
    table.insert(p.index.packages, { id = "x.held", name = "ModManagerBase", displayName = "Held", kind = "mod", description = "Held.", categories = { "ui" }, versions = { ver({}) } })
    local many = {}
    for i = 1, 16 do many[i] = { id = "x.d" .. i, version = ">=1.0.0" }; table.insert(p.index.packages, { id = "x.d" .. i, name = "D" .. i, kind = "mod", description = "D.", categories = { "ui" }, versions = { ver({}) } }) end
    table.insert(p.index.packages, { id = "x.huge", name = "Huge", kind = "mod", description = "Needs sixteen.", categories = { "ui" }, versions = { ver(many) } })
    local core, U, F = installSession{ payload = p, stagePoll = stageOk({}) }
    U = openBrowse(core)
    U.typeText("q", "uses") tick()
    clickAct(U, "m1") tick()
    ok(not asksInstall(U), "conflict: no confirm")
    eq(U.byId.msg.text, "Can't install Held (conflict)", "conflict: the message")
    eq(#lines("^%[ModManager%] INSTALL refuse x%.uses reason=conflict$"), 1, "conflict: INSTALL refuse")
    U.typeText("q", "sixteen") tick()
    clickAct(U, "m1") tick()
    eq(U.byId.msg.text, "Can't install Huge (too-many)", "too-many: the message")
    eq(#lines("^%[ModManager%] INSTALL refuse x%.huge reason=too%-many$"), 1, "too-many: INSTALL refuse")
    -- unsatisfiable (the resolver's answer; the model offers only satisfiable versions, so it is stubbed here)
    local Cat = package.loaded["catalogs"]
    local real = Cat.installSet
    Cat.installSet = function() return nil, "unsatisfiable", { name = "HUD Clock", dep = "Nucleus (Mod Core)", need = ">=9.0.0" } end
    U.typeText("q", "clock") tick()
    clickAct(U, "m1") tick()
    Cat.installSet = real
    eq(U.byId.msg.text, "Can't install: HUD Clock needs Nucleus (Mod Core) >=9.0.0", "unsatisfiable: the message")
    eq(#lines("^%[ModManager%] INSTALL refuse nuclearnightmare%-community%.hud%-clock reason=unsatisfiable$"), 1, "unsatisfiable: INSTALL refuse")
    eq(F.stages, nil, "resolver refusals: nothing staged")
    endSession()
end

do -- Stage outcomes other than ok: the message, nothing pending, INSTALL again.
    for _, c in ipairs({ { "hash-mismatch", "Install refused (hash-mismatch)" }, { "bad-zip", "Install refused (bad-zip)" },
        { "folder-in-use", "Install refused (folder-in-use)" }, { "error", "Install failed" } }) do
        local core, U, F, A = installSession{ stagePoll = function() return "done", { outcome = c[1], message = "why", payload = { failed = NNC .. "hud-clock" } } end }
        U = openBrowse(core)
        local n = rowNamed(U, "HUD Clock")
        clickAct(U, "m" .. n) tick()
        U.accept() tick()
        tick()
        eq(U.byId.msg.text, c[2], c[1] .. ": the message")
        eq(#lines("^%[ModManager%] INSTALL done outcome=" .. c[1]:gsub("%-", "%%-") .. " txn=%- owners=0 ops=%-$"), 1, c[1] .. ": INSTALL done")
        eq(A.calls.start, 0, c[1] .. ": no helper started")
        ok(actBtn(U, n).visible and actBtn(U, n).enabled, c[1] .. ": INSTALL is offered again")
        eq(U.byId.restart.visible, false, c[1] .. ": nothing pending")
        endSession()
    end
    -- refused before a job: busy, applying
    for _, c in ipairs({ { "busy", "Catalog busy" }, { "applying", "Install refused (an earlier change isn't finished yet)" }, { "no verified index", "Install refused (its catalog can't be used right now)" } }) do
        local core, U = installSession{ stage = function() return nil, c[1] end, stagePoll = stageOk({}) }
        U = openBrowse(core)
        clickAct(U, "m" .. rowNamed(U, "HUD Clock")) tick()
        U.accept() tick()
        eq(U.byId.msg.text, c[2], "stage nil, " .. c[1] .. ": the message")
        eq(#lines("^%[ModManager%] INSTALL stage job=" .. c[1]:gsub("%-", "%%-") .. "$"), 1, "stage nil, " .. c[1] .. ": logged")
        endSession()
    end
    -- a poll that never finishes: 10 minutes, then Install failed
    local core, U, F = installSession{ stagePoll = function() return "running" end }
    U = openBrowse(core)
    clickAct(U, "m" .. rowNamed(U, "HUD Clock")) tick()
    U.accept() tick()
    for _ = 1, 2400 do tick() end
    eq(U.byId.msg.text, "Install failed", "poll cap: Install failed after 10 minutes")
    eq(#lines("^%[ModManager%] INSTALL done outcome=error "), 1, "poll cap: done as error")
    local before = F.polls
    tick() tick()
    eq(F.polls, before, "poll cap: the chain stopped")
    endSession()
end

do -- A second install before the restart: both pending (core merges them into one staged change).
    local core, U, F, A = installSession{ stagePoll = function(n) if n == 1 then return stageOk({ NNC .. "hud-clock" })() end return stageOk({ NNC .. "whistle-mute" })() end }
    U = openBrowse(core)
    clickAct(U, "m" .. rowNamed(U, "HUD Clock")) tick()
    U.accept() tick() tick()
    clickAct(U, "m" .. rowNamed(U, "Whistle Emote Mute")) tick()
    U.accept() tick() tick()
    eq(stateOf(U, rowNamed(U, "HUD Clock")), "Pending restart", "merge: the first stays pending")
    eq(stateOf(U, rowNamed(U, "Whistle Emote Mute")), "Pending restart", "merge: the second pending too")
    eq(#lines("INSTALL done outcome=ok"), 2, "merge: two stages")
    eq(A.calls.start, 2, "merge: the helper asked twice (already started is fine)")
    -- a refresh keeps the marks
    U.click("refresh") tick() tick()
    eq(stateOf(U, rowNamed(U, "HUD Clock")), "Pending restart", "merge: a refresh keeps Pending restart")
    endSession()
end

do -- APPLY start "already started" counts as fine; core without core.catalog.stage: one WARN, no INSTALL flow.
    local core, U, F, A = installSession{ apply = { start = { false, "already started" } }, stagePoll = stageOk({ NNC .. "hud-clock" }) }
    U = openBrowse(core)
    clickAct(U, "m" .. rowNamed(U, "HUD Clock")) tick()
    U.accept() tick() tick()
    eq(#lines("^%[ModManager%] APPLY start already started$"), 1, "already started: logged")
    eq(U.byId.msg.text, "HUD Clock installs when the game restarts", "already started: still the result message")
    endSession()
    boot()
    local c2 = newCore{ catalog = { refresh = function() return nil, "busy" end, poll = function() return nil, "unknown job" end } }
    connect(c2)
    eq(#lines("^%[ModManager%] WARN Nucleus has no core%.catalog%.stage: the window has no INSTALL$"), 1, "no stage: one WARN")
    restore()
end

-- ---------------------------------------------------------------- v2 story 6: updates, revocations, uninstall
local A64, B64 = string.rep("a", 64), string.rep("b", 64)
local function modJson(id, v, deps)
    local d = {}
    for i, x in ipairs(deps or {}) do d[i] = '{"id":"' .. x .. '","version":">=0.1.0"}' end
    return '{"id":"' .. id .. '","version":"' .. v .. '","game":{"version":"V8.2.3","build":"26601774"},"dependsOn":[' .. table.concat(d, ",") .. ']}'
end
-- The ok fixture with HUD Clock's versions replaced (o.hud = { { version, sha }, ... }, newest first) and a revoked list
-- (o.revoked, default: HUD Clock 0.3.0 with the index's sha, "crash on map load", disable); o.extra: more packages.
local function revPayload(o)
    o = o or {}
    local p = fixture("catalog-ok.json")
    for _, pk in ipairs(p.index.packages) do
        if pk.id == NNC .. "hud-clock" then
            local base = pk.versions[1]
            pk.versions = {}
            for i, h in ipairs(o.hud or { { "0.3.1", B64 }, { "0.3.0", A64 } }) do
                local v = {}
                for k, x in pairs(base) do v[k] = x end
                v.version, v.sha256 = h[1], h[2]
                pk.versions[i] = v
            end
        end
    end
    for _, pk in ipairs(o.extra or {}) do table.insert(p.index.packages, pk) end
    p.revoked.revoked = o.revoked or { { id = NNC .. "hud-clock", version = "0.3.0", sha256 = A64, reason = "crash on map load", action = "disable" } }
    return p
end
-- A session with HUD Clock (o.hudVersion, default 0.3.0) and Whistle Emote Mute 0.2.1 installed (o.mods adds more),
-- core.restart and core.apply, W.queue on. o.stagePoll(n, job), o.unstagePoll(n, job): the jobs' polls; o.unstage(n,
-- id, version): core.catalog.unstage's answer; o.refreshPoll(n): the n-th refresh's done (default: the payload).
local function revSession(o)
    o = o or {}
    local mods2 = { HudClock = modJson(NNC .. "hud-clock", o.hudVersion or "0.3.0", { NNC .. "nucleus" }), WhistleMute = modJson(NNC .. "whistle-mute", "0.2.1") }
    for k, v in pairs(o.mods or {}) do mods2[k] = v end
    boot{ mods = mods2, files = o.files }
    if o.footer then W.footer = o.footer end
    W.queue = {}
    os.time = function() return NOW end
    local sp, up, rp = 0, 0, 0
    local payload = o.payload or revPayload()
    local F = fakeCatalog{
        stage = o.stage, unstage = o.unstage,
        poll = function(_, job)
            if job < 100 then
                rp = rp + 1
                if o.refreshPoll then return o.refreshPoll(rp) end
                return done("ok", payload)()
            end
            if job > 200 then up = up + 1 return o.unstagePoll(up, job) end
            sp = sp + 1
            return o.stagePoll(sp, job)
        end,
    }
    local core = newCore{ catalog = F.api }
    fakeRestart(core, o.restart)
    local A = fakeApply(core, o.apply)
    if o.before then o.before(core) end -- v2 story 11: e.g. a core.pause (fakePause)
    connect(core)
    tick() -- the refresh's done
    return core, core.ui, F, A
end
local function unstageOk(files, kept)
    return function()
        return "done", { outcome = "ok", message = "staged", payload = { txn = "fedcba9876543210fedcba9876543210",
            owners = { { id = NNC .. "whistle-mute", version = "0.2.1", name = "WhistleMute", files = files or 3, kept = kept or 0 } }, ops = 4 } }
    end
end
local function openMainWin(core)
    local U = core.ui
    U.open.main = nil
    U.entries[1].onClick()
    return U
end
local function mainRow(U, name) return rowOf(U, name) end

do -- The startup refresh finishes before the menu's footer is up (the VM run): the build is unknown at done, so nothing
   -- is offered yet; REVIEW and MANAGE MODS work the model out again with the build the footer then shows.
    local core, U, F = revSession{ footer = "", stagePoll = function() return "running" end }
    eq(#lines("^%[ModManager%] REVOKED nuclearnightmare%-community%.hud%-clock v=0%.3%.0 action=disable fix=none$"), 1, "early done: revoked, no fix yet (build unknown)")
    eq(U.byId["tn.text"] and U.byId["tn.text"].text, "HUD Clock 0.3.0 was revoked", "early done: the title-screen notice anyway")
    W.footer = "NUCLEAR NIGHTMARE EA V8.2.3"
    U.click("tn.review") tick()
    ok(U.open.revoked and U.byId["rv.r1.upd"].visible and U.byId["rv.r1.upd"].label == "UPDATE TO 0.3.1", "REVIEW after the footer: UPDATE TO 0.3.1")
    eq(#lines("^%[ModManager%] REVOKED nuclearnightmare%-community%.hud%-clock v=0%.3%.0 action=disable fix=0%.3%.1$"), 1, "REVIEW: the fix logged")
    U.back("revoked") tick()
    openMainWin(core)
    eq(U.byId.tabs.tabs[1].badge, "(3)", "MANAGE MODS after the footer: UPDATES counts the updates")
    ok(F.stages == nil, "nothing staged")
    endSession()
end

do -- Revoked, newer fix: the title-screen notice, REVIEW, LATER stages nothing; the main window's badge and notice line.
    local core, U, F, A = revSession{ stagePoll = function(n) if n == 1 then return "running" end return stageOk({ NNC .. "hud-clock" })() end }
    eq(#lines("^%[ModManager%] REVOKED nuclearnightmare%-community%.hud%-clock v=0%.3%.0 action=disable fix=0%.3%.1$"), 1, "revoked: REVOKED logged with its action and fix")
    local tt, tb = U.byId["tn.text"], U.byId["tn.review"]
    ok(tt and tt.visible and tt.place.host == "menu" and tt.place.corner == "top-right", "notice: a text on core's menu host, top right")
    eq(tt and tt.text, "HUD Clock 0.3.0 was revoked", "notice: one mod's text")
    ok(tb and tb.kind == "button" and tb.visible and tb.label == "REVIEW" and tb.place.host == "menu" and tb.place.corner == "top-right", "notice: REVIEW on the menu host, top right")
    eq(#lines("^%[ModManager%] NOTICE shown n=1$"), 1, "notice: NOTICE shown n=1")
    eq(W.delayed > 0 and #lines("NOTICE removed"), 0, "notice: not removed")
    -- REVIEW from the title screen (inside core's hook: nothing then; the window after it)
    local h0 = #U.hookCalls
    ok(U.click("tn.review"), "notice: REVIEW clicked")
    eq(#U.hookCalls, h0, "notice: REVIEW does no ui work inside core's hook")
    tick()
    ok(U.open.revoked, "REVIEW: the revoked window (id revoked) opens")
    eq(U.byId["rv.title"].text, "Revoked Mods", "REVIEW: its title")
    eq(U.byId["rv.r1.name"].text, "HUD Clock", "REVIEW: the mod's name")
    eq(U.byId["rv.r1.ver"].text, "0.3.0", "REVIEW: its version")
    eq(U.byId["rv.d1.why"].text, "crash on map load", "REVIEW: its reason")
    local upd, un = U.byId["rv.r1.upd"], U.byId["rv.r1.un"]
    ok(upd.kind == "button" and upd.visible and upd.enabled and upd.label == "UPDATE TO 0.3.1", "REVIEW: UPDATE TO 0.3.1, one of core's buttons (the keys and a gamepad reach it)")
    ok(un.kind == "button" and un.visible and un.enabled and un.label == "UNINSTALL", "REVIEW: UNINSTALL, one of core's buttons")
    eq(#lines("^%[ModManager%] REVIEW open n=1$"), 1, "REVIEW: logged")
    -- LATER (core's BACK, or Escape): nothing staged
    U.back("revoked") tick()
    ok(not U.open.revoked, "LATER: the window closes")
    ok(F.stages == nil and F.unstages == nil, "LATER: nothing staged")
    eq(#lines("^%[ModManager%] REVIEW closed %(close%)$"), 1, "LATER: logged")
    ok(U.byId["tn.text"].visible, "LATER: the notice stays")
    -- the main window: the state, the red badge, UPDATES (<n>)
    openMainWin(core)
    local n = mainRow(U, "HudClock")
    eq(flagOf(U, n), "Revoked", "main: the flag reads REVOKED (before UPDATE)")
    eq(actBtn(U, n).label, "UPDATE", "main: a revoked mod with a fix: UPDATE")
    local found = U.byId["m" .. n .. ".fi"]
    ok(found and found.image.icon == "warning" and found.style.tint.r == 0.871 and found.style.tint.g == 0.216 and found.style.tint.b == 0.162,
        "main: the REVOKED flag is core's warning icon in red")
    eq(found and found.tooltip, "Revoked: crash on map load", "main: the flag's tooltip")
    eq(n, 1, "main: the revoked row first (SHOW ALL)")
    eq(U.byId.tabs.tabs[1].badge, "(3)", "main: UPDATES (3)")
    ok(not U.byId["notice.text"], "main: no notice line any more")
    -- REVIEW from the title screen again, then UPDATE TO, then confirm
    U.back("main") tick()
    U.click("tn.review") tick()
    ok(U.open.revoked, "REVIEW: the revoked window opens")
    U.click("rv.r1.upd") tick()
    ok(asksInstall(U), "UPDATE TO: the confirm window (id install) opens")
    eq(U.confirmed.title, "Update HUD Clock 0.3.0 → 0.3.1?", "UPDATE: the title")
    eq(U.confirmed.confirm, "UPDATE", "UPDATE: its button reads UPDATE")
    ok(not U.confirmed.text:find("Also installs:", 1, true), "UPDATE: no ALSO INSTALLS")
    eq(U.confirmed.text, "Download 1 KB", "UPDATE: the download size")
    eq(#lines("^%[ModManager%] UPDATE ask nuclearnightmare%-community%.hud%-clock set=nuclearnightmare%-community%.hud%-clock@0%.3%.1$"), 1, "UPDATE ask")
    eq(F.stages, nil, "UPDATE: nothing staged before the confirm")
    U.accept() tick()
    ok(F.staged and #F.staged == 1 and F.staged[1].version == "0.3.1", "UPDATE: core.catalog.stage({ { hud-clock, 0.3.1 } })")
    eq(#lines("^%[ModManager%] UPDATE stage job=101$"), 1, "UPDATE stage")
    eq(U.byId["rv.msg"].text, "Downloading HUD Clock...", "UPDATE: the revoked window's message while it runs")
    tick() tick()
    eq(#lines("^%[ModManager%] UPDATE done outcome=ok txn=0123456789abcdef0123456789abcdef owners=1 ops=4$"), 1, "UPDATE done")
    eq(A.calls.start, 1, "UPDATE: core.apply.start()")
    eq(U.byId["rv.msg"].text, "HUD Clock updates when the game restarts", "UPDATE: the result message")
    eq(#lines("^%[ModManager%] NOTICE removed$"), 1, "UPDATE: the staged owner resolves the notice: NOTICE removed")
    ok(U.byId["tn.text"].removed and U.byId["tn.review"].removed, "UPDATE: the title-screen notice is gone")
    eq(U.byId["rv.r1"].visible, false, "UPDATE: the mod leaves the revoked window")
    U.back("revoked") tick()
    openMainWin(core)
    eq(U.byId.tabs.tabs[1].badge, "(2)", "UPDATE: UPDATES counts the rest")
    ok(U.byId.restart.visible, "UPDATE: RESTART NOW shows")
    n = mainRow(U, "HudClock")
    eq(flagOf(U, n), "After restart", "UPDATE: a staged row's flag reads AFTER RESTART")
    ok(actBtn(U, n).label ~= "UPDATE", "UPDATE: and offers no UPDATE")
    -- SHOW UPDATES: the update rows not staged (the UPDATES tab's rule)
    U.pick("f.show", 4) tick()
    eq(names(U), "Nucleus,Mod Manager", "SHOW UPDATES: only the update rows not staged (the installed order)")
    eq(#lines("^%[ModManager%] SHOW updates shown=2 "), 1, "SHOW updates line")
    endSession()
end

do -- The notice reappears on the next launch (no seen-state); a revoked row in Browse; Details' UPDATE.
    for launch = 1, 2 do
        local core, U = revSession{ stagePoll = stageOk({ NNC .. "hud-clock" }) }
        eq(#lines("^%[ModManager%] NOTICE shown n=1$"), 1, "launch " .. launch .. ": the notice shows again")
        if launch == 2 then
            U = openBrowse(core)
            local n = rowNamed(U, "HUD Clock")
            eq(stateOf(U, n), "Revoked", "browse: the state reads REVOKED")
            ok(not (U.byId["m" .. n .. ".sub"].style or {}).background, "browse: the REVOKED state line has no background")
            local w = U.byId["m" .. n .. ".w"]
            ok(w.image and w.image.icon == "warning" and w.style and w.style.tint and w.style.tint.r == 0.85, "browse: core's warning icon tinted red")
            eq(w.tooltip, "Revoked: crash on map load", "browse: its tooltip")
            eq(actBtn(U, n).label, "UPDATE", "browse: UPDATE in the INSTALL slot")
            ok(actBtn(U, n).visible, "browse: UPDATE shows")
            local m = rowNamed(U, "Map Waypoints+")
            ok(U.byId["m" .. m .. ".w"].style == nil, "browse: other rows' icon untinted")
            focusRow(U, n)
            ok(U.byId["dp.inst"].visible and U.byId["dp.inst"].label == "UPDATE", "the panel: UPDATE")
            ok(U.byId["dp.un"].visible and U.byId["dp.un"].label == "UNINSTALL", "details: UNINSTALL for an installed mod")
            U.click("dp.inst") tick()
            eq(U.confirmed.title, "Update HUD Clock 0.3.0 → 0.3.1?", "details: UPDATE opens the confirm")
            U.back("#confirm") tick()
            eq(#lines("^%[ModManager%] UPDATE cancel nuclearnightmare%-community%.hud%-clock$"), 1, "details: BACK cancels, logged")
            ok(U.byId.restart.visible == false or U.byId.restart.visible == nil, "details: BACK staged nothing")
        end
        endSession()
    end
end

do -- The revoked window with a gamepad (or the keys): focus moves through UPDATE TO, UNINSTALL and BACK; accept opens
   -- the matching confirm; BACK there and LATER stage nothing.
    local core, U, F = revSession{ stagePoll = stageOk({ NNC .. "hud-clock" }), unstagePoll = unstageOk() }
    U.click("tn.review") tick()
    ok(U.open.revoked, "pad: REVIEW opens the revoked window")
    local P = U.pad("revoked")
    eq(table.concat(P.items(), ","), "rv.r1.upd,rv.r1.un,BACK", "pad: the focus order is UPDATE TO, UNINSTALL, BACK")
    eq(P.at(), "rv.r1.upd", "pad: focus starts on UPDATE TO")
    ok(P.accept(), "pad: accept on UPDATE TO") tick()
    ok(asksInstall(U) and U.confirmed.title == "Update HUD Clock 0.3.0 → 0.3.1?", "pad: UPDATE TO opens the UPDATE confirm")
    eq(U.confirmed.screen, U.windows.revoked, "v2 story 23: it is opened over the revoked window")
    U.back("#confirm") tick()
    ok(not U.dialog() and U.open.revoked, "pad: CANCEL closes the confirm, the revoked window stays")
    eq(F.stages, nil, "pad: BACK staged nothing")
    eq(P.right(), "rv.r1.un", "pad: right reaches UNINSTALL")
    P.accept() tick()
    ok(asksUninstall(U), "pad: UNINSTALL opens its confirm")
    eq(U.confirmed.title, "Uninstall HUD Clock 0.3.0?", "pad: the UNINSTALL confirm names the revoked mod")
    U.back("#confirm") tick()
    ok(not U.dialog(), "pad: BACK closes the UNINSTALL confirm")
    eq(F.unstages, nil, "pad: BACK unstaged nothing")
    eq(P.down(), "BACK", "pad: down reaches LATER (core's BACK)")
    P.accept() tick()
    ok(not U.open.revoked, "pad: LATER closes the revoked window")
    ok(F.stages == nil and F.unstages == nil, "pad: LATER staged nothing")
    ok(U.byId["tn.text"].visible, "pad: the notice stays")
    endSession()
end

do -- A later REFRESH that fails keeps the notice until resolved; a revoked mod whose whole package the index dropped
   -- (an orphan) is flagged too, with UNINSTALL only. Core refuses its unstage (not-in-catalog: the id is not in the
   -- index, install.cpp run_unstage), so nothing is staged and the notice stays.
    local pl = revPayload{ revoked = {
        { id = NNC .. "hud-clock", version = "0.3.0", sha256 = A64, reason = "crash on map load", action = "disable" },
        { id = NNC .. "gone-mod", version = "1.0.0", sha256 = B64, reason = "steals saves", action = "block" } } }
    local core, U, F, A = revSession{ mods = { GoneMod = modJson(NNC .. "gone-mod", "1.0.0") }, payload = pl,
        refreshPoll = function(n) if n == 1 then return done("ok", pl)() end return done("bad-signature", nil, "bad sig")() end,
        stagePoll = stageOk({}), unstagePoll = function()
            return "done", { outcome = "not-in-catalog", message = "nuclearnightmare-community.gone-mod 1.0.0: the id is not in the catalog",
                payload = { failed = NNC .. "gone-mod" } }
        end }
    eq(#lines("^%[ModManager%] REVOKED nuclearnightmare%-community%.gone%-mod v=1%.0%.0 action=block fix=none$"), 1, "orphan: REVOKED logged, no fix")
    eq(U.byId["tn.text"].text, "2 installed mods were revoked", "orphan: counted in the title-screen notice")
    eq(#lines("^%[ModManager%] NOTICE shown n=2$"), 1, "orphan: NOTICE shown n=2")
    openMainWin(core)
    eq(U.byId.tabs.tabs[1].badge, "(4)", "orphan: UPDATES counts it")
    local g = mainRow(U, "GoneMod")
    local badge = U.byId["m" .. g .. ".fi"]
    eq(badge and badge.tooltip, "Revoked: steals saves", "orphan: the main window's REVOKED flag")
    eq(actBtn(U, g).label, "DETAILS", "orphan (no fix): DETAILS")
    -- a later REFRESH that fails (bad signature): the notice and the badge stay
    tab(U, "browse") tick()
    U.click("refresh") tick() tick()
    eq(#lines("CATALOG done outcome=bad%-signature"), 1, "refresh: the second done is refused")
    eq(#lines("NOTICE removed"), 0, "refresh: the notice is not removed")
    ok(U.byId["tn.text"].visible and U.byId["tn.text"].text == "2 installed mods were revoked", "refresh: the notice stays")
    openMainWin(core)
    eq(U.byId.tabs.tabs[1].badge, "(2)", "refresh: UPDATES keeps the revocations (no updates without a catalog)")
    -- DETAILS on the revoked row: the revoked window; the orphan's row has UNINSTALL only
    clickAct(U, "m" .. mainRow(U, "GoneMod")) tick()
    ok(U.open.revoked, "orphan: DETAILS on a revoked row opens the revoked window")
    eq(U.byId["rv.r1.name"].text, "GoneMod", "orphan: its row in the revoked window")
    eq(U.byId["rv.d1.why"].text, "steals saves", "orphan: its reason")
    ok(not U.byId["rv.r1.upd"].visible and U.byId["rv.r1.un"].visible, "orphan: UNINSTALL only")
    U.click("rv.r1.un") tick()
    eq(U.confirmed.title, "Uninstall GoneMod 1.0.0?", "orphan: the UNINSTALL confirm")
    U.accept() tick() tick()
    ok(F.unstaged and F.unstaged.id == NNC .. "gone-mod" and F.unstaged.version == "1.0.0", "orphan: core.catalog.unstage(id, version)")
    eq(#lines("^%[ModManager%] UNINSTALL done outcome=not%-in%-catalog "), 1, "orphan: UNINSTALL done outcome=not-in-catalog")
    eq(#lines("^%[ModManager%] UNINSTALL done outcome=ok "), 0, "orphan: never ok")
    eq(U.byId["rv.msg"].text, "Uninstall refused (not-in-catalog)", "orphan: Uninstall refused (not-in-catalog)")
    eq(A.calls.start, 0, "orphan: nothing staged, no helper")
    ok(not (U.byId.restart and U.byId.restart.visible), "orphan: nothing staged, no RESTART NOW")
    ok(U.byId["tn.text"].visible and U.byId["tn.text"].text == "2 installed mods were revoked", "orphan: refused, the notice stays")
    eq(#lines("NOTICE removed"), 0, "orphan: the notice is never removed")
    ok(U.byId["rv.r1"].visible and U.byId["rv.r1.un"].visible, "orphan: still in the revoked window with UNINSTALL")
    endSession()
end

do -- Revoked, older fix: UPDATE TO 0.3.1 from 0.4.0 (the only downgrade); revoked, no fix: UNINSTALL only; sha differs.
    local core, U, F = revSession{ hudVersion = "0.4.0", payload = revPayload{ hud = { { "0.4.0", A64 }, { "0.3.1", B64 } },
        revoked = { { id = NNC .. "hud-clock", version = "0.4.0", sha256 = A64, reason = "breaks saves", action = "block" } } },
        stagePoll = stageOk({ NNC .. "hud-clock" }) }
    eq(#lines("REVOKED nuclearnightmare%-community%.hud%-clock v=0%.4%.0 action=block fix=0%.3%.1$"), 1, "older fix: REVOKED fix=0.3.1")
    U.click("tn.review") tick()
    eq(U.byId["rv.r1.upd"].label, "UPDATE TO 0.3.1", "older fix: UPDATE TO 0.3.1")
    U.click("rv.r1.upd") tick()
    eq(U.confirmed.title, "Update HUD Clock 0.4.0 → 0.3.1?", "older fix: the confirm")
    U.accept() tick() tick()
    ok(F.staged and F.staged[1].version == "0.3.1", "older fix: 0.3.1 staged")
    endSession()
    core, U, F = revSession{ payload = revPayload{ hud = { { "0.3.0", A64 } } }, stagePoll = stageOk({}) }
    U.click("tn.review") tick()
    eq(U.byId["rv.r1.upd"].visible, false, "no fix: no UPDATE TO")
    eq(U.byId["rv.r1.un"].visible, true, "no fix: UNINSTALL only")
    eq(#lines("fix=none$"), 1, "no fix: REVOKED fix=none")
    U = openBrowse(core)
    eq(rowNamed(U, "HUD Clock"), nil, "no fix: no version offered for this game (other-build)")
    U.pick("f.for", 3) tick()
    local hn = rowNamed(U, "HUD Clock")
    eq(stateOf(U, hn), "Revoked", "no fix: ALL BUILDS shows it REVOKED")
    eq(actBtn(U, hn).label, "DETAILS", "no fix: BROWSE offers no UPDATE (DETAILS: the revoked window)")
    endSession()
    core, U = revSession{ payload = revPayload{ revoked = { { id = NNC .. "hud-clock", version = "0.3.0", sha256 = B64, reason = "x", action = "disable" } } }, stagePoll = stageOk({}) }
    eq(U.byId["tn.text"], nil, "sha differs: no notice")
    eq(#lines("REVOKED nuclear"), 0, "sha differs: not revoked")
    endSession()
    -- two revoked: the plural text
    core, U = revSession{ payload = revPayload{ revoked = { { id = NNC .. "hud-clock", version = "0.3.0", sha256 = A64, reason = "x", action = "disable" },
        { id = NNC .. "whistle-mute", version = "0.2.1", sha256 = A64, reason = "y", action = "block" } } }, stagePoll = stageOk({}) }
    eq(U.byId["tn.text"].text, "2 installed mods were revoked", "several: the plural text")
    eq(#lines("^%[ModManager%] NOTICE shown n=2$"), 1, "several: NOTICE shown n=2")
    endSession()
end

do -- UPDATE refusals: the resolver's and the stage's, with UPDATE texts.
    local core, U = revSession{ stagePoll = function() return "done", { outcome = "downgrade", message = "x", payload = {} } end }
    U = openBrowse(core)
    clickAct(U, "m" .. rowNamed(U, "HUD Clock")) tick()
    U.accept() tick() tick()
    eq(U.byId.msg.text, "Update refused (downgrade)", "update refused: the message")
    eq(#lines("^%[ModManager%] UPDATE done outcome=downgrade "), 1, "update refused: UPDATE done")
    endSession()
    core, U = revSession{ stagePoll = function() return "done", { outcome = "error", message = "x", payload = {} } end }
    U = openBrowse(core)
    clickAct(U, "m" .. rowNamed(U, "HUD Clock")) tick()
    U.accept() tick() tick()
    eq(U.byId.msg.text, "Update failed", "update error: UPDATE FAILED")
    endSession()
    core, U = revSession{ stagePoll = stageOk({}) }
    U = openBrowse(core)
    local Cat = package.loaded["catalogs"]
    local real = Cat.installSet
    Cat.installSet = function() return nil, "conflict", { name = "HUD Clock" } end
    clickAct(U, "m" .. rowNamed(U, "HUD Clock")) tick()
    Cat.installSet = real
    eq(U.byId.msg.text, "Can't update HUD Clock (conflict)", "update resolver refusal: the message")
    eq(#lines("^%[ModManager%] UPDATE refuse nuclearnightmare%-community%.hud%-clock reason=conflict$"), 1, "UPDATE refuse logged")
    endSession()
end

do -- v2 story 23: a raising confirm.open on INSTALL and UNINSTALL: one WARN, nothing pending, staged or unstaged.
    local core, U, F = installSession{}
    U = openBrowse(core)
    local n = rowNamed(U, "HUD Clock")
    U.failConfirm = true
    clickAct(U, "m" .. n) tick()
    ok(not U.dialog() and F.stages == nil, "v2 story 23: INSTALL: no confirm, nothing staged")
    eq(#lines("WARN INSTALL: the confirm could not be opened"), 1, "v2 story 23: INSTALL: one WARN")
    U.failConfirm = false
    clickAct(U, "m" .. n) tick()
    ok(asksInstall(U), "v2 story 23: INSTALL: the next click asks")
    restore()

    core, U, F = revSession{}
    U = openBrowse(core)
    focusRow(U, rowNamed(U, "Whistle Emote Mute"))
    U.failConfirm = true
    U.click("dp.un") tick()
    ok(not U.dialog() and F.unstages == nil, "v2 story 23: UNINSTALL: no confirm, nothing unstaged")
    eq(#lines("WARN UNINSTALL: the confirm could not be opened"), 1, "v2 story 23: UNINSTALL: one WARN")
    U.failConfirm = false
    U.click("dp.un") tick()
    ok(asksUninstall(U), "v2 story 23: UNINSTALL: the next click asks")
    restore()
end

do -- UNINSTALL from Details: the confirm, the unstage, Pending restart; Nucleus and the Mod Manager have none.
    local core, U, F, A = revSession{ unstagePoll = function(n) if n == 1 then return "running" end return unstageOk(3, 1)() end, stagePoll = stageOk({}) }
    U = openBrowse(core)
    focusRow(U, rowNamed(U, "Nucleus (Mod Core)"))
    eq(U.byId["dp.un"].visible, false, "Nucleus: no UNINSTALL")
    focusRow(U, rowNamed(U, "Mod Manager"))
    eq(U.byId["dp.un"].visible, false, "Mod Manager: no UNINSTALL")
    focusRow(U, rowNamed(U, "Map Waypoints+"))
    eq(U.byId["dp.un"].visible, false, "not installed: no UNINSTALL")
    local n = rowNamed(U, "Whistle Emote Mute")
    focusRow(U, n)
    ok(U.byId["dp.un"].visible, "installed: UNINSTALL")
    local h0 = #U.hookCalls
    U.click("dp.un")
    eq(#U.hookCalls, h0, "UNINSTALL does no ui work inside core's hook")
    tick()
    ok(asksUninstall(U), "UNINSTALL: the confirm window (id uninstall)")
    eq(U.confirmed.title, "Uninstall Whistle Emote Mute 0.2.1?", "UNINSTALL: the title")
    eq(U.confirmed.text, "Removes its files and its mods.txt line.", "UNINSTALL: the line")
    ok(U.confirmed.confirm == "UNINSTALL" and U.confirmed.screen == U.windows.main, "UNINSTALL: its button, over the main window")
    eq(#lines("^%[ModManager%] UNINSTALL ask nuclearnightmare%-community%.whistle%-mute$"), 1, "UNINSTALL ask")
    eq(F.unstages, nil, "UNINSTALL: nothing before the confirm")
    U.accept() tick()
    ok(not asksUninstall(U), "UNINSTALL: the confirm closes")
    ok(F.unstaged and F.unstaged.id == NNC .. "whistle-mute" and F.unstaged.version == "0.2.1", "UNINSTALL: core.catalog.unstage(id, version)")
    eq(#lines("^%[ModManager%] UNINSTALL stage job=201$"), 1, "UNINSTALL stage")
    eq(U.byId["dp.un"].enabled, false, "UNINSTALL: disabled while it runs")
    eq(U.byId.msg.text, "Removing Whistle Emote Mute...", "UNINSTALL: the message while it runs")
    tick()
    eq(#lines("UNINSTALL done"), 0, "UNINSTALL: polled, running")
    tick()
    eq(#lines("^%[ModManager%] UNINSTALL done outcome=ok txn=fedcba9876543210fedcba9876543210 files=3 kept=1$"), 1, "UNINSTALL done")
    eq(A.calls.start, 1, "UNINSTALL: core.apply.start()")
    eq(U.byId.msg.text, "Whistle Emote Mute is removed when the game restarts", "UNINSTALL: the message")
    eq(stateOf(U, n), "Pending restart", "UNINSTALL: the row reads Pending restart")
    eq(U.byId["dp.un"].visible, false, "UNINSTALL: Details has no UNINSTALL any more")
    ok(U.byId.restart.visible, "UNINSTALL: RESTART NOW shows")
    eq(W.async, 0, "UNINSTALL: never LoopAsync or ExecuteInGameThread")
    eq(#lines("WARN"), 0, "UNINSTALL: no WARN")
    endSession()
end

do -- v2 story 19: a mod the verified catalog does not list is uninstalled from core's installed.txt record; one core did not
    -- install says why it can't be; a core without installed.txt (nothing installed by the installer) offers nothing.
    local DATA = R .. "\\Binaries\\Win64\\ue4ss\\NucleusData\\installed.txt"
    local HEX = string.rep("a", 64)
    local rec = "nucleus-installed\t1\nDropped\t" .. HEX .. "\t" .. MODS .. "\\Dropped\\mod.json\n"
    local function session(files)
        return revSession{ files = files, unstagePoll = function() return "done", { outcome = "ok", message = "staged", payload = { txn = "fedcba9876543210fedcba9876543210",
            owners = { { id = NNC .. "dropped", version = "1.0.0", name = "Dropped", files = 1, kept = 0 } }, ops = 2 } } end, stagePoll = stageOk({}),
            mods = { Dropped = modJson(NNC .. "dropped", "1.0.0"), Loose = modJson(NNC .. "loose", "2.0.0") } }
    end
    local core, U, F, A = session{ [DATA] = rec }
    openMainWin(core)
    local n = mainRow(U, "Dropped")
    ok(n ~= nil, "orphan: the installed row is listed")
    focusRow(U, n)
    ok(U.byId["dp.un"].visible, "orphan with a record: UNINSTALL")
    focusRow(U, mainRow(U, "Loose"))
    ok(not U.byId["dp.un"].visible and U.byId["dp.lock"].visible and U.byId["dp.lock"].text:find("Not installed by Nucleus", 1, true) == 1,
        "hand-installed: no UNINSTALL, the line says why")
    focusRow(U, n)
    U.click("dp.un") tick()
    ok(asksUninstall(U), "orphan: the confirm window")
    eq(U.confirmed.title, "Uninstall Dropped 1.0.0?", "orphan: the confirm's title")
    eq(#lines("^%[ModManager%] UNINSTALL ask nuclearnightmare%-community%.dropped$"), 1, "orphan: UNINSTALL ask")
    U.accept() tick()
    ok(F.unstaged and F.unstaged.id == NNC .. "dropped" and F.unstaged.version == "1.0.0", "orphan: core.catalog.unstage(id, installed version)")
    tick() tick()
    eq(#lines("^%[ModManager%] UNINSTALL done outcome=ok "), 1, "orphan: UNINSTALL done")
    eq(A.calls.start, 1, "orphan: core.apply.start()")
    eq(#lines("WARN"), 0, "orphan: no WARN")
    endSession()
    -- installed.txt missing: core installed nothing, so nothing here is uninstallable and every orphan gets the line
    local core2, U2 = session{}
    openMainWin(core2)
    focusRow(U2, mainRow(U2, "Dropped"))
    ok(not U2.byId["dp.un"].visible and U2.byId["dp.lock"].visible, "no installed.txt: no UNINSTALL, the line")
    endSession()
    -- installed.txt holds records for another owner only: the same
    local core3, U3 = session{ [DATA] = "nucleus-installed\t1\nOther\t" .. HEX .. "\t" .. MODS .. "\\Other\\mod.json\n" }
    openMainWin(core3)
    focusRow(U3, mainRow(U3, "Dropped"))
    ok(not U3.byId["dp.un"].visible, "installed.txt without the Dropped owner: no UNINSTALL")
    endSession()
end

do -- UNINSTALL: BACK stages nothing; refusals; from the revoked window; the poll cap.
    local core, U, F = revSession{ unstagePoll = unstageOk(), stagePoll = stageOk({}) }
    U = openBrowse(core)
    focusRow(U, rowNamed(U, "Whistle Emote Mute"))
    U.click("dp.un") tick()
    U.back("#confirm") tick()
    eq(#lines("^%[ModManager%] UNINSTALL cancel nuclearnightmare%-community%.whistle%-mute$"), 1, "BACK: cancelled, logged")
    U.confirmed.onConfirm() tick()
    eq(F.unstages, nil, "BACK: a stale confirm's action unstages nothing")
    endSession()
    for _, c in ipairs({ { "not-in-catalog", "Uninstall refused (not-in-catalog)" }, { "changed", "Uninstall refused (changed)" }, { "error", "Uninstall failed" } }) do
        local core2, U2, _, A2 = revSession{ unstagePoll = function() return "done", { outcome = c[1], message = "why", payload = {} } end, stagePoll = stageOk({}) }
        U2 = openBrowse(core2)
        local n = rowNamed(U2, "Whistle Emote Mute")
        focusRow(U2, n)
        U2.click("dp.un") tick()
        U2.accept() tick() tick()
        eq(U2.byId.msg.text, c[2], c[1] .. ": the message")
        eq(#lines("^%[ModManager%] UNINSTALL done outcome=" .. c[1]:gsub("%-", "%%-") .. " txn=%- files=0 kept=0$"), 1, c[1] .. ": UNINSTALL done")
        eq(A2.calls.start, 0, c[1] .. ": no helper")
        ok(U2.byId["dp.un"].visible and U2.byId["dp.un"].enabled, c[1] .. ": UNINSTALL offered again")
        endSession()
    end
    for _, c in ipairs({ { "busy", "Catalog busy" }, { "applying", "Uninstall refused (an earlier change isn't finished yet)" }, { "interrupted", "Uninstall refused (an earlier change isn't finished yet)" } }) do
        local core2, U2 = revSession{ unstage = function() return nil, c[1] end, unstagePoll = unstageOk(), stagePoll = stageOk({}) }
        U2 = openBrowse(core2)
        focusRow(U2, rowNamed(U2, "Whistle Emote Mute"))
        U2.click("dp.un") tick()
        U2.accept() tick()
        eq(U2.byId.msg.text, c[2], "unstage nil, " .. c[1] .. ": the message")
        eq(#lines("^%[ModManager%] UNINSTALL stage job=" .. c[1] .. "$"), 1, "unstage nil, " .. c[1] .. ": logged")
        endSession()
    end
    -- from the revoked window: UNINSTALL a revoked mod
    core, U, F = revSession{ unstagePoll = function() return "done", { outcome = "ok", message = "", payload = { txn = TXN,
        owners = { { id = NNC .. "hud-clock", version = "0.3.0", name = "HudClock", files = 2, kept = 0 } }, ops = 3 } } end, stagePoll = stageOk({}) }
    U.click("tn.review") tick()
    U.click("rv.r1.un") tick()
    eq(U.confirmed.title, "Uninstall HUD Clock 0.3.0?", "revoked window: UNINSTALL opens its confirm")
    U.accept() tick() tick()
    eq(F.unstaged.version, "0.3.0", "revoked window: the revoked version unstaged")
    eq(U.byId["rv.msg"].text, "HUD Clock is removed when the game restarts", "revoked window: the message")
    eq(#lines("^%[ModManager%] NOTICE removed$"), 1, "revoked window: resolved, NOTICE removed")
    endSession()
    -- a poll that never finishes: 10 minutes, then Uninstall failed
    core, U, F = revSession{ unstagePoll = function() return "running" end, stagePoll = stageOk({}) }
    U = openBrowse(core)
    focusRow(U, rowNamed(U, "Whistle Emote Mute"))
    U.click("dp.un") tick()
    U.accept() tick()
    for _ = 1, 2400 do tick() end
    eq(U.byId.msg.text, "Uninstall failed", "poll cap: Uninstall failed after 10 minutes")
    endSession()
end

do -- UNINSTALL refused while an installed or staged mod needs it: no confirm, the names capped at 4.
    local ms = {}
    for i = 1, 6 do ms["Needs" .. i] = modJson("x.needs" .. i, "1.0.0", { NNC .. "whistle-mute" }) end
    local core, U, F = revSession{ mods = ms, unstagePoll = unstageOk(), stagePoll = stageOk({}) }
    U = openBrowse(core)
    focusRow(U, rowNamed(U, "Whistle Emote Mute"))
    U.click("dp.un") tick()
    ok(not asksUninstall(U), "needed: no confirm")
    eq(U.byId.msg.text, "Can't uninstall Whistle Emote Mute: needed by Needs1, Needs2, Needs3, Needs4 and 2 more", "needed: the names, at most 4, then AND 2 MORE")
    eq(#lines("^%[ModManager%] UNINSTALL refuse nuclearnightmare%-community%.whistle%-mute needed%-by=x%.needs%d,x%.needs%d,x%.needs%d,x%.needs%d,x%.needs%d,x%.needs%d$"), 1, "needed: UNINSTALL refuse with the ids")
    eq(F.unstages, nil, "needed: nothing unstaged")
    endSession()
    -- a staged mod that needs it (installed this session)
    local pk = { id = "x.uses", name = "Uses", kind = "mod", description = "Uses the mute.", categories = { "audio" }, versions = { { version = "1.0.0", scope = "client",
        game = { version = "V8.2.3", build = "26601774" }, dependsOn = { { id = NNC .. "whistle-mute", version = ">=0.2.0" } }, sha256 = A64, size = 10 } } }
    core, U, F = revSession{ payload = revPayload{ extra = { pk } }, unstagePoll = unstageOk(), stagePoll = stageOk({ "x.uses" }) }
    U = openBrowse(core)
    clickAct(U, "m" .. rowNamed(U, "Uses")) tick()
    U.accept() tick() tick()
    focusRow(U, rowNamed(U, "Whistle Emote Mute"))
    U.click("dp.un") tick()
    eq(U.byId.msg.text, "Can't uninstall Whistle Emote Mute: needed by Uses", "needed by a staged mod: refused")
    eq(F.unstages, nil, "needed by a staged mod: nothing unstaged")
    endSession()
end

-- ---------------------------------------------------------------- v2 story 13: UPDATE ALL
do -- UPDATE ALL: the on mods' updates (the off one skipped) and their missing or too old dependencies in one confirm,
   -- one stage job; refused while a catalog job runs (CATALOG BUSY) or a switch is staged.
    local core, U, F, A = revSession{ stagePoll = stageOk({ NNC .. "mod-manager", NNC .. "nucleus" }) }
    U = openMainWin(core)
    local hc = mainRow(U, "HudClock")
    eq(U.byId["m" .. hc .. ".sw"].text, "Off", "HudClock is off (no mods.txt line)")
    eq(U.byId.tabs.tabs[1].badge, "(3)", "the badge counts the off one")
    ok(U.byId.upall.visible and U.byId.upall.label == "UPDATE ALL (2)", "UPDATE ALL (2): the on ones")
    local h0 = #U.hookCalls
    U.click("upall")
    eq(#U.hookCalls, h0, "UPDATE ALL does no ui work inside core's hook")
    tick()
    eq(#lines("^%[ModManager%] UPDATEALL n=2 skipped=nuclearnightmare%-community%.hud%-clock$"), 1, "UPDATEALL n=2 skipped=<the off id>")
    ok(asksInstall(U), "one confirm window (id install)")
    eq(U.confirmed.title, "Update 2 Mods?", "its title")
    ok(U.confirmed.text:find("Also installs:", 1, true), "it lists the set")
    eq(#lines("^%[ModManager%] UPDATE ask all n=2 set=nuclearnightmare%-community%.nucleus@[%d.]+,nuclearnightmare%-community%.mod%-manager@0%.4%.0$"), 1, "UPDATE ask all: Nucleus once, before what needs it")
    eq(F.stages, nil, "nothing staged before the confirm")
    U.accept() tick()
    eq(F.stages, 1, "one stage job")
    eq(#F.staged, 2, "the whole set in it")
    tick() tick()
    eq(#lines("^%[ModManager%] UPDATE done outcome=ok "), 1, "UPDATE done")
    eq(U.byId.msg.text, "2 mods update when the game restarts", "the result message")
    eq(A.calls.start, 1, "the helper started")
    endSession()
    -- busy: a refresh runs (REFRESH after the startup one)
    core, U, F = revSession{ stagePoll = stageOk({}), refreshPoll = function(n) if n == 1 then return done("ok", revPayload())() end return "running" end }
    U = openMainWin(core)
    U.click("refresh") tick()
    eq(#lines("^%[ModManager%] CATALOG refresh job=2$"), 1, "busy: a second refresh runs")
    U.click("upall") tick()
    eq(#lines("^%[ModManager%] UPDATEALL refuse busy$"), 1, "a catalog job runs: refused")
    eq(U.byId.msg.text, "Catalog busy", "Catalog busy")
    ok(not asksInstall(U) and F.stages == nil, "busy: no confirm, nothing staged")
    endSession()
end

do -- UPDATE ALL whose set can't be met (the install set refuses): one log line, CAN'T UPDATE ... NEEDS, nothing staged.
    local core, U, F = revSession{ stagePoll = stageOk({}) }
    U = openMainWin(core)
    local Cat = package.loaded.catalogs -- main.lua's instance (boot loads it afresh)
    local real = Cat.installSet
    Cat.installSet = function() return nil, "unsatisfiable", { name = "HUD Clock", dep = "Nucleus (Mod Core)", need = ">=9.0.0" } end
    U.click("upall") tick()
    Cat.installSet = real
    eq(#lines("^%[ModManager%] UPDATEALL refuse reason=unsatisfiable$"), 1, "UPDATEALL refuse reason=unsatisfiable")
    eq(U.byId.msg.text, "Can't update: HUD Clock needs Nucleus (Mod Core) >=9.0.0", "the cantUpdateNeeds message")
    ok(not asksInstall(U) and F.stages == nil, "no confirm, nothing staged")
    endSession()
end

do -- UPDATE ALL while a pause is staged: refused with the switch message, nothing staged.
    local core, U, F = revSession{ stagePoll = stageOk({}), before = function(c)
        c.pause = { stage = function() return nil, "no" end, enable = function() return nil, "no" end,
            status = function() return { paused = false, count = 0, mods = {}, staged = "pause" } end }
    end }
    U = openMainWin(core)
    ok(U.byId.upall.visible, "UPDATE ALL shows")
    U.click("upall") tick()
    eq(#lines("^%[ModManager%] UPDATEALL refuse nuclearnightmare%-community%.%S+ reason=switch%-staged$"), 1, "refused: switch staged")
    eq(U.byId.msg.text, "The mods switch at the next restart. Restart first.", "the switch message")
    ok(not asksInstall(U) and F.stages == nil, "no confirm, nothing staged")
    endSession()
end

-- ---------------------------------------------------------------- v2 story 9: the one window with a gamepad (or keys)
do -- D-pad, A, X, Y, LB / RB through the one window: the panel follows, X hides it, RB to BROWSE, Y and a search, A on
   -- INSTALL, Right into the panel and its UNINSTALL; the story 8 confirm (TURN OFF a mod others need) by keys.
    local core, U, F = revSession{ stagePoll = stageOk({ NNC .. "waypoints" }), unstagePoll = unstageOk() }
    U = openMainWin(core)
    eq(#lines("^%[ModManager%] TAB installed "), 1, "pad: TAB installed on open")
    local P = U.pad("main")
    eq(P.at(), "m1.nm", "pad: focus starts on the first row's name")
    local panels = #lines("^%[ModManager%] PANEL ")
    P.down() tick()
    eq(#lines("^%[ModManager%] PANEL ") - panels, 1, "pad: DOWN, one PANEL line")
    eq(U.byId["dp.title"].text, U.byId["m2.nm"].label, "pad: the panel shows row 2 (the revoked HudClock sorts first)")
    U.focusRow = U.focusRow -- (no change)
    U.selectRow("m3") tick()
    eq(#lines("^%[ModManager%] PANEL ") - panels, 2, "pad: a hover, one more PANEL line")
    -- story 16: no X: the panel stays shown
    ok(U.key("x"), "X saves the problem report (v2 story 18)")
    tick()
    ok(U.byId.dp.visible and #lines("visible=0$") == 0, "no X: the panel stays shown")
    -- RB: BROWSE; Y: the search box; type and Enter: the first row; A: INSTALL
    U.tabKey("rb") tick()
    eq(#lines("^%[ModManager%] BROWSE open shown=5 total=5 state=ok$"), 1, "RB: BROWSE open")
    eq(#lines("^%[ModManager%] TAB browse shown=5 total=5$"), 1, "RB: TAB browse")
    U.key("y") tick()
    eq(U.focused, "q", "Y: the search box")
    U.typeText("q", "way") tick()
    U.commit("q") tick()
    eq(U.focused, "m1.nm", "Enter: the first row")
    eq(nameVer(U, 1), "Map Waypoints+  0.3.1", "the search: Waypoints")
    P = U.pad("main")
    eq(P.at(), "m1.nm", "pad: on Waypoints' row")
    P.accept() tick()
    eq(P.at(), "dp.inst", "A on the row: focus on the panel's first button, INSTALL")
    P.accept() tick()
    eq(#lines("^%[ModManager%] ACTION install nuclearnightmare%-community%.waypoints$"), 1, "A: ACTION install")
    ok(asksInstall(U), "A: the install confirm")
    U.accept() tick() tick() tick()
    eq(#lines("^%[ModManager%] INSTALL done outcome=ok "), 1, "the install staged")
    -- LB back to INSTALLED; Whistle Emote Mute: Right into the panel, UNINSTALL
    U.typeText("q", "") tick() -- the search stays across tabs: cleared
    U.tabKey("lb") tick()
    eq(#lines("^%[ModManager%] TAB installed "), 2, "LB: INSTALLED again")
    local n = rowOf(U, "WhistleMute")
    ok(n ~= nil, "WhistleMute's row")
    P = U.pad("main")
    for _ = 1, n - 1 do P.down() end
    if P.at():match("%.cb$") then P.right() end -- the row's box is before its name
    tick()
    eq(P.at(), "m" .. n .. ".nm", "pad: on WhistleMute's row (its name; the box is reached with Left)")
    eq(P.right(), "dp.tog", "RIGHT: the panel's first action (TURN OFF; story 16)")
    eq(P.right(), "dp.tog", "RIGHT: the disabled CONFIGURE (no settings) is skipped (v2 story 27)")
    eq(P.down(), "dp.un", "DOWN: UNINSTALL, apart in its own row")
    P.accept() tick()
    ok(asksUninstall(U), "A on UNINSTALL: its confirm")
    U.accept() tick() tick() tick()
    eq(#lines("^%[ModManager%] UNINSTALL done outcome=ok "), 1, "the uninstall staged")
    ok(not U.byId["dp.un"].visible, "UNINSTALL gone: staged")
    endSession()
    -- the story 8 confirm by keys: TURN OFF on Base (Dep needs it), BACK keeps it on, then TURN OFF
    local core2, U2 = session()
    local base = rowOf(U2, "Mod Manager Base")
    local P2 = U2.pad("main")
    for _ = 1, base - 1 do P2.down() end
    if P2.at():match("%.cb$") then P2.right() end
    eq(P2.right(), "dp.tog", "keys: RIGHT from the row's name into the panel (TURN OFF, the first button)")
    P2.accept()
    ok(U2.dialog(), "keys: the confirm")
    U2.back("#confirm")
    eq(W.files[TXT], TXT0, "keys: BACK, nothing written")
    eq(P2.at(), "dp.tog", "keys: focus back on TURN OFF")
    P2.accept()
    U2.accept()
    eq(W.files[TXT], (TXT0:gsub("ModManagerBase : 1", "ModManagerBase : 0")), "keys: TURN OFF written")
    eq(#lines("^%[ModManager%] ACTION toggle nuclearnightmare%-community%.mod%-manager%-base$"), 2, "ACTION toggle logged per press")
    restore()
end

-- ---------------------------------------------------------------- v2 story 12: icons
local SHA = { ["hud-clock"] = string.rep("1a", 32), waypoints = string.rep("2b", 32), ["whistle-mute"] = string.rep("3c", 32) }
-- A session whose catalog gives HUD Clock, Waypoints and WhistleMute an icon (o.icons: short id -> sha, or the default
-- three), core.has for ui.image.file and ui.image.status (o.has = false: none), core.catalog.icon (o.noIcon: none).
-- I.calls: each icon(id, version) call; icon jobs are 301, 302, ...; o.iconPoll(c) answers their polls (by default
-- done ok with the asked sha); o.iconStart(c) may answer the call instead (nil, reason).
local function iconSession(o)
    o = o or {}
    boot{ mods = o.mods }
    W.queue = {}
    os.time = function() return NOW end
    local p = o.payload or fixture("catalog-ok.json")
    local shas = o.icons or SHA
    local rp = 0
    local byId = {}
    for _, pk in ipairs(p.index.packages) do
        local short = pk.id:gsub("^nuclearnightmare%-community%.", "")
        if shas[short] then
            pk.versions[1].icon = { url = "https://github.com/" .. pk.repo .. "/releases/download/v" .. pk.versions[1].version .. "/icon.png", sha256 = shas[short]:upper(), size = 100 }
            byId[pk.id] = shas[short]
        end
    end
    local I = { calls = {}, byJob = {}, byId = byId }
    local F = fakeCatalog{
        stage = o.stage,
        poll = function(_, job)
            if job < 100 then
                rp = rp + 1
                if o.refreshPoll then return o.refreshPoll(rp, p) end
                return done("ok", p)()
            end
            if job > 300 then
                local c = I.byJob[job]
                if o.iconPoll then return o.iconPoll(c) end
                return "done", { outcome = "ok", message = "icon downloaded", payload = { id = c.id, version = c.version, sha256 = byId[c.id], size = 100, file = "x.png", cached = false } }
            end
            if o.stagePoll then return o.stagePoll(job) end
            return stageOk({ NNC .. "hud-clock" })()
        end,
    }
    if not o.noIcon then
        F.api.icon = function(id, version)
            local c = { id = id, version = version, job = 301 + #I.calls }
            I.calls[#I.calls + 1] = c
            if o.iconStart then local a, b = o.iconStart(c) if a ~= true then return a, b end end
            I.byJob[c.job] = c
            return c.job
        end
    end
    local core = newCore{ catalog = F.api }
    if o.has ~= false then
        local kinds = core.has
        core.has = function(n) return n == "ui.image.file" or n == "ui.image.status" or (kinds ~= nil and kinds(n)) end
    end
    fakeRestart(core)
    fakeApply(core)
    connect(core)
    return core, core.ui, F, I
end
local function callIds(I) local t = {} for i, c in ipairs(I.calls) do t[i] = c.id:gsub("^nuclearnightmare%-community%.", "") .. "@" .. c.version end return table.concat(t, ",") end
local function ticks(n) for _ = 1, n do tick() end end

do -- After an ok refresh: one icon job at a time, in model order, each sha once per session; ready icons show.
    local core, U, F, I = iconSession()
    eq(#I.calls, 0, "order: no icon job before the refresh is done")
    tick() -- the refresh's done: the queue starts
    eq(callIds(I), "hud-clock@0.3.0", "order: the first package with an icon (model order), its shown version")
    eq(#lines("^%[ModManager%] ICON fetch nuclearnightmare%-community%.hud%-clock v=0%.3%.0 job=301$"), 1, "ICON fetch <id> v=<v> job=<n>")
    tick() -- its done: the next one
    eq(#lines("^%[ModManager%] ICON done nuclearnightmare%-community%.hud%-clock outcome=ok cached=0$"), 1, "ICON done <id> outcome=ok cached=0")
    eq(callIds(I), "hud-clock@0.3.0,waypoints@0.3.1", "order: one at a time")
    ticks(3)
    eq(callIds(I), "hud-clock@0.3.0,waypoints@0.3.1,whistle-mute@0.2.1", "order: all three, once each")
    eq(#lines("ICON done"), 3, "three done lines")
    -- the window: HUD Clock's row shows its icon, Nucleus's a letter tile
    U = openBrowse(core)
    local n = rowOf(U, "HUD Clock")
    ok(n and U.byId["m" .. n .. ".im"].visible and not U.byId["m" .. n .. ".ic"].visible and U.byId["m" .. n .. ".im"].image.cache == SHA["hud-clock"], "a ready icon: HUD Clock's row shows it")
    local nu = rowOf(U, "Nucleus (Mod Core)") or rowOf(U, "Nucleus")
    ok(nu and U.byId["m" .. nu .. ".ic"].visible and not U.byId["m" .. nu .. ".im"].visible, "no icon: Nucleus's letter tile")
    eq(#lines("^%[ModManager%] ICON show row nuclearnightmare%-community%.hud%-clock as=icon$"), 1, "ICON show row ... as=icon")
    -- REFRESH: an ok refresh again asks for nothing already tried
    U.click("refresh")
    ticks(4)
    eq(F.refreshes, 2, "REFRESH ran")
    eq(#I.calls, 3, "each sha once per session: nothing asked again after another ok refresh")
    eq(W.async, 0, "never LoopAsync or ExecuteInGameThread")
    eq(#lines("WARN"), 0, "no WARN")
    endSession()
end

do -- Two packages with one sha: one fetch. A failure is remembered (never retried); a refusal before the job; cached=1.
    local same = string.rep("4d", 32)
    local core, U, F, I = iconSession{ icons = { ["hud-clock"] = same, waypoints = same, ["whistle-mute"] = SHA["whistle-mute"], nucleus = SHA.waypoints },
        iconStart = function(c) if c.id:find("nucleus") then return nil, "no icon" end return true end,
        iconPoll = function(c)
            if c.id:find("whistle") then return "done", { outcome = "hash-mismatch", message = "icon of package x has SHA-256 y", payload = { id = c.id, version = c.version } } end
            return "done", { outcome = "ok", message = "", payload = { id = c.id, version = c.version, sha256 = same, size = 100, file = "x.png", cached = true } }
        end }
    ticks(6)
    eq(callIds(I), "nucleus@0.22.0,hud-clock@0.3.0,whistle-mute@0.2.1", "one sha shared by two packages: fetched once")
    eq(#lines("^%[ModManager%] ICON done nuclearnightmare%-community%.nucleus outcome=no%-icon cached=0$"), 1, "a refusal: ICON done outcome=<reason>")
    eq(#lines("^%[ModManager%] ICON done nuclearnightmare%-community%.hud%-clock outcome=ok cached=1$"), 1, "cached=1")
    eq(#lines("^%[ModManager%] ICON done nuclearnightmare%-community%.whistle%-mute outcome=hash%-mismatch cached=0$"), 1, "hash-mismatch")
    U = openBrowse(core)
    local w = rowOf(U, "Whistle Emote Mute") or rowOf(U, "WhistleMute")
    ok(w and U.byId["m" .. w .. ".ic"].visible and not U.byId["m" .. w .. ".im"].visible, "hash-mismatch: the letter tile")
    local h, wp = rowOf(U, "HUD Clock"), rowOf(U, "Map Waypoints+") or rowOf(U, "Waypoints")
    ok(h and wp and U.byId["m" .. h .. ".im"].visible and U.byId["m" .. wp .. ".im"].visible, "the shared sha shows on both rows")
    U.click("refresh")
    ticks(4)
    eq(#I.calls, 3, "no retry inside the session (a failure, a refusal)")
    endSession()
end

do -- The payload names another sha: never shown (error). A poll that fails: error, the queue goes on.
    local core, U, F, I = iconSession{ iconPoll = function(c)
        if c.id:find("hud") then return "done", { outcome = "ok", payload = { id = c.id, version = c.version, sha256 = string.rep("9", 64), size = 100, file = "x" } } end
        if c.id:find("waypoints") then return nil, "unknown job" end
        return "running"
    end }
    ticks(3)
    eq(#lines("^%[ModManager%] ICON done nuclearnightmare%-community%.hud%-clock outcome=error cached=0$"), 1, "another sha in the payload: error")
    eq(#lines("^%[ModManager%] ICON done nuclearnightmare%-community%.waypoints outcome=error cached=0$"), 1, "nil, unknown job: error")
    eq(#I.calls, 3, "the queue went on")
    U = openBrowse(core)
    local h = rowOf(U, "HUD Clock")
    ok(h and U.byId["m" .. h .. ".ic"].visible, "not the sha asked for: the letter tile")
    endSession()
end

do -- A user action during an icon job waits for it (ICON busy-wait), never CATALOG BUSY; a stage always comes first.
    local release = false
    local core, U, F, I = iconSession{ iconPoll = function(c)
        if c.id:find("hud") and not release then return "running" end
        return "done", { outcome = "ok", payload = { id = c.id, version = c.version, sha256 = I.byId[c.id], size = 100, file = "x", cached = false } }
    end, stagePoll = function() return stageOk({ NNC .. "waypoints" })() end }
    tick()
    eq(#I.calls, 1, "busy-wait: HUD Clock's icon job runs")
    U = openBrowse(core)
    local n = rowOf(U, "Map Waypoints+") or rowOf(U, "Waypoints")
    eq(actBtn(U, n).label, "INSTALL", "busy-wait: Waypoints offers INSTALL")
    clickAct(U, "m" .. n)
    tick()
    ok(asksInstall(U), "busy-wait: the confirm opens")
    U.accept()
    tick()
    eq(#lines("^%[ModManager%] ICON busy%-wait install$"), 1, "ICON busy-wait install")
    eq(F.stages, nil, "busy-wait: the stage waits for the icon job")
    ok(U.byId.msg.text ~= "Catalog busy", "busy-wait: never CATALOG BUSY", U.byId.msg.text)
    -- REFRESH meanwhile waits too
    U.click("refresh")
    tick()
    eq(#lines("^%[ModManager%] ICON busy%-wait refresh$"), 1, "ICON busy-wait refresh")
    eq(F.refreshes, 1, "the refresh waits too")
    release = true
    tick() -- the icon's done: the stage starts, then the refresh (busy behind the stage: as before)
    eq(F.stages, 1, "busy-wait: the stage started once the icon job was done")
    eq(#lines("^%[ModManager%] INSTALL stage job=101$"), 1, "INSTALL stage job")
    eq(#I.calls, 1, "no icon job starts while the stage runs")
    ticks(3)
    eq(#lines("^%[ModManager%] INSTALL done outcome=ok "), 1, "the install staged")
    ticks(6)
    eq(#I.calls, 3, "after the stage: the icons go on")
    endSession()
end

do -- While the install confirm asks: no icon job starts (the running one finishes); a cancel lets the queue go on.
    local release = false
    local core, U, F, I = iconSession{ iconPoll = function(c)
        if c.id:find("hud") and not release then return "running" end
        return "done", { outcome = "ok", payload = { id = c.id, version = c.version, sha256 = I.byId[c.id], size = 100, file = "x" } }
    end }
    tick()
    eq(#I.calls, 1, "asked: HUD Clock's icon job runs")
    U = openBrowse(core)
    local n = rowOf(U, "Map Waypoints+") or rowOf(U, "Waypoints")
    clickAct(U, "m" .. n)
    tick()
    ok(asksInstall(U), "asked: the confirm is open")
    release = true
    ticks(3)
    eq(#lines("ICON done"), 1, "asked: the running icon job finished")
    eq(#I.calls, 1, "no icon job starts while the confirm asks")
    U.back("#confirm")
    ticks(4)
    ok(#I.calls == 3, "after the cancel: the icons go on", #I.calls)
    endSession()
end

do -- image.status failed: the sha is bad for the session, ICON failed, the letter tile.
    local core, U = iconSession()
    U.iconFail[SHA["hud-clock"]] = "not a PNG"
    ticks(6)
    U = openBrowse(core)
    local h = rowOf(U, "HUD Clock")
    ok(h and U.byId["m" .. h .. ".ic"].visible and not U.byId["m" .. h .. ".im"].visible, "failed: the letter tile")
    eq(#lines("^%[ModManager%] ICON failed nuclearnightmare%-community%.hud%-clock not%-a%-PNG$"), 1, "ICON failed <id> <reason>")
    local w = rowOf(U, "Map Waypoints+") or rowOf(U, "Waypoints")
    ok(w and U.byId["m" .. w .. ".im"].visible, "another sha still shows")
    endSession()
end

do -- An older core (no ui.image.file / status, or no core.catalog.icon): letter tiles only, no icon job, no WARN.
    for _, o in ipairs({ { has = false }, { noIcon = true } }) do
        local core, U, F, I = iconSession(o)
        ticks(6)
        eq(#I.calls, 0, "old core: no icon job")
        U = openBrowse(core)
        for k = 1, 6 do
            local im = U.byId["m" .. k .. ".im"]
            if im and U.byId["m" .. k].visible then ok(not im.visible and U.byId["m" .. k .. ".ic"].visible, "old core: row " .. k .. " a letter tile") end
        end
        eq(#lines("WARN"), 0, "old core: no WARN")
        eq(#lines("ICON "), 0, "old core: no ICON line")
        endSession()
    end
end

do -- A refresh that is not ok drops the queue untried (core forgot its catalog); the next ok refresh queues it again.
    local release = false
    local core, U, F, I = iconSession{
        refreshPoll = function(n, p) if n == 2 then return done("bad-signature", { details = {} }, "signature does not verify")() end return done("ok", p)() end,
        iconPoll = function(c)
            if c.id:find("hud") and not release then return "running" end
            return "done", { outcome = "ok", payload = { id = c.id, version = c.version, sha256 = I.byId[c.id], size = 100, file = "x" } }
        end }
    tick()
    U = openBrowse(core)
    U.click("refresh")
    tick()
    eq(#lines("^%[ModManager%] ICON busy%-wait refresh$"), 1, "not ok: the REFRESH waits for HUD Clock's icon job")
    release = true
    ticks(4)
    eq(F.refreshes, 2, "not ok: the second refresh ran")
    eq(#lines("CATALOG done outcome=bad%-signature"), 1, "not ok: the refresh was refused")
    eq(callIds(I), "hud-clock@0.3.0", "not ok: the queued icons are not asked (no 'no verified catalog' answers)")
    eq(#lines("ICON done .* outcome=no%-verified%-catalog"), 0, "not ok: nothing marked tried")
    U.click("refresh")
    ticks(6)
    eq(F.refreshes, 3, "the third refresh ran (ok)")
    eq(callIds(I), "hud-clock@0.3.0,waypoints@0.3.1,whistle-mute@0.2.1", "after an ok refresh: the dropped icons are asked for")
    endSession()
end

do -- UNINSTALL confirmed while an icon job runs: ICON busy-wait uninstall, no unstage until the icon job is done.
    local release = false
    local core, U, F, I = iconSession{
        mods = { WhistleMute = modJson(NNC .. "whistle-mute", "0.2.1") },
        iconPoll = function(c)
            if c.id:find("hud") and not release then return "running" end
            return "done", { outcome = "ok", payload = { id = c.id, version = c.version, sha256 = I.byId[c.id], size = 100, file = "x" } }
        end,
        stagePoll = function(job) if job > 200 then return unstageOk(3, 0)() end return stageOk({})() end }
    tick()
    eq(#I.calls, 1, "uninstall: HUD Clock's icon job runs")
    U = openBrowse(core)
    local n = rowNamed(U, "Whistle Emote Mute")
    focusRow(U, n)
    U.click("dp.un")
    tick()
    ok(asksUninstall(U), "uninstall: the confirm opens")
    U.accept()
    tick()
    eq(#lines("^%[ModManager%] ICON busy%-wait uninstall$"), 1, "ICON busy-wait uninstall")
    eq(F.unstages, nil, "uninstall: no unstage while the icon job runs")
    ok(U.byId.msg.text ~= "Catalog busy", "uninstall: never CATALOG BUSY", U.byId.msg.text)
    release = true
    tick()
    eq(F.unstages, 1, "uninstall: the unstage starts once the icon job is done")
    eq(#lines("^%[ModManager%] UNINSTALL stage job=201$"), 1, "UNINSTALL stage job")
    ticks(3)
    eq(#lines("^%[ModManager%] UNINSTALL done outcome=ok "), 1, "the uninstall staged")
    endSession()
end

do -- core.catalog.icon answering nil, "busy" (another mod's job): requeued, not tried, not counted; asked again after a stage.
    local p = fixture("catalog-ok.json")
    local base = p.index.packages[#p.index.packages]
    local shas = {}
    for i = 1, 70 do
        local pk = {}
        for k, v in pairs(base) do pk[k] = v end
        pk.id = NNC .. "many-" .. i
        pk.name = "Many" .. i
        pk.displayName = "Many " .. i
        local v = {}
        for k, x in pairs(base.versions[1]) do v[k] = x end
        pk.versions = { v }
        p.index.packages[#p.index.packages + 1] = pk
        shas["many-" .. i] = string.format("%064x", i)
    end
    local busy = true
    local core, U, F, I = iconSession{ payload = p, icons = shas,
        iconStart = function() if busy then busy = false return nil, "busy" end return nil, "no icon" end,
        stagePoll = function() return stageOk({ NNC .. "waypoints" })() end }
    ticks(3)
    eq(#I.calls, 1, "busy: one call, then the queue waits")
    eq(#lines("ICON done .* outcome=busy"), 0, "busy: no ICON done line")
    eq(#lines("ICON fetch"), 0, "busy: no ICON fetch line")
    -- a stage finishing is the next trigger
    U = openBrowse(core)
    local n = rowNamed(U, "Map Waypoints+")
    clickAct(U, "m" .. n)
    tick()
    U.accept()
    ticks(4)
    eq(#lines("^%[ModManager%] INSTALL done outcome=ok "), 1, "busy: the stage ran")
    ok(#I.calls >= 2 and I.calls[2].id == I.calls[1].id, "busy: the same id asked again after the stage", I.calls[2] and I.calls[2].id)
    eq(#I.calls, 65, "busy: not counted toward the 64 fetches (1 busy + 64)")
    eq(#lines("^%[ModManager%] ICON cap 64 "), 1, "busy: the cap after 64 counted fetches")
    endSession()
end

do -- At most 64 icon fetches per session.
    local p = fixture("catalog-ok.json")
    local base = p.index.packages[#p.index.packages]
    local shas = {}
    for i = 1, 70 do
        local pk = {}
        for k, v in pairs(base) do pk[k] = v end
        pk.id = NNC .. "many-" .. i
        pk.name = "Many" .. i
        pk.displayName = "Many " .. i
        local v = {}
        for k, x in pairs(base.versions[1]) do v[k] = x end
        pk.versions = { v }
        p.index.packages[#p.index.packages + 1] = pk
        shas["many-" .. i] = string.format("%064x", i)
    end
    local core, U, F, I = iconSession{ payload = p, icons = shas, iconStart = function(c) return nil, "no icon" end }
    ticks(3)
    eq(#I.calls, 64, "64 fetches, then no more")
    eq(#lines("^%[ModManager%] ICON cap 64 "), 1, "one ICON cap line")
    endSession()
end


-- ---------------------------------------------------------------- v2 story 11: PAUSE MODS / RESUME MODS (v2 story 13's words)
-- core.pause: o.status (what status() answers; a stage turns staged into "pause", an enable into "enable");
-- o.stage / o.enable: the answers ({ mods = n } | { nil, why } | "raise").
local function fakePause(core, o)
    o = o or {}
    local P = { calls = { stage = 0, enable = 0, status = 0 }, names = nil, st = { paused = false, count = 0, mods = {}, staged = "none" } }
    for k, v in pairs(o.status or {}) do P.st[k] = v end
    core.pause = {
        status = function()
            P.calls.status = P.calls.status + 1
            local c = {} for k, v in pairs(P.st) do c[k] = v end
            return c
        end,
        stage = function(names)
            P.calls.stage = P.calls.stage + 1
            P.names = names
            local a = o.stage or { mods = #names }
            if a == "raise" then error("boom pause") end
            if a.mods then P.st.staged = "pause" return { mods = a.mods } end
            return nil, a[2]
        end,
        enable = function()
            P.calls.enable = P.calls.enable + 1
            local a = o.enable or { mods = P.st.count, missing = 0 }
            if a.mods then P.st.staged = "enable" return { mods = a.mods, missing = a.missing } end
            return nil, a[2]
        end,
    }
    return P
end
local function pauseSession(o)
    o = o or {}
    boot{ files = o.files }
    local core = newCore()
    fakeRestart(core, o.restart)
    local A = fakeApply(core, { status = o.apply })
    local P = fakePause(core, o)
    connect(core)
    return core, core.ui, P, A
end
local function sorted(t) local c = {} for i, v in ipairs(t or {}) do c[i] = v end table.sort(c) return table.concat(c, ",") end

do -- PAUSE MODS: every mod that is on but core, the Mod Manager and UE4SS's own; staged, the helper started, RESTART NOW.
    local core, U, P, A = pauseSession()
    eq(#lines("^%[ModManager%] PAUSE state paused=false n=0 staged=none$"), 1, "onReady: PAUSE state")
    ok(not U.byId["tn.paused"], "not paused: no title-screen notice")
    core.ui.entries[1].onClick()
    ok(U.byId.pause.visible and U.byId.pause.label == "PAUSE MODS" and not U.byId.pz.visible, "PAUSE MODS in the footer, no notice slot")
    U.click("pause")
    eq(P.calls.stage, 1, "PAUSE MODS: core.pause.stage once")
    eq(sorted(P.names), "ModManagerBase,ModManagerDep,ModManagerPak", "the names: the mods that are on (a folder, a pak-only row), never Nucleus or the Mod Manager")
    eq(#lines("^%[ModManager%] PAUSE stage n=3 asked=3$"), 1, "PAUSE stage n=3")
    eq(A.calls.start, 1, "the apply helper started after the stage")
    eq(U.byId.msg.text, "3 mods pause when the game restarts.", "the message line")
    ok(U.byId.restart.visible and U.byId.quit == nil, "RESTART NOW, no QUIT GAME")
    -- a second switch, and a toggle, while the pause is staged
    U.click("pause")
    eq(P.calls.stage, 1, "a second PAUSE MODS: refused")
    eq(#lines("^%[ModManager%] PAUSE refuse switch%-staged$"), 1, "PAUSE refuse switch-staged")
    eq(U.byId.msg.text, "The mods switch at the next restart. Restart first.", "switch staged: RESTART FIRST")
    local before = W.files[TXT]
    toggleN(U, rowOf(U, "Mod Manager Base"))
    eq(W.files[TXT], before, "a toggle while a switch is staged: nothing written")
    eq(#lines("^%[ModManager%] TOGGLE refuse ModManagerBase switch%-staged$"), 1, "TOGGLE refuse switch-staged")
    eq(#badWrites(), 0, "nothing written outside the allowed paths")
    restore()
end

do -- RESTART FIRST: a change already waits for a restart (a staged plan, or a toggle): no switch.
    local core, U, P = pauseSession{ apply = { staged = "pending", txn = TXN, changes = 1 } }
    core.ui.entries[1].onClick()
    U.click("pause")
    eq(P.calls.stage, 0, "a staged change: PAUSE MODS refused")
    eq(U.byId.msg.text, "Restart first: other changes wait for a restart.", "RESTART FIRST")
    eq(#lines("^%[ModManager%] PAUSE refuse restart%-first "), 1, "PAUSE refuse restart-first")
    restore()
    core, U, P = pauseSession()
    core.ui.entries[1].onClick()
    toggleN(U, rowOf(U, "Mod Manager Dep")) -- turned off for the next start: pending
    U.click("pause")
    eq(P.calls.stage, 0, "a toggle pending: PAUSE MODS refused")
    eq(U.byId.msg.text, "Restart first: other changes wait for a restart.", "toggle pending: RESTART FIRST")
    restore()
    core, U, P = pauseSession{ status = { staged = "other" } }
    core.ui.entries[1].onClick()
    U.click("pause")
    eq(P.calls.stage, 0, "core says another change is staged: refused")
    restore()
end

do -- core's refusals: the message line, nothing staged.
    for _, c in ipairs({ { "nothing to pause", "No mods are on: nothing to pause" }, { "changes staged", "Restart first: other changes wait for a restart." },
        { "file conflict", "Could not switch the mods (file conflict)" } }) do
        local core, U, _, A = pauseSession{ stage = { nil, c[1] } }
        core.ui.entries[1].onClick()
        U.click("pause")
        eq(U.byId.msg.text, c[2], "stage refused (" .. c[1] .. "): the message")
        eq(A.calls.start, 0, "stage refused (" .. c[1] .. "): no helper")
        eq(#lines("^%[ModManager%] PAUSE stage refused " .. c[1] .. "$"), 1, "PAUSE stage refused " .. c[1])
        restore()
    end
    local core, U = pauseSession{ stage = "raise" }
    core.ui.entries[1].onClick()
    U.click("pause")
    ok(U.byId.msg.text:find("^Could not switch the mods %(") ~= nil, "a raising stage: the message, no fault", U.byId.msg.text)
    restore()
end

do -- The test-only keep list (deploy.ps1 -Test's Mods/ModManager/pause-keep.txt): its names are left out and logged.
    local core, U, P = pauseSession{ files = { [MODS .. "\\ModManager\\pause-keep.txt"] = "ModManagerDep\r\n../bad\r\n" } }
    eq(#lines("^%[ModManager%] PAUSE keep=ModManagerDep$"), 1, "onReady: PAUSE keep=ModManagerDep (a bad line ignored)")
    core.ui.entries[1].onClick()
    U.click("pause")
    eq(sorted(P.names), "ModManagerBase,ModManagerPak", "the keep name left out")
    eq(#lines("^%[ModManager%] PAUSE keep=ModManagerDep$"), 2, "the stage logs PAUSE keep= too")
    restore()
end

do -- Paused: the title-screen notice MODS PAUSED (3) · RESUME, the notice slot, paused rows; the notice's click resumes.
    local mods = { "ModManagerBase", "ModManagerDep", "ModManagerPak" }
    local core, U, P, A = pauseSession{ status = { paused = true, count = 3, mods = mods } }
    eq(#lines("^%[ModManager%] PAUSE state paused=true n=3 staged=none$"), 1, "PAUSE state paused=true n=3")
    local tn = U.byId["tn.paused"]
    ok(tn and tn.kind == "button" and tn.label == "MODS PAUSED (3) · RESUME" and tn.place.host == "menu" and tn.place.corner == "top-right", "the title-screen notice", tn and tn.label)
    eq(#lines("^%[ModManager%] NOTICE paused shown n=3$"), 1, "NOTICE paused shown n=3")
    tn.onClick()
    ok(U.open.main, "the notice's click opens the window")
    eq(P.calls.enable, 1, "and stages RESUME MODS")
    eq(#lines("^%[ModManager%] ENABLE stage n=3 missing=0$"), 1, "ENABLE stage n=3 missing=0")
    eq(A.calls.start, 1, "the helper started")
    eq(U.byId.msg.text, "3 mods resume when the game restarts.", "the message line")
    ok(U.byId.pz.visible and U.byId.pz.action.label == "RESUME MODS" and not U.byId.pause.visible and U.byId.restart.visible,
        "the notice with RESUME MODS, no PAUSE MODS, RESTART NOW")
    ok(U.byId.pz.kind == "notice" and U.byId.pz.level == "warn" and U.byId.pz.place.area == "banner", "story 4: core's warn notice in the panel's banner area")
    local resumes = 0
    for _, e in pairs(U.byId) do if e.kind == "button" and e.visible and (e.label == "RESUME MODS" or e.label == "ENABLE MODS") then resumes = resumes + 1 end end
    eq(resumes, 0, "no RESUME MODS button in the window (the notice's action; none in the footer)")
    local n = rowOf(U, "Mod Manager Base")
    ok(n and U.byId["m" .. n .. ".sw"].text == "Paused", "a paused row: PAUSED")
    eq(U.byId["m" .. rowOf(U, "Nucleus") .. ".sw"].text, "Always on", "Nucleus: ALWAYS ON")
    U.noticeClick("pz")
    eq(P.calls.enable, 1, "ENABLE again while it is staged: refused")
    eq(#lines("^%[ModManager%] ENABLE refuse switch%-staged$"), 1, "ENABLE refuse switch-staged")
    restore()
end

do -- Paused: RESUME refused while another change waits (RESTART FIRST); a paused mod's toggle is disabled and refused.
    local mods = { "ModManagerBase" }
    local core, U, P = pauseSession{ status = { paused = true, count = 1, mods = mods }, apply = { staged = "pending", txn = TXN, changes = 1 } }
    core.ui.entries[1].onClick()
    U.noticeClick("pz")
    eq(P.calls.enable, 0, "a staged change: RESUME MODS refused")
    eq(U.byId.msg.text, "Restart first: other changes wait for a restart.", "ENABLE: RESTART FIRST")
    restore()
    core, U, P = pauseSession{ status = { paused = true, count = 1, mods = mods } }
    core.ui.entries[1].onClick()
    local n = rowOf(U, "Mod Manager Base")
    focusRow(U, n)
    eq(U.byId["dp.tog"].enabled, false, "a paused row: TURN ON disabled")
    -- the click arrives anyway (the button enabled by hand, as a click racing the disable): onToggle's guard refuses it
    local before = W.files[TXT]
    U.byId["dp.tog"].enabled = true
    ok(U.click("dp.tog"), "the forced click reaches onToggle")
    eq(W.files[TXT], before, "a paused row's toggle: mods.txt unchanged")
    eq(#lines("^%[ModManager%] TOGGLE refuse ModManagerBase paused$"), 1, "TOGGLE refuse ModManagerBase paused")
    eq(U.byId.msg.text, "Paused: RESUME MODS turns it back on.", "the pausedTip message")
    restore()
end


do -- A switch staged: INSTALL, UPDATE and UNINSTALL are refused (the log line, the message), no confirm, nothing staged.
    local P
    local core, U, F = revSession{ before = function(c) P = fakePause(c, { status = { staged = "pause" } }) end,
        unstagePoll = unstageOk(3, 0), stagePoll = stageOk({}) }
    U = openBrowse(core)
    local SW = "The mods switch at the next restart. Restart first."
    for _, c in ipairs({ { "Map Waypoints+", "dp.inst", "INSTALL", "waypoints" }, { "HUD Clock", "dp.inst", "INSTALL", "hud%-clock" },
        { "Whistle Emote Mute", "dp.un", "UNINSTALL", "whistle%-mute" } }) do
        local n = rowNamed(U, c[1])
        focusRow(U, n)
        ok(U.byId[c[2]].visible, c[1] .. ": " .. c[2] .. " shown")
        U.click(c[2]) tick()
        eq(#lines("^%[ModManager%] " .. c[3] .. " refuse nuclearnightmare%-community%." .. c[4] .. " reason=switch%-staged$"), 1, c[1] .. ": " .. c[3] .. " refuse ... reason=switch-staged")
        eq(U.byId.msg.text, SW, c[1] .. ": the switchStaged message")
        ok(not asksInstall(U) and not asksUninstall(U), c[1] .. ": no confirm window")
    end
    eq(F.stages, nil, "switch staged: no core.catalog.stage call")
    eq(F.unstages, nil, "switch staged: no core.catalog.unstage call")
    eq(P.calls.stage, 0, "switch staged: no second switch")
    endSession()
end
do -- No core.pause (an older core): no PAUSE MODS, no notice, no PAUSE line.
    boot()
    local core = newCore()
    connect(core)
    core.ui.entries[1].onClick()
    ok(not core.ui.byId.pause.visible and not core.ui.byId.pz.visible and not core.ui.byId["tn.paused"], "no core.pause: no button, notice slot or notice")
    eq(#lines("PAUSE"), 0, "no PAUSE line")
    restore()
end
do -- game update V8.3.3 story 45: Nucleus's own row has the CONFIGURE that shows and changes core's unverified-version setting
    boot{ files = { [MODS .. "\\Nucleus\\mod.json"] = (MJ.Nucleus:gsub('"dependsOn":%[%]', '"dependsOn":[],"settings":{"unverified":{}}')) } }
    local core = newCore()
    core.settings.decls.Nucleus = { settings = { { key = "unverified", type = "enum", value = "ask", default = "ask", values = { "ask", "allow", "block" },
        label = "Run mods on unverified game versions", changeable = "anytime" } } }
    connect(core)
    core.ui.entries[1].onClick()
    local U = core.ui
    cfgN(U, rowOf(U, "Nucleus"))
    ok(U.open.configure, "Nucleus's Configure opens")
    ok(U.byId["s1.ch"] and U.byId["s1.ch"].visible, "its first control is the enum choice (ask, allow, block)")
    eq(core.settings.describes >= 1, true, "core's settings were read for Nucleus")
    eq(#lines("WARN"), 0, "no WARN")
    restore()
end

-- ---------------------------------------------------------------- game update V8.3.3 story 45: core's unverified-state
do -- a flagged, on mod is asked once per scan; the reply's line joins the STATUS; core, off mods and verified mods are not asked
    local function run(reply, callOk)
        boot()
        W.files[MODS .. "\\ModManagerBase\\mod.json"] =MJ.ModManagerBase:gsub("V8%.2%.3", "V8.1.0"):gsub("26601774", "26000000")
        -- story 49: Dep (dependsOn Base only, no core) is made for another game too, but is never asked
        W.files[MODS .. "\\ModManagerDep\\mod.json"] = MJ.ModManagerDep:gsub("V8%.2%.3", "V8.1.0"):gsub("26601774", "26000000")
        local core = newCore()
        local asked = {}
        core.call = function(op, folder)
            asked[#asked + 1] = op .. ":" .. tostring(folder)
            if reply == "raise" then error("boom call") end
            return callOk ~= false, reply
        end
        connect(core)
        W.footer = "NUCLEAR NIGHTMARE EA V8.2.3"
        core.ui.entries[1].onClick()
        return core, asked
    end
    local core, asked = run("unverified ask ask not asked yet")
    eq(table.concat(asked, ","), "unverified-state:ModManagerDep,unverified-state:ModManagerBase", "Dep once for the setting (story 57), then only the flagged Nucleus user (not Nucleus, the off fixture, or the verified ones)")
    eq(#lines("POLICY ModManagerBase unverified ask ask"), 1, "POLICY line")
    eq(#lines("POLICY ModManagerDep"), 0, "no POLICY line for a mod that doesn't use core")
    ok(#lines("STATUS ModManagerDep build | Made for game V8%.1%.0 %(build 26000000%)%..*Waiting for your answer: Mod Manager asks when it opens%.") == 1,
        "story 57: Dep's STATUS says Mod Manager waits for the answer (setting Ask)", lines("STATUS ModManagerDep")[1])
    ok(#lines("STATUS ModManagerBase build | Made for game V8%.1%.0 %(build 26000000%)%..*Waiting for your answer: Nucleus asks on the title menu%.") == 1, "the STATUS names the build and the wait", lines("STATUS ModManagerBase")[1])
    eq(#lines("WARN"), 0, "no WARN")
    restore()
    run("unverified hold ask you chose to keep it off"); ok(#lines("Held back: you chose KEEP IT OFF") == 1, "held (off)"); restore()
    run("opted-in hold block the setting is Block"); ok(#lines("Held back: Nucleus's setting runs only verified") == 1, "held (Block)"); restore()
    run("opted-in run ask the author says so"); ok(#lines("It runs: its author expects") == 1, "opted in"); restore()
    run("unverified run allow setting"); ok(#lines("It runs: Nucleus's setting runs mods") == 1, "allow")
    ok(#lines("STATUS ModManagerDep build | Made for game V8%.1%.0 %(build 26000000%)%..*Runs regardless: this mod doesn't use Nucleus, so the setting doesn't apply%.") == 1,
        "story 49: under Allow Dep's STATUS still says it runs regardless", lines("STATUS ModManagerDep")[1]); restore()
    run("unverified run ask you answered"); ok(#lines("It runs: you chose RUN IT") == 1, "answered"); restore()
    run("unknown run ask nothing to compare"); eq(#lines("STATUS ModManagerBase build | Made for game [^/]*$"), 1, "unknown: today's line only"); restore()
    run("garbage reply"); eq(#lines("POLICY ModManagerBase none"), 1, "a bad reply: none"); eq(#lines("It runs"), 0, "no line"); restore()
    run("err:unknown-op", false); eq(#lines("POLICY ModManagerBase none"), 1, "an older core: none"); eq(#lines("WARN"), 0, "no WARN for an older core"); restore()
    run("raise"); eq(#lines("POLICY ModManagerBase none"), 1, "a raising call: none"); eq(#lines("ERROR"), 0, "no ERROR"); restore()
end

-- ---------------------------------------------------------------- game update V8.3.3 story 57: the setting for mods without Nucleus
do
    local ANS = MODS .. "\\Nucleus\\unverified.txt"
    local DEP57 = MJ.ModManagerDep:gsub("V8%.2%.3", "V8.1.0"):gsub("26601774", "26000000")
    local function run57(setting, o)
        o = o or {}
        boot{ files = { [ANS] = o.answers } }
        W.files[MODS .. "\\ModManagerDep\\mod.json"] = o.dep or DEP57
        if o.bare then W.files[MODS .. "\\ModManagerDep\\mod.json"] = nil; W.folders.ModManagerDep = {} end
        local core = newCore()
        local asked = {}
        core.call = function(op, folder)
            asked[#asked + 1] = op .. ":" .. tostring(folder)
            if o.reply then return o.reply(op, folder) end
            return true, "unverified " .. (setting == "allow" and "run" or "hold") .. " " .. setting .. " x"
        end
        connect(core)
        core.ui.entries[1].onClick()
        return core, core.ui, asked
    end
    local DEPOFF = TXT0:gsub("ModManagerDep : 1", "ModManagerDep : 0")
    local KEY = "ModManagerDep vV8.2.3"

    -- Block, no answer: turned off in mods.txt where it was, the row says so, RUN ANYWAY, restart pending
    local core, U = run57("block")
    eq(W.files[TXT], DEPOFF, "Block: Dep's line is 0 where it was (every other byte kept)")
    local dep = rowOf(U, "Mod Manager Dep")
    ok(#lines("STATUS ModManagerDep build,restart | Made for game V8%.1%.0 %(build 26000000%)%..*Turned off: made for 26000000, setting Block%.") == 1, "Block: the row says Turned off", lines("STATUS ModManagerDep")[1])
    ok(#lines("STATUS ModManagerDep .*Turns off after a restart") == 1, "Block: a restart is pending")
    ok(U.byId.msg.text == BANNER_QUIT, "Block: the restart prompt shows")
    ok(W.files[STATE]:find('"policyOff":["ModManagerDep"]', 1, true), "Block: remembered in state.json policyOff", W.files[STATE])
    ok(not W.files[STATE]:find('"off":["ModManagerDep"', 1, true), "Block: not added to the hand-made off list")
    eq(#lines("UNVERIFIED ModManagerDep turned off %(setting block%)"), 1, "Block: logged")
    eq(#lines("WARN"), 0, "Block: no WARN")
    eq(#badWrites(), 0, "Block: only allowed paths written")
    pick(U, "Mod Manager Dep")
    eq(U.byId["dp.tog"].label, "RUN ANYWAY", "Block: the panel's turn-on button reads RUN ANYWAY")
    U.click("dp.tog")
    eq(W.files[TXT], TXT0, "RUN ANYWAY: the line flips back to 1")
    eq(W.files[ANS], KEY .. "=run\n", "RUN ANYWAY: the answer run is recorded")
    ok(isOn(U, rowOf(U, "Mod Manager Dep")), "RUN ANYWAY: on")
    eq(#lines("UNVERIFIED ModManagerDep run anyway"), 1, "RUN ANYWAY logged")
    ok(not W.files[STATE]:find('"policyOff":["ModManagerDep"]', 1, true), "RUN ANYWAY: no longer in policyOff", W.files[STATE])
    restore()
    -- ... and the next open keeps it on (answer run), after a restart
    core, U = run57("block", { answers = KEY .. "=run\n" })
    eq(W.files[TXT], TXT0, "Block + run answer: untouched")
    eq(#lines("STATUS ModManagerDep .*Turned off"), 0, "Block + run answer: no turned-off line")
    eq(#lines("UNVERIFIED ModManagerDep turned off"), 0, "Block + run answer: nothing logged")
    restore()
    -- a turned-off mod, after a restart: still says so and offers RUN ANYWAY
    core, U = run57("block")
    restore()
    boot{ files = { [TXT] = DEPOFF, [STATE] = '{"version":1,"off":[],"seen":[],"policyOff":["ModManagerDep"]}' } }
    W.files[MODS .. "\\ModManagerDep\\mod.json"] = DEP57
    core = newCore(); core.call = function() return true, "unverified hold block x" end
    connect(core); core.ui.entries[1].onClick(); U = core.ui
    ok(#lines("STATUS ModManagerDep .*Turned off: made for 26000000, setting Block") == 1, "after the restart the row still says why")
    pick(U, "Mod Manager Dep"); eq(U.byId["dp.tog"].label, "RUN ANYWAY", "after the restart: RUN ANYWAY")
    U.click("dp.tog")
    eq(W.files[TXT], TXT0, "after the restart: RUN ANYWAY turns it on in mods.txt")
    ok(U.byId.msg.text == BANNER_QUIT, "after the restart: the restart prompt shows (turns on after a restart)")
    eq(W.files[ANS], KEY .. "=run\n", "after the restart: the answer is recorded")
    restore()
    -- Allow: nothing changes
    core, U, asked = run57("allow")
    eq(W.files[TXT], TXT0, "Allow: mods.txt unchanged")
    eq(W.files[ANS], nil, "Allow: no answers file written")
    ok(not U.open.ask, "Allow: no window")
    eq(#lines("STATUS ModManagerDep .*Runs regardless"), 1, "Allow: Runs regardless as story 49")
    restore()
    -- Ask, unanswered: one window, the row waits
    core, U = run57("ask")
    ok(U.open.ask, "Ask: the window opens")
    eq(W.files[TXT], TXT0, "Ask: nothing written before the answer")
    ok(U.byId["ask.text"].text:find("Mod Manager Dep was made for V8.1.0 (build 26000000). You are running V8.2.3 (build -).", 1, true), "Ask: the text names the mod and both games", U.byId["ask.text"].text)
    eq(U.byId["ask.run"].label, "RUN IT", "Ask: RUN IT"); eq(U.byId["ask.off"].label, "KEEP IT OFF", "Ask: KEEP IT OFF")
    eq(#lines("STATUS ModManagerDep .*Waiting for your answer: Mod Manager asks when it opens"), 1, "Ask: the row waits")
    U.click("ask.run")
    ok(not U.open.ask, "RUN IT closes the window")
    eq(W.files[ANS], KEY .. "=run\n", "RUN IT: the answer run")
    eq(W.files[TXT], TXT0, "RUN IT: nothing else changes")
    eq(#lines("STATUS ModManagerDep .*Waiting"), 1, "RUN IT: no new waiting line")
    eq(#badWrites(), 0, "RUN IT: only allowed paths written")
    restore()
    -- Ask, KEEP IT OFF
    core, U = run57("ask")
    U.click("ask.off")
    ok(not U.open.ask, "KEEP IT OFF closes the window")
    eq(W.files[ANS], KEY .. "=off\n", "KEEP IT OFF: the answer off")
    eq(W.files[TXT], DEPOFF, "KEEP IT OFF: Dep is 0 in mods.txt")
    ok(U.byId.msg.text == BANNER_QUIT, "KEEP IT OFF: the restart prompt shows")
    ok(#lines("STATUS ModManagerDep .*Turned off: made for 26000000, you chose KEEP IT OFF") == 1, "KEEP IT OFF: the row says so", lines("STATUS ModManagerDep")[#lines("STATUS ModManagerDep")])
    pick(U, "Mod Manager Dep"); eq(U.byId["dp.tog"].label, "RUN ANYWAY", "KEEP IT OFF: RUN ANYWAY in the panel")
    restore()
    -- an answered off mod that is on again at the next open (setting Ask): turned off again, not asked
    core, U = run57("ask", { answers = KEY .. "=off\n" })
    ok(not U.open.ask, "answered off: not asked again")
    eq(W.files[TXT], DEPOFF, "answered off: turned off again")
    restore()
    -- BACK: nothing recorded, asked at the next open
    core, U = run57("ask")
    U.back("ask")
    eq(W.files[ANS], nil, "BACK: no answer written")
    eq(W.files[TXT], TXT0, "BACK: nothing changed")
    eq(#lines("ASK ModManagerDep cancelled"), 1, "BACK: logged")
    U.open.main = nil; U.entries[1].onClick()
    ok(U.open.ask, "BACK: asked again at the next open")
    restore()
    -- v2 story 29: the ask follows the alert's OKAY as it follows Back
    for _, how in ipairs({ "OKAY", "Back" }) do
        boot{}
        W.files[MODS .. "\\ModManagerDep\\mod.json"] = DEP57
        W.files[MODS .. "\\Nucleus\\mod.json"] = MJ.Nucleus:gsub("V8%.2%.3", "V8.1.0"):gsub("26601774", "26000000")
        core = newCore(); core.call = function() return true, "unverified ask ask x" end
        connect(core); core.ui.entries[1].onClick(); U = core.ui
        ok(U.open.alert and not U.open.ask, how .. ": the alert first, no ask yet")
        if how == "OKAY" then U.click("alert.ok") else U.back("alert") end
        ok(not U.open.alert and U.open.ask, how .. ": closed, the ask follows")
        restore()
    end
    -- the answers file cannot be written: WARN once, nothing else changes
    boot{}
    W.files[MODS .. "\\ModManagerDep\\mod.json"] = DEP57
    core = newCore(); core.call = function() return true, "unverified ask ask x" end
    connect(core); core.ui.entries[1].onClick(); U = core.ui
    W.failWrite = "unverified%.txt"
    U.click("ask.off")
    eq(#lines("WARN could not save the answer for ModManagerDep"), 1, "write failure: one WARN")
    eq(W.files[TXT], TXT0, "write failure: mods.txt unchanged")
    eq(W.files[ANS], nil, "write failure: no answer")
    eq(U.byId.msg.text, "Could not save the change", "write failure: the message line")
    restore()
    -- Block, mods.txt cannot be written: WARN once, the row unchanged, the message line
    boot{}
    W.files[MODS .. "\\ModManagerDep\\mod.json"] = DEP57
    W.failWrite = "mods%.txt"
    core = newCore(); core.call = function() return true, "unverified hold block x" end
    connect(core); core.ui.entries[1].onClick(); U = core.ui
    eq(W.files[TXT], TXT0, "Block, write fails: mods.txt unchanged")
    eq(#lines("WARN could not turn ModManagerDep off for the setting"), 1, "Block, write fails: one WARN")
    eq(U.byId.msg.text, "Could not save the change", "Block, write fails: the message line")
    ok(not (W.files[STATE] or ""):find("policyOff", 1, true), "Block, write fails: not remembered")
    restore()
    -- never touched: opted in, a mod that uses Nucleus, no mod.json, Nucleus and Mod Manager (Block)
    core, U = run57("block", { dep = DEP57:gsub('"game":{', '"game":{"unverified":"allow",') })
    eq(W.files[TXT], TXT0, "opted in: untouched")
    restore()
    core, U = run57("block", { dep = DEP57:gsub('"dependsOn":%[', '"dependsOn":[{"id":"nuclearnightmare-community.nucleus","version":">=0.1.0"},') })
    eq(W.files[TXT], TXT0, "uses Nucleus: untouched by Mod Manager (core's job)")
    restore()
    core, U = run57("block", { bare = true })
    eq(W.files[TXT], TXT0, "no mod.json: untouched")
    eq(#lines("WARN"), 0, "no mod.json: no WARN")
    restore()
    -- an older core: no nucleus.unverified, a bad reply, an error: inert (story 49's text stays)
    package.loaded["nucleus.unverified"] = nil
    package.preload["nucleus.unverified"] = function() error("module 'nucleus.unverified' not found") end
    boot{}
    W.files[MODS .. "\\ModManagerDep\\mod.json"] = DEP57
    core = newCore(); core.call = function() return true, "unverified hold block x" end
    connect(core); core.ui.entries[1].onClick(); U = core.ui
    package.preload["nucleus.unverified"] = nil
    eq(W.files[TXT], TXT0, "older core (no module): untouched")
    eq(#lines("STATUS ModManagerDep .*Runs regardless"), 1, "older core: Runs regardless stays")
    eq(#lines("WARN"), 0, "older core: no WARN")
    restore()
    core, U = run57("block", { reply = function() return true, "garbage" end })
    eq(W.files[TXT], TXT0, "bad reply: untouched"); eq(#lines("STATUS ModManagerDep .*Runs regardless"), 1, "bad reply: Runs regardless"); restore()
    core, U = run57("block", { reply = function() return nil, "err:unknown-op" end })
    eq(W.files[TXT], TXT0, "an error reply: untouched"); restore()
    core, U = run57("block", { answers = string.rep("x", 20000) })
    eq(W.files[TXT], TXT0, "an unreadable answers file: inert, untouched"); eq(#lines("WARN"), 1, "an unreadable answers file: one WARN"); restore()
    -- corrupt lines in the answers file are dropped by the next write
    core, U = run57("ask", { answers = "garbage line\nOther vV8.2.3=run\n" })
    U.click("ask.run")
    eq(W.files[ANS], KEY .. "=run\nOther vV8.2.3=run\n", "a corrupt line is dropped on the next write, the rest kept")
    restore()
end

-- game update V8.3.6 story 4: the setting buildModel reads follows Mod Manager's own read (mm.setting, set at the open
-- from core's unverified-state reply) before asking core again.
do
    local ANS = MODS .. "\\Nucleus\\unverified.txt"
    local DEP57 = MJ.ModManagerDep:gsub("V8%.2%.3", "V8.1.0"):gsub("26601774", "26000000")
    local function session(atOpen, later)
        boot{ files = { [ANS] = "" } }
        W.queue = {}
        os.time = function() return NOW end
        W.files[MODS .. "\\ModManagerDep\\mod.json"] = DEP57
        local reply = atOpen
        local F = fakeCatalog{ poll = function(_, job) return done("ok", unverifiedPayload("allow"))() end }
        local core = newCore{ catalog = F.api }
        core.call = function() return true, "unverified " .. (reply == "allow" and "run" or "hold") .. " " .. reply .. " x" end
        fakeRestart(core)
        fakeApply(core)
        connect(core)
        tick()
        core.ui.entries[1].onClick() -- the open: mm.setting is read from the reply now
        reply = later
        tab(core.ui, "browse") -- onBeforeTab: buildModel again
        tick()
        return core.ui
    end
    local U = session("block", "ask")
    ok(rowNamed(U, "HUD Clock") == nil, "unverified: mm.setting Block wins over a later reply of Ask: not offered")
    endSession()
    U = session("ask", "block")
    local n = rowNamed(U, "HUD Clock")
    ok(n and actBtn(U, n).label == "INSTALL", "unverified: mm.setting Ask wins over a later reply of Block: offered")
    endSession()
end


-- ---------------------------------------------------------------- game update V8.3.3 story 58: FORGET MY ANSWER
do
    local ANS = MODS .. "\\Nucleus\\unverified.txt"
    local DEP = MJ.ModManagerDep:gsub("V8%.2%.3", "V8.1.0"):gsub("26601774", "26000000")
    local KEY = "ModManagerDep vV8.2.3"
    local function run58(answers, resetReply, setting)
        boot{ files = { [ANS] = answers } }
        W.files[MODS .. "\\ModManagerDep\\mod.json"] = DEP
        local core = newCore()
        local asked = {}
        core.call = function(op, folder)
            asked[#asked + 1] = op .. ":" .. tostring(folder)
            if op == "unverified-reset" then
                if resetReply then return resetReply(folder) end
                return true, "forgot 0 " .. tostring(folder)
            end
            return true, "unverified run " .. (setting or "allow") .. " x"
        end
        connect(core)
        core.ui.entries[1].onClick()
        return core, core.ui, asked
    end
    local function nReset(asked) local n = 0 for _, a in ipairs(asked) do if a:find("^unverified%-reset") then n = n + 1 end end return n end

    -- answered, core knows the line: the op is sent once, core drops it, the button is gone
    local core, U, asked = run58(KEY .. "=run\n", function(f) W.files[ANS] = ""; return true, "forgot 1 " .. f end)
    pick(U, "Mod Manager Dep")
    ok(U.byId["dp.fg"].visible and U.byId["dp.fg"].label == "FORGET MY ANSWER", "story 58: the button shows on an answered mod")
    U.click("dp.fg")
    ok(asksForget(U), "story 58: the confirm window opens")
    eq(nReset(asked), 0, "story 58: nothing sent before FORGET")
    ok(U.confirmed.title == "Forget your answer for Mod Manager Dep?" and U.confirmed.text == "You are asked about it again." and U.confirmed.confirm == "FORGET",
        "story 58: the confirm names the mod", U.confirmed.title)
    U.accept()
    ok(not asksForget(U), "story 58: FORGET closes the window")
    eq(nReset(asked), 1, "story 58: the op is sent once")
    ok(not (W.files[ANS] or ""):find("ModManagerDep"), "story 58: no line of the folder is left")
    ok(not U.byId["dp.fg"].visible, "story 58: the button is gone")
    eq(U.byId.msg.text, "Forgot your answer for Mod Manager Dep: you are asked again", "story 58: the message")
    eq(#lines("WARN"), 0, "story 58: no WARN")
    restore()

    -- several builds, core unaware (a line Mod Manager wrote): Mod Manager removes both, the others stay
    core, U, asked = run58("ModManagerDep vV8.1.0=run\nmodmanagerdep vV9=off\nOther vV8.2.3=run\n")
    pick(U, "Mod Manager Dep"); U.click("dp.fg"); U.accept()
    eq(W.files[ANS], "Other vV8.2.3=run\n", "story 58: both builds forgotten, a line of another mod kept")
    ok(not U.byId["dp.fg"].visible, "story 58: the button is gone after Mod Manager's own removal")
    eq(#badWrites(), 0, "story 58: only allowed paths written")
    restore()

    -- BACK: nothing sent, nothing written
    core, U, asked = run58(KEY .. "=run\n")
    pick(U, "Mod Manager Dep"); U.click("dp.fg"); U.back("#confirm")
    eq(nReset(asked), 0, "story 58: BACK sends nothing"); eq(W.files[ANS], KEY .. "=run\n", "story 58: BACK writes nothing")
    ok(U.byId["dp.fg"].visible, "story 58: BACK keeps the button")
    restore()

    -- v2 story 23: a raising confirm.open: couldNotForget, one WARN, nothing pending, so the next click asks
    core, U, asked = run58(KEY .. "=run\n")
    U.failConfirm = true
    pick(U, "Mod Manager Dep"); U.click("dp.fg")
    ok(not U.dialog() and nReset(asked) == 0, "v2 story 23: FORGET: no confirm, nothing sent")
    eq(U.byId.msg.text, "Could not forget the answer", "v2 story 23: FORGET: the message")
    eq(#lines("WARN FORGET MY ANSWER: the confirm could not be opened"), 1, "v2 story 23: FORGET: one WARN")
    U.failConfirm = false
    U.click("dp.fg")
    ok(asksForget(U), "v2 story 23: FORGET: the next click asks")
    restore()

    -- core error: couldNotForget, nothing written, one WARN
    core, U, asked = run58(KEY .. "=run\n", function() return nil, "err:unknown-op" end)
    pick(U, "Mod Manager Dep"); U.click("dp.fg"); U.accept()
    eq(U.byId.msg.text, "Could not forget the answer", "story 58: a core error says so")
    eq(W.files[ANS], KEY .. "=run\n", "story 58: a core error writes nothing")
    eq(#lines("WARN FORGET MY ANSWER"), 1, "story 58: one WARN")
    restore()
    core, U = run58(KEY .. "=run\n", function() error("boom") end)
    pick(U, "Mod Manager Dep"); U.click("dp.fg"); U.accept()
    eq(U.byId.msg.text, "Could not forget the answer", "story 58: a raising call says so")
    eq(W.files[ANS], KEY .. "=run\n", "story 58: a raising call writes nothing")
    restore()
    core, U = run58(KEY .. "=run\n", function() return true, "forgot 1 SomethingElse" end)
    pick(U, "Mod Manager Dep"); U.click("dp.fg"); U.accept()
    eq(U.byId.msg.text, "Could not forget the answer", "story 58: a reply for another folder doesn't count")
    restore()

    -- the removal cannot be written: WARN once, couldNotSave, the button stays
    core, U, asked = run58(KEY .. "=run\n")
    pick(U, "Mod Manager Dep"); U.click("dp.fg")
    W.failWrite = "unverified%.txt"
    U.accept()
    eq(U.byId.msg.text, "Could not save the change", "story 58: a failed removal says couldNotSave")
    eq(#lines("WARN FORGET MY ANSWER: could not remove"), 1, "story 58: one WARN")
    ok(U.byId["dp.fg"].visible, "story 58: the button stays")
    restore()

    -- no button: not answered, Nucleus, Mod Manager
    core, U = run58("Other vV8.2.3=run\n")
    pick(U, "Mod Manager Dep"); ok(not U.byId["dp.fg"].visible, "story 58: no button without an answer")
    restore()
    core, U = run58("Nucleus vV8.2.3=run\nModManager vV8.2.3=run\n")
    pick(U, "Nucleus"); ok(not U.byId["dp.fg"].visible, "story 58: no button on Nucleus")
    eq(#lines("WARN"), 0, "story 58: no WARN")
    restore()

    -- an older core: no module, no button
    package.loaded["nucleus.unverified"] = nil
    package.preload["nucleus.unverified"] = function() error("module 'nucleus.unverified' not found") end
    boot{ files = { [ANS] = KEY .. "=run\n" } }
    W.files[MODS .. "\\ModManagerDep\\mod.json"] = DEP
    core = newCore(); core.call = function() return true, "unverified run allow x" end
    connect(core); core.ui.entries[1].onClick(); U = core.ui
    package.preload["nucleus.unverified"] = nil
    pick(U, "Mod Manager Dep"); ok(not U.byId["dp.fg"].visible, "story 58: an older core: no button")
    restore()
end


-- ---------------------------------------------------------------- v2 story 18: SAVE PROBLEM REPORT
do
    local UE = R .. "\\Binaries\\Win64\\ue4ss"
    local DESK, LOGS, CRASH = "C:\\Users\\Zoltan\\Desktop", "C:\\Users\\Zoltan\\AppData\\Local\\NuclearNightmare\\Saved\\Logs", "C:\\Users\\Zoltan\\AppData\\Local\\NuclearNightmare\\Saved\\Crashes"
    local realGetenv = os.getenv
    local function xml(time, msg, stack)
        return "<FGenericCrashContext><RuntimeProperties><ErrorMessage>" .. msg .. "</ErrorMessage><CallStack>mods</CallStack><PCallStack>\n" .. stack
            .. "\n</PCallStack><TimeOfCrash>" .. time .. "</TimeOfCrash></RuntimeProperties></FGenericCrashContext>"
    end
    local UELOG = "[2026-12-19 06:05:36.9] UE4SS - v3.0.1 Beta #0 - Git SHA #83330635\n[2026-12-19 06:05:37.0] [Nucleus] READY\n"
        .. "[2026-12-19 06:05:38.0] loaded C:\\Users\\Zoltan\\x from 10.1.2.3:7777 by 76561198012345678\n[Lobby] Mallory Q has joined the crew...\n"
    -- the fake core.fs: o.list[kind] = the entries (or a string: the failure reason), o.path[kind] = the path
    local function fsOf(o)
        return { list = function(kind) local l = o.list[kind] if o.raise then error("boom fs") end if type(l) == "string" then return nil, l end return l end,
            path = function(kind) local p = o.path[kind] if p == nil then return nil, kind .. " unknown" end return p end }
    end
    local function session(o)
        o = o or {}
        boot()
        os.getenv = function(n) if n == "USERNAME" then return "Zoltan" elseif n == "USERPROFILE" then return "C:\\Users\\Zoltan" elseif n == "COMPUTERNAME" then return "ZOLTAN-PC" end return realGetenv(n) end
        W.files[UE .. "\\UE4SS.log"] = o.ueLog or UELOG
        for k, v in pairs(o.files or {}) do W.files[k] = v end
        local core = newCore()
        if o.fs then core.fs = fsOf(o.fs) end
        connect(core)
        local U = openMainWin(core)
        return core, U
    end
    local function endIt() os.getenv = realGetenv RegisterKeyBind, Key, ExecuteInGameThread = nil, nil, nil restore() end
    local function reportFile()
        local found
        for p, c in pairs(W.files) do if p:match("NN%-problem%-report%-[%d%-]+%.txt$") then found = { path = p, text = c } end end
        return found
    end
    local FS = { path = { desktop = DESK, ["saved-logs"] = LOGS, ["saved-crashes"] = CRASH },
        list = { ["saved-crashes"] = { { name = "UECC-Windows-NEW_0000", isDir = true, size = 0, mtime = 1000 },
                { name = "UECC-Windows-OLD_0000", isDir = true, size = 0, mtime = 3000 }, { name = "..\\evil", isDir = true, size = 0, mtime = 5000 } },
            ["saved-logs"] = { { name = "NuclearNightmare.log", isDir = false, size = 5, mtime = 9000 },
                { name = "NuclearNightmare-backup-2026.12.19-05.00.00.log", isDir = false, size = 5, mtime = 4000 },
                { name = "NuclearNightmare-backup-2026.12.18-05.00.00.log", isDir = false, size = 5, mtime = 100 } } } }
    local NEWX = CRASH .. "\\UECC-Windows-NEW_0000\\CrashContext.runtime-xml"
    local BACKUP = LOGS .. "\\NuclearNightmare-backup-2026.12.19-05.00.00.log"
    local FILES = { [NEWX] = xml("200", "Fatal error in C:\\Users\\Zoltan\\Game", "NuclearNightmare 0x1 + 2"),
        [CRASH .. "\\UECC-Windows-OLD_0000\\CrashContext.runtime-xml"] = xml("100", "an older crash", "OLD STACK"),
        [CRASH .. "\\..\\evil\\CrashContext.runtime-xml"] = xml("999", "EVIL", "EVIL STACK"),
        [BACKUP] = "LogA: start\nLogB: Player Mallory Q was hit\nLogC: crashing here\n",
        [LOGS .. "\\NuclearNightmare-backup-2026.12.18-05.00.00.log"] = "OLDER LOG\nLogExit: Exiting.\n" }

    -- the button, normal save: one file on the Desktop with every section, scrubbed; the message shows the path and the hint
    local core, U = session{ fs = FS, files = FILES }
    ok(U.byId.report and U.byId.report.visible, "story 18: the button is in the footer")
    U.click("report")
    local r = reportFile()
    ok(r ~= nil, "story 18: a report file was written")
    eq(r and r.path:match("^(.*)\\[^\\]+$"), DESK, "story 18: on the Desktop")
    eq(#lines("^%[ModManager%] REPORT saved NN%-problem%-report%-%d+%-%d+%.txt where=desktop bytes=%d+$"), 1, "story 18: one REPORT saved line (the name only, no path)")
    for _, sct in ipairs({ "PRIVACY", "== Game ==", "Game version: V8.2.3", "UE4SS: v3.0.1 Beta #0 - Git SHA #83330635", "== Nucleus ==", "Core version (as loaded): 0.12.1",
        "== Installed mods (", "nuclearnightmare-community.mod-manager-base | 1.0.0 | on | no", "== UE4SS.log", "READY", "== Previous session ==", "backup-2026.12.19-05.00.00.log", "LogC: crashing here",
        "== Latest crash ==", "UECC-Windows-NEW_0000", "Fatal error in %USERPROFILE%", "NuclearNightmare 0x1 + 2" }) do
        ok(r and r.text:find(sct, 1, true) ~= nil, "story 18: the report has " .. sct)
    end
    ok(r and not r.text:find("an older crash", 1, true) and not r.text:find("OLDER LOG", 1, true), "story 18: the newest crash and the newest backup only")
    ok(r and not r.text:lower():find("zoltan", 1, true), "story 18: the account name appears nowhere")
    ok(r and not r.text:find("10.1.2.3", 1, true) and not r.text:find("76561198012345678", 1, true) and not r.text:find("Mallory", 1, true), "story 18: no IP, Steam ID or lobby name")
    ok(r and r.text:find("player1", 1, true) ~= nil, "story 18: the lobby name is player1")
    ok(U.byId.msg.text:find("Drag this file into Discord: %USERPROFILE%\\Desktop\\NN-problem-report-", 1, true) == 1 and not U.byId.msg.text:lower():find("zoltan", 1, true),
        "story 18: the message: the hint and the path, the profile folder as %USERPROFILE%", U.byId.msg.text)
    for _, o in ipairs(W.opens) do ok(not o.path:find("evil", 1, true), "story 18: a crash folder name with a path in it is never opened") end
    eq(#badWrites(), 0, "story 18: nothing else was written")
    ok(#lines("WARN") == 0, "story 18: no WARN")
    endIt()

    -- the pad's X runs it too
    core, U = session{ fs = FS, files = FILES }
    ok(U.key("x"), "story 18: X is bound")
    ok(reportFile() ~= nil, "story 18: X wrote the report")
    endIt()

    -- F3 (a key bind): works only while the window is open
    local bound
    RegisterKeyBind = function(k, fn) bound = { key = k, fn = fn } end
    Key = { F3 = "F3-KEY" }
    boot()
    ExecuteInGameThread = function(fn) fn() end
    os.getenv = function(n) if n == "USERNAME" then return "Zoltan" end return realGetenv(n) end
    W.files[UE .. "\\UE4SS.log"] = UELOG
    core = newCore(); connect(core)
    ok(bound and bound.key == "F3-KEY", "story 18: F3 is bound once")
    bound.fn()
    ok(reportFile() == nil, "story 18: F3 with the window closed does nothing")
    U = openMainWin(core)
    bound.fn()
    ok(reportFile() ~= nil, "story 18: F3 with the window open saves the report")
    endIt()
    -- a failing bind is one WARN, never an error
    RegisterKeyBind = function() error("no keys") end
    Key = { F3 = 1 }
    boot()
    core = newCore(); connect(core)
    eq(#lines("WARN could not bind F3"), 1, "story 18: a failing key bind is one WARN")
    endIt()

    -- Desktop unwritable: NucleusData\reports
    core, U = session{ fs = FS, files = FILES }
    W.failWrite = "Desktop"
    U.click("report")
    r = reportFile()
    ok(r and r.path == UE .. "\\NucleusData\\reports\\" .. r.path:match("[^\\]+$"), "story 18: Desktop unwritable: NucleusData\\reports", r and r.path)
    ok(U.byId.msg.text:find("NucleusData\\reports", 1, true) ~= nil, "story 18: the message says where", U.byId.msg.text)
    ok(#lines("where=reports") == 1, "story 18: the log says reports")
    endIt()
    -- no Desktop path from core
    core, U = session{ fs = { path = { ["saved-logs"] = LOGS, ["saved-crashes"] = CRASH }, list = FS.list }, files = FILES }
    U.click("report")
    r = reportFile()
    ok(r and r.path:find("NucleusData\\reports\\", 1, true) ~= nil, "story 18: no Desktop path from core: NucleusData\\reports", r and r.path)
    endIt()
    -- Desktop and reports both unwritable: NucleusData itself
    core, U = session{ fs = FS, files = FILES }
    W.failWrite, W.failWriteSkip = "Desktop", 0
    local failBoth = io.open
    io.open = function(p, mode)
        if mode == "wb" and p:find("NucleusData\\reports", 1, true) then return nil, "No such file or directory" end
        return failBoth(p, mode)
    end
    U.click("report")
    io.open = failBoth
    r = reportFile()
    ok(r and r.path == UE .. "\\NucleusData\\" .. r.path:match("[^\\]+$"), "story 18: reports missing too: NucleusData", r and r.path)
    endIt()

    -- every folder unwritable: the failure message, nothing raised
    core, U = session{ fs = FS, files = FILES }
    local failAll = io.open
    io.open = function(p, mode) if mode == "wb" and p:find("NN-problem-report", 1, true) then return nil, "Permission denied" end return failAll(p, mode) end
    ok(pcall(U.click, "report"), "story 18: a write failure raises nothing")
    io.open = failAll
    ok(reportFile() == nil, "story 18: nothing written")
    ok(U.byId.msg.text:find("Could not save the report", 1, true) == 1, "story 18: the message says it failed", U.byId.msg.text)
    ok(#lines("REPORT failed") == 1, "story 18: REPORT failed is logged once")
    endIt()

    -- no crash, no backup log
    core, U = session{ fs = { path = FS.path, list = { ["saved-crashes"] = {}, ["saved-logs"] = {} } } }
    U.click("report")
    r = reportFile()
    ok(r and r.text:find("none: no crash folder", 1, true) and r.text:find("== Previous session ==\nnone:", 1, true), "story 18: empty listings: the sections say none")
    endIt()

    -- a previous session that ended normally is left out, unless a crash came at its end
    local NORMAL = "LogB: fine\nLogExit: Exiting.\nLog file closed\n"
    core, U = session{ fs = { path = FS.path, list = { ["saved-crashes"] = {}, ["saved-logs"] = FS.list["saved-logs"] } }, files = { [BACKUP] = NORMAL } }
    U.click("report")
    r = reportFile()
    ok(r and r.text:find("ended normally", 1, true) and not r.text:find("LogB: fine", 1, true), "story 18: a normal exit: no previous-session tail")
    endIt()
    local near = { path = FS.path, list = { ["saved-crashes"] = { { name = "UECC-Windows-NEW_0000", isDir = true, size = 0, mtime = 4100 } },
        ["saved-logs"] = FS.list["saved-logs"] } }
    core, U = session{ fs = near, files = { [BACKUP] = NORMAL, [NEWX] = FILES[NEWX] } }
    U.click("report")
    r = reportFile()
    ok(r and r.text:find("LogB: fine", 1, true), "story 18: a crash written at the end of that session: its tail is included")
    endIt()

    -- core.fs missing (an older core): the crash and previous sections say so, the rest is written
    core, U = session{ files = FILES }
    U.click("report")
    r = reportFile()
    ok(r and r.text:find("== Previous session ==\nunavailable: core.fs is missing", 1, true) and r.text:find("== Latest crash ==\nunavailable: core.fs is missing", 1, true),
        "story 18: no core.fs: those sections say it is unavailable")
    ok(r and r.text:find("== Installed mods (", 1, true) and r.text:find("READY", 1, true), "story 18: no core.fs: the rest is written")
    ok(r and r.path:find("NucleusData\\reports\\", 1, true), "story 18: no core.fs: no Desktop path, so NucleusData\\reports")
    endIt()

    -- core.fs failing: raises, an error reason, a table of the wrong shape
    for _, o in ipairs({ { raise = true }, { list = { ["saved-crashes"] = "saved folder unknown", ["saved-logs"] = "native part missing" } },
        { list = { ["saved-crashes"] = { "junk", 5, { name = 7 } }, ["saved-logs"] = { { name = "NuclearNightmare-backup-x.log", mtime = "no" } } } } }) do
        o.path = FS.path
        o.list = o.list or FS.list
        core, U = session{ fs = o, files = FILES }
        ok(pcall(U.click, "report"), "story 18: a failing core.fs raises nothing")
        r = reportFile()
        ok(r and r.text:find("== Installed mods (", 1, true), "story 18: a failing core.fs: the rest is written")
        endIt()
    end

    -- crash folders that exist but can't be read: said so, not "no crash folder"
    core, U = session{ fs = { path = FS.path, list = { ["saved-crashes"] = { { name = "UECC-Windows-GONE_0000", isDir = true, size = 0, mtime = 1000 } }, ["saved-logs"] = {} } } }
    U.click("report")
    r = reportFile()
    ok(r and r.text:find("crash folders found, none readable", 1, true) and not r.text:find("none: no crash folder", 1, true), "story 18: unreadable crash folders are not 'no crash folder'")
    endIt()

    -- Nucleus's unverified-build state from its mod.json (absent, or game.unverified = "allow")
    core, U = session{ fs = FS, files = FILES }
    U.click("report")
    r = reportFile()
    ok(r and r.text:find("Unverified game builds (mod.json game.unverified): absent", 1, true), "story 18: the Nucleus view says unverified: absent")
    endIt()
    core, U = session{ fs = FS, files = { [MODS .. "\\Nucleus\\mod.json"] = MJ.Nucleus:gsub('"build":"26601774"', '"build":"26601774","unverified":"allow"') } }
    U.click("report")
    r = reportFile()
    ok(r and r.text:find("Unverified game builds (mod.json game.unverified): allow", 1, true), "story 18: the Nucleus view says unverified: allow")
    endIt()

    -- no game version known (no menu footer, the lookup raising): the report is still written
    core, U = session{ fs = FS, files = FILES }
    W.footer = ""
    FindAllOf = function() error("no widgets") end
    ok(pcall(U.click, "report"), "story 18: no running game facts raises nothing")
    r = reportFile()
    ok(r and r.text:find("== Game ==", 1, true), "story 18: no live game facts: still written")
    endIt()

    -- two saves in the same second keep both files (-2); a press while a save runs does nothing
    core, U = session{ fs = FS, files = FILES }
    local realDate = os.date
    os.date = function(f) if f and f:find("%Y%m%d", 1, true) then return "20261219-120000" end return realDate(f) end
    U.click("report")
    U.click("report")
    local n1, n2 = 0, 0
    for p in pairs(W.files) do
        if p:match("NN%-problem%-report%-20261219%-120000%.txt$") then n1 = n1 + 1 end
        if p:match("NN%-problem%-report%-20261219%-120000%-2%.txt$") then n2 = n2 + 1 end
    end
    ok(n1 == 1 and n2 == 1, "story 18: a second save in the same second is -2, nothing overwritten", n1 .. "/" .. n2)
    local pressed = false
    local openW = io.open
    io.open = function(p, mode)
        if mode == "wb" and p:find("report-20261219-120000-3", 1, true) and not pressed then pressed = true U.click("report") end
        return openW(p, mode)
    end
    U.click("report")
    io.open = openW
    os.date = realDate
    local n3 = 0
    for p in pairs(W.files) do if p:match("%-4%.txt$") and p:find("problem%-report") then n3 = n3 + 1 end end
    ok(pressed and n3 == 0, "story 18: a press while a save runs does nothing", tostring(n3))
    endIt()

    -- a log longer than its tail cap: the tail starts at a whole line (the partial first line is dropped, the cut marked)
    local lines = {}
    for i = 1, 60000 do lines[i] = "line" .. i .. " 10.9.8.7" end
    core, U = session{ fs = FS, files = FILES, ueLog = table.concat(lines, "\n") .. "\n" }
    U.click("report")
    r = reportFile()
    local sect = r and r.text:match("== UE4SS.log[^\n]*\n(.-)\n== Previous") or ""
    local first = sect:match("^[^\n]*\n([^\n]*)")
    ok(r and sect:find("cut:", 1, true) ~= nil and first and first:match("^line%d+ %[ip%]$") ~= nil, "story 18: a cut log tail starts at a whole line", tostring(first))
    endIt()

    -- hostile content: a huge log with an account name, Steam IDs and addresses, a huge crash message
    local big = {}
    for i = 1, 40000 do big[i] = "line " .. i .. " Zoltan 76561198012345678 10.0.0." .. (i % 200) .. " C:\\Users\\Zoltan\\a" end
    local hostile = {}
    for k, v in pairs(FILES) do hostile[k] = v end
    hostile[NEWX] = xml("200", string.rep("M", 900000), string.rep("S\n", 400000))
    hostile[BACKUP] = table.concat(big, "\n")
    core, U = session{ fs = FS, files = hostile, ueLog = table.concat(big, "\n") .. "\n" .. string.rep("z", 3000000) }
    U.click("report")
    r = reportFile()
    ok(r and #r.text <= 2 * 1024 * 1024, "story 18: hostile: at most 2 MB", r and #r.text)
    ok(r and not r.text:lower():find("zoltan", 1, true) and not r.text:find("76561198012345678", 1, true) and not r.text:find("10.0.0.", 1, true), "story 18: hostile: scrubbed")
    endIt()
end

-- ---------------------------------------------------------------- v2 story 26: a staged message without RESTART NOW
do -- install, update, uninstall, pause and resume just staged, no restart mode: the message line keeps the instruction.
    local none = { mode = false }
    local core, U = installSession{ restart = none, stagePoll = stageOk({ NNC .. "hud-clock" }) }
    U = openBrowse(core)
    clickAct(U, "m" .. rowNamed(U, "HUD Clock")) tick()
    U.accept() tick() tick()
    eq(#lines("^%[ModManager%] INSTALL done outcome=ok "), 1, "no mode: INSTALL staged")
    eq(U.byId.msg.text, BANNER_QUIT, "no mode: install: the instruction")
    ok(not U.byId.restart.visible, "no mode: install: no RESTART NOW")
    endSession()
    core, U = revSession{ restart = none, stagePoll = stageOk({ NNC .. "hud-clock" }) }
    U.click("tn.review") tick()
    U.click("rv.r1.upd") tick()
    U.accept() tick() tick()
    eq(#lines("^%[ModManager%] UPDATE done outcome=ok "), 1, "no mode: UPDATE staged")
    eq(U.byId["rv.msg"].text, BANNER_QUIT, "no mode: update: the instruction (the revoked window)")
    endSession()
    core, U = revSession{ restart = none, unstagePoll = unstageOk(3, 1), stagePoll = stageOk({}) }
    U = openBrowse(core)
    focusRow(U, rowNamed(U, "Whistle Emote Mute"))
    U.click("dp.un") tick()
    U.accept() tick() tick()
    eq(#lines("^%[ModManager%] UNINSTALL done outcome=ok "), 1, "no mode: UNINSTALL staged")
    eq(U.byId.msg.text, BANNER_QUIT, "no mode: uninstall: the instruction")
    endSession()
    core, U = pauseSession{ restart = none }
    core.ui.entries[1].onClick()
    U.click("pause")
    eq(#lines("^%[ModManager%] PAUSE stage n=3 "), 1, "no mode: PAUSE staged")
    eq(U.byId.msg.text, BANNER_QUIT, "no mode: pause: the instruction")
    restore()
    core, U = pauseSession{ restart = none, status = { paused = true, count = 3, mods = { "ModManagerBase", "ModManagerDep", "ModManagerPak" } } }
    U.byId["tn.paused"].onClick()
    eq(#lines("^%[ModManager%] ENABLE stage n=3 "), 1, "no mode: RESUME staged")
    eq(U.byId.msg.text, BANNER_QUIT, "no mode: resume: the instruction")
    restore()
end

-- ---------------------------------------------------------------- catalogs by URL (story 5): the CATALOGS tab
do
    local FU = require("fakeui")
    local A = "AAAAAAAAAAAAAAAA" -- core's key ids are upper-case hex (resolve compares them as such)
    local PNG = "\137PNG\r\n\26\n" .. string.rep("x", 40)
    local ICON = "C:\\core\\NucleusData\\catalogs\\a-icon.png"
    local COPY = MODS .. "\\ModManager\\catalog-icons\\" .. A .. ".png"
    local function addedPayload(id, name, o)
        o = o or {}
        local p = fixture("catalog-ok.json")
        local pkgs = {}
        for _, pk in ipairs(p.index.packages) do
            if pk.id == NNC .. "hud-clock" then
                pk.versions[1].sha256 = string.rep("9", 64)
                pkgs[#pkgs + 1] = pk
            elseif pk.id == NNC .. "whistle-mute" then
                pk.id, pk.name = "tinker.quick-stash", "QuickStash"
                pkgs[#pkgs + 1] = pk
            end
        end
        p.index.packages = pkgs
        p.source = o.source or "network"
        p.catalog_id, p.catalog_name, p.catalog_owner = id, name, o.owner or "tinkerer"
        p.icon_file, p.icon_problem = o.icon, o.problem
        return p
    end
    -- A session with a fake catalog of added catalogs. o: added = { { id, name, icon, payload, outcome } },
    -- installed = rows of installed(), preview = fn(url) -> result table | nil, why; accept = fn() -> result.
    local function catSession(o)
        local files = { [ICON] = PNG }
        for k, v in pairs(o.files or {}) do files[k] = v end
        boot{ files = files, mods = o.mods }
        W.queue = {}
        os.time = function() return NOW end
        local jobs, n = {}, 0
        local function job(res) n = n + 1 jobs[n] = res return n end
        local S = { added = o.added or {}, removed = {}, staged = {}, hold = o.hold }
        local api = {
            refresh = function(id)
                if id == nil then
                    S.official = (S.official or 0) + 1
                    return job(o.official and o.official(S.official) or { outcome = "ok", payload = fixture("catalog-ok.json") })
                end
                if o.refreshBusy and o.refreshBusy > 0 then o.refreshBusy = o.refreshBusy - 1 return nil, "busy" end
                if S.refuse then return nil, S.refuse end
                for _, c in ipairs(S.added) do
                    if c.id == id then
                        local outcome = c.outcome or "ok"
                        return job({ outcome = outcome, message = c.message or "m",
                            payload = (outcome == "ok" or c.payload) and (c.payload or addedPayload(c.id, c.name, { icon = c.icon, owner = c.owner })) or nil })
                    end
                end
                return nil, "not added"
            end,
            poll = function(j) if S.hold and jobs[j] and S.hold(jobs[j]) then return "running" end return "done", jobs[j] end,
            resolve = function(...) return require("nucleus.catalog").resolve(...) end,
            list = function()
                local out = { { id = "official", official = true, url = "https://github.com/x", name = "Official", owner = "o", key = "k", accepted = "" } }
                for _, c in ipairs(S.added) do
                    out[#out + 1] = { id = c.id, official = false, url = "https://example.test/" .. c.id, name = c.name, owner = c.owner or "tinkerer",
                        key = c.id, accepted = "2026-11-01T00:00:00Z" }
                end
                return out
            end,
            installed = function() if o.installedFails then return nil, "boom" end return o.installed or {} end,
            preview = function(url)
                S.previewed = url
                local res, why = o.preview(url)
                if not res then return nil, why end
                return job(res)
            end,
            accept = function(j)
                S.accepts = (S.accepts or 0) + 1
                local res = o.accept(S)
                return job(res)
            end,
            remove = function(id)
                if o.removeBusy then return nil, "busy" end
                for i, c in ipairs(S.added) do if c.id == id then table.remove(S.added, i) S.removed[#S.removed + 1] = id return true end end
                return nil, "not added"
            end,
            stage = function(list) if o.stageWhy then return nil, o.stageWhy end S.staged = list return job({ outcome = "ok", payload = { txn = string.rep("a", 32), owners = {}, ops = 1 } }) end,
            unstage = function() return job({ outcome = "ok", payload = { owners = {} } }) end,
        }
        if o.icons then
            api.icon = function(id, version, catalog)
                S.icons = S.icons or {}
                S.icons[#S.icons + 1] = id .. "=" .. tostring(catalog)
                return job({ outcome = "error", message = "m" })
            end
        end
        local core = newCore{ catalog = api }
        FU.extras(core.ui)
        if o.icons then
            local has = core.has
            core.has = function(n) return n == "ui.image.file" or n == "ui.image.status" or (has ~= nil and has(n)) end
        end
        connect(core)
        for _ = 1, 12 do tick() end
        return core, core.ui, S
    end
    local function settle() for _ = 1, 12 do tick() end end
    local function openWin(core)
        core.ui.open.main = nil
        core.ui.entries[1].onClick()
        settle()
        return core.ui
    end
    local function go(U, t) tab(U, t) settle() end
    local function t(U, id) return U.byId[id] and U.byId[id].text end
    local function shown(U, id) return U.byId[id] ~= nil and U.byId[id].visible ~= false end

    -- only the official catalog: the tab, BUILT IN, REFRESH only, the empty state
    local core, U, S = catSession{}
    openWin(core)
    local tabs = {}
    for _, x in ipairs(U.byId.tabs.tabs) do tabs[#tabs + 1] = x.label end
    eq(table.concat(tabs, ","), "INSTALLED,BROWSE,CATALOGS", "catalogs: the third tab")
    ok(not shown(U, "f.src"), "catalogs: no CATALOG filter with the official catalog alone")
    go(U, "catalogs")
    ok(shown(U, "cat.list") and not shown(U, "list"), "catalogs: its own list")
    eq(t(U, "cp.title"), "Official catalog", "catalogs: the official panel")
    ok(shown(U, "cp.ref") and not shown(U, "cp.rm"), "catalogs: the official catalog has no remove control")
    ok(shown(U, "cr.empty"), "catalogs: the empty state")
    eq(t(U, "cp.line"), "Built in. It can't be removed or changed.", "catalogs: built in")
    eq(t(U, "cp.of"), "Official", "catalogs: the official mark")
    ok(shown(U, "cp.of"), "catalogs: the official badge on the panel")

    -- ADD: the address, the refusals
    local preview = { outcome = "ok", payload = { url = "https://example.test/a", name = "Tinker Labs", owner = "tinkerer",
        fingerprint = A, packages = 2, details = {} } }
    local answers = {}
    core, U, S = catSession{
        preview = function(url)
            if url:find("^http:") then return nil, "bad url: not an https:// URL" end
            if url:find("official") then return nil, "bad url: that is the official catalog, which is always present" end
            local k = url:match("/(%a[%a-]*)$")
            if k == "a" then return preview end
            return { outcome = k or "unreachable", message = "m" }
        end,
        accept = function(F) F.added[#F.added + 1] = { id = A, name = "Tinker Labs" }
            return { outcome = "ok", payload = addedPayload(A, "Tinker Labs") } end }
    openWin(core)
    go(U, "catalogs")
    U.click("cat.add") settle()
    ok(U.open.catadd, "add: the dialog")
    local function check(url)
        U.typeText("ca.url", url)
        U.click("ca.check") settle()
        return t(U, "ca.err")
    end
    eq(check("http://example.test/a"), "That address starts with http. Catalogs must use https, so nothing was fetched.", "refusal: http")
    eq(check("https://example.test/unreachable"), "Couldn't reach that address. Check it and try again.", "refusal: unreachable")
    eq(check("https://example.test/bad-signature"), "That address isn't a mod catalog the game can trust, so nothing was added.", "refusal: bad signature")
    eq(check("https://official.test/x"), "That is the official catalog, which is already built in.", "refusal: official")
    ok(U.open.catadd and not U.open.cataccept, "refusals: still the address dialog")
    -- DECLINE keeps nothing
    check("https://example.test/a")
    ok(U.open.cataccept and not U.open.catadd, "accept: the prompt")
    eq(t(U, "cc.name.v"), "Tinker Labs", "accept: name")
    eq(t(U, "cc.owner.v"), "tinkerer", "accept: owner")
    eq(t(U, "cc.key.v"), "AAAA AAAA AAAA AAAA", "accept: the key in four groups")
    eq(t(U, "cc.url.v"), "https://example.test/a", "accept: the address")
    eq(t(U, "cc.count.v"), "2 mods", "accept: the mod count")
    eq(t(U, "cc.warn"), "Mods are programs. They run on your computer, and the game can't check what they do. Adding this catalog means you trust tinkerer and everything they publish here, now and later.", "accept: the warning")
    eq(t(U, "cc.mark"), "Not the official catalog", "accept: not official")
    eq(U.focused, "cc.decline", "accept: DECLINE has the focus")
    -- ticket 11: accepting is never the bright button; adding and checking are
    ok(U.byId["cc.accept"].variant ~= "primary" and U.byId["cc.decline"].variant ~= "primary", "accept: neither button is primary")
    eq(U.byId["ca.check"].variant, "primary", "add: CHECK is primary")
    eq(U.byId["cat.add"].variant, "primary", "add: ADD CATALOG is primary")
    U.click("cc.decline") settle()
    ok(not U.open.cataccept and (S.accepts or 0) == 0, "DECLINE: closed, nothing accepted")
    -- B (closing) declines too
    U.click("cat.add") settle()
    check("https://example.test/a")
    U.back("cataccept") settle()
    eq(S.accepts or 0, 0, "B: nothing accepted")
    -- ACCEPT adds and refreshes it
    U.click("cat.add") settle()
    check("https://example.test/a")
    U.click("cc.accept") settle()
    eq(S.accepts, 1, "ACCEPT: accepted once")
    ok(not U.open.cataccept, "ACCEPT: the prompt closes")
    eq(t(U, "cr.a1.nm") or U.byId["cr.a1.nm"].label, U.byId["cr.a1.nm"].label, "ACCEPT: a row")
    eq(U.byId["cr.a1.nm"].label, "Tinker Labs", "ACCEPT: its name")
    ok(shown(U, "cr.a1") and not shown(U, "cr.empty"), "ACCEPT: under ADDED BY YOU")
    eq(t(U, "cr.h2.t"), "Added by you \u{b7} 1 of 16", "ACCEPT: the count")
    eq(t(U, "cr.a1.st"), "OK", "ACCEPT: state")
    -- adding it again
    U.click("cat.add") settle()
    eq(check("https://example.test/a"), "You already added this catalog.", "refusal: already added")
    U.click("ca.cancel") settle()

    -- an accept that fails keeps nothing
    for why, msg in pairs({ ["key-changed"] = "The catalog's key changed since you checked it. Nothing was added.",
        changed = "The catalog changed since you checked it. Nothing was added.", timeout = "Couldn't reach that address. Check it and try again." }) do
        core, U, S = catSession{ preview = function() return preview end, accept = function() return { outcome = why, message = "m" } end }
        openWin(core)
        go(U, "catalogs")
        U.click("cat.add") settle()
        U.typeText("ca.url", "https://example.test/a")
        U.click("ca.check") settle()
        U.click("cc.accept") settle()
        eq(t(U, "msg"), msg, "accept " .. why .. ": message")
        ok(shown(U, "cr.empty"), "accept " .. why .. ": nothing kept")
    end

    -- sixteen
    local full = {}
    for i = 1, 16 do full[i] = { id = string.format("%016x", i), name = "C" .. i } end
    core, U, S = catSession{ added = full, preview = function() return preview end }
    openWin(core)
    go(U, "catalogs")
    U.click("cat.add") settle()
    U.typeText("ca.url", "https://example.test/a")
    U.click("ca.check") settle()
    eq(t(U, "ca.err"), "You can add up to 16 catalogs. Remove one first.", "refusal: 16")
    ok(S.previewed == nil, "refusal: 16: nothing fetched")

    -- a look-alike: the official name and an icon, still under ADDED BY YOU with a third-party mark
    core, U, S = catSession{ added = { { id = A, name = "Official catalog", icon = ICON } } }
    openWin(core)
    go(U, "catalogs")
    ok(U.byId["cr.a1.of"] == nil, "look-alike: no official badge")
    eq(U.byId["cr.a1.nm"].label, "Official catalog", "look-alike: its name as text")
    eq(W.files[COPY], PNG, "icon: copied into the mod's own folder")
    eq(U.byId["cr.a1.im"].visible, true, "icon: shown")
    go(U, "browse")
    local rows = {}
    for n = 1, 64 do
        local r = U.byId["m" .. n]
        if r and r.visible then rows[#rows + 1] = { n = n, name = U.byId["m" .. n .. ".nm"].label, mark = t(U, "m" .. n .. ".mk"),
            diff = U.byId["m" .. n .. ".df"] and U.byId["m" .. n .. ".df"].visible } end
    end
    local hud, third, off = 0, 0, 0
    for _, r in ipairs(rows) do
        if r.name == "HUD Clock" then
            hud = hud + 1
            if r.mark == "Official ca\u{2026}" then third = third + 1 elseif r.mark == "Official" then off = off + 1 end
            ok(r.diff == true, "different file: each row says so")
        end
    end
    eq(hud, 2, "two catalogs: the same id is two rows")
    ok(third == 1 and off == 1, "two catalogs: the official mark and the look-alike's ordinary mark", third .. "/" .. off)
    ok(shown(U, "f.src"), "two catalogs: the CATALOG filter")
    local opts = {}
    for _, x in ipairs(U.byId["f.src"].options) do opts[#opts + 1] = type(x) == "table" and x.text or x end
    eq(table.concat(opts, "|"), "Catalog: All|Catalog: Official|Catalog: Official ca\u{2026}", "the filter's choices")
    local all = #rows
    U.pick("f.src", 3) settle()
    local n = 0
    for k = 1, 64 do if U.byId["m" .. k] and U.byId["m" .. k].visible then n = n + 1 end end
    eq(n, 2, "the filter narrows BROWSE to the catalog's mods")
    U.pick("f.src", 1) settle()
    -- the panel: the banner and INSTALL FROM
    for _, r in ipairs(rows) do
        if r.name == "HUD Clock" and r.mark ~= "Official" then U.selectRow("m" .. r.n) settle() end
    end
    ok(t(U, "dp.ban") and t(U, "dp.ban"):find("99999999", 1, true) and t(U, "dp.ban"):find("aaaaaaaa", 1, true), "different file: the banner names both hashes", t(U, "dp.ban"))
    eq(U.byId["dp.inst"].label, "INSTALL FROM OFFICIAL CA\u{2026}", "different file: INSTALL FROM <catalog>")
    U.click("dp.inst") settle()
    ok(asksInstall(U), "install from an added catalog: the confirm")
    ok(U.dialog().text:find('From "Official catalog", a catalog you added.', 1, true), "INST1: the confirm names the catalog, in quotes",
        U.dialog().text)
    U.accept() settle()
    local got = {}
    for _, e in ipairs(S.staged) do got[#got + 1] = e.id .. "=" .. tostring(e.catalog) end
    ok(table.concat(got, ","):find(NNC .. "hud-clock=" .. A, 1, true), "install: staged from that catalog", table.concat(got, ","))

    -- a failing icon: the name alone, logged once
    core, U = catSession{ added = { { id = A, name = "Tinker Labs", icon = "C:\\nowhere.png" } } }
    openWin(core)
    go(U, "catalogs")
    ok(U.byId["cr.a1.im"].visible == false, "icon that can't be read: no image")
    eq(#lines("catalog " .. A .. ": its icon file couldn't be read"), 1, "icon that can't be read: logged once")

    -- not ok: unreachable and re-keyed
    local function installedRows(state) return { { folder = "ModManagerBase", id = NNC .. "mod-manager-base", version = "1.0.0", catalog = A,
        recorded = true, state = state, catalog_name = "Tinker Labs" } } end
    for _, case in ipairs({ { "unreachable", "UNREACHABLE" }, { "re-keyed", "KEY CHANGED" } }) do
        core, U = catSession{ added = { { id = A, name = "Tinker Labs", outcome = case[1] } }, installed = installedRows(case[1]) }
        openWin(core)
        local badge
        for _, x in ipairs(U.byId.tabs.tabs) do if x.id == "catalogs" then badge = x.badge end end
        eq(badge, "(1)", case[1] .. ": the tab's warn count")
        local row
        for k = 1, 64 do if U.byId["m" .. k] and U.byId["m" .. k].visible and U.byId["m" .. k .. ".nm"].label == "Mod Manager Base" then row = k end end
        eq(t(U, "m" .. row .. ".sw"), "Catalog unreachable", case[1] .. ": the installed mod is marked")
        -- the state column is wide on the tab's first fill, not one fill late, in every row alike
        go(U, "browse")
        go(U, "installed")
        local widths = {}
        for k = 1, 64 do if U.byId["m" .. k] and U.byId["m" .. k].visible then widths[U.byId["m" .. k .. ".sw"].style.minWidth] = true end end
        ok(widths[140] and next(widths, next(widths)) == nil, case[1] .. ": the state column is wide in every row")
        go(U, "catalogs")
        eq(t(U, "cr.a1.st"), case[2], case[1] .. ": the state word")
        U.setFocus("main", "cr.a1.nm") settle()
        eq(U.byId["cp.ref"].enabled, case[1] ~= "re-keyed", case[1] .. ": REFRESH")
        if case[1] == "re-keyed" then
            ok(t(U, "msg"):find("different key", 1, true), "re-keyed: the help line says why", t(U, "msg"))
            go(U, "browse")
            for k = 1, 64 do
                if U.byId["m" .. k] and U.byId["m" .. k].visible then ok(t(U, "m" .. k .. ".mk") == "Official", "re-keyed: its mods are never listed") end
            end
        end
    end

    -- remove: confirm, then the installed mod stays, CATALOG REMOVED, no catalog, UNINSTALL works
    local rows1 = installedRows("ok")
    core, U, S = catSession{ added = { { id = A, name = "Tinker Labs" } }, installed = rows1 }
    W.files[MODS:gsub("[\\/][^\\/]*$", "") .. "\\NucleusData\\installed.txt"] = "ModManagerBase\t" .. string.rep("a", 64) .. "\tx\r\n"
    openWin(core)
    go(U, "catalogs")
    U.setFocus("main", "cr.a1.nm") settle()
    U.click("cp.rm") settle()
    ok(U.confirmed and U.confirmed.title == "Remove Tinker Labs?" and U.confirmed.cancel == "KEEP IT", "remove: the confirm, KEEP IT")
    ok(U.confirmed.text:find("The 1 mod you installed from it stays", 1, true), "remove: the affected count", U.confirmed.text)
    eq(#S.removed, 0, "remove: nothing before the confirm")
    rows1[1].state = "removed"
    U.accept() settle()
    eq(S.removed[1], A, "remove: removed")
    ok(shown(U, "cr.empty"), "remove: the entry is gone")
    go(U, "installed")
    local row
    for k = 1, 64 do if U.byId["m" .. k] and U.byId["m" .. k].visible and U.byId["m" .. k .. ".nm"].label == "Mod Manager Base" then row = k end end
    ok(row, "remove: the mod stays")
    eq(t(U, "m" .. row .. ".sw"), "Catalog removed", "remove: CATALOG REMOVED")
    eq(t(U, "m" .. row .. ".mk"), "No catalog", "remove: mark No catalog")
    U.selectRow("m" .. row) settle()
    ok(shown(U, "dp.un"), "remove: UNINSTALL stays")

    -- busy: unchanged
    core, U, S = catSession{ added = { { id = A, name = "Tinker Labs" } }, removeBusy = true }
    openWin(core)
    go(U, "catalogs")
    U.setFocus("main", "cr.a1.nm") settle()
    U.click("cp.rm") settle()
    U.accept() settle()
    eq(t(U, "msg"), "Catalog busy", "remove busy: a message")
    ok(shown(U, "cr.a1"), "remove busy: unchanged")

    -- ---- the review's findings
    local function rowNo(U2, name)
        for k = 1, 64 do if U2.byId["m" .. k] and U2.byId["m" .. k].visible and U2.byId["m" .. k .. ".nm"].label == name then return k end end
    end
    local function thirdRow(U2) -- an added catalog's row that isn't HUD Clock (its other package)
        for k = 1, 64 do
            if U2.byId["m" .. k] and U2.byId["m" .. k].visible and t(U2, "m" .. k .. ".mk") == "Tinker Labs" and U2.byId["m" .. k .. ".nm"].label ~= "HUD Clock" then return k end
        end
    end
    local function badgeOf(U2, id)
        for _, x in ipairs(U2.byId.tabs.tabs) do if x.id == id then return x.badge end end
    end
    local RECORD = MODS:gsub("[\\/][^\\/]*$", "") .. "\\NucleusData\\installed.txt"
    local oldHud = { HudClock = modJson(NNC .. "hud-clock", "0.0.1", { NNC .. "nucleus" }) }

    -- installed() failing: nobody's update, not even the official catalog's
    core, U = catSession{ mods = oldHud }
    openWin(core)
    ok(badgeOf(U, "installed") ~= nil, "sources known: updates count")
    core, U = catSession{ mods = oldHud, installedFails = true }
    openWin(core)
    eq(badgeOf(U, "installed"), nil, "sources unknown: no update")

    -- the added catalogs are listed before the official refresh ends
    local fromA = { { folder = "ModManagerBase", id = NNC .. "mod-manager-base", version = "1.0.0", catalog = A, recorded = true,
        state = "unknown", catalog_name = "Tinker Labs" } }
    core, U = catSession{ added = { { id = A, name = "Tinker Labs" } }, installed = fromA,
        hold = function(res) return res.payload ~= nil and res.payload.catalog_id == nil end }
    openWin(core)
    local k = rowNo(U, "Mod Manager Base")
    eq(t(U, "m" .. k .. ".mk"), "Tinker Labs", "official refresh running: the added catalog's mark")
    ok(t(U, "m" .. k .. ".sw") ~= "Catalog removed", "official refresh running: not Catalog removed", t(U, "m" .. k .. ".sw"))

    -- a removed catalog's mod whose id the official catalog lists too: UNINSTALL asks
    core, U = catSession{ mods = oldHud, installed = { { folder = "HudClock", id = NNC .. "hud-clock", version = "0.0.1", catalog = A,
        recorded = true, state = "removed", catalog_name = "Tinker Labs" } } }
    W.files[RECORD] = "HudClock\t" .. string.rep("a", 64) .. "\tx\r\n"
    openWin(core)
    k = rowNo(U, "HudClock") or rowNo(U, "HUD Clock")
    U.selectRow("m" .. k) settle()
    ok(shown(U, "dp.un"), "removed catalog, id listed officially: UNINSTALL shows")
    U.click("dp.un") settle()
    ok(asksUninstall(U), "removed catalog, id listed officially: UNINSTALL asks")

    -- DECLINE and B after ACCEPT AND ADD, while core is still adding: taken out again
    for _, way in ipairs({ "DECLINE", "B" }) do
        core, U, S = catSession{ preview = function() return preview end,
            accept = function(F) F.added[#F.added + 1] = { id = A, name = "Tinker Labs" }
                return { outcome = "ok", accepting = true, payload = addedPayload(A, "Tinker Labs") } end }
        openWin(core)
        go(U, "catalogs")
        U.click("cat.add") settle()
        U.typeText("ca.url", "https://example.test/a")
        U.click("ca.check") settle()
        S.hold = function(res) return res.accepting == true end
        U.click("cc.accept") settle()
        if way == "B" then U.back("cataccept") else U.click("cc.decline") end
        settle()
        S.hold = nil
        settle()
        eq(S.removed[1], A, way .. " while adding: removed again")
        ok(shown(U, "cr.empty"), way .. " while adding: nothing kept")
    end

    -- a stage refusal in words
    core, U = catSession{ added = { { id = A, name = "Tinker Labs" } }, stageWhy = "catalog-unavailable: gone" }
    openWin(core)
    go(U, "browse")
    k = thirdRow(U)
    U.selectRow("m" .. k) settle()
    U.click("dp.inst") settle()
    U.accept() settle()
    eq(t(U, "msg"), "Install refused (its catalog can't be used right now)", "a catalog refusal in words")

    -- an unreachable catalog's cached rows offer no INSTALL
    core, U = catSession{ added = { { id = A, name = "Tinker Labs", outcome = "unreachable",
        payload = addedPayload(A, "Tinker Labs", { source = "copy" }) } } }
    openWin(core)
    go(U, "browse")
    k = thirdRow(U)
    U.selectRow("m" .. k) settle()
    ok(not shown(U, "dp.inst"), "unreachable: no INSTALL")
    ok(t(U, "dp.ban") and t(U, "dp.ban"):find("can't be used right now", 1, true), "unreachable: the panel says why", t(U, "dp.ban"))

    -- a re-keyed catalog: A never lands on REMOVE, no REFRESH hint, X refreshes nothing
    core, U = catSession{ added = { { id = A, name = "Tinker Labs", outcome = "re-keyed" } } }
    openWin(core)
    go(U, "catalogs")
    U.setFocus("main", "cr.a1.nm") settle()
    eq(U.els[U.byId["cat.list"].entry].id, "cp.ref", "re-keyed: the list's entry stays REFRESH (disabled), never REMOVE")
    for _, x in ipairs(U.byId.hints and U.byId.hints.items or {}) do
        ok(x.key ~= "x" and x.key ~= "a", "re-keyed: no REFRESH or OPEN hint", x.key)
    end
    local before = #lines("CATALOG refresh " .. A)
    U.key("x") settle()
    eq(#lines("CATALOG refresh " .. A), before, "re-keyed: X refreshes nothing")
    ok(t(U, "msg"):find("different key", 1, true), "re-keyed: X says why", t(U, "msg"))

    -- ---- the follow-up review
    for _, added in ipairs({ {}, tinker }) do
        local pl = revPayload{ revoked = { { id = NNC .. "hud-clock", version = "0.3.0", sha256 = A64, reason = "crash", action = "disable" } } }
        core, U, S = catSession{ added = added, mods = { HudClock = modJson(NNC .. "hud-clock", "0.3.0", { NNC .. "nucleus" }) },
            official = function(n) if n == 1 then return { outcome = "ok", payload = pl } end return { outcome = "bad-signature", message = "m" } end }
        openWin(core)
        local notice = U.byId["tn.text"] and U.byId["tn.text"].text
        ok(notice ~= nil, "revoked: noticed")
        go(U, "catalogs")
        U.click("cat.all") settle()
        ok(S.official == 2 and U.byId["tn.text"].visible ~= false and U.byId["tn.text"].text == notice,
            "a failed official refresh keeps the revocation, " .. #added .. " added", tostring(U.byId["tn.text"].text))
    end
    local tinker = { { id = A, name = "Tinker Labs" } }
    local function visibleRows(U2)
        local n = 0
        for i = 1, 64 do if U2.byId["m" .. i] and U2.byId["m" .. i].visible then n = n + 1 end end
        return n
    end

    -- an added catalog's refresh: core busy is tried again; a refusal is shown in words
    core, U = catSession{ added = { { id = A, name = "Tinker Labs" } }, refreshBusy = 2 }
    openWin(core)
    go(U, "catalogs")
    eq(t(U, "cr.a1.st"), "OK", "busy refresh: tried again")
    core, U, S = catSession{ added = { { id = A, name = "Tinker Labs" } } }
    openWin(core)
    go(U, "catalogs")
    U.setFocus("main", "cr.a1.nm") settle()
    before = #lines("CATALOG refresh " .. A .. " job=")
    U.click("cp.ref") settle()
    eq(#lines("CATALOG refresh " .. A .. " job="), before + 1, "REFRESH: that catalog")
    U.key("x") settle()
    eq(#lines("CATALOG refresh " .. A .. " job="), before + 2, "X: that catalog")
    local officials = S.official
    U.click("cat.all") settle()
    ok(S.official == officials + 1 and #lines("CATALOG refresh " .. A .. " job=") == before + 3, "REFRESH ALL: the official one and every added one")
    S.refuse = "data folder unknown"
    U.setFocus("main", "cr.a1.nm") settle()
    U.click("cp.ref") settle()
    ok(t(U, "msg") and t(U, "msg"):find("Couldn't refresh Tinker Labs", 1, true), "a refused refresh is shown", t(U, "msg"))

    -- a refused (bad signature) catalog lists nothing
    core, U = catSession{ added = { { id = A, name = "Tinker Labs", outcome = "bad-signature", payload = addedPayload(A, "Tinker Labs") } } }
    openWin(core)
    go(U, "catalogs")
    eq(t(U, "cr.a1.st"), "REFUSED", "bad signature: REFUSED")
    go(U, "browse")
    ok(thirdRow(U) == nil, "bad signature: none of its mods")

    -- icons of an added catalog's mods are asked of that catalog
    local withIcon = addedPayload(A, "Tinker Labs")
    for _, pk in ipairs(withIcon.index.packages) do
        if pk.id == "tinker.quick-stash" then pk.versions[1].icon = { url = "https://example.test/i.png", sha256 = string.rep("7", 64), size = 1, width = 64, height = 64 } end
    end
    core, U, S = catSession{ icons = true, added = { { id = A, name = "Tinker Labs", payload = withIcon } } }
    openWin(core)
    local asked = table.concat(S.icons or {}, ",")
    ok(asked:find("tinker.quick-stash=" .. A, 1, true), "icons: from the added catalog", asked)

    -- the catalog icon's copy: a PNG within the limit only, deleted on REMOVE
    for what, bytes in pairs({ ["not a PNG"] = "GIF89a" .. string.rep("x", 40), ["too big"] = PNG .. string.rep("x", 65536) }) do
        local good = PNG
        PNG = bytes
        core, U = catSession{ added = { { id = A, name = "Tinker Labs", icon = ICON } } }
        PNG = good
        openWin(core)
        eq(W.files[COPY], nil, "icon " .. what .. ": not copied")
    end
    core, U = catSession{ added = { { id = A, name = "Tinker Labs", icon = ICON } } }
    openWin(core)
    go(U, "catalogs")
    eq(W.files[COPY], PNG, "icon: copied")
    U.setFocus("main", "cr.a1.nm") settle()
    U.click("cp.rm") settle()
    U.accept() settle()
    eq(W.files[COPY], nil, "REMOVE: the copy is deleted")

    -- the CATALOG filter on INSTALLED, back to All when its catalog goes
    core, U = catSession{ added = { { id = A, name = "Tinker Labs" } }, installed = installedRows("ok") }
    openWin(core)
    go(U, "installed")
    local all2 = visibleRows(U)
    U.pick("f.src", 3) settle()
    ok(visibleRows(U) == 1 and all2 > 1, "INSTALLED: the filter narrows to the catalog's mod", visibleRows(U) .. "/" .. all2)
    go(U, "catalogs")
    U.setFocus("main", "cr.a1.nm") settle()
    U.click("cp.rm") settle()
    U.accept() settle()
    go(U, "installed")
    eq(visibleRows(U), all2, "INSTALLED: its catalog removed, the filter is All again")
    endSession()

    -- ---- ticket 10: the official picture, the new key, the install prompt's catalog
    local TICKFILE = MODS .. "\\ModManager\\img\\tick.png"
    local TICK = "\137PNG\r\n\26\n" .. "tick"
    local function noIcons(what)
        eq(W.files[COPY], nil, what .. ": no copy kept")
        go(U, "catalogs")
        ok(U.byId["cr.a1.im"].visible == false and U.byId["cr.a1.ic"].visible ~= false, what .. ": the list's letter tile")
        eq(t(U, "cr.a1.ic"), "O", what .. ": its letter")
        U.setFocus("main", "cr.a1.nm") settle()
        ok(U.byId["cp.im"].visible == false and U.byId["cp.ic"].visible ~= false, what .. ": the details' letter tile")
        for _, tabName in ipairs({ "browse", "installed" }) do
            go(U, tabName)
            local third = 0
            for k = 1, 64 do
                local r, mk = U.byId["m" .. k], U.byId["m" .. k .. ".mk"]
                if r and r.visible and mk and mk.text == "Official ca\u{2026}" then
                    third = third + 1
                    ok(U.byId["m" .. k .. ".ci"].visible == false, what .. ": " .. tabName .. ": the name-only mark")
                end
            end
            ok(third > 0, what .. ": " .. tabName .. ": the added catalog's row is there")
        end
    end
    -- ICON1: an added catalog declares the official picture; a copy an earlier version made goes
    core, U = catSession{ added = { { id = A, name = "Official catalog", icon = ICON } }, files = { [ICON] = TICK, [COPY] = TICK },
        installed = installedRows("ok") }
    openWin(core)
    noIcons("official picture")
    go(U, "catalogs")
    U.click("cat.all") settle()
    eq(#lines("catalog " .. A .. ": its icon is the official catalog's picture"), 1, "official picture: logged once")
    endSession()
    -- ICON2: without the reference no added icon is drawn
    core, U = catSession{ added = { { id = A, name = "Official catalog", icon = ICON } }, files = { [TICKFILE] = false, [COPY] = PNG },
        installed = installedRows("ok") }
    openWin(core)
    noIcons("no reference")
    go(U, "catalogs")
    U.click("cat.all") settle()
    eq(#lines("img/tick%.png couldn't be read"), 1, "no reference: logged once")
    endSession()

    -- KEY1-KEY3: core's re-keyed message, word for word (native/src/catalog/{added,verify,fetch}.cpp)
    local B = "BBBB2222CCCC3333"
    local function rekeyed(why, name, lead)
        return "catalog " .. (name or "Tinker Labs") .. " (key " .. A .. ") is now signed by another key than the one you accepted; "
            .. "it is refused and its earlier copy is not used (" .. (lead or "endpoint https://example.test/a(1)/: ") .. why .. ")"
    end
    local function keyPanel(message, name)
        core, U, S = catSession{ added = { { id = A, name = name or "Tinker Labs", outcome = "re-keyed", message = message },
            { id = B, name = "Other" } } }
        openWin(core)
        go(U, "catalogs")
        U.setFocus("main", "cr.a1.nm") settle()
    end
    local function newKeyShown() return U.byId["cp.newkey"] ~= nil and U.byId["cp.newkey"].visible ~= false end
    local forms = {
        "signed by key id " .. B .. ", which is not a trusted release or backup key",
        "revoked list signed by key id " .. B .. ", which is not a trusted revoke key",
        "field catalog.key: key id " .. B .. " is not the key that signed the index (" .. A .. ")",
        "field catalog.key: key id " .. B .. " is not the pinned key " .. A,
    }
    for i, why in ipairs(forms) do
        keyPanel(rekeyed(why))
        ok(newKeyShown(), "KEY1 form " .. i .. ": the New key row")
        eq(t(U, "cp.key.c"), "Accepted key", "KEY1 form " .. i .. ": the accepted key's caption")
        eq(t(U, "cp.key.v"), "AAAA AAAA AAAA AAAA", "KEY1 form " .. i .. ": the accepted key")
        eq(t(U, "cp.newkey.c"), "New key", "KEY1 form " .. i .. ": caption")
        eq(t(U, "cp.newkey.v"), "BBBB 2222 CCCC 3333", "KEY1 form " .. i .. ": four groups of four")
        endSession()
    end
    local function why(id) return "signed by key id " .. id .. ", which is not a trusted release or backup key" end
    local forged = "x (" .. why(B) .. ")"
    keyPanel(rekeyed(why(B), nil, ""))
    ok(newKeyShown(), "KEY1 without an endpoint lead")
    endSession()
    local none = {
        { "another message", "m" },
        { "another reason", rekeyed("something else") },
        { "not hex", rekeyed(why("BBBB2222CCCC333Z")) },
        { "15 digits", rekeyed(why("BBBB2222CCCC333")) },
        { "17 digits", rekeyed(why("BBBB2222CCCC33334")) },
        { "the accepted key", rekeyed(why(A)) },
        { "the accepted key in lower case", rekeyed(why(A:lower())) },
        { "another lead", rekeyed(why(B), nil, "field packages[0].id: ") },
        { "forged in the name", rekeyed("something else", forged), forged },
        { "too long", string.rep("x", 5000) .. rekeyed(why(B)) },
    }
    for _, c in ipairs(none) do
        keyPanel(c[2], c[3])
        ok(not newKeyShown(), "KEY2 " .. c[1] .. ": no New key row")
        eq(t(U, "cp.key.c"), "Key", "KEY2 " .. c[1] .. ": the caption")
        eq(t(U, "cr.a1.st"), "KEY CHANGED", "KEY2 " .. c[1] .. ": still the key-changed panel")
        endSession()
    end
    keyPanel(rekeyed(why(B)))
    U.setFocus("main", "cr.a2.nm") settle()
    ok(not newKeyShown(), "KEY3 another catalog: no New key row")
    eq(t(U, "cp.key.c"), "Key", "KEY3 another catalog: the caption")
    U.setFocus("main", "cr.a1.nm") settle()
    ok(newKeyShown(), "KEY3 back on it: the row")
    for _, outcome in ipairs({ "unreachable", "ok" }) do
        S.added[1].outcome, S.added[1].message = outcome, nil
        U.click("cat.all") settle()
        ok(not newKeyShown(), "KEY3 a later " .. outcome .. " refresh: no New key row")
        eq(t(U, "cp.key.c"), "Key", "KEY3 " .. outcome .. ": the caption")
    end
    endSession()

    -- INST1: a hostile 64-character name, as plain text in quotes
    local hostile = 'Evil "q" %s %d %n <b>&amp;</> {0} \\ ' .. string.rep("z", 64)
    core, U, S = catSession{ added = { { id = A, name = hostile, icon = ICON } } }
    openWin(core)
    go(U, "browse")
    local picked
    for k = 1, 64 do
        local r = U.byId["m" .. k]
        if r and r.visible and U.byId["m" .. k .. ".nm"].label == "QuickStash" then picked = k end
    end
    for k = 1, 64 do
        local r = U.byId["m" .. k]
        if not picked and r and r.visible and U.byId["m" .. k .. ".mk"].text ~= "Official" then picked = k end
    end
    ok(picked, "INST1: a mod of the added catalog")
    U.selectRow("m" .. picked) settle()
    U.click("dp.inst") settle()
    ok(asksInstall(U), "INST1: the confirm")
    local want = 'From "' .. require("catalog").cutChars(hostile, 64) .. '", a catalog you added.'
    ok(U.dialog().text:find(want, 1, true), "INST1: the whole cut name, nothing interpreted", U.dialog().text)
    endSession()

    -- a 64-character name and owner are cut on the row and the panel
    core, U = catSession{ added = { { id = A, name = string.rep("W", 64), owner = string.rep("O", 64), icon = ICON } } }
    openWin(core)
    go(U, "catalogs")
    U.setFocus("main", "cr.a1.nm") settle()
    local cut = string.rep("W", 23) .. "\u{2026}"
    eq(U.byId["cr.a1.nm"].label, cut, "a long name: cut on the row")
    eq(t(U, "cp.title"), cut, "a long name: cut in the panel")
    eq(t(U, "cr.a1.ow"), string.rep("O", 15) .. "\u{2026}", "a long owner: cut on the row")
    eq(t(U, "cp.owner"), string.rep("O", 39) .. "\u{2026}", "a long owner: cut in the panel")
    eq(t(U, "cr.official.ow"), "NuclearNightmare-Community", "the official owner is not cut")
    endSession()

    -- INST2: an official target's body has no such line
    core, U = catSession{ added = { { id = A, name = "Tinker Labs" } } }
    openWin(core)
    go(U, "browse")
    for k = 1, 64 do
        local r = U.byId["m" .. k]
        if r and r.visible and U.byId["m" .. k .. ".nm"].label == "HUD Clock" and U.byId["m" .. k .. ".mk"].text == "Official" then
            U.selectRow("m" .. k) settle()
        end
    end
    U.click("dp.inst") settle()
    ok(asksInstall(U), "INST2: the confirm")
    ok(not U.dialog().text:find("catalog you added", 1, true) and U.dialog().text:find("Download", 1, true), "INST2: as before", U.dialog().text)
    endSession()
end

io.stdout:write(("main_test: %d passed, %d failed\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
