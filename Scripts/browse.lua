-- Mod Manager v2 stories 5 and 6: the install (and update) and uninstall confirms. v2 story 23: both are core's confirm
-- (Screen.confirm). Story 4's Browse and Details windows lived here; v2 story 9 (layout D) moved browsing into the one
-- window (manager.lua).
--
--   local b = Browse.new(ui, strings)
--   b:openInstall(spec)           -> true | false, err. spec = { title, from = line | nil, also = { line, ... } | nil, more = n | nil,
--                                 note = text | nil (V8.3.6 story 4: a line for a version not verified on this game),
--                                 size = text, okLabel = <INSTALL | UPDATE>, ask = n, screen = window | nil }
--   b:installText(spec)           the body: the FROM line, ALSO INSTALLS and its lines, AND <n> MORE, the note, the size
--   b:openUninstall{ title, ask, screen }  -> true | false, err; REMOVES ITS FILES AND ITS MODS.TXT LINE, UNINSTALL
-- spec.ask (an integer, the caller's number for this ask) goes back with the callbacks, so the caller drops a stale one.
-- Callbacks the caller sets: onInstallConfirm(ask), onUninstallConfirm(ask) (the action), onInstallCancel(ask),
-- onUninstallCancel(ask) (any other close); defer(what, fn) (core calls back inside its Blueprint hook, where no ui
-- work may run: the confirm callbacks run through it; default: at once). The cancel callbacks run at once: no ui work.
local Screen = require("screen")

local Browse = {}
Browse.__index = Browse

Browse.INSTALL_LINES = 8 -- v2 story 5: the confirm's ALSO INSTALLS lines

function Browse.new(ui, strings)
    return setmetatable({ ui = ui, S = strings, lang = "en" }, Browse)
end

function Browse:str(key) return self.S.get(key, self.lang) end
function Browse:fmt(key, ...)
    local ok, s = pcall(string.format, self:str(key), ...)
    return ok and s or self:str(key)
end
local function later(self, what, fn)
    if self.defer then self.defer(what, fn) else fn() end
end

-- The install confirm's body. Over core's limit: fewer lines and a larger AND <n> MORE; the catalog's line, the note and
-- the size stay.
function Browse:installText(spec)
    local also = spec.also or {}
    local note = type(spec.note) == "string" and spec.note or ""
    local shown = math.min(#also, Browse.INSTALL_LINES)
    while true do
        local hidden = (spec.more or 0) + #also - shown
        local list, blocks = {}, {}
        if #also > 0 or hidden > 0 then
            list[1] = self:str("alsoInstalls")
            for k = 1, shown do list[#list + 1] = also[k] end
            if hidden > 0 then list[#list + 1] = self:fmt("alsoMore", hidden) end
            blocks[1] = table.concat(list, "\n")
        end
        if type(spec.from) == "string" then table.insert(blocks, 1, spec.from) end
        if note ~= "" then blocks[#blocks + 1] = note end
        blocks[#blocks + 1] = spec.size or ""
        local text = Screen.validText(table.concat(blocks, "\n\n"))
        if utf8.len(text) <= Screen.CONFIRM_BODY or shown == 0 then return text end
        shown = shown - 1
    end
end

function Browse:openInstall(spec)
    local ask = spec.ask
    return Screen.confirm(self.ui, { title = spec.title or "", text = self:installText(spec),
        confirm = spec.okLabel or self:str("install"), screen = spec.screen, -- v2 story 6: UPDATE for an update
        onConfirm = function()
            later(self, "the install confirm", function() if self.onInstallConfirm then self.onInstallConfirm(ask) end end)
        end,
        onCancel = function() if self.onInstallCancel then self.onInstallCancel(ask) end end })
end

function Browse:openUninstall(spec)
    local ask = spec.ask
    return Screen.confirm(self.ui, { title = spec.title or "", text = self:str("uninstallLine"), confirm = self:str("uninstall"),
        screen = spec.screen,
        onConfirm = function()
            later(self, "the uninstall confirm", function() if self.onUninstallConfirm then self.onUninstallConfirm(ask) end end)
        end,
        onCancel = function() if self.onUninstallCancel then self.onUninstallCancel(ask) end end })
end

return Browse
