-- Catalogs by URL (story 5): the ADD dialog, the accept prompt and the remove confirm (DESIGN-catalogs.md, boards add,
-- add-error, accept, remove). Through core.ui only. Everything a catalog supplies reaches here cleaned and cut
-- (added.lua) and is only ever shown as text; the accept prompt shows no icon and no badge of the catalog's.
--
--   local d = CatDialog.new(ui, strings, { defer = fn(what, fn), onCheck = fn(url), onAccept = fn(),
--             onClosed = fn(which) })   which = "add" | "accept": the player left it (CANCEL, DECLINE, BACK, B)
--   d:openAdd(lang)        step 1: one field, CHECK and CANCEL
--   d:setBusy(on)          the spinner on CHECK (the address is being fetched)
--   d:setError(text)       the refusal under the field (nil: none)
--   d:openAccept(info)     step 2: info = { name, owner, key, url, count }; DECLINE has the focus
--   d:close()              both closed, without onClosed
--   d:openRemove(screen, { name, installed, onRemove = fn() }) -> boolean
--   d:isOpen() -> "add" | "accept" | nil
local Catalog = require("catalog")
local Cats = require("catalogs")
local Screen = require("screen")
local CatView = require("catview")

local CatDialog = {}
CatDialog.__index = CatDialog

CatDialog.ADD_SIZE = { w = 640, h = 420 }
CatDialog.ACCEPT_SIZE = { w = 700, h = 760 }
CatDialog.FIELD_W = 560
CatDialog.WRAP = 600
CatDialog.CAPTION_W = 160
CatDialog.VALUE_WRAP = 420
CatDialog.TITLE_NAME = 40 -- a confirm's title is at most 64 characters

-- The refusal's slot: the error plate while it says something (core's text has no ink colour to set). The same padding
-- either way, so nothing moves.
local function errorStyle(on)
    return { font = "body", padding = "tight", background = on and CatView.ERROR_BG or "none" }
end

function CatDialog.new(ui, strings, cb)
    return setmetatable({ ui = ui, S = strings, lang = "en", cb = cb or {}, shown = nil, silent = false }, CatDialog)
end

function CatDialog:str(key) return self.S.get(key, self.lang) end
function CatDialog:fmt(key, ...) return self.S.fmt(key, self.lang, ...) end
function CatDialog:later(what, fn) if self.cb.defer then self.cb.defer(what, fn) else fn() end end

local function watch(self)
    if self.watched or type(self.ui.screen.watch) ~= "function" then return end
    self.watched = self.ui.screen.watch(function(win, inf)
        if not inf or inf.event == "opened" then return end
        local which = (win == self.addWin and "add") or (win == self.acceptWin and "accept") or nil
        if not which or self.shown ~= which then return end
        self.shown = nil
        if self.silent then return end
        self:later("the closed " .. which .. " dialog", function() if self.cb.onClosed then self.cb.onClosed(which) end end)
    end)
end

local function closeWin(self, win)
    if win and self.ui.screen.isOpen(win) then
        self.silent = true
        self.ui.screen.close(win)
        self.silent = false
    end
end

function CatDialog:close()
    closeWin(self, self.acceptWin)
    closeWin(self, self.addWin)
    self.shown = nil
end

function CatDialog:isOpen() return self.shown end

-- The player's CANCEL / DECLINE: close and say so.
local function leave(self, which)
    self:close()
    if self.cb.onClosed then self.cb.onClosed(which) end
end

function CatDialog:openAdd(lang)
    self.lang = lang or self.lang
    watch(self)
    local ui = self.ui
    closeWin(self, self.acceptWin)
    self.addWin = ui.screen.open{ id = "catadd", theme = "polar-night", title = self:str("catAddTitle"), eyebrow = self:str("catAddStep"),
        size = CatDialog.ADD_SIZE }
    self.shown = "add"
    local a = self.add
    if not a then
        local win = self.addWin
        local function at(gap) return { screen = win, corner = "top-left", gap = gap or "normal" } end
        a = { url = "" }
        a.label = ui.text.create{ id = "ca.label", text = self:str("catAddLabel"), place = at(), style = { font = "body" } }
        a.fieldSpec = { id = "ca.url", text = "", hint = self:str("catAddHint"), width = CatDialog.FIELD_W, maxChars = Cats.MAX_URL,
            place = at(), onChange = function(_, t) a.url = t end, onCommit = function(_, t) a.url = t end }
        a.field = ui.textbox.create(a.fieldSpec)
        a.error = ui.text.create{ id = "ca.err", text = " ", place = at(), style = errorStyle(false), wrap = CatDialog.FIELD_W }
        a.acts = ui.row.create{ id = "ca.acts", place = at() }
        a.cancel = ui.button.create{ id = "ca.cancel", label = self:str("catCancel"), place = { row = a.acts },
            onClick = function() self:later("CANCEL", function() leave(self, "add") end) end }
        a.check = ui.button.create{ id = "ca.check", label = self:str("catCheck"), place = { row = a.acts }, variant = "primary",
            onClick = function() self:later("CHECK", function() if self.cb.onCheck then self.cb.onCheck(a.url) end end) end }
        if type(ui.spinner) == "table" then
            a.spinner = ui.spinner.create{ id = "ca.spin", place = { row = a.acts } }
        end
        ui.hints.create{ id = "ca.hints", place = { screen = win }, items = { { key = "a", label = self:str("catCheck") } }, back = true }
        self.add = a
    end
    a.url = ""
    ui.textbox.set(a.field, "")
    self:setError(nil)
    self:setBusy(false)
    if type(ui.focus) == "function" then pcall(ui.focus, a.field) end
    return self.addWin
end

function CatDialog:setBusy(on)
    local a = self.add
    if not a then return end
    on = on == true
    if a.spinner then self.ui.spinner.setVisible(a.spinner, on) end
    self.ui.button.setEnabled(a.check, not on)
    self.busy = on
end

function CatDialog:setError(text)
    local a = self.add
    if not a then return end
    self.ui.text.set(a.error, text and Screen.cut(text, Screen.MAX_TEXT) or " ")
    self.ui.text.setStyle(a.error, errorStyle(text ~= nil))
    self.errorText = text
end

function CatDialog:openAccept(info)
    watch(self)
    local ui = self.ui
    closeWin(self, self.addWin)
    self.acceptWin = ui.screen.open{ id = "cataccept", theme = "polar-night", title = self:str("catTrustTitle"),
        eyebrow = self:str("catTrustStep"), size = CatDialog.ACCEPT_SIZE }
    self.shown = "accept"
    local t = self.accept
    local owner = Catalog.clean(info.owner or "", 64)
    local values = { name = info.name, owner = info.owner, key = info.key, url = info.url,
        count = info.count == 1 and self:str("catOffersOne") or self:fmt("catOffersValue", info.count or 0) }
    if not t then
        local win = self.acceptWin
        local function at(gap) return { screen = win, corner = "top-left", gap = gap or "tight" } end
        t = { rows = {} }
        for _, r in ipairs({ { "name", "catNameCaption" }, { "owner", "catOwnerCaption" }, { "key", "catSigningKey" },
            { "url", "catUrlCaption" }, { "count", "catOffers" } }) do
            local id = "cc." .. r[1]
            local row = ui.row.create{ id = id, place = at() }
            ui.text.create{ id = id .. ".c", text = self:str(r[2]), place = { row = row }, style = { font = "caption", minWidth = CatDialog.CAPTION_W } }
            t.rows[r[1]] = ui.text.create{ id = id .. ".v", text = " ", place = { row = row },
                style = { font = r[1] == "key" and "heading" or "body" }, wrap = CatDialog.VALUE_WRAP }
        end
        t.warn = ui.text.create{ id = "cc.warn", text = " ", place = at("normal"), wrap = CatDialog.WRAP,
            style = { font = "body", background = { r = 0.0437, g = 0.0284, b = 0.007, a = 1 } } }
        if type(ui.badge) == "table" then
            t.mark = ui.badge.create{ id = "cc.mark", text = self:str("catNotOfficial"), level = "warn", place = at("normal") }
        else
            t.mark = ui.text.create{ id = "cc.mark", text = self:str("catNotOfficial"), place = at("normal"), style = { font = "caption" } }
        end
        t.foot = ui.text.create{ id = "cc.foot", text = self:str("catSelfSays"), place = at("normal"), style = { font = "meta" }, wrap = CatDialog.WRAP }
        t.acts = ui.row.create{ id = "cc.acts", place = at("normal") }
        -- DECLINE first: core focuses a window's first control
        t.decline = ui.button.create{ id = "cc.decline", label = self:str("catDecline"), place = { row = t.acts },
            onClick = function() self:later("DECLINE", function() leave(self, "accept") end) end }
        t.ok = ui.button.create{ id = "cc.accept", label = self:str("catAccept"), place = { row = t.acts }, variant = "primary",
            onClick = function() self:later("ACCEPT AND ADD", function() if self.cb.onAccept then self.cb.onAccept() end end) end }
        ui.hints.create{ id = "cc.hints", place = { screen = win }, items = { { key = "a", label = self:str("catChoose") } }, back = true }
        self.accept = t
    end
    for key, el in pairs(t.rows) do
        local v = Screen.cut(values[key] or "", Screen.MAX_TEXT)
        ui.text.set(el, v ~= "" and v or self:str("unknown"))
    end
    ui.text.set(t.warn, Screen.cut(self:fmt("catWarning", owner ~= "" and owner or self:str("unknown")), Screen.MAX_TEXT * 2))
    ui.button.setEnabled(t.ok, true)
    if type(ui.focus) == "function" then pcall(ui.focus, t.decline) end
    return self.acceptWin
end

-- ACCEPT AND ADD pressed: no second press while the add runs.
function CatDialog:setAccepting()
    if self.accept then self.ui.button.setEnabled(self.accept.ok, false) end
end

function CatDialog:openRemove(screen, spec)
    local c = self.ui.confirm
    if not (type(c) == "table" and type(c.open) == "function") then return false end
    local n = spec.installed or 0
    local stays = n == 0 and self:str("catRemoveNone") or (n == 1 and self:str("catRemoveStaysOne")) or self:fmt("catRemoveStays", n)
    local name = Catalog.cutChars(Catalog.clean(spec.name or "", 128), CatDialog.TITLE_NAME)
    local ok = pcall(c.open, { title = self:fmt("catRemoveTitle", name), text = Screen.cut(self:fmt("catRemoveText", stays), 400),
        confirm = self:str("catRemove"), cancel = self:str("catKeepIt"), screen = screen,
        onConfirm = function() self:later("REMOVE", spec.onRemove) end })
    return ok
end

return CatDialog
