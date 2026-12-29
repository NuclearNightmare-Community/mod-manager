-- Mod Manager v2 story 9 (layout D): what each tab of the one window lists, one item per mod. Pure: no UE call, no
-- core call, no file. Inputs are main.lua's data: the inventory rows (inventory.lua, with main.lua's updateTo / revoked /
-- st), the verified catalog's package rows (catalog.lua Catalog.model) and its revoked rows (the model's rows and its
-- orphans), and this session's staged ids.
--
--   Rows.TABS = { "installed", "browse" }   (v2 story 13: UPDATES is the INSTALLED tab's SHOW UPDATES)
--   Rows.SHOW = { "all", "on", "off", "updates", "problems" }   the INSTALLED tab's SHOW filter (v2 story 13)
--   Rows.tab(tab, d, f) -> shown, matched, total
--       d = { inv = <inventory rows>, cat = <Catalog.model rows>, rev = <revoked rows: the model's and its orphans>,
--             pending = <staged ids> };
--       f = { q, cat, scope, ["for"], show }. v2 story 14: a tab applies only its own filters (Rows.FILTERS): INSTALLED
--       the search, SHOW and CATEGORY (never SCOPE or FOR); BROWSE the search, CATEGORY, SCOPE and FOR (never SHOW).
--       installed: every inventory row (pak-only too), in the inventory's order, each joined to its catalog row by id,
--                  else by folder (Catalog.model's installedOf rule); under SHOW ALL the revoked rows first (stable).
--                  Each item also carries stateKey (Rows.stateColumn), flagKey and flagTip (Rows.flag) and staged.
--       browse:    Catalog.filter's offered rows (at most Catalog.MAX_SHOWN), each joined to its installed row;
--       shown: the items after the filters (browse: capped); matched: how many matched; total: the tab's items before
--       the filters; browse also gives a 4th result, every matching catalog row (Catalog.filter's all).
--   Catalogs by URL (story 5): d.cat holds one row per (catalog, mod id) (catalogs.lua), so a catalog row's item key is
--       "c:<row.uid>" and an installed row joins only the row of the catalog it was installed from (inv.source, default
--       "official"). f.src is the CATALOG filter (both tabs): a catalog id. An item also carries catalog (nil: no catalog),
--       mark (catalogs.lua), diff (the same version with another SHA-256 in two catalogs) and, for an installed row,
--       srcState ("unreachable" | "re-keyed" | "rejected" | "removed") and srcName.
--   v2 story 14, the filter drop-downs' counts and the active-filter line:
--   Rows.counts(tab, d, f, k, values) -> { n, ... }   per value of filter k (false: ALL), how many items the tab lists
--       with that value and every other filter of f unchanged (a faceted count, before BROWSE's 120-row cap)
--   Rows.base(tab, d, f) -> n   the tab's items before its filters: INSTALLED every installed item; BROWSE the packages
--       f's FOR admits (FOR is the base set, so the rows listed never exceed it)
--   Rows.updatesCount(d, pending) -> n     the INSTALLED tab's badge: installed items with an update or revoked, not staged
--   Rows.updateAll(d) -> ids, skipped      v2 story 13: UPDATE ALL's ids (every installed item whose Catalog.action is
--       update, in inventory order, minus OFF and OFF AFTER RESTART items, minus staged ids; paused and always-on items
--       are in) and the ids it skipped because the mod is off
--   item = { key = "i:<inventory key>" | "c:<catalog id>", inv = <inventory row | nil>, cat = <catalog row | nil>,
--            id = <catalog id or mod.json id | nil>, logId = <id, else the folder, else pak:<key>>, name, desc,
--            categories, primary, scope, version, revoked = <{ reason } | nil>, paused = <boolean> }
--   v2 story 11: d.paused = { [<lower-case folder, or a pak-only row's name>] = true } (core.pause.status's mods): an
--   installed item named in it is paused, and its state is "paused" (after pending, before revoked).
--   Rows.action(item, pending) -> "install" | "update" | "configure" | "details"   the row's one button, the first that
--       applies: INSTALL (Catalog.action install), UPDATE (Catalog.action update: an update, or a revoked version with a
--       fix), CONFIGURE (an installed row; a revoked one without a fix gets DETAILS: the revoked window), else DETAILS.
--   Rows.state(item, pending) -> key, from, to    BROWSE's state text: "pending" | "paused" | "revoked" | "update" |
--       "off" | "installed" | "available" | "other-build" | "conflict" (from and to for update)
--   v2 story 13, the INSTALLED tab:
--   Rows.stateColumn(item, ctx) -> key | nil    the state column (nil: not installed): "always" (Nucleus, the Mod
--       Manager: the lock), "paused" (in core.pause's set; never always), "onAfter" / "offAfter" (the on state differs
--       from the session's baseline: status.lua st.pending on / off), else "on" / "off". A pending setting changes
--       nothing. ctx is unused (reserved).
--   Rows.flag(item, st, pending[, fmt]) -> key, tip | nil   at most one flag, by priority: "staged" (a catalog install,
--       update or uninstall staged this session), "revoked", "needs" (status.lua's dep kind: a need missing, too old or
--       off), "update" (Catalog.action update); tip is the full sentence. st: the item's status (inv.st), pending: the
--       staged ids, fmt(key, ...) a strings formatter (default English).
--   Rows.show(item, value) -> boolean   SHOW: all; on (on, always, onAfter); off (off, offAfter, paused); updates (an
--       update or revoked, not staged); problems (flag revoked or needs)
--   Rows.needText(name, need, have, st) -> text, met   a need in words (never the raw need string): name of the needed
--       mod (as written, cut to Status.MAX_TIP), need its version need (">=X.Y.Z"), have the installed version (nil: not
--       installed), st = { off = <the needed mod is off>, floor = <core's compat floor, for a need on core>, fmt }.
--   Rows.needs(item, d[, fmt]) -> { { text, met }, ... }   the item's needs against the installed rows: an installed
--       item's mod.json's only (never the catalog's), else its catalog version's
--   Rows.letter(name) -> one character: the name's first A-Z or 0-9 (ASCII, upper-cased), else "?"
--   Rows.colour(key) -> 1..#Rows.PALETTE   a stable pick by a hash of the id or folder
--   Rows.repo(v) -> v | nil   a catalog repo shown as text: "<owner>/<name>" of [%w._-], at most 100 characters
local CORE = "Nucleus"
local Catalog = require("catalog")
local MID = require(CORE:lower() .. ".modid")
local SV = require(CORE:lower() .. ".semver")
local S = require("strings")

local Rows = {}
Rows.CORE = CORE
Rows.TABS = { "installed", "browse" }
Rows.SHOW = { "all", "on", "off", "updates", "problems" }
-- v2 story 14: the filters each tab applies (the search applies on both)
Rows.FILTERS = { installed = { "show", "cat", "src" }, browse = { "cat", "scope", "for", "src" } }
-- core's tooltip cap (bytes): a need's name is cut to it. A copy of Status.MAX_TIP: status.lua requires rows.lua, so
-- rows.lua can't read it (status_test checks the two are equal)
Rows.MAX_TIP = 512
-- six dark tile backgrounds (linear RGB), white letters read on each
Rows.PALETTE = {
    { r = 0.20, g = 0.05, b = 0.05, a = 1 },
    { r = 0.04, g = 0.10, b = 0.20, a = 1 },
    { r = 0.05, g = 0.14, b = 0.06, a = 1 },
    { r = 0.18, g = 0.12, b = 0.03, a = 1 },
    { r = 0.12, g = 0.05, b = 0.18, a = 1 },
    { r = 0.04, g = 0.14, b = 0.14, a = 1 },
}

local function lowerAscii(s) return (s:gsub("[A-Z]", function(c) return string.char(c:byte() + 32) end)) end
local function str(v) return type(v) == "string" and v or nil end

function Rows.letter(name)
    local c = type(name) == "string" and name:match("[A-Za-z0-9]") or nil
    return c and c:upper() or "?"
end

function Rows.colour(key)
    local h = 5381
    for i = 1, #tostring(key or "") do h = (h * 33 + tostring(key):byte(i)) % 4294967296 end
    return h % #Rows.PALETTE + 1
end

Rows.repo = Catalog.repoText

-- The catalog row of an inventory row: the row of the catalog it was installed from, by id (normalized), else by folder =
-- the package's name without case when the inventory row has no id (the official catalog only). rev rows (orphans:
-- packages the index dropped) only by id.
local function joiner(d)
    local byId, byFolder = {}, {}
    local function key(catalog, id) return (catalog or "official") .. "/" .. id end
    for _, c in ipairs(d.cat or {}) do
        byId[key(c.catalog, c.id)] = c
        if (c.catalog or "official") == "official" and type(c.folder) == "string" then
            byFolder[c.folder:lower()] = byFolder[c.folder:lower()] or c
        end
    end
    for _, c in ipairs(d.rev or {}) do
        if c.orphan and not byId[key(c.catalog, c.id)] then byId[key(c.catalog, c.id)] = c end
    end
    return function(inv)
        if not inv.folder then return nil end
        local src = type(inv.source) == "string" and inv.source or "official"
        if type(inv.id) == "string" then return byId[key(src, MID.normalize(inv.id) or inv.id)] end
        if src ~= "official" then return nil end
        return byFolder[inv.folder:lower()]
    end
end

-- The installed row of a catalog row (the same rule the other way).
local function invJoiner(d)
    local byId, byFolder = {}, {}
    for _, r in ipairs(d.inv or {}) do
        if r.folder then
            if type(r.id) == "string" then byId[MID.normalize(r.id) or r.id] = byId[MID.normalize(r.id) or r.id] or r
            else byFolder[r.folder:lower()] = byFolder[r.folder:lower()] or r end
        end
    end
    return function(c)
        if c.elsewhere then return nil end -- the installed copy is another catalog's
        return byId[c.id] or (type(c.folder) == "string" and byFolder[c.folder:lower()]) or nil
    end
end

local function item(inv, cat)
    local it = { inv = inv, cat = cat }
    if inv then
        it.key = "i:" .. tostring(inv.key)
        it.id = cat and cat.id or (type(inv.id) == "string" and inv.id or nil)
        it.logId = it.id or inv.folder or ("pak:" .. tostring(inv.key))
        it.name = str(inv.name) or inv.folder or tostring(inv.key)
        it.scope = (type(inv.scope) == "string" and inv.scope ~= "unknown") and inv.scope or (cat and cat.scope) or inv.scope or "unknown"
        it.revoked = inv.revoked or (cat and cat.revoked) or nil
    else
        it.key = "c:" .. (cat.uid or cat.id)
        it.id = cat.id
        it.logId = cat.id
        it.name = cat.name ~= "" and cat.name or cat.id
        it.scope = cat.scope or "unknown"
        it.revoked = cat.revoked
    end
    if inv then
        it.catalog = inv.catalog or nil
        if inv.mark == nil then it.catalog = cat and (cat.catalog or "official") or it.catalog end
        it.mark = inv.mark or (cat and cat.mark) or nil
        it.srcState, it.srcName = inv.srcState, inv.srcName
    else
        it.catalog = cat.catalog or "official"
        it.mark = cat.mark
    end
    it.diff = cat and cat.diff or nil
    it.desc = cat and str(cat.description) or ""
    -- v2 story 12: the catalog package's icon ({ sha256, size } of its shown version); an installed row through its join
    it.icon = cat and type(cat.icon) == "table" and cat.icon or nil
    it.categories = cat and cat.categories or {}
    it.primary = cat and cat.primary or nil
    return it
end
Rows.item = item

-- INSTALLED's search and category (v2 story 14: never SCOPE or FOR: those are BROWSE's, where Catalog.filter applies
-- them).
local function matches(it, f, terms)
    if f.src and it.catalog ~= f.src then return false end
    if f.cat then
        local any = false
        for _, c in ipairs(it.categories or {}) do if c == f.cat then any = true end end
        if not any then return false end
    end
    if #terms > 0 then
        local hay = lowerAscii(it.name or "") .. "\n" .. lowerAscii(it.desc or "")
        for _, t in ipairs(terms) do if not hay:find(t, 1, true) then return false end end
    end
    return true
end

-- v2 story 11: whether an inventory row is paused (d.paused names its folder, or a pak-only row's name).
local function isPaused(d, inv)
    local set = type(d.paused) == "table" and d.paused or nil
    local n = inv and (inv.folder or inv.name)
    return set ~= nil and type(n) == "string" and set[n:lower()] == true
end
Rows.isPaused = isPaused

local function installedItems(d)
    local join = joiner(d)
    local out = {}
    for _, inv in ipairs(d.inv or {}) do
        local it = item(inv, join(inv))
        it.paused = isPaused(d, inv)
        out[#out + 1] = it
    end
    return out
end

local function isUpdate(it)
    if it.revoked then return true end
    return it.cat ~= nil and it.cat.state == "update"
end
-- A staged id's value is true or the catalog it was staged from: another catalog's row (no installed copy joined to it)
-- isn't pending.
local function isStaged(it, pending)
    local v = it.id ~= nil and type(pending) == "table" and pending[it.id]
    if not v then return false end
    return not (type(v) == "string" and not it.inv and it.catalog ~= nil and it.catalog ~= v)
end
Rows.isStaged = isStaged

-- ---------------------------------------------------------------- v2 story 13: the INSTALLED tab's state column and flag
function Rows.stateColumn(it, _)
    local inv = it and it.inv
    if not inv then return nil end
    if inv.state == "locked" then return "always" end
    if it.paused then return "paused" end
    local p = type(inv.st) == "table" and inv.st.pending or nil
    if p == "on" then return "onAfter" end
    if p == "off" then return "offAfter" end
    if inv.state == "off" then return "off" end
    return "on"
end

local function enFmt(key, ...) return S.fmt(key, "en", ...) end
local function cutTip(s) return (Catalog.clean(s, Rows.MAX_TIP)) end

function Rows.flag(it, st, pending, fmt)
    fmt = fmt or enFmt
    if isStaged(it, pending) then return "staged", cutTip(fmt("flagStagedTip")) end
    if it.revoked then
        local why = type(it.revoked.reason) == "string" and it.revoked.reason ~= "" and it.revoked.reason or fmt("noReason")
        return "revoked", cutTip(fmt("revokedTip", Catalog.clean(why, 480)))
    end
    if type(st) == "table" then
        for _, k in ipairs(st.kinds or {}) do
            if k == "dep" then
                local tip = st.tips and st.tips.dep
                return "needs", (type(tip) == "string" and tip ~= "") and cutTip(tip) or nil
            end
        end
    end
    if Catalog.action(it.cat, pending) == "update" then
        local c = it.cat
        return "update", cutTip(fmt("flagUpdateTip", Catalog.clean(c.installedVersion ~= "" and c.installedVersion or "-", Catalog.MAX_FIELD),
            Catalog.clean(c.offered and c.offered.version or c.version, Catalog.MAX_FIELD)))
    end
    return nil
end

local SHOW_ON = { on = true, always = true, onAfter = true }
local SHOW_OFF = { off = true, offAfter = true, paused = true }
function Rows.show(it, value)
    if value == nil or value == "all" then return true end
    if value == "on" then return SHOW_ON[it.stateKey or Rows.stateColumn(it)] == true end
    if value == "off" then return SHOW_OFF[it.stateKey or Rows.stateColumn(it)] == true end
    if value == "updates" then return isUpdate(it) and not it.staged end
    if value == "problems" then return it.flagKey == "revoked" or it.flagKey == "needs" end
    return true
end

-- A need in words: "<name> <X.Y.Z> or later · you have <v>" (met or too old), "... · not installed", "<name> · turned
-- off", "<name>" (no version given), "<name> · unknown version need", or core's floor refusing it.
function Rows.needText(name, need, have, st)
    st = type(st) == "table" and st or {}
    local fmt = st.fmt or enFmt
    local nm = Catalog.clean(type(name) == "string" and name or "-", Rows.MAX_TIP)
    if nm:match("^%s*$") then nm = "-" end
    if st.off and have ~= nil then return cutTip(fmt("needOff", nm)), false end
    if need == nil or need == "" then
        if have == nil then return cutTip(fmt("needMissing", nm)), false end
        return cutTip(nm), true
    end
    local n = SV.parseNeed(need)
    if not n then return cutTip(fmt("needUnknown", nm)), false end
    local want = fmt("needOrLater", nm, string.format("%d.%d.%d", n.major, n.minor, n.patch))
    if have == nil then return cutTip(fmt("needMissing", want)), false end
    local okC, kind = SV.check(have, need, st.floor)
    if kind == "mod-too-old" then return cutTip(fmt("needFloor")), false end
    return cutTip(fmt("needHave", want, Catalog.clean(tostring(have), Catalog.MAX_FIELD))), okC == true
end

function Rows.needs(it, d, fmt)
    d = d or {}
    local byId, core = {}, nil
    for _, r in ipairs(d.inv or {}) do
        if type(r.id) == "string" then
            local id = MID.normalize(r.id) or r.id
            byId[id] = byId[id] or r
        end
        if r.state == "locked" and type(r.folder) == "string" and r.folder:lower() == CORE:lower() then core = r end
    end
    local list = {}
    if it.inv then
        -- the installed version's needs; the catalog only names a needed mod that isn't installed
        local names = {}
        for _, x in ipairs(it.cat and it.cat.deps or {}) do
            if type(x.id) == "string" then names[MID.normalize(x.id) or x.id] = x.name end
        end
        for _, x in ipairs(it.inv.deps or {}) do
            local name = type(x.id) == "string" and names[MID.normalize(x.id) or x.id] or nil
            list[#list + 1] = { id = x.id, need = x.need, name = name }
        end
    elseif it.cat then
        for _, x in ipairs(it.cat.deps or {}) do list[#list + 1] = { id = x.id, need = x.need, name = x.name } end
    end
    local out = {}
    for _, x in ipairs(list) do
        local id = type(x.id) == "string" and (MID.normalize(x.id) or x.id) or nil
        local r = id and byId[id] or nil
        local floor = (r and r == core and type(r.floor) == "string") and r.floor or nil
        local text, met = Rows.needText(r and r.name or x.name or Catalog.token(x.id), x.need, r and (r.version or "-") or nil,
            { off = r ~= nil and r.state == "off", floor = floor, fmt = fmt })
        out[#out + 1] = { text = text, met = met }
    end
    return out
end

-- BROWSE's filter for Catalog.filter: the search, CATEGORY, SCOPE and FOR (default THIS GAME); never SHOW.
local function browseFilter(f)
    return { q = f.q, cat = f.cat, scope = f.scope, ["for"] = f["for"] or "game", show = "all", src = f.src }
end

-- INSTALLED's items with their state column, flag and staged mark (once per fill or count).
local function installedTab(d)
    local all = installedItems(d)
    local pending = d.pending
    for _, it in ipairs(all) do
        it.staged = isStaged(it, pending)
        it.stateKey = Rows.stateColumn(it)
        it.flagKey, it.flagTip = Rows.flag(it, it.inv and it.inv.st, pending, d.fmt)
    end
    return all
end
local function installedMatch(it, f, terms) return Rows.show(it, f.show or "all") and matches(it, f, terms) end

function Rows.tab(tab, d, f)
    d, f = d or {}, f or {}
    if tab == "browse" then
        local shown, matched, all = Catalog.filter(d.cat or {}, browseFilter(f))
        local invOf = invJoiner(d)
        local out = {}
        for i, c in ipairs(shown) do
            out[i] = item(invOf(c), c)
            out[i].name = c.name ~= "" and c.name or c.id -- the catalog's name on BROWSE
            out[i].paused = isPaused(d, out[i].inv)
        end
        return out, matched, #(d.cat or {}), all
    end
    local terms = Catalog.terms(f.q or "")
    local all = installedTab(d)
    if (f.show or "all") == "all" then -- the revoked rows first, otherwise the inventory's order
        local idx = {}
        for i, it in ipairs(all) do idx[it] = i end
        table.sort(all, function(a, b)
            local ra, rb = a.revoked ~= nil, b.revoked ~= nil
            if ra ~= rb then return ra end
            return idx[a] < idx[b]
        end)
    end
    local out = {}
    for _, it in ipairs(all) do if installedMatch(it, f, terms) then out[#out + 1] = it end end
    return out, #out, #all
end

-- v2 story 14: f with filter k set to v (false: ALL, nil in f).
local function with(f, k, v)
    local f2 = {}
    for key, x in pairs(f) do f2[key] = x end
    if v == false then f2[k] = nil else f2[k] = v end
    return f2
end

function Rows.counts(tab, d, f, k, values)
    d, f = d or {}, f or {}
    local out = {}
    if tab == "browse" then
        for i, v in ipairs(values or {}) do
            local _, matched = Catalog.filter(d.cat or {}, browseFilter(with(f, k, v)))
            out[i] = matched
        end
        return out
    end
    local terms = Catalog.terms(f.q or "")
    local all = installedTab(d)
    for i, v in ipairs(values or {}) do
        local f2, n = with(f, k, v), 0
        for _, it in ipairs(all) do if installedMatch(it, f2, terms) then n = n + 1 end end
        out[i] = n
    end
    return out
end

function Rows.base(tab, d, f)
    d, f = d or {}, f or {}
    if tab == "browse" then
        local _, matched = Catalog.filter(d.cat or {}, { ["for"] = f["for"] or "game", show = "all" })
        return matched
    end
    return #(d.inv or {})
end

function Rows.updatesCount(d, pending)
    local n = 0
    for _, it in ipairs(installedItems(d or {})) do
        if isUpdate(it) and not isStaged(it, pending) then n = n + 1 end
    end
    return n
end

function Rows.updateAll(d)
    d = d or {}
    local ids, skipped, seen = {}, {}, {}
    for _, it in ipairs(installedItems(d)) do
        if it.id and not seen[it.id] and Catalog.action(it.cat, d.pending) == "update" then
            seen[it.id] = true
            local k = Rows.stateColumn(it)
            if k == "off" or k == "offAfter" then skipped[#skipped + 1] = it.id else ids[#ids + 1] = it.id end
        end
    end
    return ids, skipped
end

function Rows.action(it, pending)
    local a = Catalog.action(it.cat, pending)
    if a == "install" or a == "update" then return a end
    -- a revoked installed version without a fix (not staged): DETAILS, which opens the revoked window (UNINSTALL there)
    if it.revoked and not isStaged(it, pending) then return "details" end
    if it.inv then return "configure" end
    return "details"
end

function Rows.state(it, pending)
    local c, inv = it.cat, it.inv
    if isStaged(it, pending) then return "pending" end
    if it.paused then return "paused" end -- v2 story 11
    if it.revoked then return "revoked" end
    if c and c.state == "update" then
        return "update", Catalog.clean(c.installedVersion ~= "" and c.installedVersion or "-", Catalog.MAX_FIELD), Catalog.clean(c.version, Catalog.MAX_FIELD)
    end
    if inv then
        if inv.state == "off" then return "off" end
        return "installed"
    end
    if c.state == "elsewhere" then return "elsewhere" end
    if c.state == "installed" then return "installed" end
    if c.state == "conflict" then return "conflict" end
    if c.state == "other-build" then return "other-build" end
    return "available"
end

return Rows
