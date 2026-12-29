-- Mod Manager v2 story 9 (layout D), rebuilt by v2 story 13 on core story 55's pieces and by UI design system story 4
-- on core's standard panel in the polar-night theme: the one window, id "main". A panel (screen.open{ title, eyebrow }),
-- core's tab bar in its top bar (INSTALLED with its update count, BROWSE), one filter row, one 38-unit list row per mod
-- with no action button (direction A, v2 story 16: INSTALLED rows have an on/off box), the details panel that holds every
-- action and follows the selected row, the message line, the footer and core's key-hint bar (B BACK at its right). Through core.ui only (Nucleus >= 0.45.1; v2 story 14: its drop-down and filter line). Rows (rows.lua) decides what each tab lists, the
-- row's action, its state column and its flag.
--
--   local m = Manager.new(ui, strings)
--   m:open(data, lang, size)   opens the window (or brings it back): INSTALLED, filters reset, the panel always shown; size: the viewport in layout units (main.lua layoutSize)
--   m:update(data)             new data into the open window
--   m:isOpen() -> boolean
--   m:switchTab(tab)           "installed" | "browse" (a disabled tab: nothing)
--   m:setMessage(text | nil)   the message line (bottom left)
--   m:setPending(count)        the pending text while count > 0; m:setRestartable(on) RESTART NOW with it (without it the
--                              text says to quit from the game's menu and start the game again)
--   m:setInstalling(on)        while a stage or unstage runs, the panel's INSTALL / UPDATE / UNINSTALL are disabled
--   m:refreshIcons()           v2 story 12: the rows' and the panel's tile or icon again (an icon became ready)
--   m:updateAll()              v2 story 13: UPDATE ALL (the filter row's button)
--   m.tab, m.shown, m.matched, m.total, m.filters, m.panelKey, m.boxes   the window's state now
--   m.base, m.plates, m.counts   v2 story 14: the filter line's total (SHOWING X OF Y's Y), its plates and each shown
--                              drop-down's counts ({ [k] = { n, ... } })
--   m:clearFilters(focusMove)  v2 story 14: CLEAR (the filter line's onClear, after core's hook)
-- data = { inv = <inventory rows>, cat = <Catalog.model rows>, rev = <revoked rows>, state = "checking" | "ok" | "copy" |
--          "unavailable" | "refused" | "error" | "none", outcome, buildKnown, indexIssued, revokedIssued, now,
--          pending = { [id] = true }, catalog = <boolean: core.catalog exists>, canUninstall = <boolean>,
--          recorded = { [<lower-case folder>] = true } | nil (v2 story 19: the owners core's installed.txt has records for; nil
--          when it could not be read),
--          images = <boolean: core has ui.image.file and ui.image.status>, iconReady = { [sha256] = true },
--          pauseOn = <core.pause exists>, isPaused = <the pause record exists>, paused = <rows.lua's paused set> }
-- v2 story 12: a row or the panel shows the item's icon ({ cache = <sha256> }, 56 units) in place of its letter tile when
-- the sha is ready (core fetched it this session), images is true and the sha has not failed: image.status is read
-- after the source is set and once more about 600 ms later while it says pending; "failed" marks the sha bad for the
-- session (m.iconBad) and every element showing it goes back to the letter tile. Logs ICON show <row|panel> <id>
-- as=<icon|letter> and ICON failed <id> <reason>, only on change and for at most MAX_ICON_LOGS ids.
-- Callbacks the caller sets (each runs after core's hook, through defer): onInstall(id) (INSTALL or UPDATE),
-- onUpdateAll(ids) (UPDATE ALL), onUninstall(id), onConfigure(invKey), onToggle(invKey), onForget(invKey) (FORGET MY ANSWER, story 58), onRevoked(id) (DETAILS on a
-- revoked row: the revoked window), onRefresh(), onReport() (v2 story 18: SAVE PROBLEM REPORT, X, F3), onRestart(), onPause() (PAUSE MODS), onEnable() (RESUME
-- MODS), onBeforeTab(tab) -> data | nil (before a switch fills), onTab(tab) (after it), onFilled(tab, shown, matched,
-- total, all) (after every fill), onDetails(item, lines) (DETAILS showed the panel); defer(what, fn); after(ms, what, fn)
-- (v2 story 12: fn about ms later; defer when unset); log(fmt, ...) (INFO lines); warn(fmt, ...) (one WARN line: v2
-- story 14's missing kinds); hasFilterKinds (v2 story 14: core has ui.dropdown.create and ui.filterline.create; nil:
-- whether core.ui has the two modules); focusedId() -> the id of the element focus is on, or nil when unknown (v2 story
-- 14: CLEAR's focus rule; core's public API has no such query, so in game it is nil and focus stays).
--
-- Layout (UI design system story 4: core's standard panel in the polar-night theme, the approved mockup DS_ModManager;
-- canvas units, the card core's default 1500 x 876):
--   the title block:  MOD MANAGER under the eyebrow FIELD TERMINAL MODIFICATIONS, outside the card (core draws it).
--   area "tabs":      the tab bar "tabs" (installed with the badge "(n)", browse), centred in the card's top bar.
--   area "banner":    the notice pz (level warn, MODS PAUSED: ..., its action RESUME MODS), only when the mods were
--                     paused at the open; it spans the card's inner width.
--   body, top-left:   the filter row flt (the search box q, then v2 story 14's drop-downs, each after its label f.<k>.l:
--                     SHOW f.show and CATEGORY f.cat on INSTALLED, CATEGORY, SCOPE f.scope and FOR f.for on BROWSE, each
--                     option with its count; UPDATE ALL upall on INSTALLED while there are updates); under it core's
--                     active-filter line fline (SHOWING X OF Y, a plate per active filter, CLEAR: a click, R or the
--                     right stick pressed); the list (a fixed box). Without core's ui.dropdown and ui.filterline: one
--                     WARN, the search box and UPDATE ALL only.
--   top-right:        the details panel dp, the list's side panel, in a fixed box beside the list (down at the list's
--                     top), always shown (story 16: no X, no F2).
--   bottom-left:      the message line msg (always shown: the message, else CHANGES APPLY AFTER A RESTART. (without
--                     RESTART NOW: and how to restart) while changes are pending, else story 4's status line, else its
--                     age line, else blank).
--   bottom-right:     the footer row foot (REFRESH, PAUSE MODS, RESTART NOW), a plain row.
--   the footer:       core's hint bar "hints" (A ACTIONS while the panel has a button, Y SEARCH, F1 FULL TEXT, LB/RB TABS; B BACK
--                     at the right).
--   row m<n>:         INSTALLED: the state column (the mark m<n>.sm and the word m<n>.sw, a caption), the letter tile
--                     m<n>.ic or the icon m<n>.im, the name button m<n>.nm (cut here to fit) and the version m<n>.vr
--                     (meta) right after it, the spacer m<n>.sp, the flag (m<n>.fi and m<n>.ft, at most one); the
--                     box m<n>.cb is a focus stop (Left from the name). m<n>.nm is a button with no face: the row's stop
--                     (v2 story 16, direction A: no action button). BROWSE: the tile or icon, m<n>.nm and m<n>.vr, then
--                     m<n>.tx in the spacer's place (m<n>.ds the description, m<n>.sub the state and primary category), the
--                     warning image m<n>.w.
-- Nothing resizes the card while it is open: the boxes are computed once per open from the card and the viewport.
-- Rows are made as first needed and hidden past the count, never removed. Every click is addressed by the item's key
-- at the click; when the list changed meanwhile, nothing runs and the message reads MOD LIST CHANGED.
local Screen = require("screen")
local Catalog = require("catalog")
local Rows = require("rows")
local Cats = require("catalogs")
local CatView = require("catview")
local SV = require(Rows.CORE:lower() .. ".semver")

local Manager = {}
Manager.__index = Manager

Manager.ICON = Screen.ICON
Manager.TILE = 56             -- the letter tile's minimum width
Manager.SEARCH_W = 240
-- v2 story 14: the drop-downs' widths (canvas units; core's 96..1024), sized so INSTALLED's row (search, SHOW, CATEGORY,
-- UPDATE ALL) and BROWSE's (search, CATEGORY, SCOPE, FOR) each fit one row of the card's body at 1280x720; CATEGORY
-- holds PERFORMANCE & OPTIMIZATION, SCOPE HOST, PLAYERS OPTIONAL. LINE_ID the filter line's id, PLATE_CHARS a plate's
-- characters (core's bound), FILTER_LABEL each filter's label key.
Manager.DD_W = { show = 190, cat = 350, scope = 300, ["for"] = 210 }
Manager.LINE_ID = "fline"
Manager.PLATE_CHARS = 64
Manager.FILTER_LABEL = { show = "showFilter", cat = "category", scope = "scopeFilter", ["for"] = "forFilter", src = "catCatalog" }
-- catalogs by URL (story 5): the CATALOG filter's width (it has no label: its choices say "Catalog: ..."), and the state
-- column's width while a row says CATALOG UNREACHABLE or CATALOG REMOVED
Manager.SRC_W, Manager.STATE_WIDE = 360, 140
-- UI design system story 4: the standard panel's body and the boxes in it (canvas units), worked out from core's panel
-- in the polar-night theme: CARD the card's outer size (core's default theme.panel w x h: screen.open names no size),
-- CARD_PAD its padding (theme.window.padding), TOP_H the top bar and its rule (theme.panel.tabBar 78 + rule 1), HINT_H
-- the footer (theme.hints.height 40 + its gap 12), BANNER_H the banner area while the paused notice shows
-- (theme.notice.height), CARD_MARGIN core's clamp on a narrow viewport (theme.window.margin). In the body: INSET a
-- corner stack's inset ("normal": nucleus's space.l), GAP the list's gap under the filter row and the bottom stacks'
-- inset ("tight": space.s), STACK_GAP core's room between the top and bottom stacks (theme.window.stackGap); FLT_H and
-- FOOT_ROW_H the filter row's and the footer row's height with room to spare (a 44-unit button or drop-down in its row);
-- LINE_H v2 story 14's filter line under it (its CLEAR button, 44 at most), a GAP before it. HEAD_H: from the body's top
-- to the list's top (Manager.headH: without the line, less LINE_H and its gap); FOOT_H: from the list's bottom to the
-- body's bottom. PANEL_W the details panel's box.
Manager.CARD = { w = 1500, h = 876 }
Manager.CARD_PAD, Manager.CARD_MARGIN, Manager.TOP_H, Manager.HINT_H, Manager.BANNER_H = 24, 32, 79, 52, 40
Manager.INSET, Manager.GAP, Manager.STACK_GAP = 24, 12, 24
Manager.FLT_H, Manager.FOOT_ROW_H, Manager.LINE_H = 56, 56, 44
Manager.HEAD_H = Manager.INSET + Manager.FLT_H + Manager.GAP + Manager.LINE_H + Manager.GAP
function Manager.headH(noLine) return noLine and (Manager.INSET + Manager.FLT_H + Manager.GAP) or Manager.HEAD_H end
Manager.FOOT_H = Manager.STACK_GAP + Manager.FOOT_ROW_H + Manager.GAP
Manager.PANEL_W = 560
-- v2 story 25: NO MODS MATCH in the middle of the empty list: its text's minimum width is the list's (core's most is
-- 1024), and about a body line's height to centre it by.
Manager.NOMATCH_W, Manager.NOMATCH_H = 1024, 28
Manager.PANEL_PAD = 12        -- the panel's own padding (core's "normal": nucleus's space.s)
Manager.PANEL_WRAP = Manager.PANEL_W - 2 * Manager.PANEL_PAD   -- a panel text's wrap width
Manager.CAPTION_W = 144       -- the caption column of the panel's caption / value rows (CATEGORY, WHO NEEDS IT, NEEDS)
Manager.VALUE_WRAP = Manager.PANEL_WRAP - Manager.CAPTION_W - Manager.GAP -- a value's wrap width beside its caption
Manager.NEED_WRAP = Manager.VALUE_WRAP - Screen.ICON - Manager.GAP     -- a need's, beside its icon
Manager.LIST_MIN = { w = 400, h = 200 }
Manager.MAX_ROWS = 250        -- core's list holds 256 children
Manager.STATE_W = 108         -- the state column's word: its minimum width (UI design system story 4: the mockup's)
Manager.ROW_NAME_CHARS = 32   -- a row's name is cut here with an ellipsis (it hugs: its version follows it)
Manager.ELLIPSIS = "\u{2026}"
Manager.DESC_LINES, Manager.DESC_WIDTH = 4, 60
Manager.DEP_LINES = 4
-- The panel's text widths have no maximum (core sizes a text to its content), so its lines are cut in characters: a
-- 64-character name in the heading font made the card wider than a 1280x720 viewport (VM layout run 1). v2 story 13:
-- its other texts wrap at the panel's width (core's text wrap, PANEL_WRAP; a need line beside its icon NEED_WRAP), each
-- at most PANEL_WRAP_LINES lines of about PANEL_LINE_CHARS characters.
Manager.PANEL_TITLE_CHARS, Manager.PANEL_LINE_CHARS, Manager.PANEL_WRAP_LINES = 30, 64, 2
Manager.VALUE_LINE_CHARS = 40 -- a value's line beside its caption (VALUE_WRAP)
Manager.STATUS_LINES = 3
-- v2 story 13: the panel's height budget (canvas units): its fixed parts (the tile row, the title, the version line,
-- the actions or the always-on line, the padding) and one text line with the gap; lines past the box are dropped,
-- SOURCE first (Manager.panelBudget).
Manager.PANEL_FIXED, Manager.PANEL_LINE_H = 224, 32
Manager.MAX_LOG_ROWS = 250
Manager.MAX_NEEDTEXT_LOGS = 512
Manager.ICON_PX = 56          -- v2 story 12: the panel's icon, the tile's size
Manager.ROW_H = 38            -- story 16 (direction A): every list row is this high (core's list rowHeight, units)
Manager.MARK_ICON = 16        -- a third-party catalog's icon in a row's mark
Manager.ROW_ICON = 32         -- story 16: a row's icon and letter tile (the panel keeps ICON_PX)
Manager.ICON_RECHECK_MS = 600 -- v2 story 12: image.status read again once while pending
Manager.REFOCUS_MS = 300      -- UI design system story 4: the first row's focus again after the panel settles
Manager.MAX_ICON_LOGS = 512   -- v2 story 12: distinct (where, id) pairs whose ICON show line is logged
Manager.PAUSED_IMAGE = "img/paused.png" -- v2 story 13: the paused mark (two bars, ours: img/draw.ps1)
-- v2 story 13: colours (linear RGB) of the state column's marks and the flags' icons; the word always goes with them.
Manager.COLOUR = {
    light = { r = 0.823, g = 0.855, b = 0.846, a = 1 },  -- #eaeeed
    dim = { r = 0.325, g = 0.366, b = 0.408, a = 1 },    -- #9aa3ab
    yellow = { r = 0.807, g = 0.479, b = 0.069, a = 1 }, -- #e8b84a
    red = { r = 0.871, g = 0.216, b = 0.162, a = 1 },    -- #f08070
    custom = Screen.CUSTOM,                              -- #e8b84a: Configure's custom-value marker (UI design system story 4)
}
-- The state column: key -> { mark (an image source), colour, word }.
Manager.STATE = {
    always = { image = { icon = "lock" }, colour = "light", word = "stateAlways" },
    on = { image = { icon = "checkbox-on" }, colour = "light", word = "stateOn" },
    off = { image = { icon = "checkbox-off" }, colour = "dim", word = "stateOff" },
    paused = { image = { file = Manager.PAUSED_IMAGE }, colour = "yellow", word = "statePaused" },
    onAfter = { image = { icon = "checkbox-on" }, colour = "yellow", word = "stateOnAfter" },
    offAfter = { image = { icon = "checkbox-off" }, colour = "yellow", word = "stateOffAfter" },
}
-- The flag: key -> { icon, colour, word }.
Manager.FLAG = {
    staged = { icon = "restart", colour = "yellow", word = "flagStaged" },
    revoked = { icon = "warning", colour = "red", word = "flagRevoked" },
    needs = { icon = "warning", colour = "yellow", word = "flagNeeds" },
    update = { icon = "restart", colour = "yellow", word = "flagUpdate" },
}
local SHOW_KEY = { all = "showAll", on = "showOn", off = "showOff", updates = "showUpdates", problems = "showProblems" }
local STATE_KEY = { pending = "pendingRestart", paused = "paused", revoked = "stRevoked", off = "stOff", installed = "stInstalled",
    available = "stAvailable", ["other-build"] = "stOtherBuild", conflict = "stConflict", elsewhere = "stElsewhere" }
local cut = Screen.cut

function Manager.new(ui, strings)
    return setmetatable({ ui = ui, S = strings, lang = "en", tab = "installed", made = 0, cells = {}, shown = {}, matched = 0,
        total = 0, base = 0, plates = {}, counts = {}, countSig = {}, filters = { q = "", ["for"] = "game", show = "all" }, panelKey = nil, entryId = nil,
        d = { inv = {}, cat = {}, rev = {}, state = "none", pending = {} }, message = nil, pending = 0, restartable = false,
        installing = false, texts = {}, vis = {}, logged = {}, iconBad = {}, iconLogged = {}, nIconLogged = 0,
        needLogged = {}, nNeedLogged = 0, pausedOpen = false }, Manager)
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

-- ---------------------------------------------------------------- sizes (pure)
-- UI design system story 4: the panel's body for a viewport (layout units; nil: core's default 1920 x 1080), as core
-- works it out (screen.lua SC._panelLayout): the card's inner width (the card clamped to the viewport less the margin
-- across, less the padding) and the body's height: the card less its padding, the top bar, the footer and, while the
-- paused notice shows (banner), the banner area. The canvas is 1080 units high on every screen, so the card keeps its
-- height (1500 - 2 x 24 = 1452 x 876 - 48 - 79 - 52 = 697, 657 with the banner).
function Manager.cardInner(vp, banner)
    vp = vp or { w = 1920, h = 1080 }
    local ow = Manager.CARD.w
    local mw = vp.w - 2 * Manager.CARD_MARGIN
    if mw > 0 and ow > mw then ow = mw end
    local h = Manager.CARD.h - 2 * Manager.CARD_PAD - Manager.TOP_H - Manager.HINT_H - (banner and Manager.BANNER_H or 0)
    return { w = math.max(ow - 2 * Manager.CARD_PAD, 0), h = math.max(h, 0) }
end

-- The fixed boxes for a viewport: { list = { w, h } (with the panel), panelW,
-- panelTop (the panel's offset down from the body's top: the list's top), titleMin (the panel title's minimum width: it
-- fixes the panel's width), lines (the panel's text lines that fit), inner (the body) }. notice: the paused notice
-- shows in the banner area (the body is shorter by it). noLine (v2 story 14): no filter line (an older core): the list
-- starts higher.
function Manager.boxes(vp, notice, noLine)
    local inner = Manager.cardInner(vp, notice)
    local head = Manager.headH(noLine)
    local h = math.max(Manager.LIST_MIN.h, inner.h - head - Manager.FOOT_H)
    local full = inner.w - 2 * Manager.INSET
    local w = math.max(Manager.LIST_MIN.w, full - Manager.PANEL_W - Manager.INSET)
    return { list = { w = math.floor(w), h = math.floor(h) },
        panelW = Manager.PANEL_W, panelTop = head,
        titleMin = Manager.PANEL_WRAP - Manager.ICON_PX - Manager.GAP,
        lines = math.max(1, math.floor((h - Manager.PANEL_FIXED) / Manager.PANEL_LINE_H)), inner = inner }
end

-- The lines a panel text takes: about PANEL_LINE_CHARS characters each (chars: a value beside its caption,
-- VALUE_LINE_CHARS), at least 1, at most PANEL_WRAP_LINES.
local function weight(t, chars)
    if type(t) == "table" then t = t.text end
    if type(t) ~= "string" then return 1 end
    local okL, n = pcall(utf8.len, t)
    if not (okL and n) then n = #t end
    return math.max(1, math.min(Manager.PANEL_WRAP_LINES, math.ceil(n / (chars or Manager.PANEL_LINE_CHARS))))
end
Manager._weight = weight

-- The panel's lines cut to a budget of n text lines (a wrapped text counts its lines; the always-on line counts too):
-- SOURCE first, then the
-- description down to 2 lines, then the status lines down to 1, then CATEGORY, then the needs down to 1 (with AND n
-- MORE), then the hand-installed line (lockHand), then WHO NEEDS IT, then the rest of the description. l as panelLines'; changed in place and returned.
function Manager.panelBudget(l, n)
    local function count()
        local c = #l.desc + (#l.needs == 0 and 1 or 0) -- NEEDS NOTHING ELSE (a need's row holds the caption)
        if l.descCut then c = c + 1 end -- story 17: the …more button's row
        local V = Manager.VALUE_LINE_CHARS
        for _, x in ipairs(l.needs) do c = c + weight(x, V) end
        for _, x in ipairs(l.st) do c = c + weight(x) end
        for _, k in ipairs({ "more", "src", "lock" }) do if l[k] then c = c + weight(l[k]) end end
        for _, k in ipairs({ "cat", "who", "from" }) do if l[k] then c = c + weight(l[k], V) end end
        if l.ban then c = c + weight(l.ban) + 1 end
        return c
    end
    local own = l.descOwn or #l.desc -- the lines that are the description (a map mod's credits lines are not)
    if count() > n then l.src = nil end
    -- story 17: a description line removed here cuts it: the panel shows …more (descCut) and its line counts at once
    while count() > n and #l.desc > 2 do table.remove(l.desc); if #l.desc < own then l.descCut = true end end
    while count() > n and #l.st > 1 do table.remove(l.st) end
    if count() > n then l.cat = nil end
    while count() > n and #l.needs > 1 do
        l.hidden = (l.hidden or 0) + 1
        table.remove(l.needs)
        l.more = true
    end
    -- v2 story 18: the hand-installed line (story 19) goes before WHO NEEDS IT: a mod with three needs lost WHO NEEDS IT to it
    if count() > n and l.lockHand then l.lock = nil end
    -- catalogs by URL: "Installed from" goes before WHO NEEDS IT when it says official or no catalog (the row's mark
    -- says the same); an added catalog's stays
    if count() > n and l.fromPlain then l.from = nil end
    if count() > n then l.who = nil end
    while count() > n and #l.desc > 0 do table.remove(l.desc); if #l.desc < own then l.descCut = true end end -- the rest of the description last
    return l
end

-- The list, again with the same id: its size follows the boxes and the panel (core updates it in place).
function Manager:makeList()
    local ls = self.boxes.list
    self.listSz = ls
    -- story 16 (direction A, core's UI-28): one selection (a click, or pad / key focus; hover only lights a row, with the
    -- theme's surface fill, so the list's own fill is "dark", never the default surface); rowHeight 38; entry = the
    -- panel's first button (A, Enter or Right on a row moves focus there, B or Escape back). It varies with the mod, so
    -- the list is created again (the same id replaces it) when it changes (Manager:fillPanel).
    self.list = self.ui.list.create{ id = "list", size = ls, place = { screen = self.win, corner = "top-left", gap = "tight" },
        onFocus = function(_, row) self:onRowFocus(row) end, side = self.dp, style = { background = "dark" },
        rowHeight = Manager.ROW_H, entry = self:entryHandle(),
        freezeWhenCovered = true } -- story 26: a window above (Configure) freezes the panel's mod: no onFocus while covered
end

-- The panel's button that A on a row moves into (its first visible one but UNINSTALL), or nil: A does nothing then.
function Manager:entryHandle()
    local id = self.entryId
    local p = self.p
    if not (id and p) then return nil end
    return p[Manager.ENTRY_FIELD[id]]
end
Manager.ENTRY_FIELD = { ["dp.tog"] = "tog", ["dp.inst"] = "inst", ["dp.cfg"] = "cfg", ["dp.det"] = "det", ["dp.fg"] = "fg" }
Manager.ENTRY_ORDER = { "dp.tog", "dp.inst", "dp.cfg", "dp.det", "dp.fg" } -- the panel's buttons, left to right; UNINSTALL apart below

-- ---------------------------------------------------------------- the window, once
function Manager:options(kind)
    local o = { self:str("all") }
    if kind == "cat" then for _, c in ipairs(Catalog.CATEGORIES) do o[#o + 1] = self:str("cat." .. c) end
    elseif kind == "scope" then for _, s in ipairs(Catalog.SCOPES) do o[#o + 1] = self:str("scope" .. Screen.SCOPE_KEY[s]) end
    elseif kind == "show" then
        o = {}
        for _, v in ipairs(self.showValues) do o[#o + 1] = self:str(SHOW_KEY[v]) end
    elseif kind == "src" then
        o = { self:str("catFilterAll"), self:fmt("catFilterOne", self:str("markOfficial")) }
        for _, c in ipairs(self.d.srcList or {}) do o[#o + 1] = self:fmt("catFilterOne", Cats.markName(c.name)) end
    else o = { self:str("forGame"), self:str("forReady"), self:str("forAll") } end
    return o
end

-- SHOW's values: every one with the catalog; without it no UPDATES (nothing knows an update).
function Manager:makeShowValues()
    local v = {}
    for _, s in ipairs(Rows.SHOW) do if s ~= "updates" or self.d.catalog == true then v[#v + 1] = s end end
    self.showValues = v
end

-- v2 story 14: filter k's values in option order (false: ALL), its default and the index of its value now.
local FILTER_DEFAULT = { show = "all", cat = false, scope = false, ["for"] = "game", src = false }
function Manager:filterValues(k)
    if k == "show" then return self.showValues or Rows.SHOW end
    if k == "for" then return Catalog.FOR end
    if k == "src" then
        local v = { false, Cats.OFFICIAL }
        for _, c in ipairs(self.d.srcList or {}) do v[#v + 1] = c.id end
        return v
    end
    local v = { false }
    for _, x in ipairs(k == "cat" and Catalog.CATEGORIES or Catalog.SCOPES) do v[#v + 1] = x end
    return v
end
function Manager:filterIndex(k)
    local cur = self.filters[k]
    if cur == nil then cur = FILTER_DEFAULT[k] end
    for i, x in ipairs(self:filterValues(k)) do if x == cur then return i end end
    return 1
end
-- A filter differs from its default (an active filter: a plate on the line).
function Manager:filterActive(k)
    local cur = self.filters[k]
    if cur == nil then cur = FILTER_DEFAULT[k] end
    return cur ~= FILTER_DEFAULT[k]
end

-- Whether core has the drop-down and the filter line (v2 story 14): main.lua's core.has answer, else core.ui's modules.
function Manager:filterKinds()
    if self.hasFilterKinds ~= nil then return self.hasFilterKinds == true end
    return type(self.ui.dropdown) == "table" and type(self.ui.filterline) == "table"
end

-- A plate's text: "<FILTER>: <CHOICE>" (the search: SEARCH: <text>), control characters as spaces, cut to PLATE_CHARS
-- characters with an ellipsis.
function Manager:plate(label, value)
    local s = Catalog.clean(self:fmt("plate", label, Catalog.clean(value, 256)), 512)
    local okL, n = pcall(utf8.len, s)
    if not (okL and n) then return Catalog.cutChars(s, Manager.PLATE_CHARS) end
    if n <= Manager.PLATE_CHARS then return s end
    return Catalog.cutChars(s, Manager.PLATE_CHARS - 1) .. Manager.ELLIPSIS
end
-- The current tab's active filters as plates: the search first (the row's order), then the tab's drop-downs.
function Manager:platesNow()
    local out = {}
    local q = self.filters.q or ""
    -- only a search that filters (a searchable term), its text trimmed
    if #Catalog.terms(q) > 0 then out[#out + 1] = self:plate(self:str("searchLabel"), (q:gsub("^%s+", ""):gsub("%s+$", ""))) end
    for _, k in ipairs(Rows.FILTERS[self.tab] or {}) do
        if self:filterActive(k) then
            local choice = self:options(k)[self:filterIndex(k)] or "?"
            -- the CATALOG filter's choices already say "Catalog: <name>"
            out[#out + 1] = k == "src" and cut(choice, 256) or self:plate(self:str(Manager.FILTER_LABEL[k]), choice)
        end
    end
    return out
end

function Manager:tabList()
    local t = { { id = "installed", label = self:str("tabInstalled") }, { id = "browse", label = self:str("tabBrowse"), disabled = not self:catalogTabs() } }
    if self.d.catalogsTab == true then t[3] = { id = "catalogs", label = self:str("tabCatalogs") } end
    return t
end

-- catalogs by URL (story 5): the CATALOG filter (only with an added catalog) and the CATALOGS tab
function Manager:buildCatalogs()
    local ui = self.ui
    if self.d.catalogsTab ~= true then return end
    if self.kinds then
        self.dd.src = ui.dropdown.create{ id = "f.src", options = self:options("src"), selected = 1, width = Manager.SRC_W,
            place = { screen = self.win, absolute = { anchor = "top-right", x = -Manager.INSET, y = Manager.INSET + Manager.FLT_H + Manager.GAP } },
            onChange = function(_, i) self:onDropdown("src", i) end }
        self.vis["f.src"] = true
        self:show("dropdown", "f.src", self.dd.src, false)
    end
    self.view = CatView.new(ui, self.S, {
        defer = function(what, fn) later(self, what, function() if self:isOpen() then fn() end end) end,
        log = function(fmt, ...) info(self, fmt, ...) end,
        onAdd = function() if self.onCatalogAdd then self.onCatalogAdd() end end,
        onRefreshAll = function() if self.onCatalogRefresh then self.onCatalogRefresh(nil) end end,
        onRefresh = function(id) if self.onCatalogRefresh then self.onCatalogRefresh(id) end end,
        onRemove = function(id) if self.onCatalogRemove then self.onCatalogRemove(id) end end,
        onSelect = function() self:applyPrompt(); self:applyFooter() end })
    self.view:build(self.win, self.boxes.list, self.boxes.panelTop)
end

function Manager:build()
    local ui = self.ui
    local win = self.win
    local function tl() return { screen = win, corner = "top-left", gap = "normal" } end
    -- the tabs: core's tab bar in the panel's top bar (LB/RB and Q/E select with wrap; a disabled tab is skipped)
    self.tabSel = "installed"
    self.tabBar = ui.tabs.create{ id = "tabs", place = { screen = win, area = "tabs" }, selected = "installed",
        tabs = self:tabList(),
        onSelect = function(id) later(self, "the " .. tostring(id) .. " tab", function() self:switchTab(id, true) end) end }
    self.tabDisabled = not self:catalogTabs()
    self.badge = nil
    -- the filters, one row
    local flt = ui.row.create{ id = "flt", place = tl() }
    self.fltRow = flt
    self.qSpec = { id = "q", text = "", hint = self:str("searchHint"), width = Manager.SEARCH_W, maxChars = Catalog.MAX_QUERY,
        place = { row = flt }, tooltip = self:str("searchTip"),
        onChange = function(_, text) self:onSearch(text, false) end, onCommit = function(_, text) self:onSearch(text, true) end }
    self.q = ui.textbox.create(self.qSpec)
    self.qLang = self.lang
    self.fl, self.dd, self.ddSig = {}, {}, {}
    self:makeShowValues()
    -- v2 story 14: core's drop-downs (each after its label; the counts come with the first fill) and, under the row,
    -- core's active-filter line; neither on an older core (one WARN: the search still works)
    if self.kinds then
        for _, k in ipairs({ "show", "cat", "scope", "for" }) do
            self.fl[k] = ui.text.create{ id = "f." .. k .. ".l", text = self:str(Manager.FILTER_LABEL[k]), place = { row = flt }, style = { font = "body" } }
            self.dd[k] = ui.dropdown.create{ id = "f." .. k, options = self:options(k), selected = 1, place = { row = flt }, width = Manager.DD_W[k],
                onChange = function(_, i) self:onDropdown(k, i) end }
            self.vis["f." .. k .. ".l"], self.vis["f." .. k] = true, true
        end
    end
    self.upSpec = { id = "upall", label = self:fmt("updateAll", 0), place = { row = flt },
        onClick = function() later(self, "UPDATE ALL", function() self:updateAll() end) end }
    self.upBtn = ui.button.create(self.upSpec)
    self.vis.upall = true
    if self.kinds then
        self.line = ui.filterline.create{ id = Manager.LINE_ID, place = { screen = win, corner = "top-left", gap = "tight" }, shown = 0, total = 0,
            filters = {}, onClear = function() self:onClear() end }
        self.lineSig = nil
    end
    -- UI design system story 4 (MM 6): the paused notice in the panel's banner area (shown only when the mods were
    -- paused at the open), the card's inner width; its action is RESUME MODS
    self.pzSpec = { id = "pz", place = { screen = win, area = "banner" }, level = "warn", text = self:str("pausedBanner"),
        action = { label = self:str("resumeMods"), onClick = function() later(self, self:str("resumeMods"), function() if self.onEnable then self.onEnable() end end) end } }
    self.pz = ui.notice.create(self.pzSpec)
    self.vis.pz = true
    self:show("notice", "pz", self.pz, false)
    -- the details panel (before the list: the list names it as its side panel)
    self:buildPanel()
    self:makeList()
    self:buildCatalogs()
    -- v2 story 25: NO MODS MATCH over the empty list (made after it, so it draws on top)
    self.nomatch = ui.text.create(self:noMatchSpec())
    self.texts.nomatch, self.vis.nomatch = self:str("noMatch"), true
    self:show("text", "nomatch", self.nomatch, false)
    -- the bottom: the message line (left) and the footer row (right), a plain row of buttons
    self.msg = ui.text.create{ id = "msg", text = " ", place = { screen = win, corner = "bottom-left", gap = "tight" }, style = { font = "body" } }
    self.texts.msg = " "
    local foot = ui.row.create{ id = "foot", place = { screen = win, corner = "bottom-right", gap = "tight" } }
    self.footRow = foot
    local function fb(id, key, fn) return { id = id, label = self:str(key), place = { row = foot }, onClick = function() later(self, self:str(key), fn) end } end
    self.refreshSpec = fb("refresh", "refresh", function() if self.onRefresh then self.onRefresh() end end)
    self.reportSpec = fb("report", "saveReport", function() if self.onReport then self.onReport() end end) -- v2 story 18
    self.pauseSpec = fb("pause", "pauseMods", function() if self.onPause then self.onPause() end end) -- v2 story 11 / 13
    self.restartSpec = fb("restart", "restart", function() if self.onRestart then self.onRestart() end end)
    self.refreshBtn = ui.button.create(self.refreshSpec)
    self.reportBtn = ui.button.create(self.reportSpec)
    self.pauseBtn = ui.button.create(self.pauseSpec)
    self.restartBtn = ui.button.create(self.restartSpec)
    self.vis.refresh, self.vis.report, self.vis.pause, self.vis.restart, self.vis.foot = true, true, true, true, true
    -- core's key-hint bar at the card's bottom edge (B BACK at its right; no BACK button of core's own)
    self.hintSig = nil
    self.hints = ui.hints.create{ id = "hints", place = { screen = win }, items = self:hintItems(), back = true }
end

-- The details panel's elements (once), UI design system story 4 (MM 3, the mockup DS_ModManager): the head row dp.hd
-- (the tile dp.tile or the icon dp.im, then the vertical panel dp.hx: the name dp.title in rowTitle and the version
-- line dp.ver in meta), the description lines (body), the caption / value rows dp.cat, dp.who and the needs (a caption
-- of CAPTION_W, then the value in body; a need's met or unmet icon before its text), AND n MORE, SOURCE and the status
-- lines (body), the actions row (a plain row), the always-on line, and NO MOD SELECTED (not with NO MODS MATCH).
function Manager:buildPanel()
    local ui = self.ui
    self.dp = ui.panel.create{ id = "dp", place = self:panelPlace(), layout = "vertical" }
    self.vis.dp = true
    local function at() return { panel = self.dp } end
    local function body(id, wrap, font)
        self.vis[id] = true
        return ui.text.create{ id = id, text = "", place = at(), style = { font = font or "body" }, wrap = wrap and Manager.PANEL_WRAP or nil }
    end
    -- a caption / value row: the caption (its own text, CAPTION_W wide), an optional icon, the value
    local function pair(id, capKey, icon)
        local r = { row = ui.row.create{ id = id, place = at() } }
        self.vis[id] = true
        r.cap = ui.text.create{ id = id .. ".c", text = capKey and self:str(capKey) or " ", place = { row = r.row }, style = { font = "caption", minWidth = Manager.CAPTION_W } }
        if icon then
            r.ispec = { id = id .. ".i", place = { row = r.row }, size = Manager.ICON, image = { icon = "warning" } }
            r.icon = ui.image.create(r.ispec)
        end
        r.val = ui.text.create{ id = id .. ".v", text = "", place = { row = r.row }, style = { font = "body" }, wrap = icon and Manager.NEED_WRAP or Manager.VALUE_WRAP }
        return r
    end
    local p = { desc = {}, needs = {}, st = {} }
    -- v2 story 12: the mod's letter tile or its icon (exactly one shows while a mod is selected), then the name and the
    -- version line beside it, in a row of their own so they keep their size (a vertical panel stretches its children)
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
    p.hx = ui.panel.create{ id = "dp.hx", place = { row = p.hd }, layout = "vertical", style = { background = "none", padding = "none" } }
    p.titleSpec = { id = "dp.title", text = "", place = { panel = p.hx }, style = { font = "heading", minWidth = self.boxes.titleMin } }
    p.title = ui.text.create(p.titleSpec)
    p.titleMin = self.boxes.titleMin
    p.ver = ui.text.create{ id = "dp.ver", text = "", place = { panel = p.hx }, style = { font = "meta" } }
    self.vis["dp.ver"] = true
    if self.d.catalogsTab == true then
        self.vis["dp.ban"] = true
        p.ban = ui.text.create{ id = "dp.ban", text = "", place = at(), style = { font = "body", background = CatView.WARN_BG }, wrap = Manager.PANEL_WRAP }
    end
    for k = 1, Manager.DESC_LINES do p.desc[k] = body("dp.d" .. k) end
    -- story 17: the row of the …more button (made right after the description lines: creation order is layout order);
    -- the button itself is made with the others below (act)
    p.mr = ui.row.create{ id = "dp.mr", place = at() }
    self.vis["dp.mr"] = true
    p.cat = pair("dp.cat", "category")
    p.who = pair("dp.who", "whoNeedsCaption")
    if self.d.catalogsTab == true then p.from = pair("dp.from", "catCatalog") end
    p.nh = pair("dp.nh", "needsHeading") -- NEEDS NOTHING ELSE
    p.nrow, p.nicon, p.ntext, p.nspec, p.ncap, p.nshows = {}, {}, {}, {}, {}, {}
    for k = 1, Manager.DEP_LINES do
        local r = pair("dp.n" .. k, k == 1 and "needsHeading" or nil, true)
        p.nrow[k], p.nicon[k], p.ntext[k], p.nspec[k], p.ncap[k] = r.row, r.icon, r.val, r.ispec, r.cap
    end
    p.more = body("dp.nmore")
    p.src = body("dp.src", true)
    for k = 1, Manager.STATUS_LINES do p.st[k] = body("dp.st" .. k, true) end
    -- MM 4: a plain layout row (no like, label or background): only the focused button highlights
    p.acts = ui.row.create{ id = "dp.acts", place = at() }
    self.vis["dp.acts"] = true
    local function act(id, key, fn, row)
        -- Story 26 (bound actions): the click acts on the mod the button was drawn for (core's target = its key, set by
        -- fillPanel), never on self.panelKey at the click; panelStill refuses a click on a stale panel.
        local spec = { id = id, label = self:str(key), place = { row = row or p.acts }, onClick = function(_, k0)
            if k0 == nil then return end
            self.inPanel = true -- the panel has the keyboard focus (a key or a click): a refill leaves it there
            later(self, self:str(key), function()
                local it = self:itemOf(k0)
                if not it then self:setMessage(self:str("modListChanged")) return end
                fn(it)
            end)
        end }
        self.vis[id] = true
        return spec, ui.button.create(spec)
    end
    -- story 16 (direction A): every action of a mod is here. Left to right: TURN ON / OFF (UNDO, RUN ANYWAY), INSTALL or
    -- UPDATE, CONFIGURE, DETAILS (a revoked version's window), FORGET MY ANSWER; the first visible one is the list's
    -- entry. UNINSTALL sits apart, in a row of its own at the bottom, never first.
    p.togSpec, p.tog = act("dp.tog", "turnOff", function(it)
        info(self, "ACTION toggle %s", Catalog.token(it.logId))
        if self.onToggle and it.inv then self.onToggle(it.inv.key) end
    end)
    p.instSpec, p.inst = act("dp.inst", "install", function(it)
        info(self, "ACTION %s %s", Catalog.action(it.cat, self.d.pending) or "install", Catalog.token(it.logId))
        if self.onInstall and it.id then self.onInstall(it.id, it.catalog) end
    end)
    p.cfgSpec, p.cfg = act("dp.cfg", "configure", function(it)
        info(self, "ACTION configure %s", Catalog.token(it.logId))
        if self.onConfigure and it.inv then self.onConfigure(it.inv.key) end
    end)
    p.detSpec, p.det = act("dp.det", "details", function(it)
        info(self, "ACTION details %s", Catalog.token(it.logId))
        self:details(it)
    end)
    p.fgSpec, p.fg = act("dp.fg", "forgetAnswer", function(it)
        info(self, "ACTION forget %s", Catalog.token(it.logId))
        if self.onForget and it.inv then self.onForget(it.inv.key) end
    end)
    -- story 17: …more under a cut description opens the whole text (not a list entry: ENTRY_ORDER is unchanged)
    p.moreSpec, p.moreBtn = act("dp.more", "moreText", function(it)
        info(self, "ACTION more %s", Catalog.token(it.logId))
        self:fullText(it.key)
    end, p.mr)
    p.lock = body("dp.lock", true)
    p.none = ui.text.create{ id = "dp.none", text = self:str("noModSelected"), place = at(), style = { font = "body" } }
    self.vis["dp.none"] = true
    -- UNINSTALL apart at the bottom (its own row, made last)
    p.acts2 = ui.row.create{ id = "dp.acts2", place = at() }
    self.vis["dp.acts2"] = true
    p.unSpec, p.un = act("dp.un", "uninstall", function(it)
        info(self, "ACTION uninstall %s", Catalog.token(it.logId))
        if self.onUninstall and it.id then self.onUninstall(it.id, it.catalog) end
    end, p.acts2)
    p.enabled = { inst = true, un = true, tog = true, cfg = true }
    self.p = p
end

-- The panel's place: at the body's top right, the corner stack's inset in from the right and down at the list's top.
-- Absolute, not a corner stack: core's hug rule adds a top-right stack's width to the top-left one's (the filter row),
-- which would count the panel beside the filter row. (The banner sits above the body: it moves nothing in it.)
function Manager:panelPlace()
    return { screen = self.win, absolute = { anchor = "top-right", x = -Manager.INSET, y = self.boxes.panelTop } }
end

-- v2 story 25: a search or filter hides every row (never a tab with no rows at all).
function Manager:noneMatch() return self.matched == 0 and self.total > 0 end

-- v2 story 25: the NO MODS MATCH text's create spec: on the window (not in the list: rows are recycled and focusable),
-- at least as wide as the list and centred in it, so its middle is the list's both ways.
function Manager:noMatchSpec()
    local ls = self.boxes.list
    local mw = math.min(ls.w, Manager.NOMATCH_W)
    return { id = "nomatch", text = self:str("noMatch"),
        place = { screen = self.win, absolute = { anchor = "top-left", x = Manager.GAP + math.floor((ls.w - mw) / 2),
            y = self.boxes.panelTop + math.floor((ls.h - Manager.NOMATCH_H) / 2) } },
        style = { font = "body", minWidth = mw, align = "center" } }
end

-- A cell's part shown or hidden, only on change.
local function cellShow(self, c, part, kind, h, on)
    if c.vis[part] ~= on then self.ui[kind].setVisible(h, on); c.vis[part] = on end
end

-- A mark plate: core's badge, or (an older core) a caption. plate = { spec, h, kind }.
function Manager:makePlate(id, row)
    local ui = self.ui
    local spec = { id = id, text = " ", place = { row = row } }
    if type(ui.badge) == "table" then
        spec.text, spec.level = "-", "neutral"
        return { spec = spec, h = ui.badge.create(spec), kind = "badge" }
    end
    spec.style = { font = "caption" }
    return { spec = spec, h = ui.text.create(spec), kind = "text" }
end
function Manager:setPlate(p, text, level)
    if p.spec.text == text and p.spec.level == level then return end
    p.spec.text = text
    if p.kind == "badge" then p.spec.level = level; self.ui.badge.create(p.spec) else self.ui.text.set(p.h, text) end
end

-- A row's mark: official (accent plate, a tick), a third party (its icon and its name cut at 12, or the name alone) or
-- "No catalog"; nil without the CATALOGS tab.
function Manager:markOf(it)
    local m = self.d.catalogsTab == true and it.mark or nil
    if not m then return nil end
    if m.kind == "official" then return self:str("markOfficial"), "info", nil end
    if m.kind == "none" then return self:str("markNone"), "off", nil end
    return Cats.markName(m.name), "neutral", m.icon
end

function Manager:fillMark(c, it)
    if not c.mk then return end
    local text, level, icon = self:markOf(it)
    if icon and c.ciSrc ~= icon then
        local ok = pcall(self.ui.image.set, c.ciH, { image = { file = icon, minPx = 16, maxPx = 128, maxBytes = 65536 } })
        c.ciSrc = ok and icon or false
    end
    local show = icon ~= nil and c.ciSrc == icon
    if c.vis.ci ~= show then self.ui.image.setVisible(c.ciH, show); c.vis.ci = show end
    if text then self:setPlate(c.mk, text, level) end
    cellShow(self, c, "mk", c.mk.kind, c.mk.h, text ~= nil)
    local diff = self.d.catalogsTab == true and it.diff ~= nil
    if diff then self:setPlate(c.df, self:str("markDiff"), "warn") end
    cellShow(self, c, "df", c.df.kind, c.df.h, diff)
end

-- The state column's word for a mod whose catalog is gone or unreachable, in place of the ordinary On only (PAUSED,
-- OFF, the after-restart words and a staged row keep theirs), or nil.
function Manager:sourceWord(it)
    if self.d.catalogsTab ~= true or not (it.inv and it.srcState) then return nil end
    if it.staged or (it.stateKey or Rows.stateColumn(it)) ~= "on" then return nil end
    return self:str(it.srcState == "removed" and "catRemovedState" or "catUnreachableState")
end

-- Row n's elements (made once): both tabs' cells; fillRow shows the ones of the row's tab.
function Manager:makeRow(n)
    local ui = self.ui
    local p = "m" .. n
    local c = { visible = true, ic = "", colour = nil, nm = "", vr = "", ds = "", sub = "", red = false, warn = nil, vis = {} }
    c.row = ui.row.create{ id = p, place = { list = self.list } }
    -- v2 story 13: the state column (INSTALLED): a mark and a word of a fixed width (UI design system story 4: a
    -- caption, centred on its mark by core; the row's tight gap, 12 units, before the tile)
    c.smSpec = { id = p .. ".sm", place = { row = c.row }, size = Manager.ICON, image = { icon = "checkbox-on" } }
    c.smH = ui.image.create(c.smSpec)
    -- story 16 (user test pass item 9): a toggleable mod's mark is a real checkbox in the mark's place (made before the
    -- word so it sits there); the image shows for the lock, a pak-fixed and a paused row. A click: the key at the click,
    -- deferred, then the panel's TURN OFF / ON path (runToggle). Direction A (v2 story 16): its own focus stop, reached
    -- with Left from the row's name; A or a click toggles it, and a click also selects the row. A on the name moves into
    -- the panel.
    -- Story 27 (bound actions): the click acts on the mod this slot was filled for (core's target, set by fillRow /
    -- fillInstalledRow through bindRow), not on what the slot shows by now; c.check refuses a click on a recycled slot
    -- (MOD LIST CHANGED, as the deferred run's own check does).
    c.check = function(key) return self:slotStill(n, key) end
    c.cbSpec = { id = p .. ".cb", place = { row = c.row }, size = Manager.ICON, checked = true, onChange = function(_, _, key)
        later(self, "the row's checkbox", function() self:runToggle(key, n) end)
    end }
    c.cbH = ui.checkbox.create(c.cbSpec)
    c.swSpec = { id = p .. ".sw", text = "", place = { row = c.row }, style = { font = "caption", minWidth = Manager.STATE_W } }
    c.swH = ui.text.create(c.swSpec)
    c.icSpec = { id = p .. ".ic", text = "?", place = { row = c.row }, style = { font = "heading", minWidth = Manager.ROW_ICON, align = "center", background = Rows.PALETTE[1], padding = "none" } }
    -- (padding "none": a text with a background and no padding gets core's "normal" padding on all sides, which made the
    -- tile 57 units high, so every row was; VM run of story 16: ROWH desired=57.0 on all ten rows)
    c.icH = ui.text.create(c.icSpec)
    c.colour = 1
    -- v2 story 12: the icon, made once next to the tile and hidden until the item's icon is ready
    c.imSpec = { id = p .. ".im", place = { row = c.row }, size = Manager.ROW_ICON }
    c.imH = ui.image.create(c.imSpec)
    ui.image.setVisible(c.imH, false)
    c.icVis, c.imVis, c.imSha = true, false, nil
    -- UI design system story 4 (MM 2): the name (cut to ROW_NAME_CHARS here: it hugs) and the version (meta, its own
    -- text right after the name); then the spacer (INSTALLED) or BROWSE's description and state (m<n>.tx).
    -- Direction A (v2 story 16): the name is the row's one stop, a plain button with no face and no action of its own
    -- (core selects a row through its controls: a click on it or focus on it selects the row; A on it goes into the
    -- panel, which core does before any click).
    c.nmSpec = { id = p .. ".nm", label = "", place = { row = c.row }, style = { background = "none", padding = "none", hover = "none" }, onClick = function() end }
    c.nmH = ui.button.create(c.nmSpec)
    c.vrH = ui.text.create{ id = p .. ".vr", text = "", place = { row = c.row }, style = { font = "meta" } }
    if self.d.catalogsTab == true then
        -- catalogs by URL (story 5): the row's catalog mark (the third-party icon, then a plate) and DIFFERENT FILE
        c.ciSpec = { id = p .. ".ci", place = { row = c.row }, size = Manager.MARK_ICON }
        c.ciH = ui.image.create(c.ciSpec)
        ui.image.setVisible(c.ciH, false)
        c.mk = self:makePlate(p .. ".mk", c.row)
        c.df = self:makePlate(p .. ".df", c.row)
        c.vis.ci, c.vis.mk, c.vis.df = false, true, true
    end
    c.spH = ui.text.create{ id = p .. ".sp", text = "", place = { row = c.row, fill = 1 }, style = { font = "meta" } }
    c.tx = ui.panel.create{ id = p .. ".tx", place = { row = c.row, fill = 1 }, layout = "vertical", style = { background = "none", padding = "none" } }
    c.dsH = ui.text.create{ id = p .. ".ds", text = "", place = { panel = c.tx }, style = { font = "meta", overflow = "ellipsis" } }
    c.subH = ui.text.create{ id = p .. ".sub", text = "", place = { panel = c.tx }, style = { font = "meta", overflow = "ellipsis" } }
    -- v2 story 13: the flag (INSTALLED): an icon and a word, at most one
    c.fiSpec = { id = p .. ".fi", place = { row = c.row }, size = Manager.ICON, image = { icon = "warning" } }
    c.fiH = ui.image.create(c.fiSpec)
    c.ftH = ui.text.create{ id = p .. ".ft", text = "", place = { row = c.row }, style = { font = "caption" } }
    c.wSpec = { id = p .. ".w", place = { row = c.row }, size = Manager.ICON }
    c.w = ui.image.create(c.wSpec)
    for _, k in ipairs({ "sm", "cb", "sw", "sp", "tx", "fi", "ft", "wi" }) do c.vis[k] = true end
    self.cells[n] = c
    self.made = n
    return c
end

-- Story 27: a row slot's click gate (core's `check`): the slot still shows the mod its control was bound to. A recycled
-- slot is the existing stale path: MOD LIST CHANGED and one ACTION stale line (core logs its own WARN for the refusal).
function Manager:slotStill(n, key)
    local it = self.shown[n]
    if key ~= nil and it and it.key == key then return true end
    self:setMessage(self:str("modListChanged"))
    info(self, "ACTION stale %s", key ~= nil and Catalog.token(key) or "-")
    return false
end

-- Story 26: the details panel's click gate (core's `check`): the panel still shows the mod this button was drawn for and
-- the list still has it. A stale panel is the row slots' path: MOD LIST CHANGED and one ACTION stale line.
function Manager:panelStill(key)
    if key ~= nil and self.panelKey == key and self:itemOf(key) then return true end
    self:setMessage(self:str("modListChanged"))
    info(self, "ACTION stale %s", key ~= nil and Catalog.token(key) or "-")
    return false
end

-- Story 27: the target for a control, or nil (unbound, the old click-time read) when the key is not a bindable string.
local function bindable(key) return type(key) == "string" and #key >= 1 and #key <= 128 and key or nil end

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
    if key == "available" and it.cat and it.cat.unverified then return self:str("stAvailableUnverified"), key end
    return self:str(STATE_KEY[key] or "stAvailable"), key
end

-- BROWSE's warning image: the revoked badge (red), else a status problem's icon (another game build, a dependency, a
-- change waiting for a restart), else core too old for it; its tooltip says which.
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

-- The always-on line of an always-on item (Nucleus: other mods need it; the Mod Manager: it runs this window), or nil.
-- v2 story 19: the catalog-less installed row as the unstage call takes it (Catalog.orphanRow), only once a verified catalog
-- is shown (state ok, or the last verified copy): before that every installed mod lacks a row.
function Manager:orphanOf(it)
    -- catalogs by URL (story 5): a mod whose catalog is gone or unreachable is uninstalled from core's record too
    if it and it.inv and it.cat == nil and it.srcState then return Catalog.orphanRow(it.inv) end
    local st = self.d.state
    if not (it and it.inv and it.cat == nil and (st == "ok" or st == "copy")) then return nil end
    return Catalog.orphanRow(it.inv)
end

-- Whether core's installed.txt has records for the row's folder (it installed the mod, so core can remove it).
function Manager:recordedOf(it)
    local rec = self.d.recorded
    return type(rec) == "table" and it and it.inv and type(it.inv.folder) == "string" and rec[it.inv.folder:lower()] == true
end

-- Why UNINSTALL isn't there for a mod core did not install (a hand-installed mod the catalog does not list).
function Manager:handLine(it)
    if not (self.d.canUninstall == true and self:orphanOf(it) and type(self.d.recorded) == "table" and not self:recordedOf(it)) then return nil end
    return self:str("handInstalled")
end

function Manager:alwaysLine(it)
    if not (it and it.inv and it.inv.state == "locked") then return nil end
    local f = type(it.inv.folder) == "string" and it.inv.folder:lower() or ""
    return self:str(f == Rows.CORE:lower() and "alwaysCore" or "alwaysSelf")
end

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

-- The tile (letter or icon), shared by both tabs.
local function fillTile(self, c, it)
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
end

-- UI design system story 4 (MM 2): a row's name (cut to ROW_NAME_CHARS with an ellipsis: the name hugs, so the version
-- after it always shows) and its version, two texts.
function Manager.rowName(name)
    local s = cut(tostring(name or ""), 256)
    local okL, n = pcall(utf8.len, s)
    if not (okL and n) then return cut(s, Manager.ROW_NAME_CHARS) end
    if n <= Manager.ROW_NAME_CHARS then return s end
    return Catalog.cutChars(s, Manager.ROW_NAME_CHARS - 1) .. Manager.ELLIPSIS
end
local function fillName(self, c, it)
    local ui = self.ui
    local nm = Manager.rowName(it.name)
    if c.nm ~= nm then ui.button.setLabel(c.nmH, nm); c.nm = nm end
    local vr = cut(self:versionOf(it), 64)
    if c.vr ~= vr then ui.text.set(c.vrH, vr); c.vr = vr end
end

-- v2 story 13: an INSTALLED row: the state column, the tile, the name and the version, at most one flag.
-- Returns the act, the state column's key and the flag's key.
function Manager:fillInstalledRow(c, it)
    local ui = self.ui
    for _, part in ipairs({ { "tx", "panel", c.tx }, { "wi", "image", c.w } }) do cellShow(self, c, part[1], part[2], part[3], false) end
    cellShow(self, c, "sp", "text", c.spH, true)
    local sk = it.stateKey or Rows.stateColumn(it) or "on"
    local def = Manager.STATE[sk] or Manager.STATE.on
    local tip = sk == "always" and self:alwaysLine(it) or (sk == "paused" and self:str("pausedTip")) or nil
    local ssig = sk .. "|" .. tostring(tip)
    if c.sm ~= ssig then
        c.smSpec.image, c.smSpec.style, c.smSpec.tooltip = def.image, { tint = Manager.COLOUR[def.colour] }, tip and cut(tip, 512) or nil
        ui.image.create(c.smSpec) -- source, tint and tooltip in one: the same id again
        c.sm = ssig
    end
    local orphanWord = self:sourceWord(it)
    local word = orphanWord or self:str(def.word)
    if c.sw ~= word then ui.text.set(c.swH, word); c.sw = word end
    local wide = self.wideState == true and Manager.STATE_WIDE or Manager.STATE_W
    if c.swSpec.style.minWidth ~= wide then
        c.swSpec.style.minWidth, c.swSpec.text = wide, word
        ui.text.create(c.swSpec)
    end
    -- story 16: a toggleable mod (not the lock, not a pak-fixed row, not paused) shows the real checkbox, ticked when on
    local box = self:boxOf(it, sk)
    cellShow(self, c, "sm", "image", c.smH, not box)
    cellShow(self, c, "cb", "checkbox", c.cbH, box)
    if box then
        local bk = bindable(it.key)
        if c.cbKey ~= bk or c.cbBound == nil then -- story 27: the checkbox follows the mod the slot shows (the same id again)
            c.cbSpec.target, c.cbSpec.check = bk, bk and c.check or nil
            c.cbSpec.checked = Manager.STATE[sk].image.icon == "checkbox-on"
            ui.checkbox.create(c.cbSpec)
            c.cbKey, c.cbBound = bk, true
        end
        ui.checkbox.set(c.cbH, Manager.STATE[sk].image.icon == "checkbox-on")
    end
    cellShow(self, c, "sw", "text", c.swH, true)
    fillTile(self, c, it)
    fillName(self, c, it)
    self:fillMark(c, it)
    local fk, ftip = it.flagKey, it.flagTip
    if it.flagKey == nil and it.stateKey == nil then fk, ftip = Rows.flag(it, it.inv and it.inv.st, self.d.pending, function(k, ...) return self:fmt(k, ...) end) end
    local f = fk and Manager.FLAG[fk]
    if f then
        local fsig = fk .. "|" .. tostring(ftip)
        if c.fl ~= fsig then
            c.fiSpec.image, c.fiSpec.style, c.fiSpec.tooltip = { icon = f.icon }, { tint = Manager.COLOUR[f.colour] }, ftip and cut(ftip, 512) or nil
            ui.image.create(c.fiSpec)
            c.fl = fsig
        end
        local fw = self:str(f.word)
        if c.ft ~= fw then ui.text.set(c.ftH, fw); c.ft = fw end
    end
    cellShow(self, c, "fi", "image", c.fiH, f ~= nil)
    cellShow(self, c, "ft", "text", c.ftH, f ~= nil)
    return sk, fk
end

-- A BROWSE row: the tile, the name and version, the description, the state and primary category, the warning image.
function Manager:fillBrowseRow(c, it)
    local ui = self.ui
    for _, part in ipairs({ { "sm", "image", c.smH }, { "cb", "checkbox", c.cbH }, { "sw", "text", c.swH }, { "fi", "image", c.fiH }, { "ft", "text", c.ftH }, { "sp", "text", c.spH } }) do
        cellShow(self, c, part[1], part[2], part[3], false)
    end
    fillTile(self, c, it)
    fillName(self, c, it)
    self:fillMark(c, it)
    -- story 16: a row is 38 units high: one line (state and category); the description is the panel's, not the row's
    cellShow(self, c, "ds", "text", c.dsH, false)
    local st, stKey = self:stateText(it)
    local sub = it.primary and (st .. " · " .. self:str("cat." .. it.primary)) or st
    if c.sub ~= sub then ui.text.set(c.subH, cut(sub, Screen.MAX_TEXT)); c.sub = sub end
    local red = stKey == "revoked"
    if c.red ~= red then
        ui.text.setStyle(c.subH, red and { font = "meta", overflow = "ellipsis", background = Screen.RED, padding = "none" } or { font = "meta", overflow = "ellipsis" })
        c.red = red
    end
    cellShow(self, c, "tx", "panel", c.tx, true)
    local icon, tint, tip = self:warnOf(it, stKey)
    local wsig = tostring(icon) .. "|" .. tostring(tint ~= nil) .. "|" .. tostring(tip)
    if c.warn ~= wsig then
        c.wSpec.image, c.wSpec.style, c.wSpec.tooltip = icon and { icon = icon } or nil, tint and { tint = tint } or nil, tip and cut(tip, 512) or nil
        ui.image.create(c.wSpec) -- source, tint and tooltip in one: the same id again
        c.warn = wsig
    end
    cellShow(self, c, "wi", "image", c.w, true)
    return stKey, nil
end

function Manager:fillRow(c, it)
    local ui = self.ui
    local stKey, flKey
    if self.tab == "installed" then stKey, flKey = self:fillInstalledRow(c, it) else stKey, flKey = self:fillBrowseRow(c, it) end
    local act = self:actOf(it) -- (logged: the panel's main action for this mod; the row has no button)
    if not c.visible then ui.row.setVisible(c.row, true); c.visible = true end
    return act, stKey, flKey
end

-- ---------------------------------------------------------------- the status and age lines (story 4)
local function ageText(self, iso, now)
    local a = Catalog.age(iso, now)
    if not a then return self:str("unknown") end
    if a.key == "justNow" then return self:str("justNow") end
    return self:fmt(a.key, a.n)
end
function Manager:statusText()
    local d = self.d
    if self.tab == "browse" then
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
    return nil
end
function Manager:ageLine()
    local d = self.d
    if self.tab ~= "browse" or (d.state ~= "ok" and d.state ~= "copy") or self:noneMatch() then return nil end
    local s = self:fmt("catalogUpdated", ageText(self, d.indexIssued, d.now)) .. " - " .. self:fmt("revocationsChecked", ageText(self, d.revokedIssued, d.now))
    if d.state == "copy" then s = self:str("offline") .. " - " .. s end
    return s
end
-- UI design system story 4: story 4's status and age lines are the message line's (no info row: it drew a strip under
-- the search box, MM 5); applyFooter picks the message, the pending text, the status, the age.
function Manager:fillInfo()
    self.statusLine, self.ageText = self:statusText(), self:ageLine()
    self:applyFooter()
    if self.tab == "catalogs" then return end
    if self.nomatch then -- v2 story 25: the text again (a later open's language), shown only with no match
        self:setText("nomatch", self.nomatch, self:str("noMatch"))
        self:show("text", "nomatch", self.nomatch, self:noneMatch())
    end
end

-- ---------------------------------------------------------------- fill
function Manager:catalogTabs() return self.d.catalog == true end

-- v2 story 14: the shown drop-downs' options with their counts (faceted: the tab's rows with that choice and every
-- other filter and the search unchanged), set when their texts, counts or selection changed (setOptions keeps the
-- selection and never calls onChange); a COUNTS line when a drop-down's counts changed.
function Manager:fillDropdowns()
    local ui = self.ui
    local mine = {}
    for _, k in ipairs(Rows.FILTERS[self.tab] or {}) do mine[k] = true end
    for _, k in ipairs({ "show", "cat", "scope", "for" }) do
        self:show("text", "f." .. k .. ".l", self.fl[k], mine[k] == true)
        self:show("dropdown", "f." .. k, self.dd[k], mine[k] == true)
    end
    if self.dd.src then self:show("dropdown", "f.src", self.dd.src, #(self.d.srcList or {}) > 0) end
    self.counts = {}
    for _, k in ipairs(Rows.FILTERS[self.tab] or {}) do
        if not self.dd[k] then goto continue end
        local counts = Rows.counts(self.tab, self.d, self.filters, k, self:filterValues(k))
        self.counts[k] = counts
        local texts, opts, parts = self:options(k), {}, {}
        for i, t in ipairs(texts) do
            local n = math.min(counts[i] or 0, 999999)
            opts[i] = { text = t, count = n }
            parts[i] = tostring(n)
        end
        local cs = table.concat(parts, ",")
        local sel = self:filterIndex(k)
        local sig = table.concat(texts, "\0") .. "|" .. cs .. "|" .. sel
        if self.ddSig[k] ~= sig then
            ui.dropdown.setOptions(self.dd[k], opts, sel)
            self.ddSig[k] = sig
        end
        if self.countSig[k] ~= cs then
            self.countSig[k] = cs
            info(self, "COUNTS %s %s", k, cs)
        end
        ::continue::
    end
end

-- v2 story 14: the filter line: SHOWING <rows listed> OF <the tab's rows before its filters>, a plate per active filter
-- (CLEAR shows with one), set only on change. Returns X and Y.
function Manager:fillLine(nShown)
    local x, y = math.min(nShown, 999999), math.min(math.max(self.base, nShown), 999999)
    self.plates = self:platesNow()
    if not self.line then return x, y end
    local sig = x .. "|" .. y .. "|" .. table.concat(self.plates, "\0")
    if self.lineSig ~= sig then
        self.ui.filterline.set(self.line, { shown = x, total = y, filters = self.plates })
        self.lineSig = sig
    end
    return x, y
end

-- The tab bar: the INSTALLED badge "(n)" (none at 0), BROWSE disabled without core.catalog, the CATALOGS warn count.
function Manager:fillTabs()
    local ui = self.ui
    local d = self.d
    local n = Rows.updatesCount(d, d.pending)
    local badge = n > 0 and ("(" .. math.min(n, 9999) .. ")") or nil
    if self.badge ~= badge then ui.tabs.setBadge(self.tabBar, "installed", badge); self.badge = badge end
    local dis = not self:catalogTabs()
    if self.tabDisabled ~= dis and self.tab ~= "browse" then ui.tabs.setDisabled(self.tabBar, "browse", dis); self.tabDisabled = dis end
    if self.view then
        local w = d.catWarn or 0
        local wb = w > 0 and ("(" .. math.min(w, 99) .. ")") or nil
        if self.warnBadge ~= wb then ui.tabs.setBadge(self.tabBar, "catalogs", wb); self.warnBadge = wb end
    end
end

-- catalogs by URL (story 5): the INSTALLED / BROWSE elements, or the CATALOGS tab's
function Manager:showMain(on)
    local ui = self.ui
    self:show("row", "flt", self.fltRow, on)
    if self.line and type(ui.filterline.setVisible) == "function" then self:show("filterline", "fline", self.line, on) end
    self:show("list", "list", self.list, on)
    if not on then
        self:show("panel", "dp", self.dp, false)
        if self.nomatch then self:show("text", "nomatch", self.nomatch, false) end
        if self.dd.src then self:show("dropdown", "f.src", self.dd.src, false) end
    end
    self.view:show(not on)
end

function Manager:fill()
    local ui = self.ui
    local d = self.d
    d.fmt = function(k, ...) return self:fmt(k, ...) end -- the flags' tooltips in the player's language
    -- a CATALOG filter on a catalog that is gone: back to All
    local src = self.filters.src
    if src and src ~= Cats.OFFICIAL then
        local known = false
        for _, c in ipairs(d.srcList or {}) do if c.id == src then known = true end end
        if not known then self.filters.src = nil end
    end
    if self.view then
        self:showMain(self.tab ~= "catalogs")
        if self.tab == "catalogs" then
            self:fillTabs()
            self.view:fill(d.cats, self.lang)
            self:fillInfo()
            self:applyPrompt()
            info(self, "TAB catalogs added=%d warn=%d", #((d.cats or {}).list or {}), d.catWarn or 0)
            if self.onFilled then self.onFilled(self.tab, {}, 0, 0, {}) end
            return
        end
    end
    local shown, matched, total, all = Rows.tab(self.tab, d, self.filters)
    while #shown > Manager.MAX_ROWS do table.remove(shown) end
    self.shown, self.matched, self.total = shown, matched, total
    for n = self.made + 1, #shown do self:makeRow(n) end
    -- before the rows are filled: each takes the state column's width from it
    self.wideState = false
    if self.tab == "installed" then
        for _, it in ipairs(shown) do if self:sourceWord(it) then self.wideState = true break end end
    end
    local acts, states, flags = {}, {}, {}
    for n = 1, self.made do
        local c, it = self.cells[n], shown[n]
        if it then acts[n], states[n], flags[n] = self:fillRow(c, it)
        elseif c.visible then ui.row.setVisible(c.row, false); c.visible = false end
    end
    self:fillTabs()
    -- the filter row: SHOW and UPDATE ALL on INSTALLED; SCOPE and FOR on BROWSE; CATEGORY on both (v2 story 14: the
    -- drop-downs with their counts; the filter line under the row)
    local inst = self.tab == "installed"
    self.base = Rows.base(self.tab, d, self.filters)
    if self.kinds then self:fillDropdowns() end
    local lx, ly = self:fillLine(#shown)
    local up = (inst and self:catalogTabs()) and #(Rows.updateAll(d)) or 0
    if up > 0 then
        local label = self:fmt("updateAll", up)
        if self.upSpec.label ~= label then self.upSpec.label = label; ui.button.create(self.upSpec) end
    end
    self:show("button", "upall", self.upBtn, up > 0)
    self:fillInfo()
    -- the panel: the focused item, else the first row. Core keeps the row that last held focus across a refill, so when
    -- a refill puts another mod into that row, focus returning to it fires no onFocus: the panel follows the row here.
    -- Story 26: while a window is above the list (Configure) the panel keeps its mod, whatever the refill's focus row is.
    local frozen = false
    if self.list and type(self.ui.list.isFrozen) == "function" then
        local okF, r = pcall(self.ui.list.isFrozen, self.list)
        frozen = okF and r == true
    end
    local keep = frozen and self.panelKey ~= nil and self:itemOf(self.panelKey) ~= nil
    local fr = (not keep) and self.focusRow and shown[self.focusRow]
    if fr then self.focusKey, self.panelKey = fr.key, fr.key end
    if not (self.panelKey and self:itemOf(self.panelKey)) then self.panelKey = shown[1] and shown[1].key or nil end
    self:fillPanel()
    self:applyPrompt()
    -- the log: the tab, SHOW on INSTALLED, and one line per row
    info(self, "TAB %s shown=%d total=%d", self.tab, #shown, total)
    if inst then info(self, "SHOW %s shown=%d total=%d", self.filters.show or "all", #shown, total) end
    for k, it in ipairs(shown) do
        if k > Manager.MAX_LOG_ROWS then break end
        info(self, "MROW %s %s state=%s flag=%s act=%s", self.tab, Catalog.token(it.logId), tostring(states[k]), flags[k] or "none", acts[k])
    end
    -- v2 story 14: the filter line as drawn (after the rows: a TAB line is followed by its MROW lines)
    info(self, "FILTERS tab=%s shown=%d total=%d active=%s", self.tab, lx, ly, #self.plates > 0 and table.concat(self.plates, " | ") or "-")
    if self.onFilled then self.onFilled(self.tab, shown, matched, total, all) end
end

function Manager:itemOf(key)
    for n, it in ipairs(self.shown) do if it.key == key then return it, n end end
    return nil
end

-- ---------------------------------------------------------------- the details panel
-- What the panel shows for an item: { title, ver, desc = { line, ... }, cat, who, needs = { { text, met }, ... }, more,
-- src, st = { line, ... }, lock }, cut to the panel's box (Manager.panelBudget).
local function fit(s, n)
    s = s or ""
    local okL, len = pcall(utf8.len, s)
    if not (okL and len) then len = #s end
    if len <= n then return s end
    return Catalog.cutChars(s, n - 3) .. "..."
end
Manager._fit = fit

-- The state word of an item for the panel: the state column's on INSTALLED (and for an installed item), else BROWSE's.
function Manager:stateWord(it)
    local sk = it.inv and (it.stateKey or Rows.stateColumn(it)) or nil
    if sk and Manager.STATE[sk] then return self:str(Manager.STATE[sk].word) end
    return (self:stateText(it))
end

-- catalogs by URL (story 5): the panel's banner (two files for one version, or a catalog that is gone or unreachable)
-- and its "Installed from" / "Catalog" line.
function Manager:sourceLines(l, it)
    if self.d.catalogsTab ~= true then return end
    local m = it.mark
    if m then
        local name = m.kind == "official" and self:str("markOfficial") or (m.kind == "none" and self:str("markNone")) or Catalog.clean(m.name, Catalog.MAX_NAME)
        l.from, l.fromCaption = name, self:str(it.inv and "catFrom" or "catCatalog")
        l.fromPlain = m.kind == "official" or m.kind == "none"
    end
    local mine = Catalog.clean(it.name, 64)
    local src = Catalog.clean(it.srcName or self:str("catCatalog"), 64)
    if it.inv and it.srcState then
        local key = { unreachable = "catOrphanUnreachable", ["re-keyed"] = "catOrphanRekeyed", rejected = "catOrphanRejected", removed = "catOrphanRemoved" }
        local k = key[it.srcState]
        if k then l.ban = self:fmt(k, src, mine) end
    elseif it.diff and #it.diff >= 2 then
        local a, b = it.diff[1], it.diff[2]
        for _, x in ipairs(it.diff) do if x.catalog == it.catalog then a = x end end
        for _, x in ipairs(it.diff) do if x.catalog ~= a.catalog then b = x break end end
        local function nm(x) return x.catalog == Cats.OFFICIAL and self:str("markOfficial") or Catalog.clean(x.name, Catalog.MAX_NAME) end
        local v = Catalog.clean(it.diff.version or "", 64)
        -- "This one installs" only when the row's own shown version is the one that differs
        if it.cat and it.cat.version == it.diff.version and not it.cat.blocked then l.ban = self:fmt("catDiff", mine, v, nm(a), a.sha, nm(b), b.sha, nm(a))
        else l.ban = self:fmt("catDiffOther", mine, v, nm(a), a.sha, nm(b), b.sha) end
    elseif it.cat and it.cat.blocked and not it.inv and m then
        l.ban = self:fmt("catBlocked", Catalog.clean(m.name, Catalog.MAX_NAME))
    end
end

function Manager:panelLines(it)
    local l = { title = cut(it.name, 64), desc = Catalog.wrap(it.desc or "", Manager.DESC_WIDTH, Manager.DESC_LINES), needs = {}, st = {} }
    -- UI design system story 4 (MM 3): "<ver> · FOR GAME <v> · <state>" (meta), without the word VERSION; CATEGORY and
    -- WHO NEEDS IT are values beside their captions (fillPanel)
    local v = it.inv and self:versionOf(it) or Catalog.clean(it.cat and it.cat.version or "", Catalog.MAX_FIELD)
    local parts = { cut(v, 64) }
    -- an installed mod's version, game version and needs are its mod.json's; the catalog's only when not installed
    local gv
    if it.inv then gv = it.inv.gameVersion else gv = it.cat and it.cat.gameVersion end
    if gv then parts[#parts + 1] = self:fmt("dpFor", Catalog.clean(gv, Catalog.MAX_FIELD)) end
    parts[#parts + 1] = self:stateWord(it)
    l.ver = table.concat(parts, " · ")
    local cats = {}
    for _, c in ipairs(it.categories or {}) do cats[#cats + 1] = self:str("cat." .. c) end
    l.cat = #cats > 0 and table.concat(cats, ", ") or self:str("unknown")
    -- map mods v1 story 1: a map mod's category line starts with its Map marker and the name shown in the MAP choice,
    -- and its credits take the description's last lines (the description keeps the first two)
    local map = it.inv and it.inv.map
    if map then
        l.cat = self:fmt("mapMarker", map.name) .. (#cats > 0 and (" · " .. table.concat(cats, ", ")) or "")
        local credits = map.creditsText and self:fmt("mapCredits", map.creditsText) or self:str("mapNoCredits")
        local d = Catalog.wrap(it.desc or "", Manager.DESC_WIDTH, 2)
        for _, line in ipairs(Catalog.wrap(credits, Manager.DESC_WIDTH, Manager.DESC_LINES - #d)) do d[#d + 1] = line end
        l.desc = d
    end
    local name, means = Screen.scopeWords(self, { scope = it.scope })
    l.who = name .. " - " .. means
    -- NEEDS: the installed mod.json's dependencies, or a not installed mod's catalog ones, in words (rows.lua needText)
    local all = Rows.needs(it, self.d, function(k, ...) return self:fmt(k, ...) end)
    for i, x in ipairs(all) do
        if i > Manager.DEP_LINES then l.more = true l.hidden = #all - Manager.DEP_LINES break end
        l.needs[i] = x
    end
    l.allNeeds = all
    local repo = it.cat and Catalog.repoText(it.cat.repo)
    l.src = repo and self:fmt("source", repo) or nil
    local st = it.inv and it.inv.st
    for i, s in ipairs(st and st.lines or {}) do
        if i > Manager.STATUS_LINES then break end
        l.st[i] = s
    end
    l.lock = self:alwaysLine(it)
    if not l.lock then l.lock = self:handLine(it); l.lockHand = l.lock ~= nil end
    -- game update V8.3.6 story 4: why DETAILS on a row with nothing to install has nothing to install. An installed mod
    -- only gets the line for a newer catalog version being held back, worded about that update.
    local why = it.cat and not it.cat.offered and it.cat.why
    if why and it.inv then why = it.cat.newestWhy end
    if why and not l.lock and (why == "block" or why == "dep" or why == "revoked" or why == "build") then
        local c = it.cat
        local function g(v) return Catalog.clean(v or "-", Catalog.MAX_FIELD) end
        local key = why:sub(1, 1):upper() .. why:sub(2)
        local a = { g(c.gameVersion), g(c.gameBuild), g(c.runVersion), g(c.runBuild) }
        if not it.inv then
            l.lock = self:fmt("why" .. key, table.unpack(a))
        elseif type(it.inv.version) == "string" and (SV.compare(c.version, it.inv.version) or 0) > 0 then
            l.lock = self:fmt("whyUpdate" .. key, g(c.version), table.unpack(a))
        end
    end
    -- story 17: a description the wrap's own line limit cut (the map case: only its first 2 lines are the description)
    -- shows …more; panelBudget sets it too when it removes a description line
    local fullLines = #Catalog.wrap(it.desc or "", Manager.DESC_WIDTH, 1000)
    l.descOwn = map and math.min(#l.desc, 2) or #l.desc
    if fullLines > l.descOwn then l.descCut = true end
    self:sourceLines(l, it)
    Manager.panelBudget(l, self.boxes and self.boxes.lines or 99)
    if l.more then l.more = self:fmt("andMoreNeeds", l.hidden or 0) end
    local W = Manager.PANEL_LINE_CHARS
    local W2 = W * Manager.PANEL_WRAP_LINES -- a wrapped text
    local V2 = Manager.VALUE_LINE_CHARS * Manager.PANEL_WRAP_LINES -- a wrapped value beside its caption
    l.title = fit(l.title, Manager.PANEL_TITLE_CHARS)
    l.ver, l.cat, l.more, l.src = fit(l.ver, W), l.cat and fit(l.cat, V2), l.more and fit(l.more, W), l.src and fit(l.src, W2)
    l.ban, l.from = l.ban and fit(l.ban, W * 4), l.from and fit(l.from, V2)
    l.who = l.who and fit(l.who, V2)
    for i, x in ipairs(l.needs) do l.needs[i] = { text = fit(x.text, V2), met = x.met } end
    for i, x in ipairs(l.st) do l.st[i] = fit(x, W2) end
    if l.lock then l.lock = fit(l.lock, W2) end
    return l
end

function Manager:fillPanel()
    local p = self.p
    if not p then return end
    local ui = self.ui
    local it = self.panelKey and self:itemOf(self.panelKey)
    -- v2 story 25: with no match the panel itself is hidden (an empty one still draws its padding box)
    self:show("panel", "dp", self.dp, not self:noneMatch())
    local function txt(key, el, t) if t then self:setText(key, el, t) end self:show("text", key, el, t ~= nil) end
    local l = it and self:panelLines(it) or { desc = {}, needs = {}, st = {} }
    if p.titleMin ~= self.boxes.titleMin then
        p.titleMin = self.boxes.titleMin
        p.titleSpec.style.minWidth, p.titleSpec.text = p.titleMin, self.texts["dp.title"] or ""
        ui.text.create(p.titleSpec)
    end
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
    if p.ban then txt("dp.ban", p.ban, l.ban) end
    for k = 1, Manager.DESC_LINES do txt("dp.d" .. k, p.desc[k], l.desc[k]) end
    -- the caption / value rows: a value shown shows its row (the caption is fixed)
    local function pair(id, r, t)
        if t then self:setText(id .. ".v", r.val, t) end
        self:show("row", id, r.row, t ~= nil)
    end
    pair("dp.cat", p.cat, l.cat)
    pair("dp.who", p.who, l.who)
    if p.from then
        if l.fromCaption then self:setText("dp.from.c", p.from.cap, l.fromCaption) end
        pair("dp.from", p.from, l.from)
    end
    -- NEEDS: NOTHING ELSE when there is none, else each need with core's checkbox-on (met) or warning (not met) icon,
    -- the caption on the first need's row
    pair("dp.nh", p.nh, (it and #l.needs == 0) and self:str("needsNone") or nil)
    for k = 1, Manager.DEP_LINES do
        local x = l.needs[k]
        local id = "dp.n" .. k
        if x then
            local icon = x.met and "checkbox-on" or "warning"
            if p.nshows[k] ~= icon then -- (nil at first: the first fill always draws, the tint with it)
                p.nspec[k].image = { icon = icon }
                p.nspec[k].style = (not x.met) and { tint = Manager.COLOUR.yellow } or nil
                ui.image.create(p.nspec[k])
                p.nshows[k] = icon -- (kept beside the spec: core.ui refuses unknown keys)
            end
            self:setText(id .. ".v", p.ntext[k], x.text)
        end
        self:show("row", id, p.nrow[k], x ~= nil)
    end
    txt("dp.nmore", p.more, l.more)
    txt("dp.src", p.src, l.src)
    for k = 1, Manager.STATUS_LINES do txt("dp.st" .. k, p.st[k], l.st[k]) end
    txt("dp.lock", p.lock, l.lock)
    -- v2 story 25: with no match the panel is blank; NO MOD SELECTED is for a tab with no rows at all
    txt("dp.none", p.none, (not it) and not self:noneMatch() and self:str("noModSelected") or nil)
    -- the log: each need line in words, once per item, line and text (at most MAX_NEEDTEXT_LOGS)
    if it then
        for i, x in ipairs(l.allNeeds or {}) do
            local key = Catalog.token(it.logId) .. " " .. i
            if self.needLogged[key] ~= x.text and (self.needLogged[key] or self.nNeedLogged < Manager.MAX_NEEDTEXT_LOGS) then
                if not self.needLogged[key] then self.nNeedLogged = self.nNeedLogged + 1 end
                self.needLogged[key] = x.text
                info(self, "NEEDTEXT %s %d %s", Catalog.token(it.logId), i, x.text)
            end
        end
    end
    -- the actions
    local pend = self.d.pending
    local cf = ui.confirm -- an older core without confirm.open: the button would do nothing
    local descCut = it ~= nil and l.descCut == true and type(cf) == "table" and type(cf.open) == "function"
    local act = it and Catalog.action(it.cat, pend)
    local cfg = it ~= nil and it.inv ~= nil
    local kind = it and it.inv and Screen.toggleKind(it.inv)
    local tog = kind ~= nil and kind ~= "lock"
    -- v2 story 19: an installed mod the verified catalog does not list is uninstalled from core's installed.txt record
    local orphan = self:orphanOf(it)
    local un = it ~= nil and self.d.canUninstall == true
        and (it.cat ~= nil and Catalog.canUninstall(it.cat, pend) or (orphan ~= nil and self:recordedOf(it) and Catalog.canUninstall(orphan, pend)))
    local bk = it and bindable(it.key) or nil -- story 26: the panel's buttons follow the mod the panel shows
    local check = bk and function(k) return self:panelStill(k) end or nil
    local function btn(id, spec, h, on, label, extra)
        if not on then spec.target, spec.check = nil, nil end -- hidden: unbound (bound again, re-created, when shown)
        if on then
            local dirty = spec.label ~= label
            if spec.target ~= bk then spec.target, spec.check, dirty = bk, check, true end
            for k, v in pairs(extra or {}) do
                if v == false and k == "tooltip" then v = nil end -- false: no tooltip
                if spec[k] ~= v then spec[k] = v; dirty = true end
            end
            if dirty then
                spec.label = label
                ui.button.create(spec)
                -- creating a button again makes it enabled: forget the enabled state we cached for it (the fill below sets
                -- it again; a pak-fixed row's TURN OFF / ON must stay disabled)
                p.enabled[id:sub(4)] = true
            end
        end
        self:show("button", id, h, on)
    end
    local on = it and it.inv and it.inv.state ~= "off"
    -- v2 story 11: a paused mod's toggle is disabled (RESUME MODS turns it back on); v2 story 13: a change staged this
    -- session (ON / OFF AFTER RESTART) reads UNDO (the toggle goes back to the session's baseline)
    local paused = it ~= nil and it.paused == true
    local sk = it and it.inv and Rows.stateColumn(it)
    local label = (sk == "onAfter" or sk == "offAfter") and self:str("undo") or self:str(on and "turnOff" or "turnOn")
    -- game update V8.3.3 story 57: a mod turned off for the unverified-versions setting is turned on by RUN ANYWAY
    if it and it.inv and it.inv.policyOff == true and not on then label = self:str("runAnyway") end
    local tip = paused and self:str("pausedTip") or (kind == "fixed" and self:str("pakFixed")) or false
    btn("dp.tog", p.togSpec, p.tog, tog, label, { tooltip = tip })
    local instLabel = self:str(act == "update" and "update" or "install")
    if act == "install" and self.d.catalogsTab == true and it.diff and it.cat then
        local name = it.catalog == Cats.OFFICIAL and self:str("markOfficial") or Cats.markName(it.mark and it.mark.name or "")
        instLabel = self:fmt("installFrom", name:upper())
    end
    btn("dp.inst", p.instSpec, p.inst, act ~= nil, instLabel)
    btn("dp.cfg", p.cfgSpec, p.cfg, cfg, self:str("configure"))
    -- story 16: DETAILS, formerly the row's button on a mod with nothing to install or configure (a revoked version's
    -- window, or why it can't be installed: the panel's own line)
    local det = it ~= nil and Rows.action(it, pend) == "details"
    btn("dp.det", p.detSpec, p.det, det, self:str("details"))
    -- game update V8.3.3 story 58: FORGET MY ANSWER on a mod with a remembered answer (row.answered, from main.lua)
    local fg = it ~= nil and it.inv ~= nil and it.inv.answered == true
    btn("dp.fg", p.fgSpec, p.fg, fg, self:str("forgetAnswer"))
    btn("dp.un", p.unSpec, p.un, un, self:str("uninstall"))
    btn("dp.more", p.moreSpec, p.moreBtn, descCut, self:str("moreText"))
    self:show("row", "dp.mr", p.mr, descCut)
    -- disabled: INSTALL / UPDATE / UNINSTALL while a job runs; TURN OFF / ON on a pak-fixed row; CONFIGURE without settings
    local function enable(k, h, e) if p.enabled[k] ~= e then ui.button.setEnabled(h, e); p.enabled[k] = e end end
    if act ~= nil then enable("inst", p.inst, not self.installing) end
    if un then enable("un", p.un, not self.installing) end
    if tog then enable("tog", p.tog, kind == "box" and not paused) end
    local settings = cfg and it.inv.settings and true or false
    if cfg then enable("cfg", p.cfg, settings) end
    self:show("row", "dp.acts", p.acts, act ~= nil or cfg or tog or det or fg)
    self:show("row", "dp.acts2", p.acts2, un)
    -- the list's entry: the first visible button but UNINSTALL; the list is created again when it changes
    -- a disabled TURN ON / OFF (pak-fixed or paused) or CONFIGURE (no settings) is not an entry: A goes to the next
    -- usable button, else nowhere
    local want = { ["dp.tog"] = tog and kind == "box" and not paused, ["dp.inst"] = act ~= nil and not self.installing,
        ["dp.cfg"] = settings, ["dp.det"] = det, ["dp.fg"] = fg }
    local eid = nil
    for _, id in ipairs(Manager.ENTRY_ORDER) do if want[id] then eid = id break end end
    if self.entryId ~= eid then
        self.entryId = eid
        if self.list and self.win then self:makeList() end
        self:applyPrompt() -- A ACTIONS follows the entry
    end
    -- the log: which mod the panel shows (the panel is always shown) and its first button
    local sig = (it and Catalog.token(it.logId) or "none") .. " visible=1"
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
    self.typing, self.inPanel = false, false -- focus is on the list
    if self.panelKey == it.key then return end
    self.panelKey = it.key
    if self.panelPending then return end
    self.panelPending = true
    later(self, "the details panel", function()
        self.panelPending = false
        if self:isOpen() then self:fillPanel(); self:applyPrompt() end
    end)
end

-- ---------------------------------------------------------------- the key hints and the footer
-- The hint bar's items: A ACTIONS (only when the panel has a button to go into: with none, A does nothing), Y / Ctrl+F
-- SEARCH (a click focuses the search box), F1 FULL TEXT (a click shows the focused mod's whole description; greyed while
-- no mod is shown), LB/RB (Q / E) TABS. Story 16: the panel is always shown, so there is no X / F2 item.
function Manager:hintItems()
    local items = {}
    if self.tab == "catalogs" and self.view then
        if self.view:entry() then items[#items + 1] = { key = "a", label = self:str("catOpen") } end
        items[#items + 1] = { key = "y", label = self:str("addHint"),
            onClick = function() later(self, "Y", function() if self:isOpen() and self.onCatalogAdd then self.onCatalogAdd() end end) end }
        if self.view:canRefresh() then
            items[#items + 1] = { key = "x", label = self:str("refreshHint"),
                onClick = function() later(self, "X", function() if self:isOpen() and self.onCatalogRefresh then self.onCatalogRefresh(self.view.selected) end end) end }
        end
        items[#items + 1] = { key = "lbrb", label = self:str("tabs") }
        return items
    end
    local it = (self.focusKey and self:itemOf(self.focusKey)) or (self.panelKey and self:itemOf(self.panelKey))
    if it and self.entryId then items[#items + 1] = { key = "a", label = self:str("actions") } end
    items[#items + 1] = { key = "y", kb = "ctrlf", label = self:str("search"),
        onClick = function() later(self, "Y", function() if self:isOpen() then self:focus(self.q) end end) end }
    items[#items + 1] = { key = "kb", kb = "f1", label = self:str("fullText"), disabled = it == nil,
        onClick = function() later(self, "F1", function() if self:isOpen() then self:fullText() end end) end }
    items[#items + 1] = { key = "lbrb", label = self:str("tabs") }
    -- v2 story 18: the pad's X and F3 save the problem report (main.lua binds F3; core has no F3 action)
    items[#items + 1] = { key = "x", kb = "f3", label = self:str("reportHint"),
        onClick = function() later(self, "F3", function() if self:isOpen() then self:saveReport() end end) end }
    return items
end

-- v2 story 18: SAVE PROBLEM REPORT (the footer button, the pad's X, F3): main.lua writes the file and shows where.
-- Nothing when the window is closed or main.lua gave no onReport.
function Manager:saveReport()
    if not self:isOpen() or type(self.onReport) ~= "function" then return false end
    self.onReport()
    return true
end

-- UI design system story 38: F1 / FULL TEXT: the focused (else the shown) mod's whole description in core's confirm dialog
-- (the details panel and the rows cut it). Nothing when no mod is shown, or an older core has no confirm.
function Manager:fullText(key)
    local it
    if key ~= nil then it = self:itemOf(key) -- a given key never falls back to another mod
    else it = (self.focusKey and self:itemOf(self.focusKey)) or (self.panelKey and self:itemOf(self.panelKey)) end
    local c = self.ui.confirm
    if not (it and type(c) == "table" and type(c.open) == "function") then return false end
    local text = Catalog.clean(it.desc or "", Catalog.MAX_DESCRIPTION_KEPT)
    if text == "" then text = self:str("unknown") end
    local ok, err = pcall(c.open, { title = cut(it.name or "", 64), text = cut(text, 400), confirm = self:str("closeBox"), cancel = false, screen = self.win })
    if ok then info(self, "FULLTEXT %s", cut(it.name or "", 64)) else info(self, "F1 full text: %s", tostring(err)) end
    return ok
end
function Manager:applyPrompt()
    if not self.hints then return end
    local items = self:hintItems()
    local parts = {}
    for _, x in ipairs(items) do parts[#parts + 1] = x.key .. "=" .. x.label .. (x.disabled and "!" or "") end
    local sig = table.concat(parts, "|")
    if self.hintSig ~= sig then
        self.hintSig = sig
        self.ui.hints.set(self.hints, items)
    end
end

function Manager:applyFooter()
    if not self.msg then return end
    local d = self.d or {}
    local pend = (self.pending or 0) > 0
    local rs = pend and self.restartable == true
    local rf = self:catalogTabs()
    -- v2 story 11 / 13: PAUSE MODS only while nothing is paused (RESUME MODS is the notice slot's, never the footer's)
    local pz = d.pauseOn == true and d.isPaused ~= true
    self:show("button", "restart", self.restartBtn, rs)
    local onCatalogs = self.tab == "catalogs" and self.view ~= nil
    self:show("button", "refresh", self.refreshBtn, rf and not onCatalogs) -- REFRESH ALL is the tab's own
    self:show("button", "report", self.reportBtn, true) -- v2 story 18: on every tab
    self:show("button", "pause", self.pauseBtn, pz)
    self:show("row", "foot", self.footRow, true)
    -- the message line always takes its space: the message, else the pending text, else story 4's status line, else
    -- its age line (BROWSE), else blank
    local text = self.message or (pend and self:str(rs and "banner" or "bannerQuit")) or (onCatalogs and self.view:help())
        or self.statusLine or self.ageText or " "
    self:setText("msg", self.msg, text)
end
function Manager:setPending(count) self.pending = count or 0; self:applyFooter() end
function Manager:setRestartable(on) self.restartable = on == true; self:applyFooter() end
function Manager:setMessage(text) self.message = text and cut(text, Screen.MAX_TEXT) or nil; self:applyFooter() end
function Manager:setInstalling(on)
    self.installing = on == true
    if self.built and self:isOpen() then self:fillPanel() end
end

-- v2 story 13: UPDATE ALL (after core's hook): every installed mod with an update that is on (paused and always-on
-- included), not staged; the off ones are skipped and named in the log line.
function Manager:updateAll()
    if not self:isOpen() then return end
    local ids, skipped = Rows.updateAll(self.d)
    local sk = {}
    for i, id in ipairs(skipped) do sk[i] = Catalog.token(id) end
    info(self, "UPDATEALL n=%d skipped=%s", #ids, #sk > 0 and table.concat(sk, ",") or "-")
    if #ids > 0 and self.onUpdateAll then self.onUpdateAll(ids) end
end

-- ---------------------------------------------------------------- input
-- One fill after the hook for any number of changes before it; focus = true: then the first row gets the focus.
local function refill(self, what, focus)
    if focus then self.focusAfter = true end
    if self.fillPending then return end
    self.fillPending = true
    later(self, what, function()
        self.fillPending = false
        if not self:isOpen() then return end
        self:fill()
        if self.focusAfter then self.focusAfter = false; self.typing = false; self:focusFirst()
        elseif not (self.typing or self.inPanel) then self:focusPanelRow() end
    end)
end
-- v2 story 14: a drop-down's choice (core's onChange, inside its hook, as the pickers' was): filter k set to its i-th
-- value (Lua state only), then one refill after the hook (refill: nothing when the window closed meanwhile).
function Manager:onChoice(k, i)
    local values = self:filterValues(k)
    if math.type(i) ~= "integer" or i < 1 or i > #values then return end
    local v = values[i]
    if v == false then v = nil end
    self.filters[k] = v
    self.typing = false -- the focus left the search box for the drop-down
    refill(self, "the " .. tostring(k) .. " filter")
end
function Manager:onDropdown(k, i) self:onChoice(k, i) end
-- v2 story 14: CLEAR (the filter line's onClear, inside core's hook: a click on it, R or the right stick pressed). Where
-- focus is is read now (focusedId; nil: unknown, focus stays); the clear runs after the hook.
function Manager:onClear()
    local fid = nil
    if type(self.focusedId) == "function" then
        local okF, id = pcall(self.focusedId)
        if okF then fid = id end
    end
    local wasOnClear = fid == "#clear:" .. Manager.LINE_ID
    later(self, "CLEAR", function()
        if not (self.built and self:isOpen()) then return end
        self:clearFilters(wasOnClear)
    end)
end
-- Every filter and the search back to their defaults, one fill (the line then shows no plate and no CLEAR); with
-- focusMove (focus was on CLEAR, which is gone now) the first row takes the focus, the search box when the list is empty.
function Manager:clearFilters(focusMove)
    self:resetFilters()
    info(self, "CLEAR tab=%s", self.tab)
    self:fill()
    if focusMove and not self:focusFirst() then self:focus(self.q) end
end
function Manager:onSearch(text, commit)
    text = type(text) == "string" and text or ""
    if text == self.filters.q and not commit then return end
    self.filters.q = text
    self.typing = not commit -- the search box has the focus while the player types: a refill leaves it there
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
    if self.tab == "catalogs" and self.view then return self.view:focusFirst() end
    local c = self.cells[1]
    if c and c.visible and self.shown[1] then
        local key = self.shown[1].key
        self.focusKey = key
        self.focusRow = 1
        self.inPanel = false
        -- already on row m1, core fires no onFocus (the same row): the panel follows here
        if self.panelKey ~= key then
            self.panelKey = key
            self:fillPanel()
            self:applyPrompt()
        end
        -- the row's name button is its stop (the checkbox before it is reached with Left)
        return self:focus(c.nmH)
    end
    return false
end

-- After a refill: focus goes to the button of the row the details panel shows, so A acts on the mod the panel names.
-- The panel's row gone: fill already moved the panel to the first row, which then takes the focus.
function Manager:focusPanelRow()
    if self.tab == "catalogs" then return false end
    local _, n = self:itemOf(self.panelKey)
    local c = n and self.cells[n]
    if not (c and c.visible) then return self:focusFirst() end
    self.focusKey, self.focusRow = self.shown[n].key, n
    self.inPanel = false
    return self:focus(c.nmH)
end

function Manager:visibleTabs()
    local t = { "installed" }
    if self:catalogTabs() then t[#t + 1] = "browse" end
    if self.view then t[#t + 1] = "catalogs" end
    return t
end
function Manager:switchTab(tab, focusFirst)
    local ok = false
    for _, t in ipairs(self:visibleTabs()) do if t == tab then ok = true end end
    if not ok or not self.built then return false end
    local changed = self.tab ~= tab
    self.tab = tab
    if self.tabSel ~= tab then
        pcall(self.ui.tabs.select, self.tabBar, tab) -- the look only (core's keys and clicks select it already)
        self.tabSel = tab
    end
    self.panelKey, self.focusKey, self.typing, self.inPanel = nil, nil, false, false
    if self.onBeforeTab then
        local nd = self.onBeforeTab(tab) -- fresh data for a catalog tab (the caller rebuilds its model)
        if type(nd) == "table" then self.d = nd; self.d.pending = self.d.pending or {} end
    end
    self:fill()
    if focusFirst ~= false then self:focusFirst() end
    if changed and self.onTab then self.onTab(tab) end
    return true
end

-- Story 16: does an INSTALLED row show the checkbox? Its mod switches (kind box), isn't paused and isn't always on.
function Manager:boxOf(it, sk)
    return it.inv ~= nil and Screen.toggleKind(it.inv) == "box" and sk ~= "paused" and sk ~= "always" and Manager.STATE[sk] ~= nil
end

-- Story 16: the row checkbox's click, after core's hook: the same path as the panel's TURN OFF / ON (onToggle: refused
-- toggles, the confirm window and paused / staged rows behave as there). The item is found again by its key at the click;
-- a changed list runs nothing (MOD LIST CHANGED). Either way the box shows row n's real state again afterwards (a
-- refused or confirm-waiting toggle reverts; an applied one is already refilled).
function Manager:runToggle(key, n)
    local it = key and self:itemOf(key)
    if not it then
        self:setMessage(self:str("modListChanged"))
        info(self, "ACTION stale %s", key and Catalog.token(key) or "-")
    else
        info(self, "ACTION toggle %s", Catalog.token(it.logId))
        if self.onToggle and it.inv then self.onToggle(it.inv.key) end
    end
    local c, now = self.cells[n], self.shown[n]
    if c and now and c.vis.cb and self.tab == "installed" then
        local sk = now.stateKey or Rows.stateColumn(now) or "on"
        if self:boxOf(now, sk) then self.ui.checkbox.set(c.cbH, Manager.STATE[sk].image.icon == "checkbox-on") end
    end
end

-- The panel's DETAILS button (after core's hook): a revoked version (not staged): the revoked window; otherwise the
-- panel shows this mod (it already does: its lock line says why it can't be installed).
function Manager:details(it)
    local key = Rows.state(it, self.d.pending)
    if key == "revoked" and self.onRevoked and it.id then self.onRevoked(it.id, it.catalog) return end
    self.panelKey = it.key
    local l = self:fillPanel()
    if self.onDetails then self.onDetails(it, l and #l.desc or 0) end
end

-- ---------------------------------------------------------------- open, update
function Manager:resetFilters()
    local ui = self.ui
    self.filters = { q = "", cat = nil, scope = nil, ["for"] = "game", show = "all", src = nil }
    for _, k in ipairs({ "show", "cat", "scope", "for", "src" }) do
        if self.dd and self.dd[k] then ui.dropdown.set(self.dd[k], 1) end
    end
    ui.textbox.set(self.q, "")
end

-- The labels again in the current language (a later open; only what changed).
function Manager:relabel()
    local ui = self.ui
    -- v2 story 14: the drop-downs' labels here; their options again with the next fill (fillDropdowns: their texts
    -- are part of the signature)
    for k, el in pairs(self.fl or {}) do self:setText("f." .. k .. ".l", el, self:str(Manager.FILTER_LABEL[k])) end
    -- the search box's hint and tooltip
    self.qSpec.hint, self.qSpec.tooltip = self:str("searchHint"), self:str("searchTip")
    self.qSpec.text = self.filters.q or "" -- a re-create sets the text: keep the search
    if self.qLang ~= self.lang then self.qLang = self.lang; self.ui.textbox.create(self.qSpec) end
    for _, k in ipairs({ "refresh", "restart" }) do
        local spec = self[k .. "Spec"]
        if spec.label ~= self:str(k) then spec.label = self:str(k); ui.button.create(spec) end
    end
    if self.reportSpec.label ~= self:str("saveReport") then self.reportSpec.label = self:str("saveReport"); ui.button.create(self.reportSpec) end
    if self.pauseSpec.label ~= self:str("pauseMods") then self.pauseSpec.label = self:str("pauseMods"); ui.button.create(self.pauseSpec) end
    -- the panel's title block is the open's (screen.open's title and eyebrow); the notice's text and action here
    if self.pzSpec.text ~= self:str("pausedBanner") or self.pzSpec.action.label ~= self:str("resumeMods") then
        self.pzSpec.text, self.pzSpec.action.label = self:str("pausedBanner"), self:str("resumeMods")
        ui.notice.set(self.pz, { text = self.pzSpec.text, action = self.pzSpec.action })
    end
end

function Manager:actions()
    local search = function() later(self, "Y", function() if self:isOpen() and self.tab ~= "catalogs" then self:focus(self.q) end end) end
    return {
        -- on CATALOGS the pad's Y adds a catalog and X refreshes the selected one (story 5)
        y = function()
            later(self, "Y", function()
                if not self:isOpen() then return end
                if self.tab == "catalogs" then
                    if self.onCatalogAdd then self.onCatalogAdd() end
                else self:focus(self.q) end
            end)
        end, -- the pad's Y (story 16: X and F2 are no keys any more, the panel is always shown)
        -- UI design system story 39: the keyboard map (Ctrl+F, F1); the printable X and Y are no keys any more
        search = search,
        fulltext = function() later(self, "F1", function() if self:isOpen() and self.tab ~= "catalogs" then self:fullText() end end) end,
        x = function()
            later(self, "X", function()
                if not self:isOpen() then return end
                if self.tab == "catalogs" and self.view then
                    if self.onCatalogRefresh then self.onCatalogRefresh(self.view.selected) end
                else self:saveReport() end -- v2 story 18
            end)
        end,
    }
end

-- The boxes for this open (the viewport, whether the paused notice shows): the list again and the panel's place when
-- they changed. Nothing changes them until the next open.
function Manager:layout(size)
    local b = Manager.boxes(size, self.pausedOpen, not self.kinds)
    local ui = self.ui
    local old = self.boxes
    self.boxes = b
    if not self.built then return end
    if not old or old.panelTop ~= b.panelTop then self.ui.panel.create{ id = "dp", place = self:panelPlace(), layout = "vertical" } end
    local resized = not old or old.list.w ~= b.list.w or old.list.h ~= b.list.h
    if resized then self:makeList() end
    if resized and self.view then self.view:resize(b.list) end
    if resized or old.panelTop ~= b.panelTop then -- v2 story 25: NO MODS MATCH stays in the list's middle
        local spec = self:noMatchSpec()
        ui.text.create(spec)
        self.texts.nomatch = spec.text
    end
end

function Manager:open(data, lang, size)
    local ui = self.ui
    self.lang = lang or "en"
    self.d = data or self.d
    self.d.pending = self.d.pending or {}
    self.message = nil
    -- v2 story 13: the paused notice shows when the mods were paused at this open (a pause or resume only takes effect
    -- at a restart, so it never appears or goes while the window is open)
    self.pausedOpen = self.d.pauseOn == true and self.d.isPaused == true
    -- UI design system story 4: core's standard panel in the polar-night theme, its default size (Manager.CARD)
    self.win = ui.screen.open{ id = "main", close = true, theme = "polar-night", title = self:str("title"), eyebrow = self:str("eyebrow"),
        actions = self:actions() }
    if not self.built then
        -- v2 story 14: core's drop-down and filter line, or (an older core) neither: one WARN
        self.kinds = self:filterKinds()
        if not self.kinds and not self.kindsWarned then
            self.kindsWarned = true
            if self.warn then self.warn("core has no ui.dropdown or ui.filterline (an older %s): no filter drop-downs and no filter line; the search still works", Rows.CORE) end
        end
    end
    self:layout(size)
    if not self.built then
        -- marked built only once build succeeds: a failure partway leaves the next open to build again (the same ids
        -- update what was already made)
        self.tab = "installed"
        self:build()
        self.built = true
    else
        self:relabel()
    end
    self:show("notice", "pz", self.pz, self.pausedOpen)
    self:resetFilters()
    self.typing, self.inPanel = false, false
    self.panelKey, self.focusKey, self.focusRow = nil, nil, nil -- core forgets the list's row on a fresh open
    if self.tab ~= "installed" then self:switchTab("installed", false)
    else self:fill() end
    -- core opens a window that holds a tab bar with the focus on its first tab: the first row takes it, so A acts on
    -- a mod and DOWN goes on to the next one
    self:focusFirst()
    -- UI design system story 4: a panel may still put the focus on its first line (the tab bar in its top bar) as it
    -- settles; the first row takes it again a moment later, unless a row other than the first has taken it meanwhile
    local seq = (self.openSeq or 0) + 1
    self.openSeq = seq
    after(self, Manager.REFOCUS_MS, "the first row's focus", function()
        if self.openSeq == seq and self:isOpen() and (self.focusRow == nil or self.focusRow == 1) then self:focusFirst() end
    end)
    return self.win
end

function Manager:isOpen() return self.win ~= nil and self.ui.screen.isOpen(self.win) == true end

function Manager:update(data)
    self.d = data or self.d
    self.d.pending = self.d.pending or {}
    if self.built and self:isOpen() then
        self:fill()
        if not (self.typing or self.inPanel) then self:focusPanelRow() end
    end
end

return Manager
