-- Catalogs by URL (story 5): the CATALOGS tab of the one window (DESIGN-catalogs.md, boards list, detail, detail-bad,
-- only-official): ADD CATALOG and REFRESH ALL, the list (BUILT IN: the official catalog; ADDED BY YOU: up to 16) and the
-- details panel with REFRESH and, on an added catalog only, REMOVE. Through core.ui only. Everything a catalog supplies is
-- already cleaned and cut (added.lua); it is shown as text, its icon only as the file added.lua copied.
--
--   local v = CatView.new(ui, strings, { defer = fn(what, fn), log = fn(fmt, ...), onAdd, onRefreshAll,
--             onRefresh = fn(id), onRemove = fn(id), onSelect = fn() })
--   v:build(win, listSize, panelY)   once (hidden)
--   v:show(on)                        the whole tab
--   v:fill(d, lang)                   d = { official = <catalog>, list = { <added catalog>, ... }, now }; a catalog is
--                                     { id, name, owner, key, newKey, url, state, icon, accepted, checkedAt, mods, installed }
--   v:help() -> the message line's text for the selected catalog
--   v:entry() -> boolean              the panel has a button (the A OPEN hint)
--   v:focusFirst()
local Catalog = require("catalog")
local Cats = require("catalogs")
local Screen = require("screen")

local CatView = {}
CatView.__index = CatView

CatView.ROW_H = 38
CatView.PANEL_W = 560
CatView.PANEL_WRAP = 536
CatView.VALUE_WRAP = 380
-- Characters of a catalog's name and owner drawn on one line: the longest core allows (64, any glyph) would push the
-- row's state word and the panel's rows out of view.
CatView.NAME_CHARS = 24
CatView.ROW_OWNER_CHARS = 16
CatView.PANEL_OWNER_CHARS = 40
CatView.CAPTION_W = 144
CatView.OFFICIAL = "official"
CatView.OFFICIAL_ICON = "img/tick.png" -- ours (img/draw.ps1): the game's font has no tick glyph
CatView.TILE = 32
CatView.ICON_PX = 24
CatView.HEAD_ICON = 56
-- linear RGB of the dark warn and error plates (core's polar-night badge fills: #3b2f14, #3d1a17)
CatView.WARN_BG = { r = 0.0437, g = 0.0284, b = 0.007, a = 1 }
CatView.ERROR_BG = { r = 0.0467, g = 0.0103, b = 0.0086, a = 1 }
CatView.TILE_BG = { r = 0.04, g = 0.10, b = 0.20, a = 1 }

local STATE = {
    ok = { key = "catStateOk", level = "neutral" },
    unreachable = { key = "catStateUnreachable", level = "warn" },
    ["re-keyed"] = { key = "catStateRekeyed", level = "error" },
    rejected = { key = "catStateRejected", level = "error" },
    checking = { key = "catStateChecking", level = "neutral" },
    unknown = { key = "catStateUnknown", level = "off" },
}
CatView.STATE = STATE

function CatView.new(ui, strings, cb)
    return setmetatable({ ui = ui, S = strings, lang = "en", cb = cb or {}, rows = {}, selected = CatView.OFFICIAL, shownVis = {},
        d = { list = {} }, visible = false }, CatView)
end

function CatView:str(key) return self.S.get(key, self.lang) end
function CatView:fmt(key, ...) return self.S.fmt(key, self.lang, ...) end
function CatView:later(what, fn) if self.cb.defer then self.cb.defer(what, fn) else fn() end end

local function badgeSpec(self, id, text, level, place)
    if type(self.ui.badge) == "table" then
        local spec = { id = id, text = text, level = level, place = place }
        return spec, self.ui.badge.create(spec), "badge"
    end
    local spec = { id = id, text = text, place = place, style = { font = "caption" } }
    return spec, self.ui.text.create(spec), "text"
end

local function vis(self, kind, h, key, on)
    if self.shownVis[key] ~= on then
        local api = self.ui[kind]
        if api and api.setVisible then api.setVisible(h, on) end
        self.shownVis[key] = on
    end
end

-- A badge's text or level changed: the same id again (core updates it in place).
local function setBadge(self, b, text, level)
    if b.spec.text == text and b.spec.level == level then return end
    b.spec.text = text
    if b.kind == "badge" then b.spec.level = level; self.ui.badge.create(b.spec) else self.ui.text.set(b.h, text) end
end
local function makeBadge(self, id, text, level, place)
    local spec, h, kind = badgeSpec(self, id, text, level, place)
    return { spec = spec, h = h, kind = kind, id = id }
end

local function text(self, id, value, place, style, wrap)
    local spec = { id = id, text = value, place = place, style = style, wrap = wrap }
    return { spec = spec, h = self.ui.text.create(spec), id = id, value = value }
end
local function setText(self, t, value)
    value = Screen.cut(value or "", Screen.MAX_TEXT)
    if value == "" then value = " " end
    if t.value ~= value then self.ui.text.set(t.h, value); t.value = value end
end

function CatView:makeRow(n, key, list)
    local ui = self.ui
    local p = "cr." .. key
    local r = { key = key, id = p }
    r.row = ui.row.create{ id = p, place = { list = list } }
    r.tile = text(self, p .. ".ic", "?", { row = r.row }, { font = "heading", minWidth = CatView.TILE, align = "center", background = CatView.TILE_BG, padding = "none" })
    r.imSpec = { id = p .. ".im", place = { row = r.row }, size = CatView.ICON_PX }
    r.im = ui.image.create(r.imSpec)
    ui.image.setVisible(r.im, false)
    r.nmSpec = { id = p .. ".nm", label = " ", place = { row = r.row }, style = { background = "none", padding = "none", hover = "none" }, onClick = function() end }
    r.nm = ui.button.create(r.nmSpec)
    r.owner = text(self, p .. ".ow", " ", { row = r.row }, { font = "meta" })
    r.sp = text(self, p .. ".sp", " ", { row = r.row, fill = 1 }, { font = "meta" })
    if key == CatView.OFFICIAL then r.of = makeBadge(self, p .. ".of", self:str("markOfficial"), "info", { row = r.row }) end
    r.st = makeBadge(self, p .. ".st", self:str("catStateUnknown"), "off", { row = r.row })
    r.visible = true
    return r
end

function CatView:build(win, listSize, panelY)
    if self.built then return end
    local ui = self.ui
    self.win = win
    self.bar = ui.row.create{ id = "cat.bar", place = { screen = win, corner = "top-left", gap = "normal" } }
    self.addSpec = { id = "cat.add", label = self:str("catAdd"), place = { row = self.bar }, variant = "primary",
        onClick = function() self:later("ADD CATALOG", function() if self.cb.onAdd then self.cb.onAdd() end end) end }
    self.add = ui.button.create(self.addSpec)
    self.allSpec = { id = "cat.all", label = self:str("catRefreshAll"), place = { row = self.bar },
        onClick = function() self:later("REFRESH ALL", function() if self.cb.onRefreshAll then self.cb.onRefreshAll() end end) end }
    self.all = ui.button.create(self.allSpec)
    -- the panel before the list: the list names it as its side panel
    self.panel = ui.panel.create{ id = "cat.panel", place = { screen = win, absolute = { anchor = "top-right", x = -24, y = panelY } }, layout = "vertical" }
    local function at() return { panel = self.panel } end
    local p = {}
    p.hd = ui.row.create{ id = "cp.hd", place = at() }
    p.tile = text(self, "cp.ic", "?", { row = p.hd }, { font = "heading", minWidth = CatView.HEAD_ICON, align = "center", background = CatView.TILE_BG })
    p.imSpec = { id = "cp.im", place = { row = p.hd }, size = CatView.HEAD_ICON }
    p.im = ui.image.create(p.imSpec)
    ui.image.setVisible(p.im, false)
    p.title = text(self, "cp.title", " ", { row = p.hd }, { font = "heading", minWidth = CatView.PANEL_WRAP - 200 })
    p.of = makeBadge(self, "cp.of", self:str("markOfficial"), "info", { row = p.hd })
    p.owner = text(self, "cp.owner", " ", at(), { font = "meta" })
    p.ban = text(self, "cp.ban", " ", at(), { font = "body", background = CatView.WARN_BG }, CatView.PANEL_WRAP)
    local function pair(id, capKey)
        local r = { row = ui.row.create{ id = id, place = at() }, id = id, capKey = capKey }
        r.cap = text(self, id .. ".c", self:str(capKey), { row = r.row }, { font = "caption", minWidth = CatView.CAPTION_W })
        r.val = text(self, id .. ".v", " ", { row = r.row }, { font = "body" }, CatView.VALUE_WRAP)
        return r
    end
    p.key = pair("cp.key", "catKeyCaption")
    p.newKey = pair("cp.newkey", "catNewKeyCaption") -- shown only for a changed key core named
    p.url = pair("cp.url", "catUrlCaption")
    p.state, p.mods = pair("cp.state", "catStateCaption"), pair("cp.mods", "catModsCaption")
    p.added = pair("cp.added", "catAddedCaption")
    p.line = text(self, "cp.line", self:str("catBuiltInLine"), at(), { font = "body" }, CatView.PANEL_WRAP)
    p.acts = ui.row.create{ id = "cp.acts", place = at() }
    local function act(id, key, fn)
        local spec = { id = id, label = self:str(key), place = { row = p.acts }, onClick = function(_, target)
            if target == nil then return end
            self:later(self:str(key), function() fn(target) end)
        end }
        return spec, ui.button.create(spec)
    end
    p.refSpec, p.ref = act("cp.ref", "refresh", function(id) if self.cb.onRefresh then self.cb.onRefresh(id) end end)
    -- REMOVE apart, at the right end of the row (DESIGN item 3)
    text(self, "cp.gap", " ", { row = p.acts, fill = 1 }, { font = "meta" })
    p.rmSpec, p.rm = act("cp.rm", "catRemove", function(id) if self.cb.onRemove then self.cb.onRemove(id) end end)
    self.p = p
    self.listSize = listSize
    self:makeList()
    -- the rows in their order: the headings are rows of text only (nothing to focus)
    local function heading(id, value)
        local r = { row = ui.row.create{ id = id, place = { list = self.list } }, id = id, visible = true }
        r.t = text(self, id .. ".t", value, { row = r.row }, { font = "caption" })
        return r
    end
    self.h1 = heading("cr.h1", self:str("catBuiltIn"))
    self.rows[1] = self:makeRow(1, CatView.OFFICIAL, self.list)
    self.h2 = heading("cr.h2", self:fmt("catAdded", 0, Cats.MAX_ADDED))
    for i = 1, Cats.MAX_ADDED do self.rows[i + 1] = self:makeRow(i + 1, "a" .. i, self.list) end
    self.empty = { row = ui.row.create{ id = "cr.empty", place = { list = self.list } }, visible = true }
    self.empty.t = text(self, "cr.empty.t", self:str("catEmpty"), { row = self.empty.row, fill = 1 }, { font = "body" }, 700)
    self.built = true
    self.visible = true
    self:show(false)
end

-- The list's size (the window's boxes changed): the same id again.
function CatView:resize(listSize)
    if not self.built or (self.listSize.w == listSize.w and self.listSize.h == listSize.h) then return end
    self.listSize = listSize
    self:makeList()
end

-- The list (the same id again updates it). A, Enter or Right on a row moves into the panel's first usable button.
function CatView:makeList()
    self.list = self.ui.list.create{ id = "cat.list", size = self.listSize, place = { screen = self.win, corner = "top-left", gap = "tight" },
        onFocus = function(_, row) self:onRowFocus(row) end, side = self.panel, style = { background = "dark" }, rowHeight = CatView.ROW_H,
        -- REFRESH, also while it is disabled: it takes no focus then, so A never lands on REMOVE (DESIGN item 3)
        entry = self.p.ref }
end

function CatView:show(on)
    if not self.built then return end
    on = on == true
    if self.visible == on then return end
    self.visible = on
    self.ui.row.setVisible(self.bar, on)
    self.ui.panel.setVisible(self.panel, on)
    self.ui.list.setVisible(self.list, on)
end

function CatView:catalogs()
    local out = { self.d.official }
    for _, c in ipairs(self.d.list or {}) do out[#out + 1] = c end
    return out
end
function CatView:find(id)
    for _, c in ipairs(self:catalogs()) do if c.id == id then return c end end
end

-- At most n characters, the last one an ellipsis when cut.
local function fit(s, n)
    s = s or ""
    if Catalog.cutChars(s, n) == s then return s end
    return Catalog.cutChars(s, n - 1) .. "\226\128\166"
end

local function setRow(self, r, on)
    if r.visible ~= on then self.ui.row.setVisible(r.row, on); r.visible = on end
end

local function iconSource(rel) return { file = rel, minPx = 16, maxPx = 128, maxBytes = 65536 } end

-- A catalog's tile (its letter) or its icon.
local function fillIcon(self, tile, im, c, key)
    local rel = c.icon or (c.id == CatView.OFFICIAL and CatView.OFFICIAL_ICON) or nil
    if rel and self.shownVis[key .. ".src"] ~= rel then
        local ok = pcall(self.ui.image.set, im, { image = iconSource(rel) })
        self.shownVis[key .. ".src"] = ok and rel or false
    end
    local showIm = rel ~= nil and self.shownVis[key .. ".src"] == rel
    vis(self, "image", im, key .. ".im", showIm)
    vis(self, "text", tile.h, key .. ".ic", not showIm)
    local letter = Catalog.clean(c.name or "", 1):upper()
    setText(self, tile, letter ~= "" and letter or "?")
end

function CatView:fillRow(r, c, first)
    local ui = self.ui
    setRow(self, r, c ~= nil)
    if not c then return end
    fillIcon(self, r.tile, r.im, c, r.id)
    local official = c.id == CatView.OFFICIAL -- ours, so never cut
    local name = official and c.name or fit(c.name, CatView.NAME_CHARS)
    if r.nmSpec.label ~= name then r.nmSpec.label = name; ui.button.setLabel(r.nm, name) end
    setText(self, r.owner, official and c.owner or fit(c.owner, CatView.ROW_OWNER_CHARS))
    local st = STATE[c.state] or STATE.unknown
    setBadge(self, r.st, self:str(st.key), st.level)
end

function CatView:fill(d, lang)
    if not self.built then return end
    self.d = d or self.d
    self.lang = lang or self.lang
    self:relabel()
    local list = self.d.list or {}
    if not self:find(self.selected) then self.selected = CatView.OFFICIAL end
    self:fillRow(self.rows[1], self.d.official)
    setText(self, self.h1.t, self:str("catBuiltIn"))
    setText(self, self.h2.t, self:fmt("catAdded", #list, Cats.MAX_ADDED))
    for i = 1, Cats.MAX_ADDED do self:fillRow(self.rows[i + 1], list[i]) end
    setRow(self, self.empty, #list == 0)
    self:fillPanel()
    for _, c in ipairs(self:catalogs()) do
        if self.cb.log then self.cb.log("CATROW %s state=%s mods=%d installed=%d", c.id, tostring(c.state), c.mods or 0, c.installed or 0) end
    end
end

function CatView:relabel()
    if self.labelLang == self.lang then return end
    self.labelLang = self.lang
    local ui = self.ui
    for _, x in ipairs({ { self.addSpec, "catAdd" }, { self.allSpec, "catRefreshAll" }, { self.p.refSpec, "refresh" }, { self.p.rmSpec, "catRemove" } }) do
        x[1].label = self:str(x[2])
        ui.button.create(x[1])
    end
    for _, r in ipairs({ self.p.key, self.p.newKey, self.p.url, self.p.state, self.p.mods, self.p.added }) do setText(self, r.cap, self:str(r.capKey)) end
    setText(self, self.p.line, self:str("catBuiltInLine"))
    setText(self, self.empty.t, self:str("catEmpty"))
    setBadge(self, self.p.of, self:str("markOfficial"), "info")
    setBadge(self, self.rows[1].of, self:str("markOfficial"), "info")
end

local function ageText(self, at)
    local now = self.d.now
    if type(at) ~= "number" or type(now) ~= "number" then return nil end
    local d = now - at
    if d < 3600 then return self:str("justNow") end
    if d < 48 * 3600 then return self:fmt("hoursAgo", math.floor(d / 3600)) end
    return self:fmt("daysAgo", math.floor(d / 86400))
end

-- A banner for a catalog that isn't used: text, and whether it is an error.
function CatView:banner(c)
    if c.state == "re-keyed" then return self:str("catBannerRekeyed"), true end
    if c.state == "rejected" then return self:str("catBannerRejected"), true end
    if c.state == "unreachable" then return self:str("catBannerUnreachable"), false end
    return nil
end

function CatView:fillPanel()
    local p, ui = self.p, self.ui
    local c = self:find(self.selected) or self.d.official
    if not c then return end
    local official = c.id == CatView.OFFICIAL
    fillIcon(self, p.tile, p.im, c, "cp")
    setText(self, p.title, official and c.name or fit(c.name, CatView.NAME_CHARS))
    setText(self, p.owner, official and c.owner or fit(c.owner, CatView.PANEL_OWNER_CHARS))
    vis(self, p.of.kind, p.of.h, "cp.of", official)
    local banner, red = self:banner(c)
    if banner and self.bannerRed ~= red then
        p.ban.spec.style.background = red and CatView.ERROR_BG or CatView.WARN_BG
        ui.text.setStyle(p.ban.h, p.ban.spec.style)
        self.bannerRed = red
    end
    if banner then setText(self, p.ban, banner) end
    vis(self, "text", p.ban.h, "cp.ban", banner ~= nil)
    setText(self, p.key.val, official and self:str("catOfficialKey") or c.key)
    -- a changed key: the accepted one and, under it, the new one (only when core named it)
    local newKey = not official and c.state == "re-keyed" and c.newKey or nil
    setText(self, p.key.cap, self:str(newKey and "catAcceptedKeyCaption" or "catKeyCaption"))
    if newKey then setText(self, p.newKey.val, newKey) end
    vis(self, "row", p.newKey.row, "cp.newkey", newKey ~= nil)
    setText(self, p.url.val, official and self:str("catOfficialUrl") or c.url)
    local st = STATE[c.state] or STATE.unknown
    local age = ageText(self, c.checkedAt)
    setText(self, p.state.val, age and self:fmt("catStateAge", self:str(st.key), age) or self:str(st.key))
    setText(self, p.mods.val, official and tostring(c.mods or 0) or self:fmt("catModsValue", c.mods or 0, c.installed or 0))
    if not official then setText(self, p.added.val, c.accepted or self:str("unknown")) end
    vis(self, "row", p.added.row, "cp.added", not official)
    vis(self, "text", p.line.h, "cp.line", official)
    -- REFRESH: bound to the catalog shown; disabled while its key changed (the help line says why)
    local function bind(spec, h, on, key)
        if on and spec.target ~= c.id then spec.target = c.id; spec.enabled = key; ui.button.create(spec)
        elseif on and spec.enabled ~= key then spec.enabled = key; ui.button.setEnabled(h, key) end
    end
    bind(p.refSpec, p.ref, true, c.state ~= "re-keyed")
    bind(p.rmSpec, p.rm, not official, true)
    vis(self, "button", p.rm, "cp.rm", not official)
end

-- Whether the catalog shown can be refreshed (never one whose key changed).
function CatView:canRefresh()
    local c = self:find(self.selected)
    return c ~= nil and c.state ~= "re-keyed"
end

function CatView:onRowFocus(row)
    local id = row and row.id
    if type(id) ~= "string" then return end
    local key = id:match("^cr%.(.+)$")
    local cid
    if key == CatView.OFFICIAL then cid = CatView.OFFICIAL
    else
        local n = key and tonumber(key:match("^a(%d+)$"))
        local c = n and (self.d.list or {})[n]
        cid = c and c.id or nil
    end
    if not cid or cid == self.selected then return end
    self.selected = cid
    self:later("the catalog panel", function()
        if not self.visible then return end
        self:fillPanel()
        if self.cb.onSelect then self.cb.onSelect() end
    end)
end

function CatView:entry() return self:canRefresh() end

function CatView:help()
    local c = self:find(self.selected)
    if not c or c.id == CatView.OFFICIAL then return self:str("catHelp") end
    if c.state == "re-keyed" then return self:fmt("catHelpRekeyed", c.name) end
    return self:fmt("catHelpAdded", c.name)
end

function CatView:focusFirst()
    if type(self.ui.focus) ~= "function" then return false end
    local h = self.add
    local ok, r = pcall(self.ui.focus, h)
    return ok and r == true
end

return CatView
