-- Mod Manager (spec-mod-manager-v1, stories 3 and 6): a MANAGE MODS entry in the title-screen menu that opens a
-- full-screen window listing every installed mod: toggle | name | version | scope | status icons | gear.
-- Story 6: the toggle turns a mod on or off for the next start (mods.txt, and a folder's enabled.txt, written at once
-- and atomically); the status slot shows another game build, dependency problems and changes pending a restart; turning
-- off a mod others need asks first; Nucleus made for another game build shows one alert; the gear's Configure window
-- changes settings through core.settings; while changes are pending, story 8's RESTART NOW shows when core.restart can
-- start the game again the way it was launched (core's relaunch helper, then QuitGame). Without it the message line says
-- to quit from the game's menu and start the game again.
-- The Mod Manager's own state is
-- Mods/ModManager/state.json. It writes only mods.txt, Mods/<Folder>/enabled.txt(.disabled) and its state.json (with
-- their .mm-tmp/.mm-bak), never a pak, and settings only through core.settings.
-- Runs on Nucleus (core) through the dependent bootstrap (core's api-contract.md) and uses only core's public API
-- (connect, core.ui, core.settings, core.restart, core.apply, core.catalog, core.log) and core's pure modules nucleus.modid,
-- nucleus.semver and nucleus.json. Holds no UObject between calls: element handles, plain tables and strings only.
-- v2 story 4: BROWSE (main window, top right) opens the Browse window: every mod the verified catalog offers for this
-- game build. The catalog is refreshed once at onReady and when the player presses REFRESH, through core.catalog
-- (core's native part fetches and verifies it); the job is polled from the game thread every 250 ms
-- (ExecuteInGameThreadWithDelay, chained), one job at a time, never on a timer. The Mod Manager reads no catalog file
-- and fetches nothing itself.
-- v2 story 5: INSTALL on an available Browse row (and in Details) works out the install set (catalog.lua installSet:
-- the mod and every dependency missing or too old), asks in a confirm, then stages it through
-- core.catalog.stage (core downloads, verifies and opens the zips; nothing from Lua becomes a path), polls that job like a
-- refresh, starts core's apply helper (core.apply.start) and shows RESTART NOW. The Mod Manager writes no install file.
-- v2 story 6: UPDATE (an update, or a revoked installed version with a fix) stages like INSTALL; a revoked installed
-- version is flagged (never turned off, updated or removed by itself): a red badge on its rows, the main window's
-- notice line, a notice on the title-screen menu with REVIEW, and the revoked window (UPDATE TO, UNINSTALL, LATER).
-- UNINSTALL (Details, the revoked window) stages the removal through core.catalog.unstage (core lists the installed
-- version's files; nothing from Lua becomes a path). Nothing is staged without its confirm.
-- v2 story 9 (layout D), direction A since v2 story 16: one window, id "main" (manager.lua): the tabs INSTALLED (<n>) and
-- BROWSE (v2 story 13: UPDATES is INSTALLED's SHOW UPDATES), one 38-unit row per mod with no action button, and a
-- details panel that follows the selected row and holds every action (TURN OFF / ON, INSTALL / UPDATE, CONFIGURE,
-- DETAILS, FORGET MY ANSWER; UNINSTALL apart at the bottom). The Browse and Details windows and the notice line are gone; the
-- dialogs (Configure, the confirms, the alert, the revoked window) stay. Nucleus 0.28.0's UI-18 pieces build it.
-- v2 story 12: mod icons. After every ok refresh the icon of each catalog package's shown version is fetched through
-- core.catalog.icon (Nucleus 0.33.0: core keeps it as <Core>Data/downloads/<sha256>.png), in model order, one job at a
-- time, at most MAX_ICON_FETCHES per session and each sha once per session; a refresh, stage or unstage always comes
-- first (one pressed while an icon job runs waits for it: ICON busy-wait). The window shows a ready icon in place of
-- the letter tile through core.ui.image's { cache = <sha256> } (features ui.image.file and ui.image.status). An older
-- core: letter tiles only.
-- v2 story 11: pausing mods (Nucleus 0.34.0's core.pause). PAUSE MODS (the footer) stages one change for core's apply
-- helper that turns off every installed mod that is on, except Nucleus, the Mod Manager and UE4SS's own (and, in a test
-- deploy only, the names in Mods/ModManager/pause-keep.txt); RESUME MODS (the window's notice slot, the
-- title-screen notice "MODS PAUSED (<n>) · RESUME") stages the exact inverse from core's pause record. Both apply after
-- the game exits (RESTART NOW). The Mod Manager names mods only; core works out every file. While a switch is staged,
-- installs, updates, uninstalls, toggles and a second switch are refused; while another change waits for a restart, a
-- switch is refused (RESTART FIRST).
-- v2 story 13 (Nucleus 0.36.0's shared UI pieces): the one window is a fixed card with core's tab bar (INSTALLED with its
-- update count, BROWSE; UPDATES is INSTALLED's SHOW UPDATES), core's key hints, a state column (ALWAYS ON, ON, OFF,
-- PAUSED, ON / OFF AFTER RESTART) and one flag per row, needs in words, and UPDATE ALL: one confirm and one stage job
-- for every update of a mod that is on, with the missing or too old dependencies (core.catalog.resolve). Pausing is
-- worded PAUSE MODS / RESUME MODS (the user, 2026-11-23): PAUSE MODS in the footer, RESUME MODS only in the window's
-- notice slot and the title-screen notice "MODS PAUSED (<n>) · RESUME".
local CORE, ME = "Nucleus", "ModManager"
local ENTRY = "manage"
local MAX_WARN_KEYS = 64     -- distinct warnings logged per session; then one line says the rest are dropped
local MAX_LOGGED_ROWS = 512  -- distinct mods whose data is logged per session
local APPMANIFEST = "appmanifest_2909110.acf" -- Steam's record of the installed build (docs/mod-manager-research.md 8.6)
local MAX_MANIFEST = 65536
local POLL_MS = 250          -- v2 story 4: the catalog job's poll interval
local MAX_POLLS = 2400       -- 10 minutes of polls: then the refresh counts as error
local MAX_LOGGED_PKGS = 512  -- distinct packages whose BROWSE pkg line is logged per session
local MAX_IDS_LOG = 2000     -- bytes of ids on a BROWSE filter line
local MAX_SET_LOG = 1000     -- v2 story 5: bytes of id@version pairs on an INSTALL ask line
local MAX_NEEDED_BY = 4      -- v2 story 6: names in CAN'T UNINSTALL ... NEEDED BY, then AND <n> MORE
local MAX_ICON_FETCHES = 64  -- v2 story 12: core.catalog.icon calls per session
local ICON_FIRST_MS = 10     -- v2 story 12: the first poll of an icon job (a cached one is done at once)

local source = debug.getinfo(1, "S").source:gsub("^@", "")
local scriptDir = source:match("^(.*)[/\\]") or "."

-- ---------------------------------------------------------------- the dependent bootstrap (core's api-contract.md)
local mods = source:match("^(.*)[/\\][^/\\]+[/\\][Ss]cripts[/\\]") or "."
package.path = scriptDir .. "/?.lua;" .. package.path .. ";" .. mods .. "/" .. CORE .. "/Scripts/?.lua"
local ok, client = pcall(require, CORE:lower() .. ".client")
if not ok then print(("[%s] %s is not installed. %s will not run.\n"):format(ME, CORE, ME)) return end

local NEED = require("need").need -- generated from mod.json dependsOn (tools/release/need.ps1); never a literal here
local S = require("strings")
-- Game update V8.3.3 story 57: core's pure unverified-answers module (answerKey, parseAnswers, encodeAnswers). Absent on an
-- older core: the setting is then not applied to mods that don't use Nucleus.
local okUnv, Unv = pcall(require, CORE:lower() .. ".unverified")
if not (okUnv and type(Unv) == "table" and type(Unv.answerKey) == "function" and type(Unv.parseAnswers) == "function"
    and type(Unv.encodeAnswers) == "function" and type(Unv.MAX_FILE) == "number" and type(Unv.MAX_ANSWERS) == "number") then Unv = nil end
local Inv = require("inventory")
local Screen = require("screen")
local Status = require("status")
local Mt = require("modstxt")
local Files = require("files")
local State = require("state")
local Catalog = require("catalog")
local Report = require("report") -- v2 story 18: the problem report
local Browse = require("browse") -- v2 story 9: the install and uninstall confirms
local Manager = require("manager")
local Cats = require("catalogs") -- catalogs by URL (story 5): several catalogs side by side (pure)
local Added = require("added")   -- the added catalogs' session state and jobs
local CatDialog = require("catdialog")

-- The viewport's size in layout units (the game scales UI by the shortest side, 1080 -> 1.0, so the height is 1080
-- and a wider screen only widens the columns). 1920x1080 when it can't be read.
local function layoutSize()
    local okS, w, h = pcall(function()
        local wll = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
        local pc = FindFirstOf("PlayerController")
        if not (wll and wll:IsValid() and pc and pc:IsValid()) then return nil end
        local vp, sc = wll:GetViewportSize(pc), wll:GetViewportScale(pc)
        if type(sc) ~= "number" or sc <= 0 then return nil end
        return vp.X / sc, vp.Y / sc
    end)
    local function sane(v, lo, hi) return type(v) == "number" and v == v and v >= lo and v <= hi end
    if okS and sane(w, 640, 8192) and sane(h, 480, 4096) then
        return { w = math.floor(math.max(1280, math.min(4096, w))), h = math.floor(math.max(720, math.min(4096, h))) }
    end
    return { w = 1920, h = 1080 }
end

local function parentOf(p) return type(p) == "string" and p:match("^(.*)[/\\][^/\\]+$") or nil end

-- A widget named name under w (panels and switchers by GetChildAt), depth and count bounded; nil when not found.
local FOOTER = "NN_MainFooter"
local MAX_WALK = 400
local function findWidget(w, name, depth, seen)
    local okV, valid = pcall(function() return w ~= nil and w:IsValid() end)
    if not (okV and valid) then return nil end
    seen.n = seen.n + 1
    if seen.n > MAX_WALK then return nil end
    local okN, nm = pcall(function() return w:GetFName():ToString() end)
    if okN and nm == name then return w end
    if depth <= 0 then return nil end
    local okC, n = pcall(function() return w:GetChildrenCount() end)
    if not okC or type(n) ~= "number" then return nil end
    for i = 0, math.min(n, 64) - 1 do
        local okA, c = pcall(function() return w:GetChildAt(i) end)
        local found = okA and findWidget(c, name, depth - 1, seen) or nil
        if found then return found end
    end
    return nil
end

-- UI design system story 30: whether o is a live object, before any member of it is read. UE4SS's o:IsValid() checks
-- only the address, so a menu FindAllOf still returns while the game destroys it passes it; a member read on such a
-- menu crashed the game (2026-11-29). KismetSystemLibrary:IsValid, called as a UFunction, checks the garbage flag
-- (Nucleus's ui/common.lua C.alive does the same; this mod has no access to core's code). Looked up on each call (the
-- open is rare). False on any doubt, never raises.
local KSL_ISVALID, KSL_CDO = "/Script/Engine.KismetSystemLibrary:IsValid", "/Script/Engine.Default__KismetSystemLibrary"
local function addressValid(o) return o:IsValid() end
local function kslIsValid(o)
    local fn, cdo = StaticFindObject(KSL_ISVALID), StaticFindObject(KSL_CDO)
    if not (fn and cdo and addressValid(fn) and addressValid(cdo)) then return false end
    return fn(cdo, o)
end
local function alive(o)
    local t = type(o)
    if t ~= "userdata" and t ~= "table" then return false end -- (tables: the unit tests' fakes)
    local okV, v = pcall(addressValid, o)
    if not (okV and v == true) then return false end
    local ok, r = pcall(kslIsValid, o)
    return ok and r == true
end

-- The running game: version from the live title-screen menu's footer ("NUCLEAR NIGHTMARE EA V8.2.3": its last token
-- that starts with V and a digit), build from Steam's appmanifest two folders above the game's install folder (read
-- only; missing on a dev copy: unknown). Either is nil when unknown. Found fresh on every call; no UObject is kept.
-- Story 30: a menu counts only once it is proved alive (nothing of it is read before), and it is read only from the
-- open that runs on the tick after MANAGE MODS's click, never inside the click hook (openMain's caller, below).
local function runningGame(fs, paths)
    local version
    pcall(function()
        for _, m in ipairs(FindAllOf("MainMenu_C") or {}) do
            if alive(m) and m:IsInViewport() then
                -- a widget-tree child, neither a reflected property nor reachable through GetWidgetFromName (not
                -- reflected on this game): found by name in a bounded walk from the tree's root (CanvasPanel_17 holds it)
                local t = findWidget(m.WidgetTree.RootWidget, FOOTER, 4, { n = 0 })
                local s = t and t:GetText():ToString() -- no footer in this menu: try the next one
                if type(s) == "string" and #s <= 256 then
                    for tok in s:gmatch("%S+") do if tok:match("^V%d") then version = tok end end
                end
                if version then break end
            end
        end
    end)
    if version then version = version:gsub("[^%w%.%-_]", ""):sub(1, 32) end
    if version == "" then version = nil end
    local build
    local install = paths and parentOf(paths.game)
    local steamapps = parentOf(parentOf(install))
    if fs and steamapps then
        local okR, text = pcall(fs.readFile, steamapps .. "\\" .. APPMANIFEST, MAX_MANIFEST)
        if okR and type(text) == "string" then
            local b = text:match('"buildid"%s+"(%d+)"')
            if b and #b <= 20 then build = b end
        end
    end
    return { version = version, build = build }
end

-- A setting's value for the log: true/false, a number, or the text (control characters as spaces, at most 64 bytes).
local function valueLog(v)
    if type(v) == "boolean" then return tostring(v) end
    if math.type(v) == "integer" then return tostring(v) end
    if type(v) == "number" then return string.format("%.10g", v) end
    return Screen.clean(tostring(v), 64)
end

local function start(core)
    local log = core.log
    local ui = type(core.ui) == "table" and core.ui or nil
    local need = { "menu", "screen", "list", "row", "image", "text", "button", "checkbox", "choice", "slider", "textbox", "panel", "tabs", "hints" }
    local missing = {}
    for _, k in ipairs(need) do if not (ui and type(ui[k]) == "table") then missing[#missing + 1] = k end end
    if #missing > 0 then
        log.error("%s's UI helpers lack %s. %s will not run.", CORE, table.concat(missing, ", "), ME)
        return
    end
    local settingsApi = type(core.settings) == "table" and core.settings or nil
    -- Story 8: core.restart (Nucleus 0.20.0). Missing, or a mode of nil: no RESTART NOW, the message line says how to restart.
    local restartApi = type(core.restart) == "table" and type(core.restart.mode) == "function" and type(core.restart.start) == "function" and core.restart or nil
    -- v2 story 3: core.apply (Nucleus 0.24.0): a change staged for the next exit, applied by core's helper.
    local applyApi = type(core.apply) == "table" and type(core.apply.status) == "function" and type(core.apply.start) == "function"
        and type(core.apply.ack) == "function" and core.apply or nil
    -- v2 story 4: core.catalog (Nucleus 0.23.0). Missing: BROWSE disabled, no updates (one WARN).
    local catalogApi = type(core.catalog) == "table" and type(core.catalog.refresh) == "function" and type(core.catalog.poll) == "function"
        and core.catalog or nil
    -- v2 story 11: core.pause (Nucleus 0.34.0) and this session's pause state; pz holds the pause code (below).
    local pz = { api = type(core.pause) == "table" and type(core.pause.stage) == "function" and type(core.pause.enable) == "function"
        and type(core.pause.status) == "function" and core.pause or nil, paused = false, mods = {}, set = {}, staged = "none", n = 0, keep = {} }

    -- Each warning once per session (by key), at most MAX_WARN_KEYS of them.
    local warned, nWarned = {}, 0
    local function warnOnce(key, fmt, ...)
        if warned[key] then return end
        if nWarned >= MAX_WARN_KEYS then
            if not warned["#more"] then warned["#more"] = true; log.warn("more than %d different warnings; the rest are not logged", MAX_WARN_KEYS) end
            return
        end
        warned[key], nWarned = true, nWarned + 1
        log.warn(fmt, ...)
    end
    -- A callback's fault: logged once per place, with context; the screen stays usable.
    local function guard(what, fn, ...)
        local okG, err = pcall(fn, ...)
        if not okG then warnOnce("fault:" .. what, "%s failed: %s", what, tostring(err):match("^[^\n]*")) end
        return okG
    end

    local view = Screen.new(ui, S) -- the dialogs: Configure, the confirm and alert windows, the revoked window
    local mgr = Manager.new(ui, S) -- v2 story 9: the one window, id main
    -- v2 story 23: the window a confirm is opened from (the revoked window, else the main one): its theme
    local function confirmOver()
        if view:isRevokedOpen() then return view.revWin end
        return mgr.win
    end
    local function noConfirm(what, err)
        warnOnce("confirm:" .. what, "%s: the confirm could not be opened: %s", what, tostring(err):match("^[^\n]*"))
    end
    mgr.log = function(f, ...) log.info(f, ...) end
    -- v2 story 14: the filter drop-downs and the filter line need core's ui.dropdown and ui.filterline (an older core:
    -- one WARN, the search only)
    mgr.warn = function(f, ...) warnOnce("filter kinds", f, ...) end
    do
        local okK, has = pcall(function()
            return type(core.has) == "function" and core.has("ui.dropdown.create") == true and core.has("ui.filterline.create") == true
        end)
        mgr.hasFilterKinds = okK and has == true and type(ui.dropdown) == "table" and type(ui.filterline) == "table"
    end
    local function fmt(key, ...) return S.fmt(key, view.lang, ...) end
    local session = { baseline = nil, state = State.empty(), settingsPending = {}, running = {}, status = {}, pending = 0,
        statusLogged = {}, nStatusLogged = 0, restartMode = nil, restartAsked = false,
        applyStaged = "none", applyResult = nil, applyShown = false }
    local confirm -- { n, key } while the TURN OFF confirm asks (n numbers the ask; the confirm's answer carries it)
    local confirmSeq = 0
    -- v2 story 4-6: the catalog (cat) and this session's stages (ins), set up below with Browse; declared here because
    -- the main window's rows show their update and revocation (annotate)
    local cat, ins
    -- v2 story 12: whether icons can show (core.catalog.icon, ui.image.file and ui.image.status), and the icon queue
    -- (set up below with the catalog)
    local iconsOn, icons = false, nil

    -- catalogs by URL (story 5): the added catalogs (made below, once gameFs exists)
    local adds
    -- installed()'s sources; false while they are unknown (never read as "everything is the official catalog's")
    local function sourcesNow()
        if not adds.supported then return {} end
        if not adds:ensureList() then return false end
        return adds:sources()
    end
    local function statePath(paths) return paths.mods .. "\\" .. Inv.SELF_FOLDER .. "\\state.json" end
    local function modsTxtPath(paths) return paths.mods .. "\\mods.txt" end

    local function gameFs()
        local fs, paths = Inv.gameFs(mods)
        if not fs then warnOnce("fs", "the game folder could not be read (%s); the list is empty", tostring(paths)) return nil end
        return fs, paths
    end
    -- v2 story 19: the owners core's installed.txt has records for ({ [<lower-case folder>] = true }), or nil when the file
    -- can't be read (a missing file is an empty set: nothing was installed by the installer). Core removes a mod it has
    -- no catalog entry for only from these records.
    local function readRecorded(fs, paths)
        if not (fs and paths and type(paths.mods) == "string") then return nil end
        local dir = paths.mods:gsub("[\\/][^\\/]*$", "")
        local path = dir .. "\\" .. CORE .. "Data\\installed.txt"
        local okE, there = pcall(fs.exists, path)
        if not okE then return nil end
        local out = {}
        if not there then return out end
        local okR, text = pcall(fs.readFile, path, 4194304)
        if not okR or type(text) ~= "string" then return nil end
        for line in text:gmatch("[^\r\n]+") do
            local owner = line:match("^([^\t]+)\t%x+\t")
            if owner and #owner <= 128 then out[owner:lower()] = true end
        end
        return out
    end
    local function scan(fs, paths)
        if not fs then fs, paths = gameFs() end
        if not fs then return { rows = {}, total = 0, warns = {} } end
        local result = Inv.scan(fs, paths)
        for _, w in ipairs(result.warns) do warnOnce(w.key, "%s", w.msg) end
        session.baseline = Status.baseline(result.rows, session.baseline)
        return result, fs, paths
    end

    -- At onReady: a write cut short between its renames is put back, then the first scan is the session's baseline
    -- (what UE4SS started), and the own state is read once.
    do
        local fs, paths = gameFs()
        if fs then
            for _, p in ipairs({ modsTxtPath(paths), statePath(paths) }) do
                local okR, done = pcall(Files.restore, fs, p)
                if okR and done then log.info("RESTORED %s from %s", Files.base(p), Files.base(p .. Files.BAK)) end
            end
            scan(fs, paths)
            local st, why = State.load(fs, statePath(paths))
            session.state = st
            if why then warnOnce("state", "Mods/%s/state.json %s; starting from an empty state (rewritten on the next save)", Inv.SELF_FOLDER, why) end
            -- v2 story 11 (a test deploy only: deploy.ps1 -Test): the names pause-keep.txt keeps running in a pause
            local keep = paths.mods .. "\\" .. Inv.SELF_FOLDER .. "\\pause-keep.txt"
            if pz.api and fs.exists(keep) then
                local names = {}
                for line in tostring(fs.readFile(keep, 4096) or ""):gmatch("[^\r\n]+") do
                    local n = line:match("^%s*(.-)%s*$")
                    if Inv.validName(n) and #names < 32 then names[#names + 1] = n; pz.keep[n:lower()] = true end
                end
                log.info("PAUSE keep=%s", #names > 0 and table.concat(names, ",") or "-")
            end
        end
    end
    -- v2 story 3: the staged change's status (core.apply.status), or nil when it can't be read (one WARN per reason).
    local function applyStatus()
        if not applyApi then return nil end
        local okS, st, why = pcall(applyApi.status)
        if okS and type(st) == "table" then return st end
        local reason = Screen.clean(tostring(okS and why or st), 64)
        warnOnce("apply-status:" .. reason, "the staged change's status could not be read (%s)", reason)
        return nil
    end
    -- At onReady: the status once; a change staged but with no helper waiting (pending), or an apply cut short
    -- (interrupted), gets core's helper now, so the change reaches the disk however the game exits. A result is kept for
    -- the first open of the window.
    do
        local st = applyStatus()
        if st then
            session.applyStaged = st.staged
            if st.result ~= "none" then session.applyResult = st end
            log.info("APPLY status staged=%s result=%s changes=%s attempts=%s", st.staged, st.result, tostring(st.changes), tostring(st.attempts))
            if st.staged == "pending" or st.staged == "interrupted" then
                local okA, r, why = pcall(applyApi.start)
                log.info("APPLY start %s", (okA and r == true) and "ok" or Screen.clean(tostring(okA and why or r), 64))
            end
        elseif not applyApi then
            log.info("APPLY none (%s has no core.apply)", CORE)
        end
    end
    -- v2 story 11: the pause's state (core.pause.status), read again with every scan; one PAUSE state line per change.
    function pz.read()
        if not pz.api then return end
        local okS, st, why = pcall(pz.api.status)
        if not (okS and type(st) == "table" and type(st.mods) == "table") then
            local reason = Screen.clean(tostring(okS and why or st), 64)
            warnOnce("pause-status:" .. reason, "the pause's status could not be read (%s)", reason)
            return
        end
        local set = {}
        for _, n in ipairs(st.mods) do if type(n) == "string" then set[n:lower()] = true end end
        local sig = tostring(st.paused == true) .. " " .. tostring(st.count) .. " " .. tostring(st.staged)
        pz.paused, pz.mods, pz.set, pz.staged, pz.n = st.paused == true, st.mods, set, tostring(st.staged), math.tointeger(st.count) or #st.mods
        if pz.logged ~= sig then
            pz.logged = sig
            log.info("PAUSE state paused=%s n=%d staged=%s", tostring(pz.paused), pz.n, pz.staged)
        end
    end
    -- A switch (a pause or an enable) waiting for the restart.
    function pz.switchStaged() return pz.staged == "pause" or pz.staged == "enable" end
    pz.read() -- v2 story 11: the pause's state at onReady
    local function saveState(fs, paths)
        local okS, err = State.save(fs, statePath(paths), session.state)
        if not okS then warnOnce("state-save:" .. tostring(err), "Mods/%s/state.json could not be saved: %s", Inv.SELF_FOLDER, tostring(err)) end
        return okS
    end

    -- Whether any of a mod's settings waits for a restart (core.settings.describe).
    local function describe(folder)
        if not settingsApi then return nil end
        local okD, d, err = pcall(settingsApi.describe, folder)
        if not okD then warnOnce("describe:" .. folder, "the settings of %s could not be read: %s", folder, tostring(d):match("^[^\n]*")) return nil end
        if type(d) ~= "table" or type(d.settings) ~= "table" then
            if err and not tostring(err):match("^no%-settings") then warnOnce("describe:" .. folder, "the settings of %s could not be read: %s", folder, tostring(err)) end
            return nil
        end
        local list = {}
        for i, e in ipairs(d.settings) do
            if i > Screen.MAX_SETTINGS then break end
            if type(e) == "table" and type(e.key) == "string" then list[#list + 1] = e end
        end
        return list
    end
    local function anyPending(list)
        for _, e in ipairs(list or {}) do if e.pendingRestart then return true end end
        return false
    end

    -- Statuses for the current rows: icons, tooltips and lines on each row (row.st), the pending count, and one
    -- STATUS line per row whenever its status changes.
    -- Game update V8.3.3 story 45: what core does with each mod made for another game (the read-only unverified-state op,
    -- Nucleus's story 44; an older core answers with an error and nothing is added). Only the flagged, non-core rows are asked.
    local MAX_POLICY_ASKS = 64
    local policyLogged = {}
    local function policyOf(rows)
        if type(core.call) ~= "function" then return nil end
        local out, asked = {}, 0
        for _, r in ipairs(rows) do
            if r.folder and r.key ~= Inv.CORE_FOLDER:lower() and r.state ~= "off" and asked < MAX_POLICY_ASKS
                and Status.usesCore(r) and Status.differs(r, session.running) then
                asked = asked + 1
                local okP, okC, reply = pcall(core.call, "unverified-state", r.folder)
                local p = okP and okC == true and Status.parsePolicy(reply) or nil
                out[r.key] = p
                local text = p and (p.class .. " " .. p.decision .. " " .. p.setting) or "none"
                if policyLogged[r.key] ~= text then
                    policyLogged[r.key] = text
                    log.info("POLICY %s %s", r.folder, text)
                end
            end
        end
        return out
    end
    -- Game update V8.3.3 story 57: the unverified-versions setting applied by Mod Manager itself to mods that don't use
    -- Nucleus. mm = what this open read: the setting (from core's unverified-state reply) and the answers (core's
    -- Mods/Nucleus/unverified.txt); active only when both could be read, else everything here is inert.
    local mm = { active = false, setting = nil, answers = {}, seen = {} } -- seen (story 58): lowercase folders with any line in the answers file
    local mmEnforce, mmAskNext, mmWriteAnswer, soon -- set below, after the toggle code
    local ANSWERS_FILE = "unverified.txt"
    local MAX_ASK_QUEUE = 32
    -- The rows Mod Manager waits on or has turned off for the setting; sets row.policyOff on the latter.
    local function mmMarks(rows)
        local marks = {}
        for _, r in ipairs(rows) do
            r.policyOff = nil
            -- story 58: a folder row (not core, not Mod Manager, not a pak) with a remembered answer: FORGET MY ANSWER
            r.answered = (r.folder and not r.pakOnly and r.key ~= Inv.CORE_FOLDER:lower() and r.key ~= Inv.SELF_FOLDER:lower()
                and mm.seen[r.folder:lower()] == true) or nil
            if mm.active and Status.eligible(r, session.running) then
                local d = Status.heldBy(mm.setting, mm.answers[Unv.answerKey(r.folder, session.running)])
                if r.state == "on" and d == "ask" then marks[r.key] = "wait"
                elseif r.state == "off" and d == "hold" and State.isPolicyOff(session.state, r.folder) then
                    marks[r.key] = mm.setting == "block" and "block" or "ask"
                    r.policyOff = true
                end
            end
        end
        return marks
    end
    local function computeStatus(rows)
        local st = Status.compute(rows, { baseline = session.baseline, running = session.running,
            settingsPending = session.settingsPending, policy = policyOf(rows), mmPolicy = mmMarks(rows), fmt = fmt })
        local pending = 0
        for _, r in ipairs(rows) do
            r.st = st[r.key]
            if r.st.pending then pending = pending + 1 end
            local text = Status.logText(r.st)
            local id = r.folder or ("pak:" .. r.key)
            if session.statusLogged[r.key] ~= text and (session.statusLogged[r.key] or session.nStatusLogged < MAX_LOGGED_ROWS) then
                if not session.statusLogged[r.key] then session.nStatusLogged = session.nStatusLogged + 1 end
                session.statusLogged[r.key] = text
                log.info("STATUS %s %s", id, text)
            end
        end
        -- v2 story 3: a staged change (pending, waiting for the exit, applying or cut short) is one more pending change:
        -- the banner and RESTART NOW show for it.
        if session.applyStaged ~= "none" then pending = pending + 1 end
        session.pending = pending
        return pending
    end

    local logged, nLogged = {}, 0
    local function logRows(rows)
        for i, r in ipairs(rows) do
            local line = string.format("%s | %s | %s | %s | settings=%s | need=%s | build=%s", r.folder or ("pak:" .. r.key), r.name,
                view:versionText(r), r.state, r.settings and "yes" or "no", r.need or "-", r.build or "-")
            if logged[r.key] ~= line and (logged[r.key] or nLogged < MAX_LOGGED_ROWS) then
                if not logged[r.key] then nLogged = nLogged + 1 end
                logged[r.key] = line
                log.info("MOD %d %s", i, line)
            end
        end
    end

    -- v2 story 29: what the alert's table says, from the Nucleus row and the game it was shown with and the catalog as
    -- it is now (a verified one only: not while a refresh runs, or after one that failed).
    local alerted
    local function alertContent()
        local loaded = (cat.state == "ok" or cat.state == "copy") and cat.decoded ~= nil
        return Status.alertContent(alerted.row, alerted.running, { loaded = loaded, build = cat.build, rows = cat.rows })
    end
    -- The open alert again (a refresh finished): the same alert, so no second log line and nothing written.
    local function refillAlert()
        if not alerted or not view:isAlertOpen() then return end
        local ok, err = pcall(function() view:fillAlert(alertContent()) end)
        if not ok then warnOnce("alert-fill", "the alert couldn't be updated (%s)", Catalog.clean(tostring(err), 200)) end
    end

    -- Nucleus made for another game build: one alert, once per key ever (state "seen").
    local function maybeAlert(rows, fs, paths)
        for _, r in ipairs(rows) do
            if r.folder and r.key == Inv.CORE_FOLDER:lower() then
                local isBuild = false
                for _, k in ipairs(r.st and r.st.kinds or {}) do if k == "build" then isBuild = true end end
                if not isBuild then return end
                local key = Status.alertKey(r, session.running)
                if State.hasSeen(session.state, key) then return end
                alerted = { row = r, running = session.running }
                view:openAlert(alertContent()) -- first: a key is recorded only for an alert that was shown
                log.info("ALERT nucleus-build")
                State.addSeen(session.state, key)
                if fs then saveState(fs, paths) end
                return true
            end
        end
    end

    -- The data the main window shows: a scan, the restart marks of the settings, the statuses.
    -- pre(rows, fs, paths) -> true when it changed the disk (mods.txt): the scan is taken again before the statuses.
    local function loadRows(withSettings, fs0, paths0, pre)
        local st = applyStatus()
        if st then
            if st.staged ~= session.applyStaged then log.info("APPLY staged %s", st.staged) end
            session.applyStaged = st.staged
        end
        pz.read() -- v2 story 11
        local result, fs, paths = scan(fs0, paths0)
        if pre and fs then
            local okP, changed = pcall(pre, result.rows, fs, paths)
            if not okP then warnOnce("policy-pre", "the unverified-versions setting could not be applied: %s", tostring(changed):match("^[^\n]*"))
            elseif changed then result, fs, paths = scan(fs, paths) end
        end
        -- v2 story 6: each installed mod's update (the version cell) and revocation (the red badge) from the verified
        -- catalog; a mod staged this session shows neither
        local byId, revById = {}, {}
        local function key(catalog, id) return (catalog or Cats.OFFICIAL) .. "/" .. id end
        for _, c in ipairs(cat and cat.rows or {}) do byId[key(c.catalog, c.id)] = c end
        -- the revocations of the last verified catalog (a later refresh that failed keeps them), orphans included
        for _, c in ipairs(cat and cat.revRows or {}) do if c.revoked then revById[key(c.catalog, c.id)] = c end end
        -- catalogs by URL (story 5): each installed mod's own catalog (core's installed()), its mark and why it gets
        -- no updates; its update and revocation come from that catalog only
        local sources = sourcesNow()
        local specs = adds.list
        for _, r in ipairs(result.rows) do
            local src = r.folder and Cats.sourceOf(sources, r) or nil
            -- a pak-only row (no folder) is no catalog's: Cats.mark says so
            if adds.supported then
                local mark, catalog, srcState, srcName = Cats.mark(r, { cats = specs, sources = sources }, cat and cat.officialIds)
                r.mark, r.catalog, r.srcState, r.srcName = mark, catalog, srcState, srcName
                r.source = src or "?"
            end
            -- src nil (installed() failed): no catalog's update or revocation is this mod's
            local c = src and r.folder and r.id and byId[key(src, r.id)] or nil
            local rc = src and r.folder and r.id and revById[key(src, r.id)] or nil
            local staged = ins and ((c and ins.staged[c.id]) or (rc and ins.staged[rc.id]))
            r.updateTo = (c and not staged and c.state == "update" and c.offered) and c.offered.version or nil
            r.revoked = (rc and not staged and rc.installedVersion == r.version) and { reason = rc.revoked.reason } or nil
        end
        if withSettings then
            for _, r in ipairs(result.rows) do
                if r.folder and r.settings then session.settingsPending[r.key] = anyPending(describe(r.folder)) or nil end
            end
        end
        computeStatus(result.rows)
        session.recorded = readRecorded(fs, paths) -- v2 story 19
        return result, fs, paths
    end

    -- v2 story 9: what the one window shows: the inventory rows, the verified catalog's rows and revocations, its state
    -- and ages, this session's staged ids.
    -- the CATALOGS tab's data: the official catalog and the added ones, with their counts
    local function catalogData(inv)
        local perCatalog, installed = {}, {}
        for _, r in ipairs(cat and cat.rows or {}) do
            local c = r.catalog or Cats.OFFICIAL
            perCatalog[c] = (perCatalog[c] or 0) + 1
        end
        for _, r in ipairs(inv) do
            if r.catalog then installed[r.catalog] = (installed[r.catalog] or 0) + 1 end
        end
        local st = cat and cat.state or "none"
        local states = { ok = "ok", copy = "unreachable", unavailable = "unreachable", checking = "checking", refused = "rejected", error = "rejected" }
        local official = { id = Cats.OFFICIAL, name = fmt("catOfficialName"), owner = fmt("catOfficialOwner"), state = states[st] or "unknown",
            checkedAt = cat and cat.checkedAt, mods = perCatalog[Cats.OFFICIAL] or 0 }
        local list, srcList, warn = {}, {}, 0
        for _, c in ipairs(adds.list) do
            local n = perCatalog[c.id]
            if not n and c.decoded and type(c.decoded.index) == "table" and type(c.decoded.index.packages) == "table" then n = #c.decoded.index.packages end
            list[#list + 1] = { id = c.id, name = c.name, owner = c.owner, key = c.key, url = c.url, state = c.state, icon = c.icon,
                accepted = c.accepted, checkedAt = c.checkedAt, mods = n or 0, installed = installed[c.id] or 0,
                newKey = c.newKey }
            srcList[#srcList + 1] = { id = c.id, name = c.name }
            if c.state == "unreachable" or c.state == "re-keyed" then warn = warn + 1 end
        end
        return { official = official, list = list, now = os.time() }, srcList, warn
    end
    local function mgrData(inv)
        local d = cat and cat.decoded
        local cats, srcList, warn
        if adds.supported then cats, srcList, warn = catalogData(inv or view.data or {}) end
        return { catalogsTab = adds.supported, cats = cats, srcList = srcList or {}, catWarn = warn or 0,
            inv = inv or view.data or {}, cat = cat and cat.rows or {}, rev = cat and cat.revRows or {}, state = cat and cat.state or "none",
            outcome = cat and cat.outcome, buildKnown = cat ~= nil and cat.build ~= nil, indexIssued = d and d.indexIssued,
            revokedIssued = d and d.revokedIssued, now = os.time(), pending = ins and ins.staged or {}, catalog = catalogApi ~= nil,
            canUninstall = catalogApi ~= nil and type(catalogApi.unstage) == "function", recorded = session.recorded, images = iconsOn, iconReady = icons and icons.ready or {},
            pauseOn = pz.api ~= nil, isPaused = pz.paused, paused = pz.set } -- v2 story 11
    end

    -- v2 story 6: the catalog model again (buildModel, below): the startup refresh may finish before the menu's footer
    -- says this game's build, and offered versions (updates, a revoked version's fix) need it.
    local rebuildModel
    local openedCatalogs
    -- Story 8: whether this game can be started again the way it was launched (asked once per session: the exe and its
    -- folder don't change while it runs). The mode, or nil.
    local function restartMode()
        if session.restartAsked then return session.restartMode end
        session.restartAsked = true
        if restartApi then
            local okM, m, why = pcall(restartApi.mode)
            session.restartMode = okM and (m == "steam" or m == "direct") and m or nil
            log.info("RESTARTMODE %s", session.restartMode or ("none (" .. Screen.clean(tostring(okM and why or m), 64) .. ")"))
        else
            log.info("RESTARTMODE none (%s has no core.restart)", CORE)
        end
        return session.restartMode
    end

    local function openMain()
        local micros = type(core.clock) == "table" and core.clock.micros or nil
        local t0 = micros and micros()
        local lang = S.language()
        view.lang = lang -- this open's language for the MOD and STATUS lines too
        local fs0, paths0 = gameFs()
        session.running = runningGame(fs0, paths0)
        if rebuildModel then rebuildModel() end
        session.askQueue, session.mmFailed = {}, false
        local result, fs, paths = loadRows(true, fs0, paths0, function(...) return mmEnforce(...) end)
        logRows(result.rows)
        view.data = result.rows
        view.size = layoutSize() -- the dialogs' list sizes (Configure, the revoked window)
        mgr:open(mgrData(result.rows), lang, view.size)
        if session.mmFailed then mgr:setMessage(fmt("couldNotSave")) end
        mgr:setRestartable(restartMode() ~= nil)
        mgr:setPending(session.pending)
        -- catalogs by URL (story 5): a catalog not asked yet this session is refreshed on open
        if openedCatalogs then openedCatalogs() end
        log.info("OPEN rows=%d total=%d lang=%s game=%s build=%s%s", #result.rows, result.total, lang, session.running.version or "-",
            session.running.build or "-", t0 and string.format(" us=%d", micros() - t0) or "")
        -- v2 story 3: the last staged change's result, on the first open of the session: the message line, then acked
        -- (core forgets it), so it shows once.
        local res = session.applyResult
        if res and not session.applyShown then
            session.applyShown = true
            local path = Screen.clean(res.path ~= "" and res.path or (res.reason ~= "" and res.reason or "-"), 128)
            local text = res.result == "applied" and fmt("applied") or res.result == "failed" and fmt("applyFailed", path) or fmt("applyDropped")
            mgr:setMessage(text)
            log.info("APPLY result %s reason=%s path=%s attempts=%s", res.result, Screen.clean(res.reason ~= "" and res.reason or "-", 64),
                Screen.clean(res.path ~= "" and res.path or "-", 128), tostring(res.attempts))
            local okK, r, why = pcall(applyApi.ack, res.txn)
            log.info("APPLY ack %s", (okK and r == true) and "ok" or Screen.clean(tostring(okK and why or r), 64))
        end
        -- story 57: the Nucleus build alert first, then the ask windows one at a time (after the alert is closed)
        local shownAlert = maybeAlert(result.rows, fs, paths)
        if #session.askQueue > 0 then
            if shownAlert then session.askWait = true else soon("ASK", function() mmAskNext() end) end
        end
    end

    -- After a write, a setting, a stage or a finished refresh: rescan, then the rows, states and panel in place.
    local function refresh()
        local result = loadRows(false)
        view.data = result.rows
        mgr:update(mgrData(result.rows))
        mgr:setPending(session.pending)
        return result
    end
    -- An inventory row by its key in the rows shown now: n, row (nil when it is gone).
    local function invOf(key)
        for n, r in ipairs(view.data or {}) do if r.key == key then return n, r end end
        return nil
    end

    -- ---------------------------------------------------------------- on/off
    -- Writes row's new state: mods.txt (every line of the folder to 1 or 0; on with no line: one inserted above
    -- Keybinds), and off: enabled.txt renamed to enabled.txt.disabled. true | nil, err; on a failure nothing stays
    -- written.
    local function writeToggle(fs, paths, row, on)
        if not Inv.validName(row.folder) then return nil, "not a mod folder" end
        local txt = modsTxtPath(paths)
        local old, err = fs.readFile(txt, Mt.MAX)
        if not old then return nil, "reading mods.txt: " .. tostring(err) end
        local model, perr = Mt.parse(old)
        if not model then return nil, "mods.txt: " .. tostring(perr) end
        local changed = Mt.set(model, row.folder, on)
        local new, serr = Mt.serialize(model)
        if not new then return nil, "mods.txt: " .. tostring(serr) end
        if changed then
            local okW, errW = Files.atomicWrite(fs, txt, new)
            if not okW then return nil, errW end
        end
        if not on and row.enabledTxt then
            local e = paths.mods .. "\\" .. row.folder .. "\\enabled.txt"
            local okR, errR = Files.renameAside(fs, e, e .. ".disabled")
            if not okR then
                if changed then -- put mods.txt back as it was
                    local okB, errB = Files.atomicWrite(fs, txt, old)
                    if not okB then return nil, errR .. "; mods.txt could not be put back (" .. tostring(errB) .. ")" end
                end
                return nil, errR
            end
        end
        return true
    end

    local function failToggle(row, on, why)
        warnOnce("toggle:" .. tostring(row and row.folder) .. ":" .. tostring(why), "could not turn %s %s: %s", tostring(row and row.folder), on and "on" or "off", tostring(why))
        mgr:setMessage(fmt("couldNotSave"))
    end

    local function applyToggle(row, on)
        local fs, paths = gameFs()
        if not fs then failToggle(row, on, "the game folder could not be read") return end
        local okW, err = writeToggle(fs, paths, row, on)
        if not okW then failToggle(row, on, err) return end
        State.setOff(session.state, row.folder, not on)
        if on then State.setPolicyOff(session.state, row.folder, false) end -- story 57: turned on, no longer held by the setting
        saveState(fs, paths)
        mgr:setMessage(nil)
        log.info("TOGGLE %s %s", row.folder, on and "on" or "off")
        refresh()
    end

    -- ---------------------------------------------------------------- game update V8.3.3 story 57: the unverified-versions setting
    -- for mods that don't use Nucleus (core can hold only the ones that connect to it). The setting is core's, read from its
    -- unverified-state reply; the answers are core's Mods/Nucleus/unverified.txt (core's nucleus.unverified parses and encodes
    -- it). Everything here is inert without that module, a readable answers file and a good reply.
    local function answersPath(paths) return paths.mods .. "\\" .. Inv.CORE_FOLDER .. "\\" .. ANSWERS_FILE end

    -- The answers file read and parsed (bounded, under pcall): map | nil, unreadable (the file is there but can't be read).
    local function readAnswers(fs, paths)
        local path = answersPath(paths)
        local okE, exists = pcall(fs.exists, path)
        if not okE then return nil, false end
        if not exists then return {}, false end
        local okR, text = pcall(fs.readFile, path, Unv.MAX_FILE)
        if not (okR and type(text) == "string") then return nil, true end
        local okA, map = pcall(Unv.parseAnswers, text)
        if not (okA and type(map) == "table") then return nil, false end
        return map, false
    end
    -- Story 58: the lowercase folders an answers map has lines for (keys are "<folder> <game>").
    local function seenOf(map)
        local seen = {}
        for key in pairs(map) do
            local f = type(key) == "string" and key:match("^(%S+) ") or nil
            if f then seen[f:lower()] = true end
        end
        return seen
    end

    -- Reads the setting and the answers for this open; mm.active says whether both came. mm.seen (story 58) comes from the
    -- file alone, whatever the setting reply says.
    local function mmRead(rows, fs, paths)
        local was = mm.active and mm.setting
        mm.active, mm.setting, mm.answers, mm.seen = false, nil, {}, {}
        if not Unv then return end
        local answers, unreadable = readAnswers(fs, paths)
        if answers then mm.seen = seenOf(answers) end
        if type(core.call) ~= "function" then return end
        local probe
        for _, r in ipairs(rows) do
            if Status.eligible(r, session.running) then probe = r break end
        end
        if not probe then return end
        local okP, okC, reply = pcall(core.call, "unverified-state", probe.folder)
        local p = okP and okC == true and Status.parsePolicy(reply) or nil
        if not p then return end
        if unreadable then
            warnOnce("answers-read", "Mods/%s/%s could not be read; the setting is not applied to mods that don't use %s", Inv.CORE_FOLDER, ANSWERS_FILE, Inv.CORE_FOLDER)
        end
        if not answers then return end
        mm.active, mm.setting, mm.answers = true, p.setting, answers
        if was ~= p.setting then log.info("UNVERIFIED setting %s", p.setting) end
    end

    -- Records the answer for folder on this game build: read, change, atomic write (core's own file; a corrupt line is
    -- dropped by core's parse). true | nil, why.
    function mmWriteAnswer(fs, paths, folder, value)
        if not Unv then return nil, "no answers module" end
        if value ~= "run" and value ~= "off" then return nil, "bad answer" end
        local path = answersPath(paths)
        local map = {}
        if fs.exists(path) then
            local text, err = fs.readFile(path, Unv.MAX_FILE)
            if type(text) ~= "string" then return nil, "reading " .. ANSWERS_FILE .. ": " .. tostring(err) end
            map = Unv.parseAnswers(text)
        end
        local key = Unv.answerKey(folder, session.running)
        local n = 0
        for _ in pairs(map) do n = n + 1 end
        if map[key] == nil and n >= Unv.MAX_ANSWERS then return nil, ANSWERS_FILE .. " is full" end
        map[key] = value
        local okW, errW = Files.atomicWrite(fs, path, Unv.encodeAnswers(map))
        if not okW then return nil, errW end
        mm.answers[key] = value
        mm.seen[folder:lower()] = true
        return true
    end

    -- At the open, after the baseline: turns off every on mod the setting holds (Block with no run answer, an answered
    -- KEEP IT OFF) and queues the ones Ask has no answer for. true when mods.txt changed.
    function mmEnforce(rows, fs, paths)
        mmRead(rows, fs, paths)
        if not mm.active then return false end
        pz.read()
        if pz.switchStaged() then return false end
        local changed = false
        for _, r in ipairs(rows) do
            if r.state == "on" and Status.eligible(r, session.running) and not (pz.set and pz.set[r.folder:lower()]) then
                local d = Status.heldBy(mm.setting, mm.answers[Unv.answerKey(r.folder, session.running)])
                if d == "hold" then
                    local okW, err = writeToggle(fs, paths, r, false)
                    if okW then
                        State.setPolicyOff(session.state, r.folder, true)
                        changed = true
                        log.info("UNVERIFIED %s turned off (setting %s)", r.folder, mm.setting)
                    else
                        warnOnce("policy-off:" .. r.folder, "could not turn %s off for the setting: %s", r.folder, tostring(err))
                        session.mmFailed = true
                    end
                elseif d == "ask" and #session.askQueue < MAX_ASK_QUEUE then
                    session.askQueue[#session.askQueue + 1] = r.folder
                end
            end
        end
        if changed then saveState(fs, paths) end
        return changed
    end

    -- The window for the next queued mod (one at a time), when it is still on, unanswered and made for another game.
    local ask, askSeq -- { n, folder, key } while the ask window shows
    askSeq = 0
    function mmAskNext()
        if ask or not mm.active then return end
        local okO, open = pcall(mgr.isOpen, mgr)
        if okO and open ~= true then session.askQueue = {} return end -- the window was closed meanwhile: asked again at the next open
        while #session.askQueue > 0 do
            local folder = table.remove(session.askQueue, 1)
            local row
            for _, r in ipairs(view.data or {}) do if r.folder == folder then row = r break end end
            if row and row.state == "on" and Status.eligible(row, session.running)
                and Status.heldBy(mm.setting, mm.answers[Unv.answerKey(row.folder, session.running)]) == "ask" then
                askSeq = askSeq + 1
                ask = { n = askSeq, folder = row.folder, key = row.key }
                local function at(v, b) return fmt("gameAt", Screen.clean(v or "-", 64), Screen.clean(b or "-", 64)) end
                view:openAsk(fmt("askText", Screen.clean(row.name, 64), at(row.gameVersion, row.gameBuild), at(session.running.version, session.running.build)), ask.n)
                log.info("ASK %s", row.folder)
                return
            end
        end
    end

    -- TURN OFF / TURN ON in the details panel (after core's hook): the row's state flips; turning off a mod others need
    -- asks first (core's confirm).
    local function onToggle(key)
        local _, row = invOf(key)
        if not row then mgr:setMessage(fmt("modListChanged")) return end
        if Screen.toggleKind(row) ~= "box" then return end -- the lock and a pak's fixed state: nothing
        -- v2 story 11: no toggle while a switch is staged; a paused mod's comes back with RESUME MODS
        pz.read()
        if pz.switchStaged() then log.info("TOGGLE refuse %s switch-staged", row.folder) mgr:setMessage(fmt("switchStaged")) return end
        if pz.set[(row.folder or row.name or ""):lower()] then log.info("TOGGLE refuse %s paused", row.folder) mgr:setMessage(fmt("pausedTip")) return end
        local on = not Status.isOn(row)
        if on and row.policyOff == true and mm.active then
            -- story 57: RUN ANYWAY on a mod the setting turned off: the answer is recorded first, then it is turned on
            local fs, paths = gameFs()
            if not fs then failToggle(row, on, "the game folder could not be read") return end
            local okA, errA = mmWriteAnswer(fs, paths, row.folder, "run")
            if not okA then failToggle(row, on, errA) return end
            log.info("UNVERIFIED %s run anyway", row.folder)
        end
        if not on then
            local deps = Status.dependents(view.data, row)
            if #deps > 0 then
                confirmSeq = confirmSeq + 1
                local c = { key = key, n = confirmSeq }
                local okO, errO = view:openConfirm(fmt("confirmTitle", Screen.clean(row.name, 64)), Status.needText(deps, fmt), c.n, confirmOver())
                if not okO then noConfirm("TURN OFF", errO) mgr:setMessage(fmt("couldNotSave")) return end
                confirm = c
                log.info("CONFIRM %s needed by %d", row.folder, #deps)
                return
            end
        end
        applyToggle(row, on)
    end
    -- Work a core callback starts runs on the game thread about 10 ms later, after the hook that called it returned. The callbacks
    -- (a checkbox's or control's onChange, a button's onClick) arrive inside core's Blueprint hook, and any ui.* work
    -- there may load an asset for the first time: the first restart icon of a session loads T_Restart, the first
    -- Configure a control kind's widget class. An asset load inside a hook stalls the engine ("Loading is stuck", VM
    -- run 2026-11-17; the first toggle froze the game, hand test 2026-11-17). So a callback only records what was
    -- clicked and calls soon; the deferred work re-checks that it still applies. With no scheduler (or one that
    -- refuses) the work runs at once. onFail runs (guarded) when fn faulted, after guard's one WARN.
    function soon(what, fn, onFail)
        local function run()
            if not guard(what, fn) and onFail then pcall(onFail) end
        end
        if type(ExecuteInGameThreadWithDelay) == "function" and pcall(ExecuteInGameThreadWithDelay, 10, run) then return end
        run()
    end
    -- The window's clicks, choices, keys and focus moves all arrive inside core's hooks: manager.lua records them and
    -- asks for its work through soon.
    mgr.defer = function(what, fn) soon(what, fn) end
    -- v2 story 12: fn about ms later (the icon's status read again), on the game thread
    mgr.after = function(ms, what, fn)
        if type(ExecuteInGameThreadWithDelay) == "function" and pcall(ExecuteInGameThreadWithDelay, ms, function() guard(what, fn) end) then return end
        soon(what, fn)
    end

    mgr.onToggle = function(key)
        if not guard("the toggle", onToggle, key) then pcall(mgr.setMessage, mgr, fmt("couldNotSave")) end
    end
    view.onAlertOk = function() soon("ALERT", function() view:closeAlert() end) end
    view.onConfirm = function(n)
        local c0 = confirm
        if c0 == nil or c0.n ~= n then return end -- the ask this answer belongs to is gone
        soon("TURN OFF", function()
            if confirm ~= c0 then return end -- another confirm since the click: nothing written
            local c = confirm
            confirm = nil
            local _, row = invOf(c.key)
            if row then applyToggle(row, false) else mgr:setMessage(fmt("modListChanged")) end
        end, function()
            pcall(mgr.setMessage, mgr, fmt("couldNotSave"))
        end)
    end
    -- Any other close of the confirm (CANCEL, B or Escape, a click outside, the menu lost): nothing is written.
    view.onConfirmCancel = function(n)
        local c = confirm
        if c == nil or c.n ~= n then return end
        confirm = nil
        local _, row = invOf(c.key)
        log.info("CONFIRM %s cancelled", row and row.folder or "?")
    end
    -- Story 57: RUN IT / KEEP IT OFF. The answer is recorded first (a failed write: one WARN, the message line, nothing else
    -- changes and it is asked again at the next open); KEEP IT OFF then turns the mod off like Block does.
    view.checkAsk = function(n) return ask ~= nil and ask.n == n end
    view.onAsk = function(answer, n)
        local a0 = ask
        if n ~= nil and (a0 == nil or a0.n ~= n) then return end
        soon("ASK", function()
            if ask ~= a0 or not a0 then return end
            local a = a0
            ask = nil -- before the close: the watch below must not read it as BACK
            view:closeAsk()
            local fs, paths = gameFs()
            if not fs then failToggle({ folder = a.folder }, false, "the game folder could not be read") session.askQueue = {} return end
            local okA, errA = mmWriteAnswer(fs, paths, a.folder, answer)
            if not okA then
                warnOnce("answer:" .. a.folder, "could not save the answer for %s: %s", a.folder, tostring(errA))
                mgr:setMessage(fmt("couldNotSave"))
                session.askQueue = {}
                return
            end
            log.info("ASK %s answered %s", a.folder, answer)
            if answer == "off" then
                local _, row = invOf(a.key)
                local okW, err = true, nil
                pz.read()
                local held = pz.switchStaged() or (pz.set and pz.set[(a.folder or ""):lower()])
                if row and row.state == "on" and not held then okW, err = writeToggle(fs, paths, row, false)
                elseif held then okW = false; err = "paused or a switch is staged" end -- like the manual toggle: nothing written
                if okW and row then
                    State.setPolicyOff(session.state, a.folder, true)
                    saveState(fs, paths)
                    log.info("UNVERIFIED %s turned off (answer off)", a.folder)
                elseif not okW then
                    warnOnce("policy-off:" .. a.folder, "could not turn %s off for the answer: %s", a.folder, tostring(err))
                    mgr:setMessage(fmt("couldNotSave"))
                end
            end
            refresh()
            mmAskNext()
        end, function()
            pcall(mgr.setMessage, mgr, fmt("couldNotSave"))
        end)
    end
    -- ---------------------------------------------------------------- game update V8.3.3 story 58: FORGET MY ANSWER
    -- The details panel's button asks first (core's confirm: CANCEL / FORGET, the ask's number as the TURN OFF one). FORGET
    -- sends core's unverified-reset op for the folder; core forgets only the answers it loaded at its start, so the file is
    -- read again and any line of that folder still in it (one Mod Manager wrote this session) is removed here.
    local forget, forgetSeq = nil, 0 -- { n, folder, key } while the forget confirm shows
    local function validFolder(f) return type(f) == "string" and #f >= 1 and #f <= 64 and f:match("^[A-Za-z0-9_-]+$") ~= nil end
    -- Drops every line of folder (any game build, case-insensitive) from the answers file: true | nil, why. Writes only
    -- when a line of that folder is in it.
    local function dropAnswers(fs, paths, folder)
        local map = readAnswers(fs, paths)
        if not map then return nil, ANSWERS_FILE .. " could not be read" end
        local want, drop = folder:lower(), {}
        for key in pairs(map) do
            local f = key:match("^(%S+) ")
            if f and f:lower() == want then drop[#drop + 1] = key end
        end
        if #drop == 0 then return true end
        for _, key in ipairs(drop) do map[key] = nil end
        return Files.atomicWrite(fs, answersPath(paths), Unv.encodeAnswers(map))
    end
    local function onForgetOpen(key)
        local _, row = invOf(key)
        if not row then mgr:setMessage(fmt("modListChanged")) return end
        if row.answered ~= true or forget then return end
        forgetSeq = forgetSeq + 1
        local f = { n = forgetSeq, folder = row.folder, key = row.key }
        local okO, errO = view:openForget(fmt("forgetTitle", Screen.clean(row.name, 64)), fmt("forgetText"), f.n, confirmOver())
        if not okO then noConfirm("FORGET MY ANSWER", errO) mgr:setMessage(fmt("couldNotForget")) return end
        forget = f
        log.info("FORGET ask %s", row.folder)
    end
    mgr.onForget = function(key)
        if not guard("FORGET MY ANSWER", onForgetOpen, key) then pcall(mgr.setMessage, mgr, fmt("couldNotForget")) end
    end
    view.onForgetCancel = function(n) -- nothing sent, nothing written
        if forget == nil or forget.n ~= n then return end
        log.info("FORGET %s cancelled", forget.folder)
        forget = nil
    end
    view.onForget = function(n)
        local f0 = forget
        if f0 == nil or f0.n ~= n then return end
        soon("FORGET", function()
            if forget ~= f0 then return end
            forget = nil
            local _, row = invOf(f0.key)
            if not row then mgr:setMessage(fmt("modListChanged")) return end
            if not validFolder(row.folder) then
                warnOnce("forget-name:" .. f0.key, "FORGET MY ANSWER: the folder name %s is not one Nucleus accepts; nothing sent", Screen.clean(tostring(row.folder), 64))
                mgr:setMessage(fmt("couldNotForget"))
                return
            end
            local fs, paths = gameFs()
            if not (fs and Unv and type(core.call) == "function") then mgr:setMessage(fmt("couldNotForget")) return end
            local okP, okC, reply = pcall(core.call, "unverified-reset", row.folder)
            local n, name
            if okP and okC == true and type(reply) == "string" and #reply <= 512 then n, name = reply:match("^forgot (%d+) (.+)$") end
            if not n or name ~= row.folder then
                warnOnce("forget:" .. row.folder, "FORGET MY ANSWER: %s could not be forgotten (%s)", row.folder,
                    Screen.clean(tostring(okP and (okC == true and reply or okC) or okC), 64))
                mgr:setMessage(fmt("couldNotForget"))
                return
            end
            local okC, okD, errD = pcall(dropAnswers, fs, paths, row.folder)
            if not okC then okD, errD = nil, tostring(okD):match("^[^\n]*") end
            pcall(mmRead, view.data or {}, fs, paths)
            if not okD then
                warnOnce("forget-save:" .. row.folder, "FORGET MY ANSWER: could not remove the answer for %s from %s: %s", row.folder, ANSWERS_FILE, tostring(errD))
                refresh()
                mgr:setMessage(fmt("couldNotSave"))
                return
            end
            log.info("FORGET %s core forgot %s", row.folder, n)
            refresh()
            mgr:setMessage(fmt("forgotten", Screen.clean(row.name, 64)))
        end, function()
            pcall(mgr.setMessage, mgr, fmt("couldNotForget"))
        end)
    end

    local okW, errW = pcall(ui.screen.watch, function(_, info)
        -- story 57: the ask window closed with BACK (or lost): nothing recorded, asked again at the next open, no more asks now
        if type(info) == "table" and info.id == "ask" and info.event ~= "opened" and ask then
            log.info("ASK %s cancelled (%s)", ask.folder, tostring(info.reason or info.event))
            ask = nil
            session.askQueue = {}
        end
        -- story 57: the Nucleus build alert is closed: the asks that waited for it
        if type(info) == "table" and info.id == "alert" and info.event ~= "opened" and session.askWait then
            session.askWait = false
            soon("ASK", function() mmAskNext() end)
        end
    end)
    if not okW then warnOnce("watch", "the ask and alert windows can't be watched: %s", tostring(errW):match("^[^\n]*")) end

    -- ---------------------------------------------------------------- Restart now
    local function quitGame()
        local ksl = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        local pc = FindFirstOf("PlayerController") -- fresh; nothing kept
        if not (ksl and ksl:IsValid() and pc and pc:IsValid()) then error("no KismetSystemLibrary or PlayerController") end
        ksl:QuitGame(pc:GetWorld(), pc, 0, false)
    end
    -- Story 8: core starts its relaunch helper (it waits for this game to exit, then starts it again the way it was
    -- launched), then QuitGame. "already started": a helper is already waiting, so quitting still
    -- restarts. Any other answer: the game keeps running, the message line says so, one WARN per reason.
    mgr.onRestart = function()
        guard("RESTART NOW", function()
            if not (restartApi and session.restartMode) then return end -- (the button is hidden then)
            local okS, res, why = pcall(restartApi.start)
            if okS and (res == true or why == "already started") then
                log.info("RESTART mode=%s pending=%d", session.restartMode, session.pending)
                quitGame()
                return
            end
            local reason = Screen.clean(tostring(okS and why or res), 64)
            warnOnce("restart:" .. reason, "RESTART NOW could not restart the game (%s); the game keeps running", reason)
            mgr:setMessage(fmt("cantRestart"))
        end)
    end

    -- ---------------------------------------------------------------- Configure and settings
    local cfgFolder, cfgKey
    -- CONFIGURE (a row's button or the panel's; after core's hook): the Configure window for the row with this key.
    mgr.onConfigure = function(key)
        guard("Configure", function()
            local n, r = invOf(key)
            if not r then mgr:setMessage(fmt("modListChanged")) return end
            local list = (r.folder and r.settings) and describe(r.folder) or {}
            cfgFolder, cfgKey = r.folder, r.key
            if view:openConfigure(n, list or {}) then log.info("CONFIGURE %d %s", n, r.folder or ("pak:" .. r.key)) end
        end)
    end
    -- A control's change arrives inside its hook too: saved and redrawn through soon. Nothing is saved if Configure
    -- shows another mod by then, or setting i is another key. UI design system story 4: Y (RESET ROW) and X (RESET ALL)
    -- come this way too, with the setting's default as the value.
    view.onCfgStill = function(key) return key == cfgKey end -- story 26: a bound control's check
    view.onSetting = function(i, value, boundKey)
        local e0 = view.settings and view.settings[i]
        -- story 26: the mod Configure was opened for when the control was drawn (the click-time cfgKey when unbound)
        local key0, cfg0 = e0 and e0.key, boundKey ~= nil and boundKey or cfgKey
        local e, saved
        soon("the setting", function()
            e = view.settings and view.settings[i]
            if not e then return end
            if cfgKey ~= cfg0 or e.key ~= key0 then -- Configure changed in between: control i shows its own entry
                pcall(view.setControl, view, i, e.value)
                return
            end
            if not (cfgFolder and settingsApi) then return end
            local okC, res, reason = pcall(settingsApi.setFor, cfgFolder, e.key, value)
            saved = okC and res == true
            if okC and res == true then
                log.info("SET %s %s=%s", cfgFolder, e.key, valueLog(value))
                local list = describe(cfgFolder) or {}
                session.settingsPending[cfgKey] = anyPending(list) or nil
                view:fillSettings(list)
                view:setCfgMessage(nil)
                refresh() -- (UI design system story 4: Configure shows no problem lines; the details panel does)
            else
                local why = okC and tostring(reason) or tostring(res)
                local code = okC and (why:match("^([%w%-]+)") or "refused") or "error"
                pcall(view.setControl, view, i, e.value)
                view:setCfgMessage(fmt("notSaved", code))
                warnOnce("set:" .. cfgFolder .. ":" .. e.key .. ":" .. code, "SET %s %s not saved: %s", cfgFolder, e.key, why:match("^[^\n]*"))
            end
        end, function()
            if saved or not e then return end -- saved: guard's WARN only (the value stands)
            pcall(view.setControl, view, i, e.value)
            pcall(view.setCfgMessage, view, fmt("notSaved", "error"))
        end)
    end

    -- ---------------------------------------------------------------- v2 story 4: the catalog (BROWSE, UPDATES)
    local browse = Browse.new(ui, S) -- the install and uninstall confirms
    browse.defer = function(what, fn) soon(what, fn) end
    -- cat.state: "checking" (a job runs) | "ok" | "copy" | "unavailable" | "refused" | "error" | "none" (no core.catalog)
    cat = { job = nil, polls = 0, state = catalogApi and "checking" or "none", outcome = nil, decoded = nil, rows = {},
        build = nil, loggedBuild = nil, specs = {}, officialIds = nil, checkedAt = nil }
    -- v2 story 5-6: ins.ask: { kind, id, name, set, n } while the install or update confirm asks; un.ask: { id, version,
    -- name } while the uninstall confirm asks; ins.job: the stage or unstage job while it runs (ins.kind: "install" |
    -- "update" | "uninstall"); ins.staged: the ids this session staged ({ [id] = <its catalog id> | true }), shown
    -- PENDING RESTART on the installed row and that catalog's row;
    -- ins.info: { [id] = { name, deps, removal } } for Catalog.dependents.
    ins = { ask = nil, job = nil, polls = 0, name = nil, kind = nil, staged = {}, info = {} }
    local unAsk
    local addsChanged -- (below, with buildModel)
    local function named(s) return (Catalog.clean(s or "", 64)) end -- story 18: a name keeps its own case (the strings are no longer upper case)
    -- catalogs by URL (story 5): core's refusal codes in words ("wrong-source: ...", "catalog <status>", ...), by the
    -- part before the colon
    local WHY = { ["wrong-source"] = "whyWrongSource", ["catalog-unavailable"] = "whyUnavailable",
        ["catalog not refreshed"] = "whyUnavailable", ["no verified index"] = "whyUnavailable",
        ["not-official"] = "whyNotOfficial", ["not added"] = "whyNotAdded", applying = "whyApplying",
        interrupted = "whyApplying", error = "whyError", official = "whyError", ["bad arguments"] = "whyError",
        ["data folder unknown"] = "whyError", ["native part missing"] = "whyError" }
    local function whyText(why)
        local head = tostring(why):match("^[^:]*")
        local k = WHY[head] or (head:find("^catalog ") and "whyUnavailable")
        return k and fmt(k) or named(why)
    end
    local function schedule(ms, fn)
        return type(ExecuteInGameThreadWithDelay) == "function" and pcall(ExecuteInGameThreadWithDelay, ms, fn) == true
    end
    adds = Added.new{ api = catalogApi, log = log, warnOnce = warnOnce, schedule = schedule, fs = gameFs,
        onChange = function() guard("an added catalog", function() addsChanged() end) end,
        onRefused = function(c, why)
            guard("a refused catalog refresh", function()
                mgr:setMessage(why == "busy" and fmt("busy") or fmt("catRefreshFailed", named(c.name), whyText(why)))
            end)
        end }
    -- Every confirm ask gets a number; it comes back with the confirm's answer (browse.lua), so an answer that belongs
    -- to a replaced or cancelled ask does nothing.
    local askSeq = 0
    local function nextAsk() askSeq = askSeq + 1 return askSeq end
    -- ---------------------------------------------------------------- v2 story 12: icons
    local iconApi = catalogApi and type(catalogApi.icon) == "function" and catalogApi.icon or nil
    do
        local okH, has = pcall(function()
            return type(core.has) == "function" and core.has("ui.image.file") == true and core.has("ui.image.status") == true
        end)
        iconsOn = iconApi ~= nil and okH and has == true and type(ui.image.status) == "function"
    end
    -- icons.queue: { { id, version, sha } } in model order; icons.job / icons.cur: the icon job running and its entry;
    -- icons.ready: sha -> true (fetched ok this session); icons.tried: sha -> true (asked once: never again this session);
    -- icons.fetches: core.catalog.icon calls this session; icons.waiting: the player's actions pressed while an icon
    -- job ran ({ what, fn }), started once it is done.
    icons = { queue = {}, job = nil, cur = nil, polls = 0, ready = {}, tried = {}, fetches = 0, waiting = {}, capped = false }
    local iconPump
    -- A refresh, stage or unstage asked or running: no icon job starts.
    local function iconBlocked()
        return cat.job ~= nil or adds:busy() or ins.job ~= nil or ins.ask ~= nil or unAsk ~= nil or #icons.waiting > 0
    end
    -- A player's action that starts a core job: now, or once the running icon job is done (never CATALOG BUSY for it).
    local function afterIcon(what, fn)
        if icons.job then
            log.info("ICON busy-wait %s", what)
            icons.waiting[#icons.waiting + 1] = { what = what, fn = fn }
            return
        end
        fn()
    end
    local function iconDone(res)
        local e = icons.cur or {}
        icons.job, icons.cur = nil, nil
        local outcome = Catalog.token(type(res.outcome) == "string" and res.outcome or "error")
        local p = type(res.payload) == "table" and res.payload or {}
        local good = outcome == "ok" and type(p.sha256) == "string" and p.sha256:lower() == e.sha
        if outcome == "ok" and not good then outcome = "error" end -- not the file asked for: never shown
        if good then icons.ready[e.sha] = true end
        log.info("ICON done %s outcome=%s cached=%d", Catalog.token(e.id), outcome, p.cached == true and 1 or 0)
        if outcome ~= "ok" and type(res.message) == "string" and res.message ~= "" then
            log.info("ICON message %s: %s", Catalog.token(e.id), Catalog.clean(res.message, 200))
        end
        if good and mgr:isOpen() then guard("the icons", function() mgr:refreshIcons() end) end
        -- the player's actions that waited, in order
        local w = icons.waiting
        icons.waiting = {}
        for _, a in ipairs(w) do guard(a.what, a.fn) end
        iconPump()
    end
    local iconPoll
    local function iconLater(ms)
        if type(ExecuteInGameThreadWithDelay) == "function" and pcall(ExecuteInGameThreadWithDelay, ms, iconPoll) then return end
        iconDone({ outcome = "error", message = "the game thread can't be scheduled" })
    end
    iconPoll = function()
        local okG = guard("the icon poll", function()
            local job = icons.job
            if not job then return end
            icons.polls = icons.polls + 1
            local okP, st, res = pcall(catalogApi.poll, job)
            if not okP then
                warnOnce("icon-poll", "core.catalog.poll failed: %s", Catalog.clean(tostring(st), 200))
                iconDone({ outcome = "error", message = "poll failed" })
                return
            end
            if st == "done" and type(res) == "table" then iconDone(res) return end
            if st == nil then iconDone({ outcome = "error", message = Catalog.clean(tostring(res), 200) }) return end
            if icons.polls >= MAX_POLLS then iconDone({ outcome = "error", message = "no answer in 10 minutes" }) return end
            iconLater(POLL_MS)
        end)
        if not okG and icons.job then pcall(iconDone, { outcome = "error", message = "the poll faulted" }) end
    end
    -- The next icon in the queue, when nothing else is asked or running.
    iconPump = function()
        if not iconsOn or icons.job or iconBlocked() then return end
        while #icons.queue > 0 do
            if icons.fetches >= MAX_ICON_FETCHES then
                if not icons.capped then icons.capped = true; log.info("ICON cap %d fetches this session; the rest show letters", MAX_ICON_FETCHES) end
                icons.queue = {}
                return
            end
            local e = table.remove(icons.queue, 1)
            if not icons.tried[e.sha] then
                local okI, job, why
                if e.catalog then okI, job, why = pcall(iconApi, e.id, e.version, e.catalog)
                else okI, job, why = pcall(iconApi, e.id, e.version) end
                if okI and job == nil and why == "busy" then
                    -- another mod's job holds core's worker: tried again at the next refresh, stage or icon done
                    table.insert(icons.queue, 1, e)
                    return
                end
                icons.tried[e.sha] = true
                icons.fetches = icons.fetches + 1
                if okI and math.type(job) == "integer" then
                    icons.job, icons.cur, icons.polls = job, e, 0
                    log.info("ICON fetch %s v=%s job=%d", Catalog.token(e.id), Catalog.token(e.version), job)
                    iconLater(ICON_FIRST_MS)
                    return
                end
                local reason = tostring(okI and why or job):match("^[^\n]*") or "error"
                log.info("ICON done %s outcome=%s cached=0", Catalog.token(e.id), Catalog.token((Catalog.clean(reason, 64):gsub("%s+", "-"))))
            end
        end
    end
    -- After an ok refresh: the icons of the packages' shown versions, in model order (each sha once per session).
    local function iconQueue()
        if not iconsOn then return end
        local q, seen = {}, {}
        for _, r in ipairs(cat.rows or {}) do
            local ic = r.icon
            if type(ic) == "table" and type(ic.sha256) == "string" and not icons.tried[ic.sha256] and not seen[ic.sha256] then
                seen[ic.sha256] = true
                q[#q + 1] = { id = r.id, version = r.version, sha = ic.sha256,
                    catalog = r.catalog ~= Cats.OFFICIAL and r.catalog or nil }
            end
        end
        icons.queue = q
        iconPump()
    end
    local pkgLogged, nPkgLogged = {}, 0
    local revLogged = {}
    local updateNotices -- the main window's notice line, the title-screen notice, the revoked window (below)

    -- The model again from the verified catalog: this game's build (the footer and the appmanifest, read fresh), the
    -- installed mods (a scan), core's version. Logs BUILD when the build changed and one BROWSE pkg line per package
    -- whose line changed (at most MAX_LOGGED_PKGS packages).
    local function buildModel()
        local d = cat.decoded
        -- the catalogs to show: the official one (while verified) and every added one
        local specs = {}
        specs[1] = { id = Cats.OFFICIAL, official = true, name = fmt("catOfficialName"), state = "ok",
            index = d and d.index or nil, revoked = d and d.revoked or nil }
        local listedAdded = false
        for _, c in ipairs(adds.list) do
            local dec = c.decoded
            specs[#specs + 1] = { id = c.id, name = c.name, owner = c.owner, state = c.state, icon = c.icon,
                index = dec and dec.index or nil, revoked = dec and dec.revoked or nil }
            if Cats.listed(specs[#specs]) then listedAdded = true end
        end
        cat.specs = specs
        if d then
            local ids = {}
            for _, p in ipairs(type(d.index.packages) == "table" and d.index.packages or {}) do
                local id = type(p) == "table" and type(p.id) == "string" and p.id:lower() or nil
                if id then ids[id] = true end
            end
            cat.officialIds = ids
        end
        -- the official catalog's revocations, kept while it isn't verified
        local kept = {}
        for _, r in ipairs(cat.revRows or {}) do
            if not d and (r.catalog or Cats.OFFICIAL) == Cats.OFFICIAL then kept[#kept + 1] = r end
        end
        if not d and not listedAdded then
            cat.rows = {}
            if adds.supported then cat.revRows = kept end
            return
        end
        local fs, paths = gameFs()
        session.running = runningGame(fs, paths)
        local build, from
        if d then build, from = Catalog.thisBuild(d.index, session.running) end
        if not d then build, from = session.running.build, "game" end
        cat.build = build
        local b = (build or "-") .. " from=" .. from
        if cat.loggedBuild ~= b then cat.loggedBuild = b; log.info("BUILD %s", b) end
        local installed = fs and scan(fs, paths).rows or {}
        -- game update V8.3.6 story 4: the setting, read as the policy line does; none or an older core: Ask
        local function setting()
            if mm.active and mm.setting then return mm.setting end
            if type(core.call) ~= "function" then return "ask" end
            local okP, okC, reply = pcall(core.call, "unverified-state", Inv.SELF_FOLDER)
            local p = okP and okC == true and Status.parsePolicy(reply) or nil
            return p and p.setting or "ask"
        end
        local rows, warns, _, orphans = Cats.build{ cats = specs, inv = installed, sources = sourcesNow(),
            coreVersion = type(core.version) == "string" and core.version or nil, build = build, policy = setting }
        for _, w in ipairs(warns) do warnOnce(w.key, "%s", w.msg) end
        for _, r in ipairs(rows) do -- story 4: DETAILS names both games when it says why a row has nothing to install
            if r.why then r.runVersion, r.runBuild = session.running.version, session.running.build or build end
        end
        cat.rows = rows
        -- v2 story 6: the revocations of this verified catalog, packages the index dropped included (orphans). Kept
        -- when a later refresh fails (no verified catalog: buildModel returns above), so the notice stays until resolved.
        local rev = {}
        for _, r in ipairs(kept) do rev[#rev + 1] = r end
        for _, r in ipairs(rows) do rev[#rev + 1] = r end
        for _, r in ipairs(orphans or {}) do rev[#rev + 1] = r end
        cat.revRows = rev
        for _, r in ipairs(rows) do
            local line = string.format("%s v=%s cat=%s scope=%s state=%s core=%s", r.uid or r.id, Catalog.token(r.version),
                #r.categories > 0 and table.concat(r.categories, ",") or "-", r.scope, r.state, r.needsCore and "needs" or "ok")
            local k = r.uid or r.id
            if pkgLogged[k] ~= line and (pkgLogged[k] or nPkgLogged < MAX_LOGGED_PKGS) then
                if not pkgLogged[k] then nPkgLogged = nPkgLogged + 1 end
                pkgLogged[k] = line
                log.info("BROWSE pkg %s", line)
            end
        end
        -- v2 story 6: one REVOKED line per installed revoked version whose line changed (only flagged, never acted on)
        local seen = {}
        for _, r in ipairs(rev) do
            if r.revoked then
                local line = string.format("%s v=%s action=%s fix=%s", r.id, Catalog.token(r.installedVersion),
                    Catalog.token(r.revoked.action), r.revoked.fix and Catalog.token(r.revoked.fix) or "none")
                seen[r.id] = true
                if revLogged[r.id] ~= line and (revLogged[r.id] or nPkgLogged < MAX_LOGGED_PKGS) then
                    revLogged[r.id] = line
                    log.info("REVOKED %s", line)
                end
            end
        end
        for id in pairs(revLogged) do if not seen[id] then revLogged[id] = nil end end
    end
    -- The open window's data again without a rescan (a refresh started, or the notices changed).
    local function updateMain() if mgr:isOpen() then mgr:update(mgrData(view.data)) end end
    local function stateLog()
        local st = cat.state
        if st == "none" then return "error" end
        return st
    end

    -- A finished refresh (or a poll chain that gave up: error).
    local function finish(res)
        cat.job = nil
        local outcome = Catalog.token(type(res.outcome) == "string" and res.outcome or "error")
        local message = Catalog.clean(type(res.message) == "string" and res.message or "", 200)
        cat.outcome, cat.decoded = outcome, nil
        if outcome == "ok" then cat.checkedAt = os.time() end
        if outcome == "ok" then
            local d, why = Catalog.decode(res.payload)
            if d then
                cat.decoded = d
                cat.state = d.source == "copy" and "copy" or "ok"
            else
                cat.state = "error"
                warnOnce("catalog-payload", "the catalog could not be read (%s); Browse shows CATALOG ERROR", Catalog.clean(tostring(why), 200))
            end
        elseif outcome == "error" and message:find("no endpoint reachable", 1, true) then
            cat.state = "unavailable"
        elseif outcome == "error" then
            cat.state = "error"
        else
            cat.state = "refused" -- a rejection: never the saved copy (bad signed content may be an attack)
        end
        if outcome ~= "ok" then log.info("CATALOG message %s: %s", outcome, message ~= "" and message or "-") end
        buildModel()
        refillAlert() -- v2 story 29
        local d = cat.decoded
        local nOfficial = 0
        for _, r in ipairs(cat.rows) do if (r.catalog or Cats.OFFICIAL) == Cats.OFFICIAL then nOfficial = nOfficial + 1 end end
        log.info("CATALOG done outcome=%s source=%s packages=%d index_issued=%s", outcome, d and d.source or "-", nOfficial,
            d and Catalog.token(d.indexIssued) or "-")
        if mgr:isOpen() then refresh() end -- the installed rows and the catalog's, joined again
        if updateNotices then updateNotices() end -- v2 story 6: after every done
        -- v2 story 12: the icons of this verified catalog (an ok refresh). Any other outcome: core forgot its verified
        -- catalog, so the queue is dropped untried (the next ok refresh queues those icons again).
        local queue = outcome == "ok" and cat.decoded ~= nil
        if not queue then icons.queue = {} end
        -- catalogs by URL (story 5): every accepted catalog after the official one, one at a time
        adds:refreshAll(function()
            if queue or #adds.list > 0 then iconQueue() end
        end)
    end

    addsChanged = function()
        buildModel()
        if mgr:isOpen() then refresh() end
        if updateNotices then updateNotices() end
    end

    local pollOnce
    local function pollLater()
        if type(ExecuteInGameThreadWithDelay) == "function" and pcall(ExecuteInGameThreadWithDelay, POLL_MS, pollOnce) then return end
        finish({ outcome = "error", message = "the game thread can't be scheduled" })
    end
    pollOnce = function()
        guard("the catalog poll", function()
            local job = cat.job
            if not job then return end
            cat.polls = cat.polls + 1
            local okP, st, res = pcall(catalogApi.poll, job)
            if not okP then
                warnOnce("catalog-poll", "core.catalog.poll failed: %s", Catalog.clean(tostring(st), 200))
                finish({ outcome = "error", message = "poll failed" })
                return
            end
            if st == "done" and type(res) == "table" then finish(res) return end
            -- nil, <reason> (unknown job, bad job, a call failure, an unexpected answer): the job is over, as error
            if st == nil then finish({ outcome = "error", message = Catalog.clean(tostring(res), 200) }) return end
            if cat.polls >= MAX_POLLS then finish({ outcome = "error", message = "no answer in 10 minutes" }) return end
            pollLater()
        end)
    end

    -- A refresh: at onReady and on REFRESH. One job at a time: a second ask, or core's "busy", shows CATALOG BUSY and is
    -- never retried by itself.
    local function startRefreshNow()
        if not catalogApi then return end
        if cat.job or adds:busy() then
            log.info("CATALOG refresh busy")
            mgr:setMessage(fmt("busy"))
            return
        end
        local okR, job, why = pcall(catalogApi.refresh)
        if okR and math.type(job) == "integer" then
            cat.job, cat.polls, cat.state = job, 0, "checking"
            log.info("CATALOG refresh job=%d", job)
            updateMain()
            pollLater()
        elseif okR and why == "busy" then
            log.info("CATALOG refresh busy")
            if cat.state == "checking" then cat.state = "error" end -- nothing of ours runs: no CHECKING forever
            updateMain()
            mgr:setMessage(fmt("busy"))
        else
            local reason = Catalog.clean(tostring(okR and why or job), 64)
            log.info("CATALOG refresh error %s", reason)
            cat.state, cat.outcome, cat.decoded, cat.rows = "error", "error", nil, {}
            updateMain()
            adds:refreshAll()
        end
    end
    -- v2 story 12: a refresh pressed while an icon job runs waits for it
    local function startRefresh()
        if not catalogApi then return end
        afterIcon("refresh", startRefreshNow)
    end

    rebuildModel = buildModel
    openedCatalogs = function()
        if not adds.supported or cat.job or adds:busy() then return end
        adds:reload()
        for _, c in ipairs(adds.list) do
            if c.state == "unknown" then adds:refreshAll(iconQueue) return end
        end
    end

    -- v2 story 9: BROWSE is a tab of the one window (v2 story 13: UPDATES is INSTALLED's SHOW UPDATES). Before it
    -- fills, the model again (the installed mods and the build as they are now: the menu's footer is up), as story 4's
    -- BROWSE did.
    mgr.onBeforeTab = function(tab)
        if tab == "installed" then return nil end
        buildModel()
        return mgrData(view.data)
    end
    mgr.onTab = function(tab)
        if tab == "browse" then log.info("BROWSE open shown=%d total=%d state=%s", mgr.matched, #cat.rows, stateLog()) end
    end
    mgr.onRefresh = function() startRefresh() end

    -- ---------------------------------------------------------------- catalogs by URL (story 5): the CATALOGS tab
    local dialogs -- the ADD dialog, the accept prompt, the remove confirm
    local addSeq = 0 -- the current CHECK / ACCEPT: an answer for a dialog the player left is dropped
    local function addError(why, url)
        why = tostring(why or "")
        if why:find("^bad url") then
            if why:find("official", 1, true) then return fmt("catErrOfficial") end
            if type(url) == "string" and url:lower():find("^%s*http:") then return fmt("catErrHttp") end
            return fmt("catErrAddress")
        end
        if why == "busy" then return fmt("busy") end
        if why == "unreachable" or why == "timeout" or why == "error" or why == "no answer in 10 minutes" then return fmt("catErrUnreachable") end
        return fmt("catErrInvalid")
    end
    local function acceptError(why)
        local known = { ["key-changed"] = "catErrKeyChanged", changed = "catErrChanged", ["already added"] = "catErrAlready",
            ["16 catalogs are added"] = "catErrFull", ["official key"] = "catErrOfficial", unreachable = "catErrUnreachable",
            timeout = "catErrUnreachable", busy = "busy" }
        local k = known[tostring(why)]
        return k and fmt(k) or fmt("catErrOther", Catalog.clean(tostring(why), 64))
    end
    dialogs = CatDialog.new(ui, S, {
        defer = function(what, fn) soon(what, fn) end,
        onClosed = function(which)
            addSeq = addSeq + 1
            adds:dropPreview()
            log.info("CATALOG %s cancelled", which)
        end,
        onCheck = function(url)
            url = (type(url) == "string" and url or ""):gsub("^%s+", ""):gsub("%s+$", "")
            if #adds.list >= Cats.MAX_ADDED then dialogs:setError(fmt("catErrFull")) return end
            addSeq = addSeq + 1
            local seq = addSeq
            dialogs:setError(nil)
            dialogs:setBusy(true)
            afterIcon("check a catalog", function()
                if seq ~= addSeq then return end
                log.info("CATALOG check")
                adds:preview(url, function(info, why)
                    guard("the catalog check", function()
                        iconPump() -- the icons the check held back
                        if seq ~= addSeq or dialogs:isOpen() ~= "add" then adds:dropPreview() return end
                        dialogs:setBusy(false)
                        if not info then dialogs:setError(addError(why, url)) return end
                        for _, c in ipairs(adds.list) do
                            if c.key == info.key then adds:dropPreview() dialogs:setError(fmt("catErrAlready")) return end
                        end
                        log.info("CATALOG prompt packages=%d", info.count)
                        dialogs:openAccept(info)
                    end)
                end)
            end)
        end,
        onAccept = function()
            addSeq = addSeq + 1
            local seq = addSeq
            dialogs:setAccepting()
            afterIcon("accept a catalog", function()
                if seq ~= addSeq then return end
                adds:accept(function(ok, id)
                    guard("the catalog accept", function()
                        if seq ~= addSeq then
                            -- the player left the prompt while core was adding it: taken out again
                            if ok and id then
                                local okR, whyR = adds:remove(id)
                                log.info("CATALOG accept undone %s %s", id, okR and "ok" or Catalog.token(whyR))
                                if not okR then mgr:setMessage(fmt("catRemoveFailed", whyText(whyR))) end
                                addsChanged()
                            end
                            return
                        end
                        dialogs:close()
                        if not ok then
                            iconPump()
                            mgr:setMessage(acceptError(id))
                            return
                        end
                        local c = id and adds:find(id) or nil
                        addsChanged()
                        mgr:setMessage(fmt("catAddedMessage", named(c and c.name or "-")))
                        if c and not c.decoded then adds:refreshAll(iconQueue, c.id) else iconQueue() end
                    end)
                end)
            end)
        end })
    mgr.onCatalogAdd = function()
        if not adds.supported or not mgr:isOpen() then return end
        dialogs:openAdd(view.lang)
    end
    mgr.onCatalogRefresh = function(id)
        if id == nil or id == Cats.OFFICIAL then startRefresh() return end
        local c = adds:find(id)
        if not c then return end
        if c.state == "re-keyed" then mgr:setMessage(fmt("catHelpRekeyed", c.name)) return end
        if cat.job or adds:busy() then mgr:setMessage(fmt("busy")) return end
        afterIcon("refresh", function() adds:refreshAll(iconQueue, id) end)
    end
    mgr.onCatalogRemove = function(id)
        local c = adds:find(id)
        if not c or not mgr:isOpen() then return end
        local n = 0
        for _, r in ipairs(view.data or {}) do if r.catalog == id then n = n + 1 end end
        log.info("CATALOG remove ask %s installed=%d", c.id, n)
        dialogs.lang = view.lang
        dialogs:openRemove(mgr.win, { name = c.name, installed = n, onRemove = function()
            local name = named(c.name)
            local ok, why = adds:remove(id)
            if not ok then
                mgr:setMessage(why == "busy" and fmt("busy") or fmt("catRemoveFailed", whyText(why)))
                return
            end
            addsChanged()
            mgr:setMessage(fmt("catRemoved", name))
        end })
    end

    -- v2 story 18 (finishes story 15): SAVE PROBLEM REPORT (the footer button, the pad's X, F3). One scrubbed plain-text file
    -- for Discord: this machine's facts and the tails of the logs, written to the Desktop (core.fs.path("desktop"); else
    -- NucleusData/reports, else NucleusData: Lua can't create a folder, so reports/ is used only when it exists). The
    -- pure builder is report.lua; this part reads the files. Every core.fs call is pcall'd and a missing core.fs or any
    -- failure only turns that section into "unavailable: <why>". Nothing read from a file becomes a path or code: a crash
    -- folder's name must pass a name check first, and the folders come from core.fs, never from Lua.
    local MAX_XML = 1048576
    local MAX_CRASHES = 8
    local MAX_MOD_JSON = 65536
    local function why1(v) return Screen.clean(tostring(v or "?"):match("^[^\n]*") or "?", 96) end
    local function readEnd(path, maxBytes)
        local f = io.open(path, "rb")
        if not f then return nil, "cannot open it" end
        local okR, text = pcall(function()
            local size = f:seek("end")
            if math.type(size) ~= "integer" then return nil end
            -- one byte more than wanted when the file is longer: Report.tail then drops the partial first line (and marks the cut)
            local from = math.max(0, size - maxBytes - 1)
            f:seek("set", from)
            return f:read(size - from) or ""
        end)
        pcall(f.close, f)
        if not okR or type(text) ~= "string" then return nil, "cannot read it" end
        return text
    end
    local function readStart(path, maxBytes)
        local f = io.open(path, "rb")
        if not f then return nil, "cannot open it" end
        local okR, text = pcall(function() return f:read(maxBytes) or "" end)
        pcall(f.close, f)
        if not okR or type(text) ~= "string" then return nil, "cannot read it" end
        return text
    end
    -- written through the adapter's writeFile (flushed and closed), like every other write of this mod
    local function writeText(fs, path, text)
        if not (fs and type(fs.writeFile) == "function") then return nil, "the game folder could not be read" end
        local okW, res = pcall(fs.writeFile, path, text)
        if not (okW and res == true) then return nil, "cannot write the file" end
        return true
    end
    local function envOf(name)
        local okE, v = pcall(os.getenv, name)
        return okE and type(v) == "string" and v ~= "" and v or nil
    end
    local function coreFs()
        local f = core.fs
        if type(f) == "table" and type(f.list) == "function" and type(f.path) == "function" then return f end
        return nil
    end
    local function fsList(cf, kind)
        local okL, list, why = pcall(cf.list, kind)
        if not okL then return nil, "error: " .. why1(list) end
        if type(list) ~= "table" then return nil, why1(why) end
        return list
    end
    local function fsPath(cf, kind)
        local okP, p, why = pcall(cf.path, kind)
        if not okP then return nil, "error: " .. why1(p) end
        if type(p) ~= "string" then return nil, why1(why) end
        return p
    end
    local function safeName(n) return type(n) == "string" and #n >= 1 and #n <= 128 and n:match("^[%w%._%-]+$") ~= nil and n ~= "." and n ~= ".." end
    local function newest(list, want)
        local out = {}
        for _, e in ipairs(list) do
            if type(e) == "table" and want(e) and safeName(e.name) and math.type(e.mtime) == "integer" then out[#out + 1] = e end
        end
        table.sort(out, function(a, b) if a.mtime ~= b.mtime then return a.mtime > b.mtime end return a.name < b.name end)
        return out
    end

    local function gatherReport(fs, paths)
        local run = session.running or {} -- nil-safe: runningGame is only read at an open
        local inp = { time = os.date("%Y-%m-%d %H:%M:%S"),
            identity = { user = envOf("USERNAME"), profile = envOf("USERPROFILE"), computer = envOf("COMPUTERNAME") },
            game = { version = run.version, build = run.build }, ue4ss = nil, mods = {} }
        local ueDir = paths and parentOf(paths.mods)
        -- the installed mods and Nucleus's view, from the last scan
        local nuc
        for _, r in ipairs(view.data or {}) do
            inp.mods[#inp.mods + 1] = { id = r.id or (r.folder and r.name) or ("pak:" .. tostring(r.key)), name = r.name, version = r.version,
                state = r.state, map = r.map ~= nil }
            if r.folder and r.key == Inv.CORE_FOLDER:lower() then nuc = r end
        end
        local function at(v, b) return fmt("gameAt", Screen.clean(v or "-", 64), Screen.clean(b or "-", 64)) end
        if nuc then
            local dev
            if fs and paths then
                local okR, text = pcall(fs.readFile, paths.mods .. "\\" .. nuc.folder .. "\\mod.json", MAX_MOD_JSON)
                if okR and type(text) == "string" then dev = text:match('"devBuild"%s*:%s*([%w%.%-"]+)') end
            end
            inp.nucleus = { coreVersion = type(core.version) == "string" and core.version or nil, version = nuc.version, devBuild = dev and dev:gsub('"', "") or nil,
                madeFor = at(nuc.gameVersion, nuc.gameBuild), running = at(run.version, run.build),
                otherBuild = Status.differs(nuc, run) == true, unverified = nuc.gameUnverified and "allow" or "absent" }
        else
            inp.nucleus = { missing = true }
        end
        -- UE4SS: its version from the head of its log, and the tail of the current session's log
        if ueDir then
            local head = readStart(ueDir .. "\\UE4SS.log", 8192)
            inp.ue4ss = head and head:match("UE4SS %- (v[^\r\n]+)") or nil
            local text, why = readEnd(ueDir .. "\\UE4SS.log", Report.CAP_LOG)
            inp.ue4ssLog = text and { text = text } or { why = why or "not read" }
        else
            inp.ue4ssLog = { why = "the game folder could not be read" }
        end
        -- the previous session and the newest crash: core.fs
        local cf = coreFs()
        if not cf then
            local why = "core.fs is missing (an older Nucleus)"
            inp.previous, inp.crash = { why = why }, { why = why }
            return inp, nil
        end
        local crashPick
        local crashes, cwhy = fsList(cf, "saved-crashes")
        local cdir = crashes and fsPath(cf, "saved-crashes")
        if not crashes or not cdir then
            inp.crash = { why = "cannot list the crash folders (" .. (cwhy or "no path") .. ")" }
        else
            local cands = {}
            local dirs = newest(crashes, function(x) return x.isDir == true end)
            for i, e in ipairs(dirs) do
                if i > MAX_CRASHES then break end
                local xml = readStart(cdir .. "\\" .. e.name .. "\\CrashContext.runtime-xml", MAX_XML)
                if xml then cands[#cands + 1] = { name = e.name, mtime = e.mtime, xml = xml } end
            end
            crashPick = Report.pickCrash(cands)
            inp.crash = crashPick and { name = crashPick.name, message = crashPick.message, stack = crashPick.stack }
                or (#dirs > 0 and { why = "crash folders found, none readable" } or {})
        end
        local logs, lwhy = fsList(cf, "saved-logs")
        local ldir = logs and fsPath(cf, "saved-logs")
        if not logs or not ldir then
            inp.previous = { why = "cannot list the log folder (" .. (lwhy or "no path") .. ")" }
        else
            local backups = newest(logs, function(x) return x.isDir ~= true and x.name:match("^NuclearNightmare%-backup%-[%w%.%-]+%.log$") ~= nil end)
            local b = backups[1]
            if not b then
                inp.previous = {}
            else
                local text, why = readEnd(ldir .. "\\" .. b.name, Report.CAP_LOG)
                if not text then
                    inp.previous = { why = "cannot read " .. b.name .. " (" .. (why or "?") .. ")" }
                else
                    -- only when that session crashed or ended abnormally: no exit line in its log, or a crash written then
                    local near = crashPick and math.type(crashPick.mtime) == "integer" and math.abs(crashPick.mtime - b.mtime) <= 300
                    inp.previous = { included = Report.endedAbnormally(text) or near == true, name = b.name, text = text }
                end
            end
        end
        return inp, cf
    end

    local saving = false -- a second press (or F3) while a save runs does nothing
    local function saveReportOnce()
        local fs, paths = gameFs()
        local okG, got = pcall(runningGame, fs, paths)
        session.running = (session.running and session.running.version and session.running) or (okG and type(got) == "table" and got) or {}
        local inp, cf = gatherReport(fs, paths)
        local text = Report.build(inp)
        local name = Report.fileName(os.date("%Y%m%d-%H%M%S"))
        local dirs = {}
        local okD, desk = pcall(function() return cf and fsPath(cf, "desktop") end)
        if okD and desk then dirs[#dirs + 1] = { desk, "desktop" } end
        local ueDir = paths and parentOf(paths.mods)
        if ueDir then
            dirs[#dirs + 1] = { ueDir .. "\\" .. CORE .. "Data\\reports", "reports" }
            dirs[#dirs + 1] = { ueDir .. "\\" .. CORE .. "Data", "data" }
        end
        local lastWhy = "no folder to write to"
        for _, d in ipairs(dirs) do
            local base = d[1]:gsub("[\\/]+$", "") .. "\\"
            -- two saves in one second never overwrite each other: -2, -3 ... before the extension
            local file = name
            for n = 2, 50 do
                if not (fs and fs.exists(base .. file)) then break end
                file = name:gsub("%.txt$", "-" .. n .. ".txt")
            end
            local path = base .. file
            local okW, why = writeText(fs, path, text)
            if okW then
                log.info("REPORT saved %s where=%s bytes=%d", file, d[2], #text)
                -- the path as the player's own words: the profile folder as %USERPROFILE% (shorter, so it fits the message line)
                mgr:setMessage(fmt("reportSaved", Screen.clean(Report.scrub(path, inp.identity), 180)))
                return true
            end
            lastWhy = why or lastWhy
        end
        log.info("REPORT failed %s", lastWhy)
        mgr:setMessage(fmt("reportFailed", lastWhy))
        return false
    end
    local function saveReport()
        if saving then return false end
        saving = true
        local okS, res = pcall(saveReportOnce)
        saving = false
        if not okS then error(res, 0) end
        return res
    end
    mgr.onReport = function() guard("SAVE PROBLEM REPORT", saveReport) end
    -- F3 (core has no F3 action): a UE4SS key bind, acting only while the window is open, on the game thread
    if type(RegisterKeyBind) == "function" and type(Key) == "table" and Key.F3 ~= nil then
        local okB, errB = pcall(RegisterKeyBind, Key.F3, function()
            local function act() guard("F3", function() if mgr:isOpen() then mgr:saveReport() end end) end
            if not (type(ExecuteInGameThread) == "function" and pcall(ExecuteInGameThread, act)) then act() end
        end)
        if not okB then warnOnce("f3", "could not bind F3: %s", why1(errB)) end
    end
    -- story 4's filter line, on every BROWSE fill (SHOW is gone: always all)
    mgr.onFilled = function(tab, _, matched, _, all)
        if tab ~= "browse" then return end
        local f = mgr.filters
        local ids, bytes = {}, 0
        for _, r in ipairs(all or {}) do
            if bytes + #r.id + 1 > MAX_IDS_LOG then ids[#ids + 1] = "..." break end
            ids[#ids + 1] = r.id
            bytes = bytes + #r.id + 1
        end
        log.info("BROWSE filter cat=%s show=all scope=%s for=%s q=%s shown=%d ids=%s", f.cat or "all", f.scope or "all",
            f["for"] or "game", table.concat(Catalog.terms(f.q), " "), matched, #ids > 0 and table.concat(ids, ",") or "-")
    end
    mgr.onDetails = function(it, lines) log.info("DETAILS %s lines=%d", Catalog.token(it.logId), lines) end

    -- ---------------------------------------------------------------- v2 story 5: INSTALL; v2 story 6: UPDATE, UNINSTALL
    local stageApi = catalogApi and type(catalogApi.stage) == "function" and catalogApi.stage or nil
    local unstageApi = catalogApi and type(catalogApi.unstage) == "function" and catalogApi.unstage or nil
    local function say(text)
        mgr:setMessage(text)
        view:setRevokedMessage(text) -- v2 story 6: the revoked window's message line (when it was made)
    end
    local function setLog(set)
        local parts, bytes = {}, 0
        for _, e in ipairs(set) do
            local p = e.id .. "@" .. Catalog.token(e.version)
            if bytes + #p + 1 > MAX_SET_LOG then parts[#parts + 1] = "..." break end
            parts[#parts + 1] = p
            bytes = bytes + #p + 1
        end
        return table.concat(parts, ",")
    end
    -- the catalog row of id: catalog's, else the one of the catalog the installed mod came from (never another one's),
    -- else the installed or revoked one, else the official one, else any
    local function rowOfCat(id, catalog)
        local inv
        for _, r in ipairs(view.data or {}) do if r.id == id and r.folder then inv = r break end end
        local own = catalog
        if not own and inv and inv.source ~= "?" then own = inv.source end
        local function pick(rows)
            local official, any
            for _, r in ipairs(rows or {}) do
                local c = r.catalog or Cats.OFFICIAL
                if r.id == id then
                    if own then
                        if c == own then return r end
                    else
                        if r.revoked or (r.installedVersion ~= nil and r.installedVersion ~= "") then return r end
                        if c == Cats.OFFICIAL then official = official or r end
                        any = any or r
                    end
                end
            end
            return official or any
        end
        local found = pick(cat.rows) or
        -- v2 story 6: a revoked package the index dropped (an orphan: UNINSTALL only), or the last verified catalog's
        -- revoked row after a refresh that failed
            pick(cat.revRows)
        if found then return found end
        -- v2 story 19: an installed mod folder the verified catalog does not list (UNINSTALL from core's installed.txt);
        -- catalogs by URL: or one whose catalog is gone or unreachable
        if inv and session.recorded and type(inv.folder) == "string" and session.recorded[inv.folder:lower()]
            and (cat.state == "ok" or cat.state == "copy" or inv.srcState) then
            return Catalog.orphanRow(inv)
        end
        return nil
    end
    -- catalogs by URL (story 5): the install set comes from core.catalog.resolve, over every listed catalog
    local function installSet(targets)
        local fs, paths = gameFs()
        local inv = fs and scan(fs, paths).rows or {}
        local resolve = catalogApi and catalogApi.resolve
        if type(resolve) ~= "function" then return nil, "error", {} end
        return Cats.installSet{ resolve = resolve, cats = cat.specs, rows = cat.rows, inv = inv,
            sources = sourcesNow(), build = cat.build, targets = targets }
    end
    local TAG = { install = "INSTALL", update = "UPDATE", uninstall = "UNINSTALL" }

    -- ---------------------------------------------------------------- v2 story 6: the notices and the revoked window
    -- The revoked window (id "revoked", on top: over the main window, or straight over the title-screen menu).
    local function openRevokedWin()
        view.lang = S.language()
        buildModel() -- this game's build now (the fix needs it), as Browse does
        local list = Catalog.revokedInstalled(cat.revRows or {}, ins.staged)
        view:openRevoked(list)
        log.info("REVIEW open n=%d", #list)
    end
    -- The title-screen notice: while any installed version is revoked (in the verified revoked list) and not staged
    -- this session, a text and REVIEW on core's menu host, top right. Shown at every launch until resolved (no
    -- seen-state, no timer); removed once nothing is left. The list is the last verified catalog's (cat.revRows): a
    -- later refresh that fails doesn't drop it.
    local tn = { shown = false, n = 0, text = nil }
    local function titleNotice()
        local list = Catalog.revokedInstalled(cat.revRows or {}, ins.staged)
        local n = #list
        if n == 0 then
            if tn.shown then
                tn.shown = false
                if not pcall(ui.text.remove, tn.textEl) then pcall(ui.text.setVisible, tn.textEl, false) end
                if not pcall(ui.button.remove, tn.btnEl) then pcall(ui.button.setVisible, tn.btnEl, false) end
                tn.textEl, tn.btnEl, tn.text, tn.n = nil, nil, nil, 0
                log.info("NOTICE removed")
            end
            return
        end
        local lang = S.language()
        local text = n == 1 and S.fmt("oneRevoked", lang, named(list[1].name), Catalog.clean(list[1].version or "-", 64)) or S.fmt("manyRevoked", lang, n)
        text = Screen.cut(text, Screen.MAX_TEXT)
        if not tn.shown then
            local place = { host = "menu", corner = "top-right" }
            tn.textEl = ui.text.create{ id = "tn.text", text = text, place = place, style = { font = "body" } }
            tn.btnEl = ui.button.create{ id = "tn.review", label = S.get("review", lang), place = { host = "menu", corner = "top-right" },
                onClick = function() soon("REVIEW", openRevokedWin) end }
            tn.shown, tn.n, tn.text = true, n, text
            log.info("NOTICE shown n=%d", n)
        else
            if tn.text ~= text then ui.text.set(tn.textEl, text); tn.text = text end
            if tn.n ~= n then tn.n = n; log.info("NOTICE shown n=%d", n) end
        end
    end
    updateNotices = function()
        guard("the notices", function()
            updateMain() -- the INSTALLED badge (<n>), the rows' states and flags
            titleNotice()
            if view:isRevokedOpen() then view:fillRevoked(Catalog.revokedInstalled(cat.revRows or {}, ins.staged)) end
        end)
    end

    -- ---------------------------------------------------------------- the stage and unstage jobs
    -- After a stage or unstage that went through: core's apply helper waits for this game to exit ("already started":
    -- one waits already), and the status again, so the pending count (the banner, RESTART NOW) includes this change.
    local function afterStaged()
        if applyApi then
            local okA, r, why = pcall(applyApi.start)
            local started = okA and r == true
            log.info("APPLY start %s", started and "ok" or Screen.clean(tostring(okA and why or r), 64))
        else
            log.info("APPLY start none (%s has no core.apply)", CORE)
        end
        if mgr.built then refresh() else
            local st = applyStatus()
            if st then session.applyStaged = st.staged end
        end
    end

    -- The message line's text once a change is staged: without RESTART NOW the instruction to restart by hand (the
    -- pending text) takes its place, so a message never covers it.
    local function stagedText(text)
        return restartMode() and text or fmt("bannerQuit")
    end

    -- ---------------------------------------------------------------- v2 story 11: PAUSE MODS / RESUME MODS (the log
    -- keeps its PAUSE / ENABLE tags: a test contract)
    -- A stage (INSTALL, UPDATE, UNINSTALL) while a switch is staged: refused, the message says why. true when refused.
    function pz.refuseStage(tag, id)
        pz.read()
        if not pz.switchStaged() then return false end
        log.info("%s refuse %s reason=switch-staged", tag, Catalog.token(id))
        say(fmt("switchStaged"))
        return true
    end
    -- The mods to pause: every installed row that is on (its mods.txt line or enabled.txt, or any pak not .disabled),
    -- except Nucleus and the Mod Manager (locked), UE4SS's own (never rows) and pause-keep.txt's names. The name is the
    -- folder (a pak-only row: its pak's name), [A-Za-z][A-Za-z0-9_-]{0,63} (the plan's rule; others are left out and
    -- logged), each once without case, at most 256 (the rest logged).
    function pz.names(rows)
        local list, seen, kept = {}, {}, {}
        for _, r in ipairs(rows or {}) do
            local name = r.folder or r.name
            local on = r.state == "on"
            for _, f in ipairs(r.paks or {}) do if type(f) == "string" and not f:lower():find("%.disabled$") then on = true end end
            if r.state ~= "locked" and on and type(name) == "string" and not seen[name:lower()] then
                seen[name:lower()] = true
                if pz.keep[name:lower()] then kept[#kept + 1] = name
                elseif not (#name <= 64 and name:match("^[A-Za-z][A-Za-z0-9_-]*$")) then log.info("PAUSE skip %s (not a plan name)", Screen.clean(name, 64))
                elseif #list < 256 then list[#list + 1] = name
                else log.info("PAUSE skip %s (over 256)", name) end
            end
        end
        return list, kept
    end
    -- The refusals of a switch: true when refused (the message line says why).
    function pz.refused(tag)
        pz.read()
        if pz.switchStaged() then
            log.info("%s refuse switch-staged", tag)
            mgr:setMessage(fmt("switchStaged"))
            return true
        end
        if session.pending > 0 or session.applyStaged ~= "none" or pz.staged == "other" or ins.job then
            log.info("%s refuse restart-first pending=%d staged=%s", tag, session.pending, pz.staged)
            mgr:setMessage(fmt("restartFirst"))
            return true
        end
        return false
    end
    -- A switch's refusal reason from core: the message line and one log line.
    function pz.failed(tag, why)
        local reason = Screen.clean(tostring(why), 64)
        log.info("%s stage refused %s", tag, reason)
        if why == "changes staged" then mgr:setMessage(fmt("restartFirst"))
        elseif why == "switch staged" then mgr:setMessage(fmt("switchStaged"))
        elseif why == "nothing to pause" then mgr:setMessage(fmt("nothingToPause"))
        else mgr:setMessage(fmt("pauseRefused", named(reason))) end
    end
    -- PAUSE MODS (after core's hook): the pause, staged for the next exit; then core's helper waits (afterStaged).
    function pz.disable()
        if not pz.api or pz.refused("PAUSE") then return end
        if pz.paused then pz.enable() return end
        local result = scan()
        local names, kept = pz.names(result.rows)
        if #kept > 0 then log.info("PAUSE keep=%s", table.concat(kept, ",")) end
        if #names == 0 then
            log.info("PAUSE stage n=0 (nothing on)")
            mgr:setMessage(fmt("nothingToPause"))
            return
        end
        local okS, r, why = pcall(pz.api.stage, names)
        if not (okS and type(r) == "table" and math.type(r.mods) == "integer") then pz.failed("PAUSE", okS and why or r) return end
        log.info("PAUSE stage n=%d asked=%d", r.mods, #names)
        afterStaged()
        pz.read()
        mgr:setMessage(stagedText(fmt("pauseStaged", r.mods)))
        if mgr:isOpen() then refresh() end
    end
    -- RESUME MODS (the window's notice slot, the title-screen notice; after core's hook): the inverse, from core's
    -- record.
    function pz.enable()
        if not pz.api or pz.refused("ENABLE") then return end
        if not pz.paused then return end
        local okS, r, why = pcall(pz.api.enable)
        if not (okS and type(r) == "table" and math.type(r.mods) == "integer") then pz.failed("ENABLE", okS and why or r) return end
        log.info("ENABLE stage n=%d missing=%s", r.mods, tostring(math.tointeger(r.missing) or 0))
        afterStaged()
        pz.read()
        mgr:setMessage(stagedText(fmt("resumeStaged", r.mods)))
        if mgr:isOpen() then refresh() end
    end
    mgr.onPause = function() guard("PAUSE MODS", pz.disable) end
    mgr.onEnable = function() guard("RESUME MODS", pz.enable) end
    -- The title-screen notice while paused: one button, top right on core's menu host, "MODS PAUSED (<n>) · RESUME"; a
    -- click opens the window and stages RESUME MODS there (RESTART NOW beside it). Removed once nothing is paused.
    function pz.notice()
        if not (pz.api and pz.paused) then
            if pz.noticeEl then
                if not pcall(ui.button.remove, pz.noticeEl) then pcall(ui.button.setVisible, pz.noticeEl, false) end
                pz.noticeEl, pz.noticeLabel = nil, nil
                log.info("NOTICE paused removed")
            end
            return
        end
        local label = Screen.cut(S.fmt("modsPaused", S.language(), pz.n), Screen.MAX_TEXT)
        if pz.noticeLabel == label then return end
        pz.noticeEl = ui.button.create{ id = "tn.paused", label = label, place = { host = "menu", corner = "top-right" },
            onClick = function() soon("RESUME MODS", function() openMain() pz.enable() end) end }
        pz.noticeLabel = label
        log.info("NOTICE paused shown n=%d", pz.n)
    end

    -- A finished stage (install or update), or a poll chain that gave up: error.
    local function installDone(res)
        local kind = ins.kind or "install"
        ins.job = nil
        mgr:setInstalling(false)
        local outcome = Catalog.token(type(res.outcome) == "string" and res.outcome or "error")
        local p = type(res.payload) == "table" and res.payload or {}
        local owners = type(p.owners) == "table" and p.owners or {}
        log.info("%s done outcome=%s txn=%s owners=%d ops=%s", TAG[kind], outcome, Catalog.token(p.txn), #owners, math.type(p.ops) == "integer" and tostring(p.ops) or "-")
        if outcome ~= "ok" then
            if type(res.message) == "string" and res.message ~= "" then log.info("%s message %s: %s", TAG[kind], outcome, Catalog.clean(res.message, 200)) end
            if kind == "update" then say(outcome == "error" and fmt("updateFailed") or fmt("updateRefused", whyText(outcome)))
            else say(outcome == "error" and fmt("installFailed") or fmt("installRefused", whyText(outcome))) end
            return
        end
        for _, o in ipairs(owners) do
            local id = type(o) == "table" and type(o.id) == "string" and o.id or nil
            if id then
                ins.staged[id] = ins.from and ins.from[id] or true
                local r = rowOfCat(id, ins.from and ins.from[id])
                ins.info[id] = { name = r and r.name or id, deps = r and r.offered and r.offered.deps or {} }
            end
        end
        afterStaged()
        if ins.many then say(stagedText(fmt("updateAllOnRestart", ins.many))) -- v2 story 13: UPDATE ALL
        else say(stagedText(fmt(kind == "update" and "updatesOnRestart" or "installsOnRestart", ins.name or "-"))) end
        updateNotices()
    end

    -- A finished unstage (uninstall), or a poll chain that gave up: error.
    local function uninstallDone(res)
        ins.job = nil
        mgr:setInstalling(false)
        local outcome = Catalog.token(type(res.outcome) == "string" and res.outcome or "error")
        local p = type(res.payload) == "table" and res.payload or {}
        local owners = type(p.owners) == "table" and p.owners or {}
        local files, kept = 0, 0
        for _, o in ipairs(owners) do
            if type(o) == "table" then
                if math.type(o.files) == "integer" and o.files >= 0 then files = files + o.files end
                if math.type(o.kept) == "integer" and o.kept >= 0 then kept = kept + o.kept end
            end
        end
        log.info("UNINSTALL done outcome=%s txn=%s files=%d kept=%d", outcome, Catalog.token(p.txn), files, kept)
        if outcome ~= "ok" then
            if type(res.message) == "string" and res.message ~= "" then log.info("UNINSTALL message %s: %s", outcome, Catalog.clean(res.message, 200)) end
            say(outcome == "error" and fmt("uninstallFailed") or fmt("uninstallRefused", whyText(outcome)))
            return
        end
        local ids = { ins.target }
        for _, o in ipairs(owners) do if type(o) == "table" and type(o.id) == "string" then ids[#ids + 1] = o.id end end
        for _, id in ipairs(ids) do
            local src
            for _, r in ipairs(view.data or {}) do if r.id == id then src = r.source break end end
            ins.staged[id] = src ~= "?" and src or true
            ins.info[id] = { name = ins.name or id, deps = {}, removal = true }
        end
        afterStaged()
        say(stagedText(fmt("removedOnRestart", ins.name or "-")))
        updateNotices()
    end
    local function jobDone(res)
        if ins.kind == "uninstall" then uninstallDone(res) else installDone(res) end
        iconPump() -- v2 story 12: the icons go on after a stage or unstage
    end

    local jobPoll
    local function jobLater()
        if type(ExecuteInGameThreadWithDelay) == "function" and pcall(ExecuteInGameThreadWithDelay, POLL_MS, jobPoll) then return end
        jobDone({ outcome = "error", message = "the game thread can't be scheduled" })
    end
    jobPoll = function()
        local okG = guard("the " .. (ins.kind or "install") .. " poll", function()
            local job = ins.job
            if not job then return end
            ins.polls = ins.polls + 1
            local okP, st, res = pcall(catalogApi.poll, job)
            if not okP then
                warnOnce("install-poll", "core.catalog.poll failed: %s", Catalog.clean(tostring(st), 200))
                jobDone({ outcome = "error", message = "poll failed" })
                return
            end
            if st == "done" and type(res) == "table" then jobDone(res) return end
            if st == nil then jobDone({ outcome = "error", message = Catalog.clean(tostring(res), 200) }) return end
            if ins.polls >= MAX_POLLS then jobDone({ outcome = "error", message = "no answer in 10 minutes" }) return end
            jobLater()
        end)
        if not okG and ins.job then pcall(jobDone, { outcome = "error", message = "the poll faulted" }) end
    end

    -- ---------------------------------------------------------------- INSTALL and UPDATE
    -- INSTALL or UPDATE on a row, in Details or in the revoked window (after core's hook): the install set, then the
    -- confirm, or why not.
    local function onInstall(id, catalog)
        if not stageApi then return end
        if ins.job then say(fmt("busy")) return end -- a stage job runs: the row's button stays enabled, so say why not
        if pz.refuseStage("INSTALL", id) then return end -- v2 story 11: a switch is staged
        local row = rowOfCat(id, catalog)
        local kind = Catalog.action(row, ins.staged) -- staged meanwhile, or the catalog changed: nothing
        if not kind then return end
        local tag = TAG[kind]
        local set, why, info = installSet({ { id = id, catalog = row.catalog or Cats.OFFICIAL } })
        if not set then
            log.info("%s refuse %s reason=%s", tag, id, Catalog.token(why))
            info = info or {}
            if why == "unsatisfiable" and info.dep then
                say(fmt(kind == "update" and "cantUpdateNeeds" or "cantInstallNeeds", named(info.name), named(info.dep), Catalog.clean(info.need or "", 64)))
            else
                say(fmt(kind == "update" and "cantUpdate" or "cantInstall", named(info.name or id), whyText(why)))
            end
            return
        end
        local target = set[#set]
        local also, bytes = {}, 0
        for i, e in ipairs(set) do
            bytes = bytes + (e.size or 0)
            if i < #set then
                also[#also + 1] = e.flag == "update" and fmt("alsoUpdate", named(e.name), Catalog.clean(e.version, 64), Catalog.clean(e.from or "-", 64))
                    or fmt("alsoNew", named(e.name), Catalog.clean(e.version, 64))
            end
        end
        local more = #also > Browse.INSTALL_LINES and #also - Browse.INSTALL_LINES or nil
        while #also > Browse.INSTALL_LINES do table.remove(also) end
        local size = Catalog.sizeText(bytes)
        local note
        for _, e in ipairs(set) do -- game update V8.3.6 story 4: a version made for another game build
            if e.unverified then
                note = fmt("installUnverified", named(e.name), Catalog.clean(e.gameVersion or "?", Catalog.MAX_FIELD))
                break
            end
        end
        -- catalogs by URL (ticket 10): a mod from an added catalog names it, always in quotes
        local from
        if target.catalog ~= Cats.OFFICIAL then
            local catalogName = target.catalog
            for _, c in ipairs(cat.specs or {}) do if c.id == target.catalog then catalogName = c.name break end end
            from = fmt("fromAddedCatalog", Catalog.clean(catalogName, Catalog.MAX_NAME))
        end
        local a = { kind = kind, id = id, name = named(target.name), set = set, n = nextAsk() }
        log.info("%s ask %s set=%s", tag, id, setLog(set))
        local title = kind == "update"
            and fmt("updateTitle", named(target.name), Catalog.clean(row.installedVersion ~= "" and row.installedVersion or "-", 64), Catalog.clean(target.version, 64))
            or fmt("installTitle", named(target.name), Catalog.clean(target.version, 64))
        browse.lang = view.lang
        local okO, errO = browse:openInstall{ title = title, from = from, also = also, more = more, note = note, size = fmt("downloadSize", fmt(size.key, size.n)),
            okLabel = S.get(kind == "update" and "update" or "install", view.lang), ask = a.n, screen = confirmOver() }
        if not okO then noConfirm(tag, errO) return end
        ins.ask = a
    end
    mgr.onInstall = onInstall
    -- v2 story 13: UPDATE ALL (manager.lua chose the ids and logged UPDATEALL; after core's hook): one confirm
    -- listing every update and every missing or too old dependency of them (core.catalog.resolve), then the same
    -- confirm and stage job as UPDATE. Refused while a catalog job runs (CATALOG BUSY) or a switch is staged.
    mgr.onUpdateAll = function(ids)
        if not stageApi or type(ids) ~= "table" or #ids == 0 then return end
        if ins.job or cat.job or adds:busy() then log.info("UPDATEALL refuse busy") say(fmt("busy")) return end
        if pz.refuseStage("UPDATEALL", ids[1]) then return end
        local targets = {}
        for _, id in ipairs(ids) do
            local r = rowOfCat(id)
            targets[#targets + 1] = { id = id, catalog = r and r.catalog or Cats.OFFICIAL }
        end
        local set, why, info = installSet(targets)
        if not set then
            log.info("UPDATEALL refuse reason=%s", Catalog.token(why))
            info = info or {}
            if why == "unsatisfiable" and info.dep then say(fmt("cantUpdateNeeds", named(info.name), named(info.dep), Catalog.clean(info.need or "", 64)))
            else say(fmt("cantUpdate", named(info.name or "-"), whyText(why))) end
            return
        end
        local also, bytes = {}, 0
        for _, e in ipairs(set) do
            bytes = bytes + (e.size or 0)
            also[#also + 1] = e.flag == "update" and fmt("alsoUpdate", named(e.name), Catalog.clean(e.version, 64), Catalog.clean(e.from or "-", 64))
                or fmt("alsoNew", named(e.name), Catalog.clean(e.version, 64))
        end
        local more = #also > Browse.INSTALL_LINES and #also - Browse.INSTALL_LINES or nil
        while #also > Browse.INSTALL_LINES do table.remove(also) end
        local size = Catalog.sizeText(bytes)
        local a = { kind = "update", id = ids[1], name = fmt("countAll", #ids), set = set, many = #ids, n = nextAsk() }
        log.info("UPDATE ask all n=%d set=%s", #ids, setLog(set))
        browse.lang = view.lang
        local okO, errO = browse:openInstall{ title = fmt("updateAllTitle", #ids), also = also, more = more, size = fmt("downloadSize", fmt(size.key, size.n)),
            okLabel = S.get("update", view.lang), ask = a.n, screen = confirmOver() }
        if not okO then noConfirm("UPDATEALL", errO) return end
        ins.ask = a
    end
    -- v2 story 12: the icons held back while a confirm asked go on (soon: after the confirm's action took its turn).
    local function iconsAfterConfirm()
        if iconPump then soon("the icons", iconPump) end
    end
    -- Any other close of the confirm (CANCEL, B or Escape, a click outside, the menu lost): nothing is staged.
    browse.onInstallCancel = function(ask)
        local a = ins.ask
        if a and a.n == ask then
            ins.ask = nil
            log.info("%s cancel %s", TAG[a.kind], a.id)
        end
        iconsAfterConfirm()
    end
    browse.onUninstallCancel = function(ask)
        local a = unAsk
        if a and a.n == ask then
            unAsk = nil
            log.info("UNINSTALL cancel %s", a.id)
        end
        iconsAfterConfirm()
    end
    -- The confirm's INSTALL or UPDATE (after core's hook): the stage job, polled from the game thread.
    browse.onInstallConfirm = function(ask)
        local a = ins.ask
        if not a or a.n ~= ask then return end
        ins.ask = nil
        iconsAfterConfirm()
        if ins.job then say(fmt("busy")) return end
        if not stageApi then return end
        afterIcon(a.kind, function() -- v2 story 12: after a running icon job
        if ins.job then say(fmt("busy")) return end
        local tag = TAG[a.kind]
        local list = {}
        local from = {}
        for _, e in ipairs(a.set) do
            local c = e.catalog ~= Cats.OFFICIAL and e.catalog or nil
            list[#list + 1] = { id = e.id, version = e.version, catalog = c }
            from[e.id] = e.catalog
        end
        ins.from = from
        local okS, job, why = pcall(stageApi, list)
        if okS and math.type(job) == "integer" then
            ins.job, ins.polls, ins.name, ins.kind, ins.many = job, 0, a.name, a.kind, a.many
            log.info("%s stage job=%d", tag, job)
            mgr:setInstalling(true)
            say(fmt("downloading", a.name))
            jobLater()
            return
        end
        local reason = Catalog.clean(tostring(okS and why or job), 64)
        log.info("%s stage job=%s", tag, reason ~= "" and reason or "-")
        local upd = a.kind == "update"
        if okS and why == "busy" then say(fmt("busy"))
        elseif not okS or reason:find("^error") then say(fmt(upd and "updateFailed" or "installFailed"))
        else say(fmt(upd and "updateRefused" or "installRefused", whyText(reason))) end
        iconPump()
        end)
    end

    -- ---------------------------------------------------------------- UNINSTALL
    -- At most MAX_NEEDED_BY names, then AND <n> MORE.
    local function neededBy(names)
        local shown = {}
        for i = 1, math.min(#names, MAX_NEEDED_BY) do shown[i] = named(names[i]) end
        local text = table.concat(shown, ", ")
        if #names > MAX_NEEDED_BY then text = fmt("andMoreNames", text, #names - MAX_NEEDED_BY) end
        return text
    end
    -- UNINSTALL in Details or in the revoked window (after core's hook): refused while an installed or staged mod needs
    -- it (no confirm), else the confirm.
    local function onUninstall(id, catalog)
        if ins.job or not unstageApi then return end
        if pz.refuseStage("UNINSTALL", id) then return end -- v2 story 11: a switch is staged
        local row = rowOfCat(id, catalog)
        if not Catalog.canUninstall(row, ins.staged) then return end -- Nucleus, the Mod Manager, not installed, staged
        local fs, paths = gameFs()
        local installed = fs and scan(fs, paths).rows or {}
        local names, ids = Catalog.dependents(installed, ins.info, id)
        if #names > 0 then
            local idLog, bytes = {}, 0
            for _, d in ipairs(ids) do
                if bytes + #d + 1 > MAX_SET_LOG then idLog[#idLog + 1] = "..." break end
                idLog[#idLog + 1] = d
                bytes = bytes + #d + 1
            end
            log.info("UNINSTALL refuse %s needed-by=%s", id, table.concat(idLog, ","))
            say(fmt("cantUninstall", named(row.name), neededBy(names)))
            return
        end
        local a = { id = id, version = row.installedVersion, name = named(row.name), n = nextAsk() }
        log.info("UNINSTALL ask %s", id)
        browse.lang = view.lang
        local okO, errO = browse:openUninstall{ title = fmt("uninstallTitle", a.name, Catalog.clean(row.installedVersion, 64)), ask = a.n,
            screen = confirmOver() }
        if not okO then noConfirm("UNINSTALL", errO) return end
        unAsk = a
    end
    mgr.onUninstall = onUninstall
    -- The confirm's UNINSTALL (after core's hook): the unstage job, polled from the game thread.
    browse.onUninstallConfirm = function(ask)
        local a = unAsk
        if not a or a.n ~= ask then return end
        unAsk = nil
        iconsAfterConfirm()
        if ins.job then say(fmt("busy")) return end
        if not unstageApi then return end
        afterIcon("uninstall", function() -- v2 story 12: after a running icon job
        if ins.job then say(fmt("busy")) return end
        local okS, job, why = pcall(unstageApi, a.id, a.version)
        if okS and math.type(job) == "integer" then
            ins.job, ins.polls, ins.name, ins.kind, ins.target = job, 0, a.name, "uninstall", a.id
            log.info("UNINSTALL stage job=%d", job)
            mgr:setInstalling(true)
            say(fmt("removing", a.name))
            jobLater()
            return
        end
        local reason = Catalog.clean(tostring(okS and why or job), 64)
        log.info("UNINSTALL stage job=%s", reason ~= "" and reason or "-")
        if okS and why == "busy" then say(fmt("busy"))
        elseif not okS or reason:find("^error") then say(fmt("uninstallFailed"))
        else say(fmt("uninstallRefused", whyText(reason))) end
        iconPump()
        end)
    end

    -- The main window's notice line and the revoked window's buttons (core calls them inside its hook: after it).
    mgr.onRevoked = function() openRevokedWin() end -- DETAILS on a revoked row (after core's hook)
    view.onRevokedUpdate = function(id) soon("UPDATE TO", function() onInstall(id) end) end
    view.onRevokedUninstall = function(id) soon("UNINSTALL", function() onUninstall(id) end) end

    local okIW, errIW = pcall(ui.screen.watch, function(_, info)
        if type(info) == "table" and info.event ~= "opened" and info.id == "revoked" then
            log.info("REVIEW closed (%s)", tostring(info.reason or info.event)) -- LATER: nothing staged
        end
    end)
    if not okIW then warnOnce("watch-revoked", "the revoked window can't be watched: %s", tostring(errIW):match("^[^\n]*")) end
    if catalogApi and not stageApi then warnOnce("no-stage", "%s has no core.catalog.stage: the window has no INSTALL", CORE) end
    if catalogApi and not unstageApi then warnOnce("no-unstage", "%s has no core.catalog.unstage: the window has no UNINSTALL", CORE) end
    if catalogApi then
        startRefresh()
    else
        warnOnce("no-catalog", "%s has no core.catalog: the main window's BROWSE tab is disabled", CORE)
    end

    -- UI design system story 30: the window opens on the next game-thread tick (soon), never inside the click. The
    -- click arrives inside a native hook on CommonButtonBase:HandleButtonClicked; core's own Lua hooks the same function
    -- (its lobby buttons), and UE4SS runs every hook of one mod on that mod's one hook thread, where a native pre-hook's
    -- return value waits until its post-hook. A channel call made meanwhile reaches core's channel hook on that same
    -- thread, and UE4SS's script hook takes the reply from stack index 1, which holds the waiting value: a nil there
    -- loses the reply (bp-default, the open's first settings-get in story 30's VM runs). Outside the hook the thread
    -- holds nothing.
    local okE, err = pcall(ui.menu.entry, { id = ENTRY, label = S.byLanguage("manage"), style = "options",
        onClick = function() soon("the Mod Manager window", openMain) end })
    if not okE then
        log.error("could not add the menu entry: %s. %s will not run.", tostring(err):match("^[^\n]*"), ME)
        return
    end
    log.info("READY entry=%s need=%s", ENTRY, NEED)
    guard("the paused notice", pz.notice) -- v2 story 11
end

client.connect{
    mod = ME, need = NEED,
    onReady = function(core)
        local okR, err = pcall(start, core)
        if not okR then print(("[%s] ERROR start failed: %s\n"):format(ME, tostring(err))) end
    end,
    -- connect has already logged the one line naming the cause (exactly one [ModManager] line). Nothing to add.
    onFail = function() end,
}
