-- Mod Manager v2 story 9 (layout D): the one window, id "main". Three tabs (INSTALLED, BROWSE, UPDATES), one list row
-- per mod with exactly one button, and a details panel that follows the focused row. Through core.ui only (Nucleus >=
-- 0.28.0: list onFocus and side, window actions, core.ui.focus, a button's selected look, text minWidth and align, a
-- vertical panel in a row). Rows (rows.lua) decides what each tab lists, the row's action and its state.
--
--   local m = Manager.new(ui, strings)
--   m:open(data, lang, size)   opens the window (or brings it back): INSTALLED, filters reset, the panel as the session
--                              left it (shown at first); size as screen.lua's (layout units)
--   m:update(data)             new data into the open window
--   m:isOpen() -> boolean
--   m:switchTab(tab)           "installed" | "browse" | "updates" (a hidden tab: nothing)
--   m:setMessage(text | nil)   the message line (bottom right)
--   m:setPending(count)        QUIT GAME and the banner while count > 0; m:setRestartable(on) RESTART NOW beside them
--   m:setInstalling(on)        while a stage or unstage runs, the panel's INSTALL / UPDATE / UNINSTALL are disabled
--   m:togglePanel()            X: the details panel hidden (the list wider) or shown again
--   m:refreshIcons()           v2 story 12: the rows' and the panel's tile or icon again (an icon became ready)
--   m.tab, m.shown, m.matched, m.total, m.filters, m.panelShown, m.panelKey   the window's state now
-- data = { inv = <inventory rows>, cat = <Catalog.model rows>, rev = <revoked rows>, state = "checking" | "ok" | "copy" |
--          "unavailable" | "refused" | "error" | "none", outcome, buildKnown, indexIssued, revokedIssued, now,
--          pending = { [id] = true }, catalog = <boolean: core.catalog exists>, canUninstall = <boolean>,
--          images = <boolean: core has ui.image.file and ui.image.status>, iconReady = { [sha256] = true } }
-- v2 story 12: a row or the panel shows the item's icon ({ cache = <sha256> }, 56 units) in place of its letter tile when
-- the sha is ready (core fetched it this session), images is true and the sha has not failed: image.status is read
-- after the source is set and once more about 600 ms later while it says pending; "failed" marks the sha bad for the
-- session (m.iconBad) and every element showing it goes back to the letter tile. Logs ICON show <row|panel> <id>
-- as=<icon|letter> and ICON failed <id> <reason>, only on change and for at most MAX_ICON_LOGS ids.
-- v2 story 11: data.pauseOn (core.pause exists), data.isPaused (the pause record exists) and data.paused (the paused
-- names, rows.lua): the footer's DISABLE MODS (ENABLE MODS while paused; onPause() / onEnable()), the paused banner pb
-- (pb.t and its ENABLE MODS pb.en, onEnable()) while paused, a paused row's state PAUSED and its TURN ON disabled.
-- Callbacks the caller sets (each runs after core's hook, through defer): onInstall(id) (INSTALL or UPDATE),
-- onUninstall(id), onConfigure(invKey), onToggle(invKey), onRevoked(id) (DETAILS on a revoked row: the revoked window),
-- onRefresh(), onQuit(), onRestart(), onBeforeTab(tab) -> data | nil (before a switch fills), onTab(tab) (after it), onFilled(tab, shown, matched, total, all) (after
-- every fill), onDetails(item, lines) (DETAILS showed the panel); defer(what, fn); after(ms, what, fn) (v2 story 12: fn
-- about ms later; defer when unset); log(fmt, ...) (INFO lines).
--
-- Layout (reference/mod-manager-layout-d.html, in core's game look):
--   top-left:     the title; the tab row (tab.installed, tab.browse, tab.updates; the current one selected); the
--                 filter row (the search box q, CATEGORY f.cat, SCOPE f.scope, FOR f.for on BROWSE only); the age line and
--                 the status line (story 4's, BROWSE and UPDATES); the list.
--   top-right:    the details panel dp, the list's side panel (Right from a row's button, Left back).
--   bottom-right: the message line, the banner, the paused banner, the footer row (REFRESH on BROWSE and UPDATES,
--                 DISABLE / ENABLE MODS, RESTART NOW, QUIT GAME),
--                 the prompt row (A, X, Y, LB/RB, B with captions, then <shown> OF <total> MODS). BACK is core's.
--   row m<n>:     a letter tile m<n>.ic or the icon m<n>.im (v2 story 12; exactly one shows), a vertical panel m<n>.tx (m<n>.nm name and version, m<n>.ds description,
--                 m<n>.sub state and primary category), the warning image m<n>.w, the one button m<n>.act.
-- Rows are made as first needed and hidden past the count, never removed. Every click is addressed by the item's key
-- at the click; when the list changed meanwhile, nothing runs and the message reads MOD LIST CHANGED.
local Screen = require("screen")
local Catalog = require("catalog")
local Rows = require("rows")
local SV = require(("Nucleus"):lower() .. ".semver") -- core's pure semver module (its name: catalog.lua's CORE)

local Manager = {}
Manager.__index = Manager

Manager.ICON = Screen.ICON
Manager.TILE = 56             -- the letter tile's minimum width
Manager.GLYPH = 28            -- a prompt glyph's minimum width
Manager.PANEL_W = 520         -- the panel title's minimum width: it fixes the panel's width
Manager.SEARCH_W = 360
-- Layout budget (layout units; the card's chrome and BACK are core's): RESERVE_H is the height of everything in the
-- card but the list (title, tabs, filters, age and status lines, the bottom-right stack, gaps); RESERVE_W the width
-- left of and around the list; PANEL_RESERVE the list's width given to the details panel while it shows.
Manager.RESERVE_H = 640
Manager.RESERVE_W = 480
Manager.PANEL_RESERVE = 600
Manager.LIST_MIN = { w = 400, h = 200 }
Manager.MAX_ROWS = 250        -- core's list holds 256 children
Manager.DESC_LINES, Manager.DESC_WIDTH = 5, 60
Manager.DEP_LINES = 4
-- The panel's text widths have no maximum (core sizes a text to its content), so its lines are cut in characters: a
-- 64-character name in the heading font made the card wider than a 1280x720 viewport (VM layout run 1).
Manager.PANEL_TITLE_CHARS, Manager.PANEL_LINE_CHARS = 30, 72
Manager.STATUS_LINES = 3
Manager.MAX_LOG_ROWS = 250
Manager.ICON_PX = 56          -- v2 story 12: a row's and the panel's icon, the tile's size
Manager.ICON_RECHECK_MS = 600 -- v2 story 12: image.status read again once while pending
Manager.MAX_ICON_LOGS = 512   -- v2 story 12: distinct (where, id) pairs whose ICON show line is logged
Manager.GLYPHS = {            -- the prompt's glyphs and their colours (linear RGB)
    { id = "a", key = "padA", caption = nil, colour = { r = 0.11, g = 0.52, b = 0.07, a = 1 } },
    { id = "x", key = "padX", caption = nil, colour = { r = 0.04, g = 0.27, b = 0.69, a = 1 } },
    { id = "y", key = "padY", caption = "filters", colour = { r = 0.80, g = 0.57, b = 0.07, a = 1 } },
    { id = "lb", key = "padLbRb", caption = "tabs", colour = { r = 0.15, g = 0.17, b = 0.19, a = 1 } },
    { id = "b", key = "padB", caption = "back", colour = { r = 0.69, g = 0.09, b = 0.08, a = 1 } },
}
local ACT_KEY = { install = "install", update = "update", configure = "configure", details = "details" }
local STATE_KEY = { pending = "pendingRestart", paused = "paused", revoked = "stRevoked", off = "stOff", installed = "stInstalled",
    available = "stAvailable", ["other-build"] = "stOtherBuild", conflict = "stConflict" }
local TAB_KEY = { installed = "tabInstalled", browse = "tabBrowse", updates = "tabUpdates" }
local cut = Screen.cut

function Manager.new(ui, strings)
    return setmetatable({ ui = ui, S = strings, lang = "en", tab = "installed", made = 0, cells = {}, shown = {}, matched = 0,
        total = 0, filters = { q = "", ["for"] = "game" }, panelShown = true, panelKey = nil,
        d = { inv = {}, cat = {}, rev = {}, state = "none", pending = {} }, message = nil, pending = 0, restartable = false,
        installing = false, texts = {}, vis = {}, logged = {}, iconBad = {}, iconLogged = {}, nIconLogged = 0 }, Manager)
end

function Manager:str(key) return self.S.get(key, self.lang) end
function Manager:fmt(key, ...)
    if self.S.fmt then return self.S.fmt(key, self.lang, ...) end
    local ok, s = pcall(string.format, self:str(key), ...)
    return ok and s or self:str(key)
end
local function later(self, what, fn)
    if self.defer then self.defer(what, fn) else fn() end
end
local function info(self, fmt, ...) if self.log then self.log(fmt, ...) end end
local function after(self, ms, what, fn)
    if self.after then self.after(ms, what, fn) else later(self, what, fn) end
end

-- Text and visibility, only when they changed.
function Manager:setText(key, h, text)
    text = cut(text or "", Screen.MAX_TEXT)
    if self.texts[key] ~= text then self.ui.text.set(h, text); self.texts[key] = text end
end
function Manager:show(kind, key, h, on)
    if self.vis[key] ~= on then self.ui[kind].setVisible(h, on); self.vis[key] = on end
end

-- ---------------------------------------------------------------- sizes
function Manager.listSize(size, panel)
    size = size or { w = 1920, h = 1080 }
    local w = size.w - Manager.RESERVE_W - (panel and Manager.PANEL_RESERVE or 0)
    return { w = math.max(Manager.LIST_MIN.w, w), h = math.max(Manager.LIST_MIN.h, size.h - Manager.RESERVE_H) }
end

-- The list, again with the same id: its size follows the layout size and the panel (core updates it in place).
function Manager:makeList()
    local ls = Manager.listSize(self.size, self.panelShown)
    self.listSz = ls
    self.list = self.ui.list.create{ id = "list", size = ls, place = { screen = self.win, corner = "top-left", gap = "normal" },
        onFocus = function(_, row) self:onRowFocus(row) end, side = self.dp }
end

-- ---------------------------------------------------------------- the window, once
function Manager:options(kind)
    local o = { self:str("all") }
    if kind == "cat" then for _, c in ipairs(Catalog.CATEGORIES) do o[#o + 1] = self:str("cat." .. c) end
    elseif kind == "scope" then for _, s in ipairs(Catalog.SCOPES) do o[#o + 1] = self:str("scope" .. Screen.SCOPE_KEY[s]) end
    else o = { self:str("forGame"), self:str("forReady"), self:str("forAll") } end
    return o
end

function Manager:build(size)
    local ui = self.ui
    local win = self.win
    self.size = { w = size.w, h = size.h }
    local function tl() return { screen = win, corner = "top-left", gap = "normal" } end
    self.title = ui.text.create{ id = "title", text = self:str("title"), place = tl(), style = { font = "title" } }
    -- the tabs
    local tabs = ui.row.create{ id = "tabs", place = tl() }
    self.tabRow = tabs
    self.tabSpec, self.tabBtn, self.tabSel = {}, {}, {}
    for _, t in ipairs(Rows.TABS) do
        local spec = { id = "tab." .. t, label = self:str(TAB_KEY[t]), place = { row = tabs }, selected = t == self.tab,
            onClick = function() later(self, "the " .. t .. " tab", function() self:switchTab(t, true) end) end }
        self.tabSpec[t], self.tabBtn[t], self.tabSel[t] = spec, ui.button.create(spec), t == self.tab
    end
    -- the filters, one row
    local flt = ui.row.create{ id = "flt", place = tl() }
    self.fltRow = flt
    self.qSpec = { id = "q", text = "", hint = self:str("searchHint"), width = Manager.SEARCH_W, maxChars = Catalog.MAX_QUERY,
        place = { row = flt }, tooltip = self:str("searchTip"),
        onChange = function(_, text) self:onSearch(text, false) end, onCommit = function(_, text) self:onSearch(text, true) end }
    self.q = ui.textbox.create(self.qSpec)
    self.qLang = self.lang
    self.fl = {}
    local function choice(k, labelKey)
        self.fl[k] = ui.text.create{ id = "f." .. k .. ".l", text = self:str(labelKey), place = { row = flt }, style = { font = "body" } }
        return ui.choice.create{ id = "f." .. k, options = self:options(k), selected = 1, place = { row = flt },
            onChange = function(_, i) self:onChoice(k, i) end }
    end
    self.cat = choice("cat", "category")
    self.scope = choice("scope", "scopeFilter")
    self.forC = choice("for", "forFilter")
    self.age = ui.text.create{ id = "age", text = "", place = tl(), style = { font = "small" } }
    self.status = ui.text.create{ id = "status", text = "", place = tl(), style = { font = "body" } }
    self.vis.age, self.vis.status = true, true
    self:show("text", "age", self.age, false)
    self:show("text", "status", self.status, false)
    -- the details panel (before the list: the list names it as its side panel)
    self:buildPanel()
    self:makeList()
    -- the bottom-right stack, from the bottom up: the prompt, the footer buttons, the banner, the message line
    local function br() return { screen = win, corner = "bottom-right", gap = "normal" } end
    local pr = ui.row.create{ id = "prompt", place = br() }
    self.glyph, self.glyphTile = {}, {}
    for _, g in ipairs(Manager.GLYPHS) do
        self.glyphTile[g.id] = ui.text.create{ id = "pr." .. g.id, text = self:str(g.key), place = { row = pr },
            style = { font = "small", minWidth = Manager.GLYPH, align = "center", background = g.colour, padding = "tight" } }
        self.glyph[g.id] = ui.text.create{ id = "pr." .. g.id .. ".t", text = g.caption and self:str(g.caption) or "", place = { row = pr },
            style = { font = "small" } }
    end
    self.count = ui.text.create{ id = "pr.count", text = "", place = { row = pr }, style = { font = "small" } }
    local foot = ui.row.create{ id = "foot", place = br() }
    self.footRow = foot
    local function fb(id, key, fn) return { id = id, label = self:str(key), place = { row = foot }, onClick = function() later(self, self:str(key), fn) end } end
    self.refreshSpec = fb("refresh", "refresh", function() if self.onRefresh then self.onRefresh() end end)
    self.restartSpec = fb("restart", "restart", function() if self.onRestart then self.onRestart() end end)
    self.quitSpec = fb("quit", "quit", function() if self.onQuit then self.onQuit() end end)
    -- v2 story 11: DISABLE MODS (ENABLE MODS while paused), with core.pause
    self.pauseSpec = fb("pause", "disableMods", function()
        if self.d.isPaused then
            if self.onEnable then self.onEnable() end
        elseif self.onPause then self.onPause() end
    end)
    self.refreshBtn = ui.button.create(self.refreshSpec)
    self.pauseBtn = ui.button.create(self.pauseSpec)
    self.restartBtn = ui.button.create(self.restartSpec)
    self.quitBtn = ui.button.create(self.quitSpec)
    self.vis.refresh, self.vis.pause, self.vis.restart, self.vis.quit, self.vis.foot = true, true, true, true, true
    -- v2 story 11: the paused banner (while the pause record exists) with its own ENABLE MODS
    local pb = ui.row.create{ id = "pb", place = br() }
    self.pbRow = pb
    self.pbText = ui.text.create{ id = "pb.t", text = self:str("pausedBanner"), place = { row = pb }, style = { font = "body" } }
    self.pbSpec = { id = "pb.en", label = self:str("enableMods"), place = { row = pb },
        onClick = function() later(self, self:str("enableMods"), function() if self.onEnable then self.onEnable() end end) end }
    self.pbBtn = ui.button.create(self.pbSpec)
    self.vis.pb = true
    self:show("row", "pb", self.pbRow, false)
    self.banner = ui.text.create{ id = "banner", text = self:str("banner"), place = br(), style = { font = "body" } }
    self.msg = ui.text.create{ id = "msg", text = "", place = br(), style = { font = "body" } }
    self.vis.banner, self.vis.msg = true, true
    self:show("text", "banner", self.banner, false)
    self:show("text", "msg", self.msg, false)
end

-- The details panel's elements (once): title, version line, description lines, CATEGORY, WHO NEEDS IT, NEEDS lines,
-- SOURCE, status lines, the actions row, and NO MOD SELECTED.
function Manager:buildPanel()
    local ui = self.ui
    self.dp = ui.panel.create{ id = "dp", place = { screen = self.win, corner = "top-right", gap = "normal" }, layout = "vertical" }
    local function at() return { panel = self.dp } end
    local function body(id, font) self.vis[id] = true return ui.text.create{ id = id, text = "", place = at(), style = { font = font or "body" } } end
    local p = { desc = {}, needs = {}, st = {} }
    -- v2 story 12: the mod's letter tile or its icon, above the title (exactly one shows while a mod is selected), in
    -- a row of their own so they keep their size (a vertical panel stretches its children across its width)
    p.hd = ui.row.create{ id = "dp.hd", place = at() }
    self.vis["dp.hd"] = true
    p.tileSpec = { id = "dp.tile", text = "?", place = { row = p.hd }, style = { font = "heading", minWidth = Manager.TILE, align = "center", background = Rows.PALETTE[1] } }
    p.tile = ui.text.create(p.tileSpec)
    p.tileColour, p.tileLetter = 1, "?"
    self.vis["dp.tile"] = true
    p.imSpec = { id = "dp.im", place = { row = p.hd }, size = Manager.ICON_PX }
    p.im = ui.image.create(p.imSpec)
    self.vis["dp.im"] = true
    self:show("image", "dp.im", p.im, false)
    p.title = ui.text.create{ id = "dp.title", text = "", place = at(), style = { font = "heading", minWidth = Manager.PANEL_W } }
    p.ver = body("dp.ver", "small")
    for k = 1, Manager.DESC_LINES do p.desc[k] = body("dp.d" .. k) end
    p.cat = body("dp.cat")
    p.who = body("dp.who")
    for k = 1, Manager.DEP_LINES do p.needs[k] = body("dp.n" .. k) end
    p.more = body("dp.nmore")
    p.src = body("dp.src")
    for k = 1, Manager.STATUS_LINES do p.st[k] = body("dp.st" .. k) end
    p.acts = ui.row.create{ id = "dp.acts", place = at() }
    self.vis["dp.acts"] = true
    local function act(id, key, fn)
        local spec = { id = id, label = self:str(key), place = { row = p.acts }, onClick = function()
            local k0 = self.panelKey -- the panel's mod at the click
            later(self, self:str(key), function()
                local it = self:itemOf(k0)
                if not it then self:setMessage(self:str("modListChanged")) return end
                fn(it)
            end)
        end }
        self.vis[id] = true
        return spec, ui.button.create(spec)
    end
    p.instSpec, p.inst = act("dp.inst", "install", function(it)
        info(self, "ACTION %s %s", Catalog.action(it.cat, self.d.pending) or "install", Catalog.token(it.logId))
        if self.onInstall and it.id then self.onInstall(it.id) end
    end)
    p.cfgSpec, p.cfg = act("dp.cfg", "configure", function(it)
        info(self, "ACTION configure %s", Catalog.token(it.logId))
        if self.onConfigure and it.inv then self.onConfigure(it.inv.key) end
    end)
    p.togSpec, p.tog = act("dp.tog", "turnOff", function(it)
        info(self, "ACTION toggle %s", Catalog.token(it.logId))
        if self.onToggle and it.inv then self.onToggle(it.inv.key) end
    end)
    p.unSpec, p.un = act("dp.un", "uninstall", function(it)
        info(self, "ACTION uninstall %s", Catalog.token(it.logId))
        if self.onUninstall and it.id then self.onUninstall(it.id) end
    end)
    p.none = ui.text.create{ id = "dp.none", text = self:str("noModSelected"), place = at(), style = { font = "body" } }
    self.vis["dp.none"] = true
    p.enabled = { inst = true, un = true, tog = true }
    self.p = p
end

-- Row n's elements (made once).
function Manager:makeRow(n)
    local ui = self.ui
    local p = "m" .. n
    local c = { visible = true, ic = "", colour = nil, nm = "", ds = "", sub = "", red = false, warn = nil, act = nil }
    c.row = ui.row.create{ id = p, place = { list = self.list } }
    c.icSpec = { id = p .. ".ic", text = "?", place = { row = c.row }, style = { font = "heading", minWidth = Manager.TILE, align = "center", background = Rows.PALETTE[1] } }
    c.icH = ui.text.create(c.icSpec)
    c.colour = 1
    -- v2 story 12: the icon, made once next to the tile and hidden until the item's icon is ready
    c.imSpec = { id = p .. ".im", place = { row = c.row }, size = Manager.ICON_PX }
    c.imH = ui.image.create(c.imSpec)
    ui.image.setVisible(c.imH, false)
    c.icVis, c.imVis, c.imSha = true, false, nil
    c.tx = ui.panel.create{ id = p .. ".tx", place = { row = c.row, fill = 1 }, layout = "vertical", style = { background = "none", padding = "none" } }
    c.nmH = ui.text.create{ id = p .. ".nm", text = "", place = { panel = c.tx }, style = { font = "body", overflow = "ellipsis" } }
    c.dsH = ui.text.create{ id = p .. ".ds", text = "", place = { panel = c.tx }, style = { font = "small", overflow = "ellipsis" } }
    c.subH = ui.text.create{ id = p .. ".sub", text = "", place = { panel = c.tx }, style = { font = "small", overflow = "ellipsis" } }
    c.wSpec = { id = p .. ".w", place = { row = c.row }, size = Manager.ICON }
    c.w = ui.image.create(c.wSpec)
    c.actSpec = { id = p .. ".act", label = self:str("details"), place = { row = c.row }, onClick = function()
        local it = self.shown[n]
        local key = it and it.key -- the item at the click: a refill before the deferred run must not act on another mod
        if key then later(self, "the row's button", function() self:runAct(key) end) end
    end }
    c.actH = ui.button.create(c.actSpec)
    self.cells[n] = c
    self.made = n
    return c
end

-- ---------------------------------------------------------------- what a row shows
function Manager:versionOf(it)
    if it.inv then
        if it.inv.pakOnly then return self:str("unmanaged") end
        return it.inv.version or self:str("unknown")
    end
    return Catalog.clean(it.cat.version, Catalog.MAX_FIELD)
end

function Manager:stateText(it)
    local key, a, b = Rows.state(it, self.d.pending)
    if key == "update" then return self:fmt("stUpdateArrow", a, b), key end
    return self:str(STATE_KEY[key] or "stAvailable"), key
end

-- The warning image: the revoked badge (red), else a status problem's icon (another game build, a dependency, a change
-- waiting for a restart), else core too old for it; its tooltip says which.
function Manager:warnOf(it, stKey)
    local ICONS = { build = "warning", dep = "warning", restart = "restart" }
    if stKey == "revoked" then
        local why = it.revoked and it.revoked.reason
        return "warning", Screen.RED, self:fmt("revokedTip", cut(type(why) == "string" and why ~= "" and why or self:str("noReason"), 480))
    end
    local st = it.inv and it.inv.st
    for _, k in ipairs(st and st.kinds or {}) do
        if ICONS[k] then
            local tip = st.tips and st.tips[k]
            return ICONS[k], nil, (tip ~= "" and tip) or nil
        end
    end
    if it.cat and it.cat.needsCore then return "warning", nil, self:fmt("needsCore", it.cat.coreNeed or self:str("unknown")) end
    return nil
end

function Manager:actOf(it) return Rows.action(it, self.d.pending) end

-- ---------------------------------------------------------------- v2 story 12: icons
-- The sha256 to show for an item now, or nil (the letter tile).
function Manager:iconOf(it)
    local d = self.d
    local ic = it and it.icon
    if not (d.images == true and type(ic) == "table" and type(ic.sha256) == "string") then return nil end
    local sha = ic.sha256
    if not (type(d.iconReady) == "table" and d.iconReady[sha]) or self.iconBad[sha] then return nil end
    return sha
end

local function iconLog(self, where, it, as)
    if self.d.images ~= true then return end -- an older core: letters only, nothing to say
    local key = where .. " " .. Catalog.token(it.logId)
    if self.iconLogged[key] == as then return end
    if not self.iconLogged[key] then
        if self.nIconLogged >= Manager.MAX_ICON_LOGS then return end
        self.nIconLogged = self.nIconLogged + 1
    end
    self.iconLogged[key] = as
    info(self, "ICON show %s %s as=%s", where, Catalog.token(it.logId), as)
end

-- A sha whose image failed: bad for the session; every element showing it goes back to its letter tile.
function Manager:iconFailed(sha, it, reason)
    if self.iconBad[sha] then return end
    self.iconBad[sha] = true
    local why = Catalog.token((tostring(reason or "failed"):gsub("%s+", "-")))
    info(self, "ICON failed %s %s", Catalog.token(it and it.logId or sha), why)
    if self.built and self:isOpen() then self:refreshIcons() end
end

-- image.status of h, which shows sha for it (just set): failed marks the sha bad; pending is read again once, later.
-- still(): whether h still shows sha then.
function Manager:checkIcon(h, sha, it, still)
    local status = self.ui.image.status
    if type(status) ~= "function" then return end
    local okS, st, why = pcall(status, h)
    if not okS then return end
    if st == "failed" then self:iconFailed(sha, it, why) return end
    if st ~= "pending" then return end
    after(self, Manager.ICON_RECHECK_MS, "the icon's status", function()
        if not still() or self.iconBad[sha] then return end
        local okL, st2, why2 = pcall(status, h)
        if okL and st2 == "failed" then self:iconFailed(sha, it, why2) end
    end)
end

-- One tile-or-icon slot: shows sha's icon (sha) or the letter tile (nil). slot = { icVis, imVis, imSha }; handles ic, im.
function Manager:applyIcon(slot, kind, icKey, imKey, ic, im, sha, it, where)
    local ui = self.ui
    if sha and slot.imSha ~= sha then
        ui.image.set(im, { image = { cache = sha } })
        slot.imSha = sha
        self:checkIcon(im, sha, it, function() return slot.imSha == sha and slot.imVis == true end)
        if self.iconBad[sha] then sha = nil end -- failed at once: the tile after all
    end
    local showIm = sha ~= nil
    if slot.imVis ~= showIm then ui.image.setVisible(im, showIm); slot.imVis = showIm end
    if slot.icVis ~= not showIm then ui[kind].setVisible(ic, not showIm); slot.icVis = not showIm end
    if icKey then self.vis[icKey], self.vis[imKey] = slot.icVis, slot.imVis end
    if it then iconLog(self, where, it, showIm and "icon" or "letter") end
end

-- An icon became ready (or failed): every visible row's slot and the panel's again (no other cell changes).
function Manager:refreshIcons()
    if not (self.built and self:isOpen()) then return end
    for n = 1, self.made do
        local c, it = self.cells[n], self.shown[n]
        if it and c.visible then self:applyIcon(c, "text", nil, nil, c.icH, c.imH, self:iconOf(it), it, "row") end
    end
    self:fillPanel()
end

function Manager:fillRow(c, it)
    local ui = self.ui
    local letter = Rows.letter(it.name)
    local colour = Rows.colour(it.id or (it.inv and it.inv.folder) or it.key)
    if c.colour ~= colour then
        c.icSpec.text, c.icSpec.style.background = letter, Rows.PALETTE[colour]
        ui.text.create(c.icSpec) -- a style change: the same id again (core updates it in place)
        c.colour, c.ic = colour, letter
    end
    if c.ic ~= letter then ui.text.set(c.icH, letter); c.ic = letter end
    self:applyIcon(c, "text", nil, nil, c.icH, c.imH, self:iconOf(it), it, "row")
    local nm = cut(it.name, 64) .. "  " .. cut(self:versionOf(it), 64)
    if c.nm ~= nm then ui.text.set(c.nmH, nm); c.nm = nm end
    local ds = cut(Catalog.cutChars(it.desc or "", Catalog.MAX_DESCRIPTION), Screen.MAX_TEXT)
    if c.ds ~= ds then ui.text.set(c.dsH, ds); c.ds = ds end
    local st, stKey = self:stateText(it)
    local sub = it.primary and (st .. " · " .. self:str("cat." .. it.primary)) or st
    if c.sub ~= sub then ui.text.set(c.subH, cut(sub, Screen.MAX_TEXT)); c.sub = sub end
    local red = stKey == "revoked"
    if c.red ~= red then
        ui.text.setStyle(c.subH, red and { font = "small", overflow = "ellipsis", background = Screen.RED } or { font = "small", overflow = "ellipsis" })
        c.red = red
    end
    local icon, tint, tip = self:warnOf(it, stKey)
    local wsig = tostring(icon) .. "|" .. tostring(tint ~= nil) .. "|" .. tostring(tip)
    if c.warn ~= wsig then
        c.wSpec.image, c.wSpec.style, c.wSpec.tooltip = icon and { icon = icon } or nil, tint and { tint = tint } or nil, tip and cut(tip, 512) or nil
        ui.image.create(c.wSpec) -- source, tint and tooltip in one: the same id again
        c.warn = wsig
    end
    local act = self:actOf(it)
    local label = self:str(ACT_KEY[act])
    local dim = act == "configure" and not (it.inv and it.inv.settings) or false
    if c.act ~= label or c.dim ~= dim then
        c.actSpec.label, c.actSpec.dimmed = label, dim
        ui.button.create(c.actSpec)
        c.act, c.dim = label, dim
    end
    if not c.visible then ui.row.setVisible(c.row, true); c.visible = true end
    return act, stKey
end

-- ---------------------------------------------------------------- the status and age lines (story 4, BROWSE and UPDATES)
local function ageText(self, iso, now)
    local a = Catalog.age(iso, now)
    if not a then return self:str("unknown") end
    if a.key == "justNow" then return self:str("justNow") end
    return self:fmt(a.key, a.n)
end
function Manager:statusText()
    local d = self.d
    local catTab = self.tab ~= "installed"
    if catTab then
        local st = d.state
        if st == "checking" then return self:str("checking") end
        if st == "unavailable" then return self:str("unavailable") end
        if st == "refused" then
            if d.outcome == "schema-too-new" then return self:str("tooNew") end
            return self:fmt("refused", Catalog.token(d.outcome))
        end
        if st == "error" or st == "none" then return self:str("catalogError") end
        if not d.buildKnown then return self:str("buildUnknown") end
    end
    if self.matched == 0 and self.total > 0 then return self:str("noMatch") end
    return nil
end
function Manager:ageLine()
    local d = self.d
    if self.tab == "installed" or (d.state ~= "ok" and d.state ~= "copy") then return nil end
    local s = self:fmt("catalogUpdated", ageText(self, d.indexIssued, d.now)) .. " - " .. self:fmt("revocationsChecked", ageText(self, d.revokedIssued, d.now))
    if d.state == "copy" then s = self:str("offline") .. " - " .. s end
    return s
end
local function line(self, key, el, text)
    if text then self:setText(key, el, text) end
    self:show("text", key, el, text ~= nil)
end

-- ---------------------------------------------------------------- fill
function Manager:catalogTabs() return self.d.catalog == true end

function Manager:fill()
    local ui = self.ui
    local d = self.d
    local shown, matched, total, all = Rows.tab(self.tab, d, self.filters)
    while #shown > Manager.MAX_ROWS do table.remove(shown) end
    self.shown, self.matched, self.total = shown, matched, total
    for n = self.made + 1, #shown do self:makeRow(n) end
    local acts, states = {}, {}
    for n = 1, self.made do
        local c, it = self.cells[n], shown[n]
        if it then acts[n], states[n] = self:fillRow(c, it)
        elseif c.visible then ui.row.setVisible(c.row, false); c.visible = false end
    end
    -- the tabs: labels (UPDATES (<n>)), BROWSE and UPDATES only with core.catalog
    for _, t in ipairs(Rows.TABS) do
        local label = t == "updates" and self:fmt("tabUpdates", Rows.updatesCount(d, d.pending)) or self:str(TAB_KEY[t])
        local spec = self.tabSpec[t]
        if spec.label ~= label then spec.label = label; ui.button.create(spec) end
        self:show("button", "tab." .. t, self.tabBtn[t], t == "installed" or self:catalogTabs())
    end
    -- FOR on BROWSE only
    local isBrowse = self.tab == "browse"
    self:show("text", "f.for.l", self.fl["for"], isBrowse)
    self:show("choice", "f.for", self.forC, isBrowse)
    line(self, "age", self.age, self:ageLine())
    line(self, "status", self.status, self:statusText())
    local count = self:fmt("count", matched, total)
    if matched > #shown then count = count .. " - " .. self:fmt("capped", #shown) end
    self:setText("count", self.count, count)
    self:applyFooter()
    -- the panel: the focused item, else the first row. Core keeps the row that last held focus across a refill, so when
    -- a refill puts another mod into that row, focus returning to it fires no onFocus: the panel follows the row here.
    local fr = self.focusRow and shown[self.focusRow]
    if fr then self.focusKey, self.panelKey = fr.key, fr.key end
    if not (self.panelKey and self:itemOf(self.panelKey)) then self.panelKey = shown[1] and shown[1].key or nil end
    self:fillPanel()
    self:applyPrompt()
    -- the log: the tab and one line per row
    info(self, "TAB %s shown=%d total=%d", self.tab, #shown, total)
    for n, it in ipairs(shown) do
        if n > Manager.MAX_LOG_ROWS then break end
        info(self, "MROW %s %d id=%s act=%s state=%s", self.tab, n, Catalog.token(it.logId), acts[n], states[n])
    end
    if self.onFilled then self.onFilled(self.tab, shown, matched, total, all) end
end

function Manager:itemOf(key)
    for n, it in ipairs(self.shown) do if it.key == key then return it, n end end
    return nil
end

-- ---------------------------------------------------------------- the details panel
-- What the panel shows for an item: { title, ver, desc = { line, ... }, cat, who, needs = { line, ... }, more, src, st }.
local function fit(s, n)
    s = s or ""
    local okL, len = pcall(utf8.len, s)
    if not (okL and len) then len = #s end
    if len <= n then return s end
    return Catalog.cutChars(s, n - 3) .. "..."
end
Manager._fit = fit

function Manager:panelLines(it)
    local l = { title = cut(it.name, 64), desc = Catalog.wrap(it.desc or "", Manager.DESC_WIDTH, Manager.DESC_LINES), needs = {}, st = {} }
    local parts = { self:fmt("dpVersion", cut(it.cat and Catalog.clean(it.cat.version, Catalog.MAX_FIELD) or self:versionOf(it), 64)) }
    if it.cat and it.cat.gameVersion then parts[#parts + 1] = self:fmt("dpFor", Catalog.clean(it.cat.gameVersion, Catalog.MAX_FIELD)) end
    if it.inv then parts[#parts + 1] = self:fmt("dpInstalled", cut(self:versionOf(it), 64)) end
    l.ver = table.concat(parts, " · ")
    local cats = {}
    for _, c in ipairs(it.categories or {}) do cats[#cats + 1] = self:str("cat." .. c) end
    l.cat = self:fmt("categoryLine", #cats > 0 and table.concat(cats, ", ") or self:str("unknown"))
    local name, means = Screen.scopeWords(self, { scope = it.scope })
    l.who = self:fmt("whoNeeds", name .. " - " .. means)
    -- NEEDS: the catalog's dependencies with met / not met; an installed mod outside the catalog: its mod.json's,
    -- met when an installed mod's version satisfies the need
    local deps = {}
    if it.cat and it.cat.deps then
        for _, x in ipairs(it.cat.deps) do deps[#deps + 1] = { name = x.name or Catalog.token(x.id), need = x.need or "", met = x.met } end
    elseif it.inv then
        local byId = {}
        for _, r in ipairs(self.d.inv or {}) do if type(r.id) == "string" then byId[r.id] = r end end
        for _, x in ipairs(it.inv.deps or {}) do
            local r = byId[x.id]
            local met = r ~= nil and type(r.version) == "string" and (x.need == nil or SV.satisfies(r.version, x.need) == true)
            deps[#deps + 1] = { name = r and r.name or Catalog.token(x.id), need = x.need or "", met = met }
        end
    end
    if #deps == 0 then l.needs[1] = self:str("needsNothing") end
    for i, x in ipairs(deps) do
        if i > Manager.DEP_LINES then l.more = self:fmt("andMoreNeeds", #deps - Manager.DEP_LINES) break end
        l.needs[i] = self:fmt("needLine", cut(x.name, 64), Catalog.clean(x.need, Catalog.MAX_FIELD), self:str(x.met and "met" or "notMet"))
    end
    local repo = it.cat and Catalog.repoText(it.cat.repo)
    l.src = repo and self:fmt("source", repo) or nil
    local st = it.inv and it.inv.st
    for i, s in ipairs(st and st.lines or {}) do
        if i > Manager.STATUS_LINES then break end
        l.st[i] = s
    end
    local W = Manager.PANEL_LINE_CHARS
    l.title = fit(l.title, Manager.PANEL_TITLE_CHARS)
    -- (WHO NEEDS IT is a fixed vocabulary, at most 86 characters: kept whole, as Configure repeats it)
    l.ver, l.cat, l.more, l.src = fit(l.ver, W), fit(l.cat, W), l.more and fit(l.more, W), l.src and fit(l.src, W)
    for i, x in ipairs(l.needs) do l.needs[i] = fit(x, W) end
    for i, x in ipairs(l.st) do l.st[i] = fit(x, W) end
    return l
end

function Manager:fillPanel()
    local p = self.p
    if not p then return end
    local ui = self.ui
    local it = self.panelKey and self:itemOf(self.panelKey)
    local function txt(key, el, t) if t then self:setText(key, el, t) end self:show("text", key, el, t ~= nil) end
    local l = it and self:panelLines(it) or { desc = {}, needs = {}, st = {} }
    if it then self:setText("dp.title", p.title, l.title) end
    self:show("text", "dp.title", p.title, it ~= nil)
    -- v2 story 12: the tile or the icon above the title; neither with NO MOD SELECTED
    self:show("row", "dp.hd", p.hd, it ~= nil)
    if it then
        local letter = Rows.letter(it.name)
        local colour = Rows.colour(it.id or (it.inv and it.inv.folder) or it.key)
        if p.tileColour ~= colour then
            p.tileSpec.text, p.tileSpec.style.background = letter, Rows.PALETTE[colour]
            ui.text.create(p.tileSpec)
            p.tileColour, p.tileLetter = colour, letter
            self.texts["dp.tile"] = letter
        end
        self:setText("dp.tile", p.tile, letter)
        p.slot = p.slot or { icVis = self.vis["dp.tile"], imVis = self.vis["dp.im"] }
        p.slot.icVis, p.slot.imVis = self.vis["dp.tile"], self.vis["dp.im"]
        self:applyIcon(p.slot, "text", "dp.tile", "dp.im", p.tile, p.im, self:iconOf(it), it, "panel")
    else
        self:show("text", "dp.tile", p.tile, false)
        self:show("image", "dp.im", p.im, false)
    end
    txt("dp.ver", p.ver, l.ver)
    for k = 1, Manager.DESC_LINES do txt("dp.d" .. k, p.desc[k], l.desc[k]) end
    txt("dp.cat", p.cat, l.cat)
    txt("dp.who", p.who, l.who)
    for k = 1, Manager.DEP_LINES do txt("dp.n" .. k, p.needs[k], l.needs[k]) end
    txt("dp.nmore", p.more, l.more)
    txt("dp.src", p.src, l.src)
    for k = 1, Manager.STATUS_LINES do txt("dp.st" .. k, p.st[k], l.st[k]) end
    txt("dp.none", p.none, (not it) and self:str("noModSelected") or nil)
    -- the actions
    local pend = self.d.pending
    local act = it and Catalog.action(it.cat, pend)
    local cfg = it ~= nil and it.inv ~= nil
    local kind = it and it.inv and Screen.toggleKind(it.inv)
    local tog = kind ~= nil and kind ~= "lock"
    local un = it ~= nil and self.d.canUninstall == true and Catalog.canUninstall(it.cat, pend)
    local function btn(id, spec, h, on, label, extra)
        if on then
            local dirty = spec.label ~= label
            for k, v in pairs(extra or {}) do
                if v == false and k == "tooltip" then v = nil end -- false: no tooltip
                if spec[k] ~= v then spec[k] = v; dirty = true end
            end
            if dirty then spec.label = label; ui.button.create(spec) end
        end
        self:show("button", id, h, on)
    end
    btn("dp.inst", p.instSpec, p.inst, act ~= nil, self:str(act == "update" and "update" or "install"))
    btn("dp.cfg", p.cfgSpec, p.cfg, cfg, self:str("configure"), { dimmed = not (it and it.inv and it.inv.settings) })
    local on = it and it.inv and it.inv.state ~= "off"
    -- v2 story 11: a paused mod's toggle is disabled (ENABLE MODS turns it back on)
    local paused = it ~= nil and it.paused == true
    local tip = paused and self:str("pausedTip") or (kind == "fixed" and self:str("pakFixed")) or false
    btn("dp.tog", p.togSpec, p.tog, tog, self:str(on and "turnOff" or "turnOn"), { tooltip = tip })
    btn("dp.un", p.unSpec, p.un, un, self:str("uninstall"))
    -- disabled: INSTALL / UPDATE / UNINSTALL while a job runs; TURN OFF / ON on a pak-fixed row
    local function enable(k, h, e) if p.enabled[k] ~= e then ui.button.setEnabled(h, e); p.enabled[k] = e end end
    if act ~= nil then enable("inst", p.inst, not self.installing) end
    if un then enable("un", p.un, not self.installing) end
    if tog then enable("tog", p.tog, kind == "box" and not paused) end
    self:show("row", "dp.acts", p.acts, act ~= nil or cfg or tog or un)
    -- the log: which mod the panel shows, and whether it is visible
    local sig = (it and Catalog.token(it.logId) or "none") .. " visible=" .. (self.panelShown and "1" or "0")
    if self.panelLogged ~= sig then self.panelLogged = sig; info(self, "PANEL %s", sig) end
    return l
end

-- A row of the list got the focus (core's onFocus, inside its hook): the panel follows after it.
function Manager:onRowFocus(row)
    local id = row and row.id
    local n = type(id) == "string" and tonumber(id:match("^m(%d+)$")) or nil
    local it = n and self.shown[n]
    if not it then return end
    self.focusRow = n
    self.focusKey = it.key
    if self.panelKey == it.key then return end
    self.panelKey = it.key
    if self.panelPending then return end
    self.panelPending = true
    later(self, "the details panel", function()
        self.panelPending = false
        if self:isOpen() then self:fillPanel(); self:applyPrompt() end
    end)
end

-- X: the panel hidden (the list re-created wider, the same id) or shown again; the session remembers it.
function Manager:setPanel(on)
    if self.panelShown == on then return end
    self.panelShown = on
    self.ui.panel.setVisible(self.dp, on)
    self:makeList()
    self:fillPanel()
    self:applyPrompt()
end
function Manager:togglePanel() self:setPanel(not self.panelShown) end

-- ---------------------------------------------------------------- the prompt and the footer
function Manager:applyPrompt()
    if not self.glyph then return end
    local it = (self.focusKey and self:itemOf(self.focusKey)) or (self.panelKey and self:itemOf(self.panelKey))
    local a = it and self:str(ACT_KEY[self:actOf(it)]) or ""
    self:setText("pr.a.t", self.glyph.a, a)
    self:setText("pr.x.t", self.glyph.x, self:str(self.panelShown and "hideDetails" or "showDetails"))
    self:setText("pr.y.t", self.glyph.y, self:str("filters"))
    self:setText("pr.lb.t", self.glyph.lb, self:str("tabs"))
    self:setText("pr.b.t", self.glyph.b, self:str("back"))
end

function Manager:applyFooter()
    if not self.built then return end
    local pend = (self.pending or 0) > 0
    local rs = pend and self.restartable == true
    local rf = self.tab ~= "installed" and self:catalogTabs()
    -- v2 story 11: DISABLE MODS, or ENABLE MODS while paused (with core.pause); the paused banner while paused
    local d = self.d or {}
    local pz = d.pauseOn == true
    if pz then
        local label = self:str(d.isPaused and "enableMods" or "disableMods")
        if self.pauseSpec.label ~= label then self.pauseSpec.label = label; self.ui.button.create(self.pauseSpec) end
    end
    self:show("button", "quit", self.quitBtn, pend)
    self:show("button", "restart", self.restartBtn, rs)
    self:show("button", "refresh", self.refreshBtn, rf)
    self:show("button", "pause", self.pauseBtn, pz)
    self:show("row", "foot", self.footRow, pend or rf or pz)
    self:show("row", "pb", self.pbRow, pz and d.isPaused == true)
    self:show("text", "banner", self.banner, pend)
    if self.message then self:setText("msg", self.msg, self.message) end
    self:show("text", "msg", self.msg, self.message ~= nil)
end
function Manager:setPending(count) self.pending = count or 0; self:applyFooter() end
function Manager:setRestartable(on) self.restartable = on == true; self:applyFooter() end
function Manager:setMessage(text) self.message = text and cut(text, Screen.MAX_TEXT) or nil; self:applyFooter() end
function Manager:setInstalling(on)
    self.installing = on == true
    if self.built and self:isOpen() then self:fillPanel() end
end

-- ---------------------------------------------------------------- input
local FILTER_VALUE = {
    cat = function(i) return Catalog.CATEGORIES[i - 1] end,
    scope = function(i) return Catalog.SCOPES[i - 1] end,
    ["for"] = function(i) return Catalog.FOR[i] or "game" end,
}
-- One fill after the hook for any number of changes before it; focus = true: then the first row gets the focus.
local function refill(self, what, focus)
    if focus then self.focusAfter = true end
    if self.fillPending then return end
    self.fillPending = true
    later(self, what, function()
        self.fillPending = false
        if not self:isOpen() then return end
        self:fill()
        if self.focusAfter then self.focusAfter = false; self:focusFirst() end
    end)
end
function Manager:onChoice(k, i)
    self.filters[k] = FILTER_VALUE[k](i)
    refill(self, "the filter")
end
function Manager:onSearch(text, commit)
    text = type(text) == "string" and text or ""
    if text == self.filters.q and not commit then return end
    self.filters.q = text
    refill(self, "the search", commit)
end

-- core.ui.focus, guarded: true when it moved.
function Manager:focus(h)
    if not (h and type(self.ui.focus) == "function") then return false end
    local ok, r = pcall(self.ui.focus, h)
    return ok and r == true
end
-- The first row's button (after a tab switch or a search commit), when there is a row.
function Manager:focusFirst()
    local c = self.cells[1]
    if c and c.visible and self.shown[1] then
        local key = self.shown[1].key
        self.focusKey = key
        self.focusRow = 1
        -- already on row m1, core fires no onFocus (the same row): the panel follows here
        if self.panelKey ~= key then
            self.panelKey = key
            self:fillPanel()
            self:applyPrompt()
        end
        return self:focus(c.row)
    end
    return false
end

function Manager:visibleTabs()
    local t = { "installed" }
    if self:catalogTabs() then t[2], t[3] = "browse", "updates" end
    return t
end
function Manager:switchTab(tab, focusFirst)
    local ok = false
    for _, t in ipairs(self:visibleTabs()) do if t == tab then ok = true end end
    if not ok or not self.built then return false end
    local changed = self.tab ~= tab
    self.tab = tab
    for _, t in ipairs(Rows.TABS) do
        local sel = t == tab
        if self.tabSel[t] ~= sel then self.ui.button.setSelected(self.tabBtn[t], sel); self.tabSel[t] = sel; self.tabSpec[t].selected = sel end
    end
    self.panelKey, self.focusKey = nil, nil
    if self.onBeforeTab then
        local nd = self.onBeforeTab(tab) -- fresh data for a catalog tab (the caller rebuilds its model)
        if type(nd) == "table" then self.d = nd; self.d.pending = self.d.pending or {} end
    end
    self:fill()
    if focusFirst ~= false then self:focusFirst() end
    if changed and self.onTab then self.onTab(tab) end
    return true
end
function Manager:stepTab(dir)
    local v = self:visibleTabs()
    for i, t in ipairs(v) do
        if t == self.tab then
            local nt = v[i + dir]
            if nt then return self:switchTab(nt) end
            return false
        end
    end
    return false
end

-- A row's button (after core's hook), by the item's key at the click.
function Manager:runAct(key)
    local it = self:itemOf(key)
    if not it then
        self:setMessage(self:str("modListChanged"))
        info(self, "ACTION stale %s", Catalog.token(key))
        return
    end
    local act = self:actOf(it)
    info(self, "ACTION %s %s", act, Catalog.token(it.logId))
    if act == "install" or act == "update" then
        if self.onInstall then self.onInstall(it.id) end
    elseif act == "configure" then
        if self.onConfigure then self.onConfigure(it.inv.key) end
    else
        self:details(it)
    end
end

-- DETAILS: a revoked row (not staged): the revoked window; otherwise the panel shows this mod (shown if it was hidden)
-- and its first action takes the focus.
function Manager:details(it)
    local key = Rows.state(it, self.d.pending)
    if key == "revoked" and self.onRevoked and it.id then self.onRevoked(it.id) return end
    self.panelKey = it.key
    if not self.panelShown then self:setPanel(true) end
    local l = self:fillPanel()
    if self.onDetails then self.onDetails(it, l and #l.desc or 0) end
    local p = self.p
    for _, kh in ipairs({ { "dp.inst", p.inst }, { "dp.cfg", p.cfg }, { "dp.tog", p.tog }, { "dp.un", p.un } }) do
        if self.vis[kh[1]] and self:focus(kh[2]) then break end
    end
end

-- ---------------------------------------------------------------- open, update
function Manager:resetFilters()
    local ui = self.ui
    self.filters = { q = "", cat = nil, scope = nil, ["for"] = "game" }
    ui.choice.set(self.cat, 1); ui.choice.set(self.scope, 1); ui.choice.set(self.forC, 1)
    ui.textbox.set(self.q, "")
end

-- The labels again in the current language (a later open; only what changed).
function Manager:relabel()
    local ui = self.ui
    self:setText("title", self.title, self:str("title"))
    self:setText("f.cat.l", self.fl.cat, self:str("category"))
    self:setText("f.scope.l", self.fl.scope, self:str("scopeFilter"))
    self:setText("f.for.l", self.fl["for"], self:str("forFilter"))
    self:setText("banner", self.banner, self:str("banner"))
    -- the search box's hint and tooltip, the prompt's glyphs and captions
    self.qSpec.hint, self.qSpec.tooltip = self:str("searchHint"), self:str("searchTip")
    self.qSpec.text = self.filters.q or "" -- a re-create sets the text: keep the search
    if self.qLang ~= self.lang then self.qLang = self.lang; self.ui.textbox.create(self.qSpec) end
    for _, g in ipairs(Manager.GLYPHS) do
        self:setText("pr." .. g.id, self.glyphTile[g.id], self:str(g.key))
        if g.caption then self:setText("pr." .. g.id .. ".t", self.glyph[g.id], self:str(g.caption)) end
    end
    self:applyPrompt()
    for _, k in ipairs({ "refresh", "restart", "quit" }) do
        local spec = self[k .. "Spec"]
        if spec.label ~= self:str(k) then spec.label = self:str(k); ui.button.create(spec) end
    end
    -- v2 story 11: the paused banner and its button (DISABLE / ENABLE MODS follows in applyFooter)
    self:setText("pb.t", self.pbText, self:str("pausedBanner"))
    if self.pbSpec.label ~= self:str("enableMods") then self.pbSpec.label = self:str("enableMods"); ui.button.create(self.pbSpec) end
    if self.optLang ~= self.lang then
        self.optLang = self.lang
        for _, k in ipairs({ "cat", "scope", "for" }) do
            ui.choice.create{ id = "f." .. k, options = self:options(k), selected = 1, place = { row = self.fltRow },
                onChange = function(_, i) self:onChoice(k, i) end }
        end
    end
end

function Manager:actions()
    return {
        x = function() later(self, "X", function() if self:isOpen() then self:togglePanel() end end) end,
        y = function() later(self, "Y", function() if self:isOpen() then self:focus(self.q) end end) end,
        lb = function() later(self, "LB", function() if self:isOpen() then self:stepTab(-1) end end) end,
        rb = function() later(self, "RB", function() if self:isOpen() then self:stepTab(1) end end) end,
    }
end

function Manager:open(data, lang, size)
    local ui = self.ui
    self.lang = lang or "en"
    self.d = data or self.d
    self.d.pending = self.d.pending or {}
    self.message = nil
    size = size or { w = 1920, h = 1080 }
    self.win = ui.screen.open{ id = "main", close = true, actions = self:actions() }
    if not self.built then
        -- marked built only once build succeeds: a failure partway leaves the next open to build again (the same ids
        -- update what was already made)
        self.tab = "installed"
        self:build(size)
        self.optLang = self.lang
        self.built = true
    else
        if self.size.w ~= size.w or self.size.h ~= size.h then
            self.size = { w = size.w, h = size.h }
            self:makeList()
        end
        self:relabel()
    end
    self:resetFilters()
    self.panelKey, self.focusKey, self.focusRow = nil, nil, nil -- core forgets the list's row on a fresh open
    if self.tab ~= "installed" then self:switchTab("installed", false)
    else self:fill() end
    return self.win
end

function Manager:isOpen() return self.win ~= nil and self.ui.screen.isOpen(self.win) == true end

function Manager:update(data)
    self.d = data or self.d
    self.d.pending = self.d.pending or {}
    if self.built and self:isOpen() then self:fill() end
end

return Manager
