-- A fake core.ui for the unit tests (screen_test, main_test): records every call and keeps each element's state, with
-- core's id rule (1-64 of A-Z a-z 0-9 _ . -, unique per mod across kinds; the same kind's id again updates it).
-- Story 6: checkbox, choice and slider (a real click: U.toggle / U.pick / U.slide, which change the state and call
-- onChange as core does; set never calls back), image.set with false, screen.watch/top/close with reasons
-- (U.back(id) is BACK or Escape), list.setVisible, and a fake core.settings (F.settings).
-- v2 story 9 (Nucleus 0.28.0, UI-18): panel (a vertical one in a row holds only text and images, at most 8), list onFocus
-- and side, screen.open's actions, core.ui.focus, a button's selected and setSelected, text style minWidth and align;
-- U.key("x") (a window action key), U.hover(rowId) (the pointer into a row), and U.pad's lines (a list row's focusables
-- left to right, Right from a row's last one into the list's side panel, Left from a panel line's first one back).
-- v2 story 12: image sources { cache = <sha256> } and image.status (U.iconPending, U.iconFail; see U.image).
-- Story 11: core calls onChange and onClick inside a Blueprint hook. U.toggle / U.pick / U.slide / U.click raise U.inHook
-- around the callback, and every ui.* call made while it is up is also recorded in U.hookCalls (the dependent must do
-- no ui work there: an asset load inside a hook stalls the engine).
-- v2 story 13 (Nucleus 0.36.0, core story 55): screen.open's size (and the actions lb / rb refused next to a keyed tab
-- bar), core.ui.tabs (create, select, selected, setBadge, setDisabled, setKeys, remove; U.tabKey("rb" | "lb") is LB/RB
-- or Q/E: the next / previous enabled tab with wrap, its onSelect(id, "keys") inside the hook; U.tabClick(bar, id)) and
-- core.ui.hints (create, set, remove: U.hints.items(h) reads the items; U.hintClick(key) clicks one with onClick).
local F = {}

function F.new()
    local U = { calls = {}, els = {}, byId = {}, windows = {}, open = {}, entries = {}, watchers = {}, order = {}, hookCalls = {}, inHook = false }
    local function rec(name, ...)
        local c = { name = name, args = table.pack(...) }
        U.calls[#U.calls + 1] = c
        if U.inHook then U.hookCalls[#U.hookCalls + 1] = c end
    end
    -- A callback as core's hook calls it: the flag up around it (and down again if it raises).
    local function inHook(fn, ...)
        local was = U.inHook
        U.inHook = true
        local okH, err = pcall(fn, ...)
        U.inHook = was
        if not okH then error(err, 0) end
    end
    local function handle(kind, id)
        return setmetatable({}, { __index = { id = id }, __newindex = function() error("read-only") end, __metatable = kind .. " handle" })
    end
    local function create(kind, opts)
        assert(type(opts) == "table", kind .. ".create: expected a table")
        local id = opts.id
        assert(type(id) == "string" and #id >= 1 and #id <= 64 and id:match("^[%w_%.%-]+$"), kind .. ".create: bad id " .. tostring(id))
        if U.failOn and U.failOn == id then error("nucleus.ui." .. kind .. ".create: boom", 0) end
        if opts.tooltip ~= nil then
            assert(type(opts.tooltip) == "string" and #opts.tooltip >= 1 and #opts.tooltip <= 512, kind .. ".create: bad tooltip")
        end
        -- UI-18: a vertical panel in a row holds only text and images, at most 8; a list's onFocus and side; selected
        local pl = opts.place
        -- UI design system story 4 (Nucleus 0.41.0, story 3): place.area ("tabs" | "banner") goes only with screen, on
        -- a window opened with a title (a panel), never with corner or absolute
        if type(pl) == "table" and pl.area ~= nil then
            assert(pl.area == "tabs" or pl.area == "banner", kind .. ".create: area must be one of tabs, banner")
            assert(pl.screen and U.titled[pl.screen.id], kind .. ".create: area needs a panel window")
            assert(pl.corner == nil and pl.absolute == nil, kind .. ".create: area and corner are exclusive")
        end
        if type(pl) == "table" and pl.panel then
            local pe = U.els[pl.panel]
            assert(pe and pe.kind == "panel", kind .. ".create: place.panel is not a panel")
            if type(pe.place) == "table" and pe.place.row then
                assert(kind == "text" or kind == "image", kind .. ".create: a panel in a row holds only text and images")
                local n = 0
                for _, e in pairs(U.byId) do if e ~= U.byId[id] and type(e.place) == "table" and e.place.panel == pl.panel then n = n + 1 end end
                assert(U.byId[id] or n < 8, kind .. ".create: a panel in a row holds at most 8 children")
            end
        end
        if kind == "panel" and type(pl) == "table" and pl.row then assert(opts.layout == "vertical", "panel.create: a panel in a row must be vertical") end
        if kind == "list" then
            assert(opts.onFocus == nil or type(opts.onFocus) == "function", "list.create: onFocus must be a function")
            assert(opts.side == nil or (U.els[opts.side] and U.els[opts.side].kind == "panel"), "list.create: side must be a panel handle")
            -- design language v1 story 33 (core 0.55.0, UI-28): entry is a control handle on the side panel (needs side),
            -- rowHeight 16..200 units; a list with side selects by click or focus and hover only lights (U.hover)
            if opts.entry ~= nil then
                assert(opts.side ~= nil, "list.create: entry needs side (the panel the entry control sits on)")
                local e = U.els[opts.entry]
                assert(e and not e.removed, "list.create: entry must be an element handle on the side panel or nil")
                assert(e.kind ~= "panel" and e.kind ~= "list" and e.kind ~= "row", "list.create: entry is not a control on the side panel")
                local on = false
                local up, n = e.place and e.place.panel and U.els[e.place.panel], 0
                local rowUp = e.place and e.place.row and U.els[e.place.row]
                if rowUp then up = rowUp.place and rowUp.place.panel and U.els[rowUp.place.panel] end
                while up and n < 4 do
                    if up.handle == opts.side then on = true break end
                    up, n = up.place and up.place.panel and U.els[up.place.panel], n + 1
                end
                assert(on, "list.create: entry is not on the side panel")
            end
            assert(opts.rowHeight == nil or (type(opts.rowHeight) == "number" and opts.rowHeight >= 16 and opts.rowHeight <= 200), "list.create: rowHeight must be a number from 16 to 200")
        end
        if kind == "button" then assert(opts.selected == nil or type(opts.selected) == "boolean", "button.create: selected must be a boolean") end
        if kind == "text" and type(opts.style) == "table" then
            local st = opts.style
            assert(st.minWidth == nil or (math.type(st.minWidth) == "integer" and st.minWidth >= 0 and st.minWidth <= 1024), "text: style.minWidth 0..1024")
            assert(st.align == nil or st.align == "left" or st.align == "center" or st.align == "right", "text: style.align")
        end
        local el = U.byId[id]
        if el then
            assert(el.kind == kind, kind .. ".create: id '" .. id .. "' is already a " .. el.kind)
            el.updates = el.updates + 1
            -- an image's create again sets its source, style, dimmed and tooltip as given (nil clears), as core does
            if kind == "image" then el.image, el.style, el.dimmed, el.tooltip = nil, nil, nil, nil end
            if el.removed then el.removed, el.visible = nil, true end -- removed, then made again: a new element
        else
            el = { kind = kind, id = id, visible = true, updates = 0, enabled = true }
            el.handle = handle(kind, id)
            U.byId[id] = el
            U.els[el.handle] = el
        end
        for k, v in pairs(opts) do el[k] = v end
        if kind == "list" then el.entry, el.rowHeight = opts.entry, opts.rowHeight end -- creating again clears them (core)
        -- Story 27 (core 0.52.0's bound actions): target (a string of 1-128 bytes or an integer) and check on a button or
        -- checkbox; the same id again replaces both (a create without them unbinds)
        if kind == "button" or kind == "checkbox" then
            local t = opts.target
            assert(t == nil or (type(t) == "string" and #t >= 1 and #t <= 128) or math.type(t) == "integer", kind .. ".create: bad target")
            assert(opts.check == nil or (t ~= nil and type(opts.check) == "function"), kind .. ".create: check needs a target and is a function")
            el.target, el.check = t, opts.check
        end
        if opts.enabled == nil and (kind == "checkbox" or kind == "choice" or kind == "slider" or kind == "button" or kind == "textbox" or kind == "dropdown") then el.enabled = true end
        if kind == "text" then
            assert(opts.text == nil or #tostring(opts.text) <= 256, "text.create: over 256 characters (core would WARN)")
        end
        rec(kind .. ".create", opts)
        return el.handle
    end
    local function elOf(h) local el = U.els[h] assert(el, "not a handle") return el end
    local function tip(t) assert(t == nil or (type(t) == "string" and #t >= 1 and #t <= 512), "bad tooltip") return t end
    local function vis(kind) return function(h, v) rec(kind .. ".setVisible", h, v) assert(type(v) == "boolean") elOf(h).visible = v end end
    U.text = {
        create = function(o) return create("text", o) end,
        set = function(h, t) rec("text.set", h, t) assert(#tostring(t) <= 256, "text.set: over 256 characters") elOf(h).text = t end,
        setVisible = vis("text"),
        setTooltip = function(h, t) rec("text.setTooltip", h, t) elOf(h).tooltip = tip(t) end,
        setStyle = function(h, st) rec("text.setStyle", h, st) assert(type(st) == "table", "text.setStyle: a style table") elOf(h).style = st end,
        remove = function(h) rec("text.remove", h) local el = elOf(h) el.removed, el.visible = true, false end,
    }
    -- v2 story 12 (Nucleus 0.33.0): { cache = <64 hex> } sources and image.status: "none" without a source; for a cache
    -- source "pending" while U.iconPending[sha] > 0 (each read counts one down), then "failed", U.iconFail[sha] when set,
    -- else "ok". An older core has no image.status: a test sets U.image.status = nil.
    U.iconFail, U.iconPending = {}, {}
    local function validImage(src)
        if type(src) == "table" and src.cache ~= nil then
            assert(type(src.cache) == "string" and #src.cache == 64 and not src.cache:find("[^0-9a-fA-F]"), "image: cache must be 64 hex digits")
            local n = 0
            for _ in pairs(src) do n = n + 1 end
            assert(n == 1, "image: a cache source has one key")
        end
    end
    U.image = {
        create = function(o) validImage(o.image) return create("image", o) end,
        set = function(h, c) rec("image.set", h, c) local el = elOf(h) assert(next(c) ~= nil, "image.set: empty")
            if c.image then validImage(c.image) end
            for k, v in pairs(c) do if v == false then el[k] = nil else el[k] = v end end end,
        status = function(h, ...)
            assert(select("#", ...) == 0, "image.status: one argument")
            rec("image.status", h)
            local el = elOf(h)
            local src = el.image
            if type(src) ~= "table" then return "none" end
            local sha = src.cache
            if sha then
                if (U.iconPending[sha] or 0) > 0 then U.iconPending[sha] = U.iconPending[sha] - 1 return "pending" end
                if U.iconFail[sha] then return "failed", U.iconFail[sha] end
            end
            return "ok"
        end,
        setTooltip = function(h, t) rec("image.setTooltip", h, t) elOf(h).tooltip = tip(t) end,
        setVisible = vis("image"),
    }
    U.button = {
        create = function(o) return create("button", o) end,
        setVisible = vis("button"),
        setLabel = function(h, l) rec("button.setLabel", h, l) elOf(h).label = l end,
        -- v2 story 5: INSTALL is disabled while a stage runs
        setEnabled = function(h, e) rec("button.setEnabled", h, e) assert(type(e) == "boolean") elOf(h).enabled = e end,
        remove = function(h) rec("button.remove", h) local el = elOf(h) el.removed, el.visible = true, false end,
        -- v2 story 9 (UI-18): a tab's selected look
        setSelected = function(h, b) rec("button.setSelected", h, b) assert(type(b) == "boolean", "button.setSelected: a boolean") elOf(h).selected = b end,
    }
    U.panel = {
        create = function(o)
            assert(o.layout == nil or o.layout == "vertical" or o.layout == "horizontal", "panel.create: layout")
            return create("panel", o)
        end,
        setVisible = vis("panel"),
        setStyle = function(h, st) rec("panel.setStyle", h, st) elOf(h).style = st end,
    }
    U.checkbox = {
        create = function(o)
            assert(type(o.onChange) == "function", "checkbox: onChange")
            assert(o.focusable == nil or type(o.focusable) == "boolean", "checkbox: focusable is a boolean or nil")
            return create("checkbox", o)
        end,
        set = function(h, c) rec("checkbox.set", h, c) assert(type(c) == "boolean") elOf(h).checked = c end,
        get = function(h) return elOf(h).checked == true end,
        setEnabled = function(h, e) rec("checkbox.setEnabled", h, e) elOf(h).enabled = e end,
        setTooltip = function(h, t) rec("checkbox.setTooltip", h, t) elOf(h).tooltip = tip(t) end,
        setVisible = vis("checkbox"),
    }
    U.choice = {
        create = function(o)
            assert(type(o.options) == "table" and #o.options >= 1 and #o.options <= 64, "choice: options")
            for _, s in ipairs(o.options) do assert(type(s) == "string" and #s >= 1 and #s <= 64, "choice: option") end
            local h = create("choice", o)
            local el = elOf(h)
            el.index = o.selected or 1
            return h
        end,
        set = function(h, i) rec("choice.set", h, i) elOf(h).index = i end,
        get = function(h) local el = elOf(h) return el.index, el.options[el.index] end,
        setEnabled = function(h, e) rec("choice.setEnabled", h, e) elOf(h).enabled = e end,
        setTooltip = function(h, t) rec("choice.setTooltip", h, t) elOf(h).tooltip = tip(t) end,
        setVisible = vis("choice"),
    }
    -- Mod Manager v2 story 14 (UI design system story 9): core.ui.dropdown. options 1-64, each a string or { text,
    -- count } (text 1-64 characters, count an integer 0..999999 or nil); selected in range; onChange(h, i, text) only
    -- on a real choice (U.pickDropdown, U.pick); set and setOptions never call it; setOptions keeps the selection while
    -- in range, else 1, or takes selected. U.optTexts(id) / U.optCounts(id) read the options.
    local function validOptions(opts, what)
        assert(type(opts) == "table" and #opts >= 1 and #opts <= 64, what .. ": options 1..64")
        for _, o in ipairs(opts) do
            local t, c = o, nil
            if type(o) == "table" then
                for k in pairs(o) do assert(k == "text" or k == "count", what .. ": option key " .. tostring(k)) end
                t, c = o.text, o.count
            end
            assert(type(t) == "string" and #t >= 1 and utf8.len(t) and utf8.len(t) <= 64 and not t:find("[%z\1-\31\127]"), what .. ": option text " .. tostring(t))
            assert(c == nil or (math.type(c) == "integer" and c >= 0 and c <= 999999), what .. ": option count " .. tostring(c))
        end
    end
    local function optText(o) return type(o) == "table" and o.text or o end
    U.dropdown = {
        create = function(o)
            validOptions(o.options, "dropdown.create")
            assert(o.selected == nil or (math.type(o.selected) == "integer" and o.selected >= 1 and o.selected <= #o.options), "dropdown.create: selected")
            assert(type(o.onChange) == "function", "dropdown.create: onChange")
            assert(o.width == nil or (math.type(o.width) == "integer" and o.width >= 96 and o.width <= 1024), "dropdown.create: width 96..1024")
            assert(type(o.place) == "table", "dropdown.create: drop-downs need a host with a cursor")
            local h = create("dropdown", o)
            elOf(h).index = o.selected or 1
            return h
        end,
        setOptions = function(h, opts, sel, ...)
            assert(select("#", ...) == 0, "dropdown.setOptions: at most 3 arguments")
            rec("dropdown.setOptions", h, opts, sel)
            validOptions(opts, "dropdown.setOptions")
            assert(sel == nil or (math.type(sel) == "integer" and sel >= 1 and sel <= #opts), "dropdown.setOptions: selected")
            local el = elOf(h)
            el.options = opts
            if sel then el.index = sel elseif el.index > #opts then el.index = 1 end
        end,
        set = function(h, i) rec("dropdown.set", h, i) local el = elOf(h)
            assert(math.type(i) == "integer" and i >= 1 and i <= #el.options, "dropdown.set: index") el.index = i end,
        get = function(h) local el = elOf(h) local o = el.options[el.index] return el.index, optText(o), type(o) == "table" and o.count or nil end,
        setEnabled = function(h, e) rec("dropdown.setEnabled", h, e) elOf(h).enabled = e end,
        setVisible = vis("dropdown"),
        isShown = function(h) return elOf(h).visible == true end,
        isOpen = function() return false end,
        close = function(h) rec("dropdown.close", h) end,
        remove = function(h) rec("dropdown.remove", h) local el = elOf(h) el.removed, el.visible = true, false end,
    }
    function U.optTexts(id) local out = {} for i, o in ipairs(U.byId[id].options) do out[i] = optText(o) end return out end
    function U.optCounts(id) local out = {} for i, o in ipairs(U.byId[id].options) do out[i] = type(o) == "table" and o.count or false end return out end
    -- core.ui.filterline: shown / total integers 0..999999 with shown <= total, filters 0-64 strings of 1-64 characters
    -- on one line; set changes only the keys given ({} raises). U.clear(id) is a click on its CLEAR (focus moves onto it,
    -- U.focused = "#clear:<id>"), U.clearKey() R or the right stick on the top window (its first line showing CLEAR;
    -- focus stays). CLEAR shows only with a filter.
    local function validLine(o, what)
        for _, k in ipairs({ "shown", "total" }) do
            if o[k] ~= nil then assert(math.type(o[k]) == "integer" and o[k] >= 0 and o[k] <= 999999, what .. ": " .. k) end
        end
        if o.filters ~= nil then
            assert(type(o.filters) == "table" and #o.filters <= 64, what .. ": filters")
            for _, s in ipairs(o.filters) do
                assert(type(s) == "string" and #s >= 1 and utf8.len(s) and utf8.len(s) <= 64 and not s:find("[%z\1-\31\127]"), what .. ": filter '" .. tostring(s) .. "'")
            end
        end
    end
    U.filterline = {
        create = function(o)
            validLine(o, "filterline.create")
            assert(o.onClear == nil or type(o.onClear) == "function", "filterline.create: onClear")
            assert(type(o.place) == "table" and o.place.list == nil and o.place.row == nil, "filterline.create: a filter line goes on a host or in a panel")
            assert((o.shown or 0) <= (o.total or 0), "filterline.create: shown > total")
            local h = create("filterline", o)
            local el = elOf(h)
            el.filters = o.filters or {}
            return h
        end,
        set = function(h, c, ...)
            assert(select("#", ...) == 0, "filterline.set: 2 arguments")
            rec("filterline.set", h, c)
            assert(type(c) == "table" and next(c) ~= nil, "filterline.set: changes is empty")
            for k in pairs(c) do assert(k == "shown" or k == "total" or k == "filters", "filterline.set: unknown key " .. tostring(k)) end
            validLine(c, "filterline.set")
            local el = elOf(h)
            local shown, total = c.shown or el.shown, c.total or el.total
            assert(shown <= total, "filterline.set: shown (" .. shown .. ") is greater than total (" .. total .. ")")
            el.shown, el.total = shown, total
            if c.filters then el.filters = c.filters end
        end,
        setVisible = vis("filterline"),
        isShown = function(h) return elOf(h).visible == true end,
        remove = function(h) rec("filterline.remove", h) local el = elOf(h) el.removed, el.visible = true, false end,
    }
    local function clears(el) return el and el.kind == "filterline" and not el.removed and el.visible and #(el.filters or {}) > 0 end
    function U.clear(id)
        local el = U.byId[id]
        assert(el and el.kind == "filterline", "no filter line " .. id)
        if not clears(el) then return false end
        U.focused, U.focusRow = "#clear:" .. id, nil
        if el.onClear then inHook(el.onClear, el.handle) end
        return true
    end
    function U.clearKey()
        local win = U.order[#U.order]
        for _, c in ipairs(U.calls) do
            if c.name == "filterline.create" then
                local el = U.byId[c.args[1].id]
                if clears(el) and type(el.place) == "table" and el.place.screen and el.place.screen.id == win then
                    if el.onClear then inHook(el.onClear, el.handle) end
                    return true
                end
            end
        end
        return false
    end
    U.slider = {
        create = function(o)
            assert(type(o.min) == "number" and type(o.max) == "number" and o.min < o.max and o.step > 0, "slider: range")
            assert((o.max - o.min) / o.step <= 10000 + 1e-9, "slider: over 10,000 steps")
            assert(o.value == nil or (o.value >= o.min and o.value <= o.max), "slider: value out of range")
            return create("slider", o)
        end,
        set = function(h, v) rec("slider.set", h, v) elOf(h).value = v end,
        get = function(h) return elOf(h).value end,
        setEnabled = function(h, e) rec("slider.setEnabled", h, e) elOf(h).enabled = e end,
        setTooltip = function(h, t) rec("slider.setTooltip", h, t) elOf(h).tooltip = tip(t) end,
        setVisible = vis("slider"),
    }
    -- v2 story 4: core.ui.textbox (Nucleus 0.25.0): width 64-1024, maxChars 1-256, hint at most 64 bytes, text at most
    -- maxChars characters; set never calls back. U.typeText / U.commit are the player's typing and Enter.
    U.textbox = {
        create = function(o)
            assert(o.width == nil or (math.type(o.width) == "integer" and o.width >= 64 and o.width <= 1024), "textbox: width")
            assert(o.maxChars == nil or (math.type(o.maxChars) == "integer" and o.maxChars >= 1 and o.maxChars <= 256), "textbox: maxChars")
            assert(o.hint == nil or (type(o.hint) == "string" and #o.hint <= 64), "textbox: hint")
            assert(o.onChange == nil or type(o.onChange) == "function", "textbox: onChange")
            assert(o.onCommit == nil or type(o.onCommit) == "function", "textbox: onCommit")
            assert(o.text == nil or (type(o.text) == "string" and utf8.len(o.text) <= (o.maxChars or 64)), "textbox: text")
            local h = create("textbox", o)
            U.els[h].text = o.text or ""
            return h
        end,
        set = function(h, t) rec("textbox.set", h, t) assert(type(t) == "string" and utf8.len(t) <= (elOf(h).maxChars or 64), "textbox.set: text") elOf(h).text = t end,
        get = function(h) return elOf(h).text end,
        setEnabled = function(h, e) rec("textbox.setEnabled", h, e) elOf(h).enabled = e end,
        setTooltip = function(h, t) rec("textbox.setTooltip", h, t) elOf(h).tooltip = tip(t) end,
        setVisible = vis("textbox"),
    }
    U.row = { create = function(o) return create("row", o) end, setVisible = vis("row") }
    -- core story 55: tab bars and key-hint bars
    local bars = {}
    U.tabs = {
        create = function(o)
            assert(type(o.tabs) == "table" and #o.tabs >= 1 and #o.tabs <= 8, "tabs.create: 1 to 8 tabs")
            local ids = {}
            for _, t in ipairs(o.tabs) do
                assert(type(t.id) == "string" and t.id:match("^[%w_.-]+$") and #t.id <= 32 and not ids[t.id], "tabs.create: tab id")
                assert(type(t.label) == "string" and #t.label >= 1 and #t.label <= 32, "tabs.create: label")
                assert(t.badge == nil or (type(t.badge) == "string" and #t.badge <= 8), "tabs.create: badge")
                ids[t.id] = t
            end
            assert(ids[o.selected] and not ids[o.selected].disabled, "tabs.create: selected must be an enabled tab")
            assert(type(o.onSelect) == "function", "tabs.create: onSelect")
            local pl = o.place
            assert(pl == nil or (type(pl) == "table" and pl.row == nil and pl.list == nil), "tabs.create: never in a row or a list")
            local win = type(pl) == "table" and pl.screen and pl.screen.id
            if win and o.keys ~= false then
                local a = U.actions[win]
                assert(not (a and (a.lb or a.rb)), "tabs.create: keys with actions.lb / rb")
            end
            local h = create("tabbar", o)
            local el = U.els[h]
            el.tabs, el.sel, el.keysOn, el.win = {}, o.selected, o.keys ~= false, win
            for i, t in ipairs(o.tabs) do el.tabs[i] = { id = t.id, label = t.label, badge = t.badge, disabled = t.disabled == true } end
            bars[#bars + 1] = el
            return h
        end,
        select = function(h, id) rec("tabs.select", h, id) local el = elOf(h) el.sel = id end,
        selected = function(h) return elOf(h).sel end,
        setBadge = function(h, id, b) rec("tabs.setBadge", h, id, b)
            assert(b == nil or (type(b) == "string" and #b <= 8), "tabs.setBadge: badge")
            for _, t in ipairs(elOf(h).tabs) do if t.id == id then t.badge = b end end end,
        setDisabled = function(h, id, d) rec("tabs.setDisabled", h, id, d)
            local el = elOf(h)
            assert(not (d and el.sel == id), "tabs.setDisabled: the selected tab")
            for _, t in ipairs(el.tabs) do if t.id == id then t.disabled = d end end end,
        setKeys = function(h, on) rec("tabs.setKeys", h, on) elOf(h).keysOn = on end,
        remove = function(h) rec("tabs.remove", h) local el = elOf(h) el.removed, el.visible = true, false end,
    }
    function U.tabOf(h, id) for _, t in ipairs(elOf(h).tabs) do if t.id == id then return t end end end
    -- LB/RB (Q/E) on the top window: its keyed bar steps with wrap, skipping disabled tabs.
    function U.tabKey(k)
        local win = U.order[#U.order]
        for _, el in ipairs(bars) do
            if el.win == win and el.keysOn and not el.removed then
                local n, at = #el.tabs, 1
                for i, t in ipairs(el.tabs) do if t.id == el.sel then at = i end end
                local dir = k == "lb" and -1 or 1
                for j = 1, n do
                    local t = el.tabs[((at - 1 + dir * j) % n) + 1]
                    if not t.disabled then
                        if t.id ~= el.sel then el.sel = t.id; inHook(el.onSelect, t.id, "keys") end
                        return true
                    end
                end
                return false
            end
        end
        return false
    end
    function U.tabClick(h, id)
        local el = elOf(h)
        local t = U.tabOf(h, id)
        if not t or t.disabled then return false end
        el.sel = id
        inHook(el.onSelect, id, "click")
        return true
    end
    local HINT_KEYS = { a = true, x = true, y = true, lb = true, rb = true, lbrb = true, dpad = true, kb = true }
    local KB_KEYS = { del = true, shiftdel = true, ctrlf = true, f1 = true, f2 = true, f3 = true }
    local function validHints(items)
        assert(type(items) == "table" and #items <= 8, "hints: items")
        for _, x in ipairs(items) do
            assert(HINT_KEYS[x.key], "hints: key " .. tostring(x.key))
            assert(type(x.label) == "string" and #x.label >= 1 and #x.label <= 32, "hints: label " .. tostring(x.label))
            assert(x.onClick == nil or type(x.onClick) == "function", "hints: onClick")
            assert(x.disabled == nil or type(x.disabled) == "boolean", "hints: disabled")
            assert(x.kb == nil or KB_KEYS[x.kb], "hints: kb " .. tostring(x.kb)) -- core 0.56.0
        end
    end
    U.hints = {
        create = function(o)
            assert(type(o.place) == "table" and o.place.screen, "hints need a window")
            validHints(o.items or {})
            local h = create("hintbar", o)
            elOf(h).items = o.items or {}
            return h
        end,
        set = function(h, items) rec("hints.set", h, items) validHints(items) elOf(h).items = items end,
        remove = function(h) rec("hints.remove", h) local el = elOf(h) el.removed, el.visible = true, false end,
        items = function(h) return elOf(h).items end,
    }
    function U.hintClick(key)
        for _, e in pairs(U.byId) do
            if e.kind == "hintbar" and not e.removed then
                for _, x in ipairs(e.items or {}) do if (x.key == key or x.kb == key) and x.onClick and not x.disabled then inHook(x.onClick, e.handle) return true end end
            end
        end
        return false
    end
    -- Story 26 (core 0.52.0's freeze): freezeWhenCovered on create; isFrozen is true while U.covered is set (a window above
    -- the list) or after setFrozen(h, true); a test sets U.covered to stand for Configure above the main window.
    U.covered = false
    U.list = { create = function(o)
            assert(o.freezeWhenCovered == nil or type(o.freezeWhenCovered) == "boolean", "list.create: freezeWhenCovered is a boolean")
            return create("list", o)
        end, setVisible = vis("list"),
        setFrozen = function(h, f) rec("list.setFrozen", h, f) assert(type(f) == "boolean") elOf(h).frozen = f end,
        isFrozen = function(h)
            local el = elOf(h)
            return el.frozen == true or (el.freezeWhenCovered == true and U.covered == true)
        end }
    -- UI design system story 4: core.ui.notice (Nucleus 0.37.0; core story 59): level info | warn | error, text at most
    -- 160 bytes, an action { label 1-32 bytes, onClick }; set changes only the keys given ({} raises). U.noticeClick(id)
    -- is a click on its action.
    local function validNotice(o, what)
        assert(o.level == nil or o.level == "info" or o.level == "warn" or o.level == "error", what .. ": level")
        assert(o.text == nil or (type(o.text) == "string" and #o.text <= 160), what .. ": text")
        if o.action ~= nil and o.action ~= false then
            assert(type(o.action) == "table" and type(o.action.label) == "string" and #o.action.label >= 1 and #o.action.label <= 32
                and type(o.action.onClick) == "function", what .. ": action")
        end
    end
    U.notice = {
        create = function(o)
            validNotice(o, "notice.create")
            assert(type(o.place) == "table" and o.place.row == nil and o.place.list == nil, "notice.create: never in a row or a list")
            return create("notice", o)
        end,
        set = function(h, c) rec("notice.set", h, c) assert(type(c) == "table" and next(c) ~= nil, "notice.set: empty") validNotice(c, "notice.set")
            local el = elOf(h)
            for k, v in pairs(c) do if v == false then el[k] = nil else el[k] = v end end end,
        setVisible = vis("notice"),
        isShown = function(h) return elOf(h).visible == true end,
    }
    function U.noticeClick(id)
        local el = U.byId[id]
        assert(el and el.kind == "notice", "no notice " .. id)
        if not el.visible or not el.action then return false end
        inHook(el.action.onClick, el.handle)
        return true
    end
    local function dispatch(info) for _, w in ipairs(U.watchers) do w(U.windows[info.id], info) end end
    U.callHook = inHook
    local function closeOne(id, reason)
        U.open[id] = nil
        for i = #U.order, 1, -1 do if U.order[i] == id then table.remove(U.order, i) end end
        dispatch({ event = "closed", id = id, reason = reason })
        if id == "#confirm" and U.pending then
            local o = U.pending
            U.pending = nil
            if o.onCancel then inHook(o.onCancel) end
        end
    end
    -- F.confirm's dialog window, on top (core's internal window: the watchers see it open and close too)
    function U.openDialog()
        U.windows["#confirm"] = U.windows["#confirm"] or handle("window", "#confirm")
        U.open["#confirm"] = true
        U.order[#U.order + 1] = "#confirm"
        dispatch({ event = "opened", id = "#confirm", reason = "screen.open" })
    end
    local function closeWith(id, reason)
        local idx
        for i, o in ipairs(U.order) do if o == id then idx = i end end
        if not idx then return end
        for i = #U.order, idx + 1, -1 do closeOne(U.order[i], "parent") end
        closeOne(id, reason)
    end
    U.actions = {}
    U.sizes = {}
    U.titled, U.titles, U.themes = {}, {}, {}
    local function validLabel(v, what)
        if type(v) == "table" then
            assert(type(v.en) == "string", what .. " needs an en string")
            for _, s in pairs(v) do assert(type(s) == "string" and #s >= 1 and #s <= 64, what .. ": 1 to 64 bytes") end
        else
            assert(type(v) == "string" and #v >= 1 and #v <= 64 and not v:find("[%z\1-\31\127]"), what .. " must be a string of 1 to 64 bytes, got " .. tostring(v))
        end
    end
    U.screen = {
        open = function(o)
            rec("screen.open", o)
            -- UI design system story 1 / 3 (Nucleus 0.41.0): theme nightmare | polar-night; title and eyebrow (1-64 bytes or
            -- a table by language with en; eyebrow needs title) make the window a panel (applied at a fresh open)
            for k in pairs(o) do
                assert(({ id = true, close = true, actions = true, over = true, returnTo = true, size = true, dismiss = true, theme = true,
                    title = true, eyebrow = true })[k], "screen.open: unknown key " .. tostring(k))
            end
            assert(o.theme == nil or o.theme == "nightmare" or o.theme == "polar-night", "screen.open: theme must be nightmare or polar-night")
            if o.title ~= nil then validLabel(o.title, "screen.open: title") end
            if o.eyebrow ~= nil then
                assert(o.title ~= nil, "screen.open: eyebrow needs title")
                validLabel(o.eyebrow, "screen.open: eyebrow")
            end
            -- core story 55: size = { w = 320..3840, h = 240..2160 } (integers)
            if o.size ~= nil then
                assert(type(o.size) == "table" and math.type(o.size.w) == "integer" and o.size.w >= 320 and o.size.w <= 3840
                    and math.type(o.size.h) == "integer" and o.size.h >= 240 and o.size.h <= 2160, "screen.open: bad size")
            end
            if not U.open[o.id] then U.sizes[o.id] = o.size end
            -- UI-18: actions = { x, y, lb, rb } (any subset; each open sets or replaces them)
            if o.actions ~= nil then
                assert(type(o.actions) == "table", "screen.open: actions must be a table")
                for k, v in pairs(o.actions) do
                    -- core 0.56.0 (UI design system story 38): the keyboard map's actions
                    assert(k == "x" or k == "y" or k == "lb" or k == "rb" or k == "search" or k == "details" or k == "fulltext" or k == "resetRow" or k == "resetTab",
                        "screen.open: unknown action " .. tostring(k))
                    if k == "lb" or k == "rb" then
                        for _, e in pairs(U.byId) do assert(not (e.kind == "tabbar" and e.win == o.id and e.keysOn and not e.removed), "screen.open: actions.lb / rb next to a keyed tab bar") end
                    end
                    assert(type(v) == "function", "screen.open: action " .. tostring(k) .. " must be a function")
                end
            end
            U.actions[o.id] = o.actions
            if U.noMenu then error("nucleus.ui.screen.open: the title-screen menu is not open (windows open only over it)", 0) end
            local w = U.windows[o.id]
            if not w then w = handle("window", o.id) U.windows[o.id] = w end
            if not U.open[o.id] then
                U.titled[o.id] = o.title ~= nil or nil
                U.titles[o.id] = { title = o.title, eyebrow = o.eyebrow }
                U.themes[o.id] = o.theme
                U.open[o.id] = true
                U.order[#U.order + 1] = o.id
                dispatch({ event = "opened", id = o.id, reason = "screen.open" })
            end
            return w
        end,
        close = function(w) rec("screen.close", w) closeWith(w.id, "api") end,
        isOpen = function(w) return U.open[w.id] == true end,
        top = function() local id = U.order[#U.order] return id and U.windows[id] or nil end,
        watch = function(fn) rec("screen.watch", fn) U.watchers[#U.watchers + 1] = fn return #U.watchers end,
    }
    U.menu = {
        entry = function(o)
            rec("menu.entry", o)
            if U.failEntry then error("nucleus.ui.menu.entry: boom", 0) end
            U.entries[#U.entries + 1] = o
            return handle("entry", o.id)
        end,
    }
    -- Story 27: core's click gate for a bound element: check(target) false, raising or not a boolean refuses the click
    -- (the handler does not run); U.refused lists { id, target } per refusal (core logs one WARN each).
    U.refused = {}
    function U.gate(el)
        if el.target == nil or el.check == nil then return true end
        local ok, res = pcall(el.check, el.target)
        if ok and res == true then return true end
        U.refused[#U.refused + 1] = { id = el.id, target = el.target }
        return false
    end
    -- A player's input: BACK (or Escape) on a window; a click on a checkbox or a button; an arrow of a choice; a slider's commit.
    function U.back(id) closeWith(id, "close") end
    function U.lose() for i = #U.order, 1, -1 do closeOne(U.order[i], "lost") end end
    function U.toggle(id)
        local el = U.byId[id]
        assert(el and el.kind == "checkbox", "no checkbox " .. id)
        if not el.enabled or not el.visible then return false end
        if not U.gate(el) then return false end -- a refused click leaves the box as it was
        el.checked = not el.checked
        if el.target ~= nil then inHook(el.onChange, el.handle, el.checked, el.target) else inHook(el.onChange, el.handle, el.checked) end
        return true
    end
    function U.pick(id, index)
        local el = U.byId[id]
        assert(el and (el.kind == "choice" or el.kind == "dropdown"), "no choice " .. id)
        if el.kind == "dropdown" then return U.pickDropdown(id, index) end
        if not el.enabled or index == el.index then return false end
        el.index = index
        inHook(el.onChange, el.handle, index, el.options[index])
        return true
    end
    -- v2 story 14: a choice in a drop-down's open list (a click on the control, then on option index): onChange once
    -- when it differs from the current one; refused when hidden, disabled or out of range.
    function U.pickDropdown(id, index)
        local el = U.byId[id]
        assert(el and el.kind == "dropdown", "no drop-down " .. id)
        if not el.enabled or not el.visible or el.removed or index == el.index then return false end
        assert(math.type(index) == "integer" and index >= 1 and index <= #el.options, "pickDropdown: index out of range")
        el.index = index
        local o = el.options[index]
        inHook(el.onChange, el.handle, index, type(o) == "table" and o.text or o)
        return true
    end
    function U.slide(id, value)
        local el = U.byId[id]
        assert(el and el.kind == "slider", "no slider " .. id)
        if not el.enabled or value == el.value then return false end
        el.value = value
        inHook(el.onChange, el.handle, value)
        return true
    end
    -- v2 story 4: typing into a textbox (onChange when the text differs, as core does) and its commit (Enter).
    function U.typeText(id, text)
        local el = U.byId[id]
        assert(el and el.kind == "textbox", "no textbox " .. id)
        if not el.enabled or not el.visible or text == el.text then return false end
        el.text = text
        if el.onChange then inHook(el.onChange, el.handle, text) end
        return true
    end
    function U.commit(id)
        local el = U.byId[id]
        assert(el and el.kind == "textbox", "no textbox " .. id)
        if el.onCommit then inHook(el.onCommit, el.handle, el.text) end
        return true
    end
    -- A click on a button (core's Nucleus_OnClicked post-hook): refused when hidden or disabled, as core does.
    function U.click(id)
        local el = U.byId[id]
        assert(el and el.kind == "button", "no button " .. id)
        if not el.visible or el.enabled == false then return false end
        if not U.gate(el) then return false end
        if el.target ~= nil then inHook(el.onClick, el.handle, el.target) else inHook(el.onClick) end
        return true
    end
    -- ---------------------------------------------------------------- focus (core's focus model, simplified)
    local FOCUSABLE = { button = true, textbox = true, choice = true, checkbox = true, slider = true, dropdown = true }
    -- The element's containers up to its window: row, list, panels; nil when hidden on the way or not on winId.
    local function chain(el, winId)
        local c = { panels = {} }
        for _ = 1, 8 do
            if not el or el.removed or el.visible == false then return nil end
            local pl = el.place or {}
            if pl.screen then return pl.screen.id == winId and c or nil end
            local up = pl.row or pl.list or pl.panel
            if not up then return nil end
            local p = U.els[up]
            if not p then return nil end
            if pl.row and not c.row then c.row = p.id end
            if pl.list and not c.list then c.list = p.id end
            if pl.panel then c.panels[#c.panels + 1] = p.id end
            el = p
        end
        return nil
    end
    U.chain = chain
    -- The window's lines: each list's rows (their focusables left to right), then the window's own elements (a row's
    -- focusables one line, a lone control its own line), then BACK. line = { ids..., row = id, list = id, panels }.
    function U.lines(winId)
        local listLines, other, byKey = {}, {}, {}
        local seen = {}
        for _, c in ipairs(U.calls) do
            local kind = c.name:match("^(%a+)%.create$")
            if kind and FOCUSABLE[kind] and type(c.args[1]) == "table" then
                local el = U.byId[c.args[1].id]
                if el and not seen[el.id] and el.enabled ~= false and el.focusable ~= false then
                    local ch = chain(el, winId)
                    if ch then
                        seen[el.id] = true
                        local key = ch.row or el.id
                        local l = byKey[key]
                        if not l then
                            l = { row = ch.row, list = ch.list, panels = ch.panels }
                            byKey[key] = l
                            if ch.list then listLines[#listLines + 1] = l else other[#other + 1] = l end
                        end
                        l[#l + 1] = el.id
                    end
                end
            end
        end
        local out = {}
        for _, l in ipairs(listLines) do out[#out + 1] = l end
        for _, l in ipairs(other) do out[#out + 1] = l end
        out[#out + 1] = { "BACK" }
        return out
    end
    -- Focus moves to id on winId: a list's onFocus once when the focused row changes (as core does, inside its hook).
    function U.setFocus(winId, id)
        U.focused = id
        local el = U.byId[id]
        local ch = el and chain(el, winId)
        local row = ch and ch.list and ch.row or nil
        if row ~= U.focusRow then
            U.focusRow = row
            local list = row and U.byId[ch.list]
            if list and list.onFocus then inHook(list.onFocus, list.handle, U.byId[row].handle) end
        end
    end
    local function topId() return U.order[#U.order] end
    -- core.ui.focus(h) -> true | nil, reason: a focusable (a row: its first focusable) on the mod's top open window.
    function U.focus(h, ...)
        rec("focus", h)
        assert(select("#", ...) == 0, "focus: one argument")
        local el = U.els[h]
        assert(el and not el.removed, "nucleus.ui.focus: not an element handle")
        local win = topId()
        if not win then return nil, "not on top window" end
        local target = el
        if el.kind == "row" then
            target = nil
            for _, l in ipairs(U.lines(win)) do if l.row == el.id then target = U.byId[l[1]] break end end
            if not target then
                for id in pairs(U.open) do if id ~= win and chain(el, id) then return nil, "not on top window" end end
                return nil, "not focusable"
            end
        elseif not FOCUSABLE[el.kind] or el.focusable == false then
            return nil, "not focusable"
        end
        if not chain(target, win) then
            for id in pairs(U.open) do if id ~= win and chain(target, id) then return nil, "not on top window" end end
            return nil, "not focusable"
        end
        if target.enabled == false then return nil, "not focusable" end
        U.setFocus(win, target.id)
        return true
    end
    -- A window action key (X, Y, LB, RB and their keyboard twins): the top window's action, inside core's hook.
    function U.key(k)
        local win = topId()
        local a = win and U.actions[win]
        local fn = a and a[k]
        if not fn then return false end
        inHook(fn, U.windows[win])
        return true
    end
    -- The pointer into list row rowId of the top window (or of winId): focus to its first focusable (story 36).
    function U.hover(rowId, winId)
        local win = winId or topId()
        for _, l in ipairs(win and U.lines(win) or {}) do
            if l.row == rowId then
                local list = l.list and U.byId[l.list]
                if list and list.side then U.lit = rowId return true end -- story 33: hover only lights a row of a side list
                U.setFocus(win, l[1])
                return true
            end
        end
        return false
    end
    -- A click on a row's name (its stop): focus goes to it, so the row is selected (onFocus once when the row changes), as
    -- core does for a click on a row's control. Returns false when the row has no such stop.
    function U.selectRow(rowId, winId)
        local win = winId or topId()
        local el = U.byId[rowId .. ".nm"]
        if not (win and el and el.kind == "button") then return false end
        U.setFocus(win, el.id)
        return true
    end
    -- A gamepad (or the arrow keys and Enter) on window id: U.pad(id) -> { at(), down(), up(), left(), right(), accept(),
    -- items(), lines() }. Lines as U.lines; Up / Down to the next line (nearest column), Left / Right within a line;
    -- Right on a list row's last focusable goes to the list's side panel's first line, Left on a panel line's first
    -- element back to the row that held focus. accept clicks a button (U.click), on BACK closes the window (U.back).
    -- Focus starts on the focused element when it is on the window, else the first line.
    function U.pad(winId)
        local P = { line = 1, col = 1 }
        function P.lines() return U.lines(winId) end
        function P.items()
            local out = {}
            for _, l in ipairs(P.lines()) do for _, id in ipairs(l) do out[#out + 1] = id end end
            return out
        end
        local function clamp()
            local ls = P.lines()
            P.line = math.max(1, math.min(P.line, #ls))
            P.col = math.max(1, math.min(P.col, #ls[P.line]))
            return ls
        end
        function P.at() local ls = clamp() return ls[P.line][P.col] end
        local function moved() local id = P.at() if id ~= "BACK" then U.setFocus(winId, id) else U.focused = "BACK" end return id end
        do -- start on the focused element
            for i, l in ipairs(P.lines()) do for j, id in ipairs(l) do if id == U.focused then P.line, P.col = i, j end end end
            moved()
        end
        function P.down() clamp() P.line = P.line + 1 return moved() end
        function P.up() clamp() P.line = P.line - 1 return moved() end
        local function sideOf(l)
            local list = l.list and U.byId[l.list]
            return list and list.side and U.els[list.side] or nil
        end
        function P.right()
            local ls = clamp()
            local l = ls[P.line]
            if P.col < #l then P.col = P.col + 1 return moved() end
            local side = sideOf(l)
            if side and U.byId[l.list].entry then
                local ent = U.els[U.byId[l.list].entry]
                for i, x in ipairs(ls) do
                    for j, id in ipairs(x) do
                        if id == ent.id then P.fromRow, P.line, P.col = l.row, i, j return moved() end
                    end
                end
            end
            if side then
                for i, x in ipairs(ls) do
                    for _, pid in ipairs(x.panels or {}) do
                        if pid == side.id then P.fromRow, P.line, P.col = l.row, i, 1 return moved() end
                    end
                end
            end
            return P.at()
        end
        function P.left()
            local ls = clamp()
            local l = ls[P.line]
            if P.col > 1 then P.col = P.col - 1 return moved() end
            local inSide = false
            for _, x in ipairs(ls) do
                local side = sideOf(x)
                for _, pid in ipairs(l.panels or {}) do if side and pid == side.id then inSide = true end end
            end
            if inSide then
                local first
                for i, x in ipairs(ls) do
                    if x.list then first = first or i end
                    if x.row and x.row == P.fromRow then P.line, P.col = i, 1 return moved() end
                end
                if first then P.line, P.col = first, 1 return moved() end
            end
            return P.at()
        end
        function P.accept()
            assert(U.open[winId], "pad: window " .. winId .. " is not open")
            local id = P.at()
            if id == "BACK" then U.back(winId) return true end
            local el = U.byId[id]
            -- story 33: A on a row of a list with an entry moves focus there (a checkbox keeps A: it toggles)
            local ls = clamp()
            local l = ls[P.line]
            local list = l.list and U.byId[l.list]
            if list and list.entry and el.kind ~= "checkbox" then
                local ent = U.els[list.entry]
                for i, x in ipairs(ls) do
                    for j, eid in ipairs(x) do
                        if eid == ent.id then P.fromRow, P.line, P.col = l.row, i, j moved() return true end
                    end
                end
                return true -- the entry is not focusable (hidden): nothing moves
            end
            if el.kind == "button" then return U.click(id) end
            if el.kind == "checkbox" then return U.toggle(id) end
            return true
        end
        -- B or Escape on the side panel of a list with an entry: back to the row that held focus, onto its first focusable (core's rule)
        function P.back()
            local ls = clamp()
            local l = ls[P.line]
            if not (l and P.fromRow) then return false end
            for i, x in ipairs(ls) do
                if x.row == P.fromRow then P.line, P.col = i, 1 moved() return true end
            end
            return false
        end
        return P
    end
    function U.count(name) local n = 0 for _, c in ipairs(U.calls) do if c.name == name then n = n + 1 end end return n end
    function U.since(i, name) local r = {} for k = i + 1, #U.calls do if not name or U.calls[k].name == name then r[#r + 1] = U.calls[k] end end return r end
    return U
end

-- A fake core.settings over declarations (folder -> { settings = { entries } }), with setFor's refusals scripted:
-- Z.refuse = "write-failed disk full" makes the next setFor return false, that; Z.raise = "msg" makes it raise.
function F.settings(decls)
    local Z = { decls = decls or {}, sets = {}, describes = 0 }
    local function find(folder, key)
        local d = Z.decls[folder]
        if not d then return nil end
        for _, e in ipairs(d.settings) do if e.key == key then return e end end
    end
    function Z.describe(folder)
        Z.describes = Z.describes + 1
        local d = Z.decls[folder]
        if not d then return nil, "unknown-mod " .. tostring(folder) end
        local out = { settings = {} }
        for i, e in ipairs(d.settings) do
            local c = {}
            for k, v in pairs(e) do c[k] = v end
            out.settings[i] = c
        end
        return out
    end
    function Z.setFor(folder, key, value)
        Z.sets[#Z.sets + 1] = { folder = folder, key = key, value = value }
        if Z.raise then local m = Z.raise; Z.raise = nil; error(m, 0) end
        if Z.refuse then local r = Z.refuse; Z.refuse = nil; return false, r end
        local e = find(folder, key)
        if not e then error("nucleus.settings.setFor: unknown key " .. tostring(key), 0) end
        if e.restart then
            e.saved = value
            e.pendingRestart = value ~= e.value
        else
            e.value = value
        end
        return true
    end
    return Z
end

-- Catalogs by URL (story 5): the three newer widgets (core.ui.badge, spinner, confirm), added to a fake only by the
-- tests that need them (other tests stand for a core without them); confirm is F.confirm, below.
function F.extras(U)
    local function add(kind, o) assert(type(o.id) == "string" and o.id:match("^[%w_%.%-]+$"), kind .. ".create: bad id") end
    local function simple(kind)
        local api = {}
        function api.create(o)
            add(kind, o)
            local el = U.byId[o.id]
            if not el then
                el = { id = o.id, kind = kind, visible = true }
                el.handle = setmetatable({}, { __index = { id = o.id }, __metatable = kind .. " handle" })
                U.byId[o.id] = el
                U.els[el.handle] = el
            end
            el.text, el.level, el.place = o.text, o.level, o.place
            return el.handle
        end
        function api.set(h, text, level) local el = U.els[h]; el.text, el.level = text, level or el.level end
        function api.setVisible(h, on) U.els[h].visible = on == true end
        return api
    end
    U.badge, U.spinner = simple("badge"), simple("spinner")
    return F.confirm(U)
end

-- core.ui.confirm (Nucleus 0.41.0, UI design system story 9): the dialog is the window "#confirm", over screen; one at a
-- time (an open while one is open raises); title 1-64 and labels 1-64 characters on one line, text 1-400 (newlines
-- allowed). U.accept() presses the action: the dialog closes, then onConfirm; any other close (U.back("#confirm"):
-- CANCEL, B, Escape, a click outside; U.back of a window below; U.lose()) runs onCancel. Both run inside core's hook,
-- as U.click's handlers do. U.confirmed is the last confirm's options; U.dialog() the open one's, else nil.
function F.confirm(U)
    local function chars(v, what, max, lines)
        local n = type(v) == "string" and utf8.len(v)
        assert(n and n >= 1 and n <= max, "confirm: " .. what .. " must be 1 to " .. max .. " characters")
        assert(not v:find(lines and "[%z\1-\9\11-\31\127]" or "[%z\1-\31\127]"), "confirm: " .. what .. " has a control byte")
    end
    U.confirm = { open = function(o, ...)
        assert(select("#", ...) == 0, "confirm.open: one argument")
        for k in pairs(o) do
            assert(({ title = true, text = true, confirm = true, cancel = true, onConfirm = true, onCancel = true, screen = true })[k], "confirm: unknown key " .. tostring(k))
        end
        chars(o.title, "title", 64)
        chars(o.text, "text", 400, true)
        if o.confirm ~= nil then chars(o.confirm, "confirm", 64) end
        if type(o.cancel) == "string" then chars(o.cancel, "cancel", 64) end
        assert(o.screen == nil or U.open[o.screen.id], "confirm: screen is not open")
        if U.failConfirm then error("nucleus.ui.confirm.open: boom", 0) end
        if U.open["#confirm"] then error("nucleus.ui.confirm.open: a confirm is already open", 0) end
        U.confirmed, U.pending = o, o
        U.openDialog(o.screen)
        return true
    end }
    function U.dialog() return U.open["#confirm"] and U.pending or nil end
    function U.accept()
        local o = U.dialog()
        if not o then return false end
        U.pending = nil -- before the close: it is not a cancel
        U.back("#confirm")
        if o.onConfirm then U.callHook(o.onConfirm) end
        return true
    end
    return U
end

return F
