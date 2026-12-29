-- Mod Manager stories 3 and 6: the dialogs, through core.ui only: the Configure window, story 6's confirm and alert
-- windows, and v2 story 6's revoked window; plus the pure helpers the other windows share (cut, clean, the scope words,
-- toggleKind). v2 story 9 (layout D) moved the main window to manager.lua.
--
--   local view = Screen.new(ui, strings)
--   view.data = <inventory rows>; view.size = { w, h } (the layout size; the dialogs' list sizes)
--   view:openConfirm(text)            the confirm window (TURN OFF), on top; view:closeConfirm()
--   view:openAsk(text, ask)           story 57: the RUN IT / KEEP IT OFF window; view:closeAsk(); callbacks onAsk(answer, ask), checkAsk(ask)
--   view:openAlert(content)           the alert window (v2 story 29: heading, table, message, OKAY), on top; content =
--                                     Status.alertContent's; view:fillAlert(content) new content into it (open or not),
--                                     view:isAlertOpen(), view:closeAlert()
--   view:openConfigure(n, settings)   the Configure window for row n of view.data, on top; settings = describe's list
--                                     ({} for none)
--   view:fillSettings(settings)       new values into the open Configure window's controls
--   view:setControl(i, value)         sets setting i's control back without a callback
--   view:setCfgMessage(text | nil)    Configure's note line: NOT SAVED (...) in place of CHANGES APPLY AT ONCE.
--   view:resetRow() / resetAll()      UI design system story 4: Y and X on Configure (the focused setting, or every
--                                     one that differs, back to its default through onSetting)
--   view:openRevoked(list) / fillRevoked(list) / closeRevoked() / isRevokedOpen() / setRevokedMessage(text): the
--                                     revoked window, id "revoked" (v2 story 6)
-- Callbacks the caller sets (main.lua wraps each in pcall): onConfirm(), onSetting(i, value), onRevokedUpdate(id),
-- onRevokedUninstall(id), onAlertOk() (OKAY; without it the alert is closed at once).
--
-- Elements are created once per session and reused on every open: a window's elements stay created across closes and
-- attach again on the next open of the same id (core's screen host). Rows are made as they are first needed; rows above
-- the current count are hidden, never removed. UI design system story 4: every window opens in the polar-night theme;
-- Configure is a standard panel titled with the mod's name (its settings list, or NO SETTINGS, and its note line).
local Screen = {}
Screen.__index = Screen

Screen.ICON = 28           -- icons and icon buttons, square, canvas units
-- Layout budget of the dialogs' lists (layout units): LIST_RESERVE from the height, SIDE_RESERVE from the width.
Screen.LIST_RESERVE = 540
Screen.SIDE_RESERVE = 720
-- v2 story 6: the revoked window (one mod per two list rows: name | version | UPDATE TO | UNINSTALL, then its reason)
Screen.REVOKED_MAX = 32
Screen.REVOKED_REASON = 120  -- characters of a reason shown
Screen.REVOKED_LIST_H = 420
Screen.REVOKED_FILL = { name = 3, ver = 1 }
Screen.RED = { r = 0.85, g = 0.1, b = 0.1, a = 1 } -- the revoked badge's tint
-- UI design system story 4: Configure, a standard panel (nucleus) of CFG_SIZE: its body CFG_BODY is the card less its
-- padding (2 x 24) and the footer (the hint bar 40 + its gap 12); CFG_NOTE_H the note line under the list (its 12-unit
-- inset, the line, room to spare). TITLE_MAX: a panel title's bytes (core's limit). The custom-value marker: our own
-- img/custom.png (a white disc, img/draw.ps1) MARKER units square, tinted CUSTOM (#e8b84a, linear).
Screen.CFG_SIZE = { w = 900, h = 660 }
Screen.CFG_BODY = { w = 900 - 2 * 24, h = 660 - 2 * 24 - 52 }
Screen.CFG_NOTE_H = 48
Screen.TITLE_MAX = 64
Screen.MARKER = 8
Screen.CUSTOM_IMAGE = { file = "img/custom.png", minPx = 32 }
Screen.CUSTOM = { r = 0.807, g = 0.479, b = 0.069, a = 1 }
Screen.MAX_SETTINGS = 64
Screen.SETTING_FILL = { label = 3, control = 2 }
Screen.MAX_TEXT = 256      -- core's text cap (characters); longer texts are cut here, so core never warns
-- Story 12: a row's scope (inventory.lua: host, client, host-plus, both, unknown) -> its strings' key part
-- (scope<Part> is the name, scope<Part>Means the meaning). Anything else reads as unknown.
Screen.SCOPE_KEY = { host = "Host", client = "Client", ["host-plus"] = "HostPlus", both = "Both", unknown = "Unknown" }

function Screen.new(ui, strings)
    return setmetatable({ ui = ui, S = strings, lang = "en", data = {}, size = nil, cfgWin = nil, cfgMade = false, sCells = {}, sMade = 0 }, Screen)
end

function Screen:str(key) return self.S.get(key, self.lang) end
function Screen:fmt(key, ...)
    if self.S.fmt then return self.S.fmt(key, self.lang, ...) end
    local ok, s = pcall(string.format, self:str(key), ...)
    return ok and s or self:str(key)
end

-- At most n bytes, cut on a UTF-8 boundary.
local function cut(s, n)
    s = tostring(s)
    if #s <= n then return s end
    local i = n
    while i > 0 and (s:byte(i + 1) or 0) >= 0x80 and (s:byte(i + 1) or 0) < 0xC0 do i = i - 1 end
    return s:sub(1, i)
end
Screen.cut = cut
-- Text from a mod.json (label, help, source, values): control characters as spaces, at most n bytes.
function Screen.clean(v, n)
    if type(v) ~= "string" then return "" end
    return cut((v:gsub("[%z\1-\31\127]", " "):gsub("\194[\128-\159]", "  ")), n)
end

-- A choice's text as shown (UI design system story 18, docs/ui-style.md): the first letter of each space-separated word
-- upper case, the rest as written ("restore" -> "Restore", "two words" -> "Two Words"). Only the display: the stored value
-- and what onSettingChange gets are the mod.json value.
function Screen.titled(s)
    return (s:gsub("(%S)(%S*)", function(a, b) return a:upper() .. b end))
end

-- The toggle's kind for a row: "lock" (Nucleus, the Mod Manager), "fixed" (a pak-only row, or a folder row with a
-- joined pak: shown, never switched), else "box".
function Screen.toggleKind(row)
    if row.state == "locked" then return "lock" end
    if row.pakOnly or (row.paks and #row.paks > 0) then return "fixed" end
    return "box"
end

-- What a row shows: name, version (UNMANAGED for a pak with no folder, - when unknown).
function Screen:versionText(row)
    if row.pakOnly then return self:str("unmanaged") end
    return row.version or self:str("unknown")
end
-- Story 12: a row's scope key (unknown for anything inventory.lua didn't give), its words, its tooltip and its
-- Configure line.
function Screen.scopeOf(row)
    local s = row and row.scope
    if type(s) ~= "string" or not Screen.SCOPE_KEY[s] then s = "unknown" end
    return s
end
function Screen:scopeWords(row)
    local part = Screen.SCOPE_KEY[Screen.scopeOf(row)]
    return self:str("scope" .. part), self:str("scope" .. part .. "Means")
end
function Screen:scopeTip(row)
    local name, means = self:scopeWords(row)
    return name .. " - " .. means
end
function Screen:scopeLine(row)
    local name, means = self:scopeWords(row)
    return self:str("scopeLabel") .. ": " .. name .. " - " .. means
end

-- ---------------------------------------------------------------- the confirm and alert windows

-- Story 27 (bound actions): ask (an integer, the caller's number for this ask) binds TURN OFF to it; checkConfirm(ask)
-- (the caller's: is that ask still the pending one) lets core refuse a click that belongs to a gone ask.
function Screen:openConfirm(text, ask)
    local ui = self.ui
    text = cut(text, Screen.MAX_TEXT)
    self.confirmWin = ui.screen.open{ id = "confirm", theme = "polar-night" }
    if not self.confirmMade then
        local function at() return { screen = self.confirmWin, corner = "top-left", gap = "normal" } end
        self.confirmText = ui.text.create{ id = "confirm.text", text = text, place = at(), style = { font = "body" } }
        self.confirmSpec = { id = "confirm.ok", label = self:str("turnOff"), place = at(),
            onClick = function(_, a) if self.onConfirm then self.onConfirm(a) end end }
        self.confirmBtn = ui.button.create(self.confirmSpec)
        self.confirmMade = true
    else
        ui.text.set(self.confirmText, text)
    end
    local target = math.type(ask) == "integer" and ask or nil
    if self.confirmSpec.label ~= self:str("turnOff") or self.confirmSpec.target ~= target then
        self.confirmSpec.label = self:str("turnOff")
        self.confirmSpec.target = target
        self.confirmSpec.check = target and function(a) return self.checkConfirm ~= nil and self.checkConfirm(a) == true end or nil
        ui.button.create(self.confirmSpec)
    end
    return self.confirmWin
end
function Screen:closeConfirm()
    if self.confirmWin and self.ui.screen.isOpen(self.confirmWin) then self.ui.screen.close(self.confirmWin) end
end

-- Game update V8.3.3 story 57: the ask window for a mod that doesn't use Nucleus (RUN IT / KEEP IT OFF), on top. Both
-- buttons are bound to ask (an integer, the caller's number for this ask); checkAsk(ask) says whether it is still the
-- pending one. onAsk(answer, ask) with answer "run" | "off". BACK closes it (the caller's watch sees the close).
function Screen:openAsk(text, ask)
    local ui = self.ui
    text = cut(text, Screen.MAX_TEXT)
    self.askWin = ui.screen.open{ id = "ask", theme = "polar-night" }
    local function at() return { screen = self.askWin, corner = "top-left", gap = "normal" } end
    local target = math.type(ask) == "integer" and ask or nil
    local check = target and function(a) return self.checkAsk ~= nil and self.checkAsk(a) == true end or nil
    if not self.askMade then
        self.askText = ui.text.create{ id = "ask.text", text = text, place = at(), style = { font = "body" } }
        self.askRunSpec = { id = "ask.run", label = self:str("runIt"), place = at(), target = target, check = check,
            onClick = function(_, a) if self.onAsk then self.onAsk("run", a) end end }
        self.askOffSpec = { id = "ask.off", label = self:str("keepOff"), place = at(), target = target, check = check,
            onClick = function(_, a) if self.onAsk then self.onAsk("off", a) end end }
        ui.button.create(self.askRunSpec)
        ui.button.create(self.askOffSpec)
        self.askMade = true
    else
        ui.text.set(self.askText, text)
        for _, spec in ipairs({ self.askRunSpec, self.askOffSpec }) do
            spec.target, spec.check = target, check
            ui.button.create(spec)
        end
    end
    return self.askWin
end
function Screen:closeAsk()
    if self.askWin and self.ui.screen.isOpen(self.askWin) then self.ui.screen.close(self.askWin) end
end

-- Game update V8.3.3 story 58: the FORGET MY ANSWER confirm, on top: one FORGET button bound to ask (an integer, the
-- caller's number for this ask); checkForget(ask) says whether it is still the pending one; onForget(ask) is the click.
-- BACK closes it (the caller's watch sees the close).
function Screen:openForget(text, ask)
    local ui = self.ui
    text = cut(text, Screen.MAX_TEXT)
    self.forgetWin = ui.screen.open{ id = "forget", theme = "polar-night" }
    local target = math.type(ask) == "integer" and ask or nil
    local check = target and function(a) return self.checkForget ~= nil and self.checkForget(a) == true end or nil
    if not self.forgetMade then
        local function at() return { screen = self.forgetWin, corner = "top-left", gap = "normal" } end
        self.forgetText = ui.text.create{ id = "forget.text", text = text, place = at(), style = { font = "body" } }
        self.forgetSpec = { id = "forget.ok", label = self:str("forget"), place = at(), target = target, check = check,
            onClick = function(_, a) if self.onForget then self.onForget(a) end end }
        ui.button.create(self.forgetSpec)
        self.forgetMade = true
    else
        ui.text.set(self.forgetText, text)
        self.forgetSpec.target, self.forgetSpec.check = target, check
        ui.button.create(self.forgetSpec)
    end
    return self.forgetWin
end
function Screen:closeForget()
    if self.forgetWin and self.ui.screen.isOpen(self.forgetWin) then self.ui.screen.close(self.forgetWin) end
end

-- v2 story 29: the alert. A wrapped heading, the table (a row of three columns: the row labels, YOU HAVE, YOU NEED, so
-- the columns size to their longest text), a wrapped message, OKAY, and core's key hints: back = true there, so core
-- draws no BACK button and ESC / B still close the window.
Screen.ALERT_WRAP = 540 -- the heading's and message's width, layout units (the window hugs its content)

local ALERT_COLUMNS = { "what", "have", "need" }

-- content -> heading, message, { what = { header, Nucleus cell, game cell }, have = ..., need = ... }
function Screen:alertTexts(content)
    local have, need = content.have, content.need
    local function value(v) return v or self:str("alertUnknown") end
    local function game(side)
        if side.build then return self:fmt("gameAt", value(side.game), side.build) end
        return value(side.game)
    end
    local needed = need.nucleus or self:str(need.state == "none" and "alertNotOut" or "alertUnknown")
    return self:str(content.outdated and "alertOutdated" or "alertNotReady"),
        self:str(content.outdated and "alertUpdate" or "alertWait"),
        { what = { " ", self:str("alertNucleus"), self:str("alertGame") },
            have = { self:str("alertHave"), value(have.nucleus), game(have) },
            need = { self:str("alertNeed"), needed, game(need) } }
end

function Screen:fillAlert(content)
    local al, ui = self.al, self.ui
    if not al then return end
    local heading, message, cells = self:alertTexts(content)
    ui.text.set(al.heading, heading)
    ui.text.set(al.message, message)
    for _, col in ipairs(ALERT_COLUMNS) do
        for i, h in ipairs(al.cells[col]) do ui.text.set(h, cells[col][i]) end
    end
end

function Screen:openAlert(content)
    local ui = self.ui
    self.alertWin = ui.screen.open{ id = "alert", theme = "polar-night" }
    if not self.al then
        local win = self.alertWin
        local function at(gap) return { screen = win, corner = "top-left", gap = gap or "normal" } end
        local heading, message, cells = self:alertTexts(content)
        local al = { cells = {} }
        al.heading = ui.text.create{ id = "alert.heading", text = heading, place = at(), style = { font = "title" }, wrap = Screen.ALERT_WRAP }
        al.table = ui.row.create{ id = "alert.table", place = at(), gap = "loose" }
        for _, col in ipairs(ALERT_COLUMNS) do
            local p = ui.panel.create{ id = "alert." .. col, place = { row = al.table }, layout = "vertical",
                style = { background = "none", padding = "none" } }
            al.cells[col] = {}
            for i, text in ipairs(cells[col]) do
                al.cells[col][i] = ui.text.create{ id = "alert." .. col .. i, text = text, place = { panel = p },
                    style = { font = i == 1 and "small" or "body" } }
            end
        end
        al.message = ui.text.create{ id = "alert.message", text = message, place = at(), style = { font = "body" }, wrap = Screen.ALERT_WRAP }
        al.ok = ui.button.create{ id = "alert.ok", label = self:str("alertOkay"), place = at("loose"), onClick = function()
            if self.onAlertOk then self.onAlertOk() else self:closeAlert() end
        end }
        al.hints = ui.hints.create{ id = "alert.hints", place = { screen = win }, items = {}, back = true }
        self.al = al
    else
        self:fillAlert(content)
    end
    -- OKAY holds the keys and the pad from the start
    if type(ui.focus) == "function" then pcall(ui.focus, self.al.ok) end
    return self.alertWin
end

function Screen:isAlertOpen() return self.alertWin ~= nil and self.ui.screen.isOpen(self.alertWin) == true end
function Screen:closeAlert()
    if self:isAlertOpen() then self.ui.screen.close(self.alertWin) end
end

-- ---------------------------------------------------------------- v2 story 6: the revoked window
-- Window id "revoked", on top (over the main window or straight over the title-screen menu). Its title, the message
-- line (hidden until set), then a list: per revoked mod two rows, rv.r<k> (name | version | UPDATE TO <v> | UNINSTALL)
-- and rv.d<k> (the reason, at most REVOKED_REASON characters, in the small font). Core's BACK is LATER. Every button is
-- one of core's (focusable: the keys and a gamepad move between them and BACK). list = Catalog.revokedInstalled's
-- entries; UPDATE TO shows only with a fix. Clicks give the mod's id at the click: onRevokedUpdate(id),
-- onRevokedUninstall(id).
function Screen:buildRevoked()
    local ui = self.ui
    local win = self.revWin
    local function at(gap) return { screen = win, corner = "top-left", gap = gap or "normal" } end
    local size = self.size or { w = 1920, h = 1080 }
    local rv = { rows = {}, made = 0 }
    rv.title = ui.text.create{ id = "rv.title", text = self:str("revokedTitle"), place = at(), style = { font = "title" } }
    rv.msg = ui.text.create{ id = "rv.msg", text = "", place = at(), style = { font = "body" } }
    ui.text.setVisible(rv.msg, false)
    rv.msgShown, rv.msgText = false, ""
    rv.list = ui.list.create{ id = "rv.list", size = { w = size.w - Screen.SIDE_RESERVE, h = math.min(Screen.REVOKED_LIST_H, size.h - Screen.LIST_RESERVE) }, place = at() }
    self.rv = rv
end

function Screen:makeRevokedRow(k)
    local ui = self.ui
    local rv = self.rv
    local p, d = "rv.r" .. k, "rv.d" .. k
    local c = { visible = true, name = "", ver = "", why = "", updLabel = nil, updShown = true }
    c.row = ui.row.create{ id = p, place = { list = rv.list } }
    c.nameH = ui.text.create{ id = p .. ".name", text = "", place = { row = c.row, fill = Screen.REVOKED_FILL.name }, style = { font = "body", overflow = "ellipsis" } }
    c.verH = ui.text.create{ id = p .. ".ver", text = "", place = { row = c.row, fill = Screen.REVOKED_FILL.ver }, style = { font = "body", overflow = "ellipsis" } }
    -- Story 27 (bound actions): the buttons are bound to the mod id the row was filled for (fillRevoked); the check refuses
    -- a click once the row shows another mod (or none).
    c.check = function(id) local e = self.revList and self.revList[k] return e ~= nil and e.id == id end
    c.updSpec = { id = p .. ".upd", label = self:str("update"), place = { row = c.row }, onClick = function(_, id)
        if id ~= nil and self.onRevokedUpdate then self.onRevokedUpdate(id) end
    end }
    c.upd = ui.button.create(c.updSpec)
    c.unSpec = { id = p .. ".un", label = self:str("uninstall"), place = { row = c.row }, onClick = function(_, id)
        if id ~= nil and self.onRevokedUninstall then self.onRevokedUninstall(id) end
    end }
    c.un = ui.button.create(c.unSpec)
    c.drow = ui.row.create{ id = d, place = { list = rv.list } }
    c.whyH = ui.text.create{ id = d .. ".why", text = "", place = { row = c.drow, fill = 1 }, style = { font = "small", overflow = "ellipsis" } }
    rv.rows[k] = c
    rv.made = k
    return c
end

-- New entries into the revoked window's rows (only what changed); rows past the count hidden.
function Screen:fillRevoked(list)
    local ui = self.ui
    local rv = self.rv
    if not rv then return end
    self.revList = {}
    for i = 1, math.min(#(list or {}), Screen.REVOKED_MAX) do self.revList[i] = list[i] end
    for k = rv.made + 1, #self.revList do self:makeRevokedRow(k) end
    for k = 1, rv.made do
        local c, e = rv.rows[k], self.revList[k]
        if e then
            local name = cut(Screen.clean(e.name, 64), 64)
            if c.name ~= name then ui.text.set(c.nameH, name ~= "" and name or "-"); c.name = name end
            local ver = Screen.clean(e.version or "-", 64)
            if c.ver ~= ver then ui.text.set(c.verH, ver); c.ver = ver end
            local reason = type(e.reason) == "string" and e.reason ~= "" and e.reason or self:str("noReason")
            local okL, len = pcall(utf8.len, reason)
            if okL and len and len > Screen.REVOKED_REASON then reason = reason:sub(1, utf8.offset(reason, Screen.REVOKED_REASON + 1) - 1)
            elseif not (okL and len) then reason = cut(reason, Screen.REVOKED_REASON) end
            if c.why ~= reason then ui.text.set(c.whyH, reason); c.why = reason end
            local fix = type(e.fix) == "string" and e.fix or nil
            local label = fix and self:fmt("updateTo", Screen.clean(fix, 64)) or nil
            local bid = type(e.id) == "string" and #e.id >= 1 and #e.id <= 128 and e.id or nil -- the target (nil: unbound)
            local rebind = c.boundId ~= bid or c.bound == nil
            if rebind then c.boundId, c.bound = bid, true end
            if rebind or (label and c.updSpec.label ~= label) then
                if label then c.updSpec.label = label end
                c.updSpec.target, c.updSpec.check = bid, bid and c.check or nil
                ui.button.create(c.updSpec)
            end
            if c.updShown ~= (fix ~= nil) then ui.button.setVisible(c.upd, fix ~= nil); c.updShown = fix ~= nil end
            if rebind or c.unSpec.label ~= self:str("uninstall") then
                c.unSpec.label = self:str("uninstall")
                c.unSpec.target, c.unSpec.check = bid, bid and c.check or nil
                ui.button.create(c.unSpec)
            end
            if not c.visible then ui.row.setVisible(c.row, true); ui.row.setVisible(c.drow, true); c.visible = true end
        elseif c.visible then
            ui.row.setVisible(c.row, false); ui.row.setVisible(c.drow, false)
            c.visible = false
        end
    end
end

function Screen:openRevoked(list)
    local ui = self.ui
    self.revWin = ui.screen.open{ id = "revoked", theme = "polar-night" }
    if not self.rv then self:buildRevoked() else ui.text.set(self.rv.title, self:str("revokedTitle")) end
    self:setRevokedMessage(nil)
    self:fillRevoked(list)
    return self.revWin
end
function Screen:isRevokedOpen() return self.revWin ~= nil and self.ui.screen.isOpen(self.revWin) == true end
function Screen:closeRevoked()
    if self:isRevokedOpen() then self.ui.screen.close(self.revWin) end
end
function Screen:setRevokedMessage(text)
    local rv = self.rv
    if not rv then return end
    local ui = self.ui
    if text then
        text = cut(text, Screen.MAX_TEXT)
        if rv.msgText ~= text then ui.text.set(rv.msg, text); rv.msgText = text end
    end
    if rv.msgShown ~= (text ~= nil) then ui.text.setVisible(rv.msg, text ~= nil); rv.msgShown = text ~= nil end
end

-- ---------------------------------------------------------------- Configure

-- UI design system story 4 (MM 7, the mockup DS_ModConfigure): Configure is a smaller standard panel in the nucleus
-- theme, CFG_SIZE, titled with the mod's name under the eyebrow CONFIGURE. Its body (CFG_BODY: the card less its
-- padding and the footer; no tab bar) holds only the settings list (at the body's top left, the body's width, its
-- height less the note line), NO SETTINGS when there are none, and one note line under the list: CHANGES APPLY AT ONCE.,
-- or the NOT SAVED message while one stands. The version, the needs, the game build, where it runs and the problems are
-- the details panel's. Its key hints: A CHANGE, Y RESET ROW, X RESET ALL and B BACK.
function Screen:buildConfigure()
    local ui = self.ui
    local win = self.cfgWin
    local cfg = {}
    cfg.none = ui.text.create{ id = "cfg.none", text = self:str("noSettings"), place = { screen = win, corner = "top-left", gap = "normal" }, style = { font = "body" } }
    cfg.noneShown = true
    cfg.list = ui.list.create{ id = "cfg.list", size = Screen.cfgListSize(), place = { screen = win, absolute = { anchor = "top-left", x = 0, y = 0 } },
        onFocus = function(_, row) self:onSettingFocus(row) end }
    cfg.listShown = true
    cfg.note = ui.text.create{ id = "cfg.note", text = self:str("cfgNote"), place = { screen = win, corner = "bottom-left", gap = "tight" }, style = { font = "meta" } }
    cfg.noteText, cfg.noteShown = self:str("cfgNote"), true
    cfg.msg = ui.text.create{ id = "cfg.msg", text = "", place = { screen = win, corner = "bottom-left", gap = "tight" }, style = { font = "meta" } }
    ui.text.setVisible(cfg.msg, false)
    cfg.msgShown, cfg.msgText = false, ""
    cfg.hintSig = nil
    cfg.hints = ui.hints.create{ id = "cfg.hints", place = { screen = win }, items = self:cfgHintItems(), back = true }
    self.cfg = cfg
end

-- The settings list's box: the body's width, its height less the note line.
function Screen.cfgListSize()
    return { w = Screen.CFG_BODY.w, h = Screen.CFG_BODY.h - Screen.CFG_NOTE_H }
end

-- Configure's key hints: A CHANGE, Y / Delete RESET ROW, X / Shift+Delete RESET ALL (a click runs it too); core draws B BACK
-- at the right. UI design system story 39: the keyboard shows Del and Shift+Del as chips; an item with nothing to reset is
-- greyed (disabled: a click and the key do nothing), never hidden.
function Screen:cfgHintItems()
    local i = self.cfgFocus
    local e = i and self.settings and self.settings[i]
    local canRow = Screen.resettable(e) and Screen.isCustom(e)
    local canAll = false
    for j, x in ipairs(self.settings or {}) do
        if j > Screen.MAX_SETTINGS then break end
        if Screen.resettable(x) and Screen.isCustom(x) then canAll = true break end
    end
    return {
        { key = "a", label = self:str("change") },
        { key = "y", kb = "del", label = self:str("resetRow"), disabled = not canRow, onClick = function() self:resetRow() end },
        { key = "x", kb = "shiftdel", label = self:str("resetAll"), disabled = not canAll, onClick = function() self:resetAll() end },
    }
end
-- The signature of the items' labels and enabled state (a change sets the bar again).
function Screen:cfgHintSig()
    local items = self:cfgHintItems()
    return items[1].label .. "|" .. items[2].label .. (items[2].disabled and "!" or "") .. "|" .. items[3].label .. (items[3].disabled and "!" or "")
end
-- The bar follows the focused setting and the values: set again only when the signature changed. Never raises.
function Screen:refreshCfgHints()
    local cfg = self.cfg
    if not (cfg and cfg.hints) then return end
    local sig = self:cfgHintSig()
    if cfg.hintSig == sig then return end
    cfg.hintSig = sig
    pcall(self.ui.hints.set, cfg.hints, self:cfgHintItems())
end

-- The note line, or the NOT SAVED message in its place while one stands (nil: the note again).
function Screen:setCfgMessage(text)
    local cfg = self.cfg
    if not cfg then return end
    local ui = self.ui
    if text then
        text = cut(text, Screen.MAX_TEXT)
        if cfg.msgText ~= text then ui.text.set(cfg.msg, text); cfg.msgText = text end
    end
    if cfg.msgShown ~= (text ~= nil) then ui.text.setVisible(cfg.msg, text ~= nil); cfg.msgShown = text ~= nil end
    if cfg.noteShown ~= (text == nil) then ui.text.setVisible(cfg.note, text == nil); cfg.noteShown = text == nil end
end

-- A list row got the focus (core's onFocus, inside its hook): the focused setting, for RESET ROW.
function Screen:onSettingFocus(row)
    local id = row and row.id
    self.cfgFocus = type(id) == "string" and tonumber(id:match("^s(%d+)$")) or nil
    self:refreshCfgHints()
end

-- UI design system story 4: a setting's value as the player set it (a restart setting's saved value while its change
-- waits for the restart, else its value), whether it can be reset (a control the player changes, not lobby-only, with a
-- declared default) and whether it differs from its default (the custom marker).
function Screen.currentOf(e)
    if e.saved ~= nil then return e.saved end
    return e.value
end
function Screen.resettable(e)
    return type(e) == "table" and not e.readOnly and e.changeable ~= "lobby" and e.default ~= nil and Screen.controlOf(e) ~= "ro"
end
function Screen.isCustom(e)
    if type(e) ~= "table" or e.readOnly or e.default == nil then return false end
    local v = Screen.currentOf(e)
    return v ~= nil and v ~= e.default
end

-- Y (RESET ROW): the focused setting back to its default, through onSetting (a changed control's path); nothing for a
-- setting that can't be reset or already is its default. X (RESET ALL): every such setting that differs, no confirm.
-- Each returns how many it asked to set.
function Screen:resetRow()
    local i = self.cfgFocus
    local e = i and self.settings and self.settings[i]
    if not (Screen.resettable(e) and Screen.isCustom(e)) then return 0 end
    self:onSettingChange(i, e.default)
    return 1
end
function Screen:resetAll()
    local n = 0
    for i, e in ipairs(self.settings or {}) do
        if i > Screen.MAX_SETTINGS then break end
        if Screen.resettable(e) and Screen.isCustom(e) then self:onSettingChange(i, e.default); n = n + 1 end
    end
    return n
end

-- What control a declared setting gets: "cb" (bool), "ch" (enum), "sl" (bounded int/number), else "ro" (a text: the
-- value, or SET BY <SOURCE>); every readOnly setting is "ro". Returns kind, and for a slider its step.
function Screen.controlOf(e)
    if e.readOnly then return "ro" end
    if e.type == "bool" then return "cb" end
    if e.type == "enum" and type(e.values) == "table" and #e.values >= 1 and #e.values <= 64 then return "ch" end
    if (e.type == "int" or e.type == "number") and type(e.min) == "number" and type(e.max) == "number" and e.min < e.max then
        local step = type(e.step) == "number" and e.step > 0 and e.step or (e.type == "int" and 1 or (e.max - e.min) / 100)
        if (e.max - e.min) / step <= 10000 + 1e-9 then return "sl", step end
    end
    return "ro"
end

-- A setting's value as text (a read-only control).
function Screen:valueText(e)
    if e.source then return self:fmt("setBy", Screen.clean(e.source, 32)) end
    local v = e.value
    if v == nil then return self:str("unknown") end
    if type(v) == "boolean" then return self:str(v and "on" or "off") end
    if math.type(v) == "integer" then return tostring(v) end
    if type(v) == "number" then return string.format("%.10g", v) end
    return Screen.clean(v, 64)
end

local CONTROL_KINDS = { "cb", "ch", "sl", "ro" }

-- Setting row i (made once): the custom-value marker (an image cell that keeps its size: empty while the setting is its
-- default), the label (rowTitle), the controls, the restart mark.
function Screen:makeSettingRow(i)
    local ui = self.ui
    local p = "s" .. i
    local sc = { row = ui.row.create{ id = p, place = { list = self.cfg.list } }, visible = true, controls = {}, shown = {} }
    sc.mk = ui.image.create{ id = p .. ".mk", place = { row = sc.row }, size = Screen.MARKER, style = { tint = Screen.CUSTOM } }
    sc.custom = false
    sc.lbl = ui.text.create{ id = p .. ".lbl", text = "", place = { row = sc.row, fill = Screen.SETTING_FILL.label }, style = { font = "heading", overflow = "ellipsis" } }
    sc.lblText = ""
    self.sCells[i] = sc
    self.sMade = i
    -- Every control kind now, hidden, in the row's order (a row only appends): label, the four controls, the restart
    -- mark. fillSettings shows the one the setting needs and updates it with the same id.
    local place = { row = sc.row, fill = Screen.SETTING_FILL.control }
    local function nop() end
    sc.controls.cb = ui.checkbox.create{ id = p .. ".cb", checked = false, size = Screen.ICON, place = place, onChange = nop }
    sc.controls.ch = ui.choice.create{ id = p .. ".ch", options = { "-" }, place = place, onChange = nop }
    sc.controls.sl = ui.slider.create{ id = p .. ".sl", min = 0, max = 1, step = 1, place = place, onChange = nop }
    sc.controls.ro = ui.text.create{ id = p .. ".ro", text = "", place = place, style = { font = "body", overflow = "ellipsis" } }
    for _, k in ipairs({ "cb", "ch", "sl", "ro" }) do
        ui[({ cb = "checkbox", ch = "choice", sl = "slider", ro = "text" })[k]].setVisible(sc.controls[k], false)
        sc.shown[k] = false
    end
    sc.rs = ui.image.create{ id = p .. ".rs", place = { row = sc.row }, size = Screen.ICON }
    return sc
end

-- The control element for setting i of kind k, updated with its id (core updates it in place).
function Screen:control(i, k, e, step)
    local ui = self.ui
    local sc = self.sCells[i]
    local p = "s" .. i
    local place = { row = sc.row, fill = Screen.SETTING_FILL.control }
    local lobby = e.changeable == "lobby"
    local tip = lobby and self:str("lobbyOnly") or nil
    -- Story 26 (bound actions): every control acts for the mod this Configure was opened for (self.cfgBound), not for what
    -- the window shows by the time of the click. The checkbox is bound in core (target + check); the choice and the
    -- slider (no target in core) pass the key on to onSetting, which refuses a change for another mod.
    local k0 = self.cfgBound
    local h
    if k == "cb" then
        h = ui.checkbox.create{ id = p .. ".cb", checked = e.value == true, size = Screen.ICON, place = place, enabled = not lobby,
            tooltip = tip, target = k0, check = k0 and function(key) return self:cfgStill(key) end or nil,
            onChange = function(_, checked) self:onSettingChange(i, checked, k0) end }
    elseif k == "ch" then
        local opts, sel = {}, 1
        for j, v in ipairs(e.values) do
            -- story 17: core's label for the value (labels[value], 1-64 bytes) as written; else the value in Title Case
            -- (story 18). Only the display: the stored value is e.values[j]
            local raw = (type(e.labels) == "table" and type(v) == "string") and e.labels[v] or nil
            local lab = (type(raw) == "string" and #raw <= 64) and Screen.clean(raw, 64) or "" -- 65 bytes or more: not a label
            local o = Screen.clean(v, 64)
            opts[j] = lab:match("%S") and lab or (o ~= "" and Screen.titled(o) or "-")
            if v == e.value then sel = j end
        end
        h = ui.choice.create{ id = p .. ".ch", options = opts, selected = sel, place = place, enabled = not lobby, tooltip = tip,
            onChange = function(_, index) self:onSettingChange(i, e.values[index], k0) end }
    elseif k == "sl" then
        local function inRange(v) return type(v) == "number" and v == v and v >= e.min and v <= e.max end
        h = ui.slider.create{ id = p .. ".sl", min = e.min, max = e.max, step = step,
            value = inRange(e.value) and e.value or nil, defaultValue = inRange(e.default) and e.default or nil,
            place = place, enabled = not lobby, tooltip = tip,
            onChange = function(_, value)
                if value == nil then value = e.default end -- Default: the declared default
                if e.type == "int" and type(value) == "number" then value = math.tointeger(value) or value end
                self:onSettingChange(i, value, k0)
            end }
    else
        h = ui.text.create{ id = p .. ".ro", text = self:valueText(e), place = place, style = { font = "body", overflow = "ellipsis" } }
        ui.text.setTooltip(h, tip)
    end
    sc.controls[k] = h
    return h
end

function Screen:onSettingChange(i, value, key)
    if self.onSetting then self.onSetting(i, value, key) end
end

-- Story 26: a bound Configure control's click gate (core's `check`): Configure still shows the mod it was opened for
-- (main.lua's onCfgStill answers; without it nothing is refused).
function Screen:cfgStill(key)
    if self.onCfgStill == nil then return true end
    local ok, r = pcall(self.onCfgStill, key)
    return ok and r == true
end

local VIS = { cb = "checkbox", ch = "choice", sl = "slider", ro = "text" }

-- New values into the Configure window's settings list: one row per declared setting (at most 64), rows beyond the
-- count hidden, NO SETTINGS when there are none.
function Screen:fillSettings(settings)
    local ui = self.ui
    local cfg = self.cfg
    if not cfg then return end
    settings = settings or {}
    local count = math.min(#settings, Screen.MAX_SETTINGS)
    self.settings = settings
    local none = count == 0
    if cfg.noneShown ~= none then ui.text.setVisible(cfg.none, none); cfg.noneShown = none end
    if none then ui.text.set(cfg.none, self:str("noSettings")) end
    if cfg.listShown ~= not none then ui.list.setVisible(cfg.list, not none); cfg.listShown = not none end
    for i = 1, count do
        local e = settings[i]
        local sc = self.sCells[i] or self:makeSettingRow(i)
        local label = Screen.clean(e.label, 64)
        if label:match("^%s*$") then label = Screen.clean(e.key, 64) end
        if sc.lblText ~= label then ui.text.set(sc.lbl, label); sc.lblText = label end
        local help = Screen.clean(e.help, 256)
        if help:match("^%s*$") then help = nil end
        if sc.help ~= help then ui.text.setTooltip(sc.lbl, help); sc.help = help end
        local k, step = Screen.controlOf(e)
        sc.kind, sc.entry = k, e
        self:control(i, k, e, step)
        for _, other in ipairs(CONTROL_KINDS) do
            local want = other == k
            local h = sc.controls[other]
            if h and sc.shown[other] ~= want then ui[VIS[other]].setVisible(h, want); sc.shown[other] = want end
        end
        -- the restart mark, last in the row: the restart icon for a restart setting (dimmed until its change is
        -- pending), an empty spacer otherwise, so the controls line up
        local rsIcon = e.restart and "restart" or nil
        if sc.rsIcon ~= rsIcon or sc.rsDim ~= (not e.pendingRestart) then
            ui.image.set(sc.rs, { image = rsIcon and { icon = rsIcon } or false, dimmed = not e.pendingRestart })
            sc.rsIcon, sc.rsDim = rsIcon, not e.pendingRestart
        end
        local rsTip = e.restart and self:str("appliesAfterRestart") or nil
        if sc.rsTip ~= rsTip then ui.image.setTooltip(sc.rs, rsTip); sc.rsTip = rsTip end
        -- UI design system story 4: the custom marker while the value differs from the default
        local custom = Screen.isCustom(e)
        if sc.custom ~= custom then
            ui.image.set(sc.mk, { image = custom and { file = Screen.CUSTOM_IMAGE.file, minPx = Screen.CUSTOM_IMAGE.minPx } or false })
            sc.custom = custom
        end
        if not sc.visible then ui.row.setVisible(sc.row, true); sc.visible = true end
    end
    for i = count + 1, self.sMade do
        local sc = self.sCells[i]
        if sc.visible then ui.row.setVisible(sc.row, false); sc.visible = false end
    end
    self:refreshCfgHints() -- UI design system story 39: RESET ROW / RESET ALL grey while there is nothing to reset
end

-- Setting i's control back to value, without a callback (a refused or failed set).
function Screen:setControl(i, value)
    local sc = self.sCells[i]
    if not sc or not sc.entry then return end
    local ui, e = self.ui, sc.entry
    local h = sc.controls[sc.kind]
    if sc.kind == "cb" then ui.checkbox.set(h, value == true)
    elseif sc.kind == "ch" then
        for j, v in ipairs(e.values) do if v == value then ui.choice.set(h, j) end end
    elseif sc.kind == "sl" then
        if type(value) == "number" and value >= e.min and value <= e.max then ui.slider.set(h, value) else ui.slider.set(h, nil) end
    end
end

-- Configure's panel title: the mod's name (control bytes as spaces), cut to TITLE_MAX bytes; - when it has none.
function Screen.cfgTitle(row)
    local t = Screen.clean(row and row.name, Screen.TITLE_MAX)
    if t:match("^%s*$") then t = Screen.clean(row and (row.folder or row.key), Screen.TITLE_MAX) end
    if t:match("^%s*$") then t = "-" end
    return t
end

function Screen:openConfigure(n, settings)
    local row = self.data[n]
    if not row then return nil end
    local ui = self.ui
    self.cfgRow = n
    local ck = row.key
    self.cfgBound = type(ck) == "string" and #ck >= 1 and #ck <= 128 and ck or nil -- story 26: the controls' target
    self.cfgWin = ui.screen.open{ id = "configure", theme = "polar-night", title = Screen.cfgTitle(row), eyebrow = self:str("configureEyebrow"),
        size = { w = Screen.CFG_SIZE.w, h = Screen.CFG_SIZE.h }, actions = {
            x = function() self:resetAll() end, y = function() self:resetRow() end, -- the pad's X and Y
            resetRow = function() self:resetRow() end, resetTab = function() self:resetAll() end } } -- UI design system story 38: Delete, Shift+Delete
    if not self.cfgMade then
        self:buildConfigure()
        self.cfgMade = true
    else
        local cfg = self.cfg
        if cfg.noteText ~= self:str("cfgNote") then ui.text.set(cfg.note, self:str("cfgNote")); cfg.noteText = self:str("cfgNote") end
    end
    self.cfgFocus = nil
    self:setCfgMessage(nil)
    self:fillSettings(settings or {}) -- ends with refreshCfgHints
    return self.cfgWin
end

return Screen
