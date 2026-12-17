-- Mod Manager v2 stories 5 and 6: the install (and update) and uninstall confirm windows, through core.ui only. Story 4's
-- Browse and Details windows lived here; v2 story 9 (layout D) moved browsing into the one window (manager.lua).
--
--   local b = Browse.new(ui, strings)
--   b:setInstalling(on)           while a stage or unstage runs, the confirms' INSTALL / UPDATE / UNINSTALL are disabled
--   b:openInstall(spec)           the confirm window (id "install") on top; spec = { title, also = { line, ... } | nil,
--                                 more = n | nil, note = text | nil (V8.3.6 story 4: a line for a version not verified on this game), size = text, okLabel = <INSTALL | UPDATE> }; INSTALL and core's BACK.
--   b:closeInstall()
--   b:openUninstall{ title }      the confirm window (id "uninstall"): its title, REMOVES ITS FILES AND ITS MODS.TXT LINE,
--                                 UNINSTALL; BACK is core's. b:closeUninstall()
-- UI design system story 27 (bound actions): spec.ask (an integer, the caller's number for this ask) binds the confirm's
-- button to the ask it was opened for; checkInstall(ask) / checkUninstall(ask) (the caller's, true while that ask is still
-- the pending one) refuse a click on a window whose ask was replaced or cancelled (core logs one WARN, nothing runs).
-- Callbacks the caller sets: onInstallConfirm(ask) (the install confirm's button), onUninstallConfirm(ask) (the uninstall
-- confirm's); defer(what, fn) (core calls a button's onClick inside its Blueprint hook, where no ui work may run: the
-- caller runs fn after the hook returned; default: at once). Both windows' buttons are core's (the keys and a gamepad
-- reach them).
local Screen = require("screen")

local Browse = {}
Browse.__index = Browse

Browse.INSTALL_LINES = 8 -- v2 story 5: the confirm window's ALSO INSTALLS lines

function Browse.new(ui, strings)
    return setmetatable({ ui = ui, S = strings, lang = "en", installing = false }, Browse)
end

function Browse:str(key) return self.S.get(key, self.lang) end
function Browse:fmt(key, ...)
    local ok, s = pcall(string.format, self:str(key), ...)
    return ok and s or self:str(key)
end
local cut = Screen.cut
local function later(self, what, fn)
    if self.defer then self.defer(what, fn) else fn() end
end

function Browse:setInstalling(on)
    self.installing = on == true
    if self.inOk and self.inOkEnabled == self.installing then self.ui.button.setEnabled(self.inOk, not self.installing); self.inOkEnabled = not self.installing end
    if self.unOk and self.unOkEnabled == self.installing then self.ui.button.setEnabled(self.unOk, not self.installing); self.unOkEnabled = not self.installing end
end

-- The confirm window (id "install"), on top.
function Browse:openInstall(spec)
    local ui = self.ui
    self.inWin = ui.screen.open{ id = "install", theme = "polar-night" }
    local w = self.inW
    if not w then
        w = { lines = {}, shown = {} }
        local function at(gap) return { screen = self.inWin, corner = "top-left", gap = gap or "tight" } end
        w.title = ui.text.create{ id = "in.title", text = "", place = at("normal"), style = { font = "title" } }
        w.also = ui.text.create{ id = "in.also", text = self:str("alsoInstalls"), place = at("normal"), style = { font = "body" } }
        for k = 1, Browse.INSTALL_LINES do
            w.lines[k] = ui.text.create{ id = "in.l" .. k, text = "", place = at(), style = { font = "body" } }
        end
        w.more = ui.text.create{ id = "in.more", text = "", place = at(), style = { font = "body" } }
        w.note = ui.text.create{ id = "in.note", text = "", place = at("normal"), style = { font = "body" } }
        w.size = ui.text.create{ id = "in.size", text = "", place = at("normal"), style = { font = "body" } }
        self.inOkSpec = { id = "in.ok", label = self:str("install"), place = at("normal"),
            onClick = function(_, ask) later(self, "the install confirm", function() if self.onInstallConfirm then self.onInstallConfirm(ask) end end) end }
        self.inOk = ui.button.create(self.inOkSpec)
        self.inOkEnabled = true
        w.shown = { also = true, more = true, note = true }
        for k = 1, Browse.INSTALL_LINES do w.shown[k] = true end
        self.inW = w
    end
    local okLabel = spec.okLabel or self:str("install") -- v2 story 6: UPDATE for an update
    local ask = math.type(spec.ask) == "integer" and spec.ask or nil -- story 27: the button's target
    if self.inOkSpec.label ~= okLabel or self.inOkSpec.target ~= ask then
        self.inOkSpec.label = okLabel
        self.inOkSpec.target = ask
        self.inOkSpec.check = ask and function(a) return self.checkInstall ~= nil and self.checkInstall(a) == true end or nil
        self.inOkSpec.enabled = not self.installing -- a create again sets the enabled state too
        ui.button.create(self.inOkSpec)
        self.inOkEnabled = not self.installing
    end
    local function show(key, el, on)
        if w.shown[key] ~= on then ui.text.setVisible(el, on); w.shown[key] = on end
    end
    ui.text.set(w.title, cut(spec.title or "", Screen.MAX_TEXT))
    local also = spec.also or {}
    show("also", w.also, #also > 0)
    if #also > 0 then ui.text.set(w.also, self:str("alsoInstalls")) end
    for k = 1, Browse.INSTALL_LINES do
        local t = also[k]
        if t then ui.text.set(w.lines[k], cut(t, Screen.MAX_TEXT)) end
        show(k, w.lines[k], t ~= nil)
    end
    show("more", w.more, (spec.more or 0) > 0)
    if (spec.more or 0) > 0 then ui.text.set(w.more, self:fmt("alsoMore", spec.more)) end
    show("note", w.note, type(spec.note) == "string" and spec.note ~= "")
    if type(spec.note) == "string" and spec.note ~= "" then ui.text.set(w.note, cut(spec.note, Screen.MAX_TEXT)) end
    ui.text.set(w.size, cut(spec.size or "", Screen.MAX_TEXT))
    if self.inOkEnabled == self.installing then ui.button.setEnabled(self.inOk, not self.installing); self.inOkEnabled = not self.installing end
    return self.inWin
end
function Browse:closeInstall()
    if self.inWin and self.ui.screen.isOpen(self.inWin) then self.ui.screen.close(self.inWin) end
end

-- The confirm window (id "uninstall"), on top: its title, REMOVES ITS FILES AND ITS MODS.TXT LINE, UNINSTALL; BACK is
-- core's. spec = { title }.
function Browse:openUninstall(spec)
    local ui = self.ui
    self.unWin = ui.screen.open{ id = "uninstall", theme = "polar-night" }
    local w = self.unW
    if not w then
        w = {}
        local function at() return { screen = self.unWin, corner = "top-left", gap = "normal" } end
        w.title = ui.text.create{ id = "un.title", text = "", place = at(), style = { font = "title" } }
        w.line = ui.text.create{ id = "un.line", text = self:str("uninstallLine"), place = at(), style = { font = "body" } }
        self.unOkSpec = { id = "un.ok", label = self:str("uninstall"), place = at(),
            onClick = function(_, ask) later(self, "the uninstall confirm", function() if self.onUninstallConfirm then self.onUninstallConfirm(ask) end end) end }
        self.unOk = ui.button.create(self.unOkSpec)
        self.unOkEnabled = true
        self.unW = w
    else
        ui.text.set(w.line, self:str("uninstallLine"))
    end
    local ask = math.type(spec.ask) == "integer" and spec.ask or nil -- story 27: the button's target
    if self.unOkSpec.label ~= self:str("uninstall") or self.unOkSpec.target ~= ask then
        self.unOkSpec.label = self:str("uninstall")
        self.unOkSpec.target = ask
        self.unOkSpec.check = ask and function(a) return self.checkUninstall ~= nil and self.checkUninstall(a) == true end or nil
        self.unOkSpec.enabled = not self.installing -- a create again sets the enabled state too
        ui.button.create(self.unOkSpec)
        self.unOkEnabled = not self.installing
    end
    ui.text.set(w.title, cut(spec.title or "", Screen.MAX_TEXT))
    if self.unOkEnabled == self.installing then ui.button.setEnabled(self.unOk, not self.installing); self.unOkEnabled = not self.installing end
    return self.unWin
end
function Browse:closeUninstall()
    if self.unWin and self.ui.screen.isOpen(self.unWin) then self.ui.screen.close(self.unWin) end
end

return Browse
