-- Mod Manager v2 story 9 (layout D): what each tab of the one window lists, one item per mod. Pure: no UE call, no
-- core call, no file. Inputs are main.lua's data: the inventory rows (inventory.lua, with main.lua's updateTo / revoked /
-- st), the verified catalog's package rows (catalog.lua Catalog.model) and its revoked rows (the model's rows and its
-- orphans), and this session's staged ids.
--
--   Rows.TABS = { "installed", "browse", "updates" }
--   Rows.tab(tab, d, f) -> shown, matched, total
--       d = { inv = <inventory rows>, cat = <Catalog.model rows>, rev = <revoked rows: the model's and its orphans> };
--       f = { q, cat, scope, ["for"] } (FOR counts on BROWSE only).
--       installed: every inventory row (pak-only too), in the inventory's order, each joined to its catalog row by id,
--                  else by folder (Catalog.model's installedOf rule);
--       browse:    Catalog.filter's offered rows (at most Catalog.MAX_SHOWN), each joined to its installed row;
--       updates:   the installed items whose catalog state is update, or that are revoked.
--       shown: the items after the filters (browse: capped); matched: how many matched; total: the tab's items before
--       the filters; browse also gives a 4th result, every matching catalog row (Catalog.filter's all).
--   Rows.updatesCount(d, pending) -> n     the UPDATES tab's count: its items not already staged
--   item = { key = "i:<inventory key>" | "c:<catalog id>", inv = <inventory row | nil>, cat = <catalog row | nil>,
--            id = <catalog id or mod.json id | nil>, logId = <id, else the folder, else pak:<key>>, name, desc,
--            categories, primary, scope, version, revoked = <{ reason } | nil>, paused = <boolean> }
--   v2 story 11: d.paused = { [<lower-case folder, or a pak-only row's name>] = true } (core.pause.status's mods): an
--   installed item named in it is paused, and its state is "paused" (after pending, before revoked).
--   Rows.action(item, pending) -> "install" | "update" | "configure" | "details"   the row's one button, the first that
--       applies: INSTALL (Catalog.action install), UPDATE (Catalog.action update: an update, or a revoked version with a
--       fix), CONFIGURE (an installed row; a revoked one without a fix gets DETAILS: the revoked window), else DETAILS.
--   Rows.state(item, pending) -> key, from, to    key: "pending" | "paused" | "revoked" | "update" | "off" | "installed" |
--       "available" | "other-build" | "conflict" (from and to for update)
--   Rows.letter(name) -> one character: the name's first A-Z or 0-9 (ASCII, upper-cased), else "?"
--   Rows.colour(key) -> 1..#Rows.PALETTE   a stable pick by a hash of the id or folder
--   Rows.repo(v) -> v | nil   a catalog repo shown as text: "<owner>/<name>" of [%w._-], at most 100 characters
local CORE = "Nucleus"
local Catalog = require("catalog")
local MID = require(CORE:lower() .. ".modid")

local Rows = {}
Rows.TABS = { "installed", "browse", "updates" }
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

-- The catalog row of an inventory row: by id (normalized), else by folder = the package's name without case when the
-- inventory row has no id. rev rows (orphans: packages the index dropped) only by id.
local function joiner(d)
    local byId, byFolder = {}, {}
    for _, c in ipairs(d.cat or {}) do
        byId[c.id] = c
        if type(c.folder) == "string" then byFolder[c.folder:lower()] = byFolder[c.folder:lower()] or c end
    end
    for _, c in ipairs(d.rev or {}) do if c.orphan and not byId[c.id] then byId[c.id] = c end end
    return function(inv)
        if not inv.folder then return nil end
        if type(inv.id) == "string" then return byId[MID.normalize(inv.id) or inv.id] end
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
        it.key = "c:" .. cat.id
        it.id = cat.id
        it.logId = cat.id
        it.name = cat.name ~= "" and cat.name or cat.id
        it.scope = cat.scope or "unknown"
        it.revoked = cat.revoked
    end
    it.desc = cat and str(cat.description) or ""
    -- v2 story 12: the catalog package's icon ({ sha256, size } of its shown version); an installed row through its join
    it.icon = cat and type(cat.icon) == "table" and cat.icon or nil
    it.categories = cat and cat.categories or {}
    it.primary = cat and cat.primary or nil
    return it
end
Rows.item = item

-- The search, the category and the scope (every tab), FOR (browse only: Catalog.filter applies it there).
local function matches(it, f, terms)
    if f.cat then
        local any = false
        for _, c in ipairs(it.categories or {}) do if c == f.cat then any = true end end
        if not any then return false end
    end
    if f.scope and it.scope ~= f.scope then return false end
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

function Rows.tab(tab, d, f)
    d, f = d or {}, f or {}
    local terms = Catalog.terms(f.q or "")
    if tab == "browse" then
        local shown, matched, all = Catalog.filter(d.cat or {}, { q = f.q, cat = f.cat, scope = f.scope, ["for"] = f["for"] or "game", show = "all" })
        local invOf = invJoiner(d)
        local out = {}
        for i, c in ipairs(shown) do
            out[i] = item(invOf(c), c)
            out[i].name = c.name ~= "" and c.name or c.id -- the catalog's name on BROWSE
            out[i].paused = isPaused(d, out[i].inv)
        end
        return out, matched, #(d.cat or {}), all
    end
    local all = installedItems(d)
    if tab == "updates" then
        local u = {}
        for _, it in ipairs(all) do if isUpdate(it) then u[#u + 1] = it end end
        all = u
    end
    local out = {}
    for _, it in ipairs(all) do if matches(it, f, terms) then out[#out + 1] = it end end
    return out, #out, #all
end

function Rows.updatesCount(d, pending)
    local n = 0
    for _, it in ipairs(installedItems(d or {})) do
        if isUpdate(it) and not (pending and it.id and pending[it.id]) then n = n + 1 end
    end
    return n
end

function Rows.action(it, pending)
    local a = Catalog.action(it.cat, pending)
    if a == "install" or a == "update" then return a end
    -- a revoked installed version without a fix (not staged): DETAILS, which opens the revoked window (UNINSTALL there)
    if it.revoked and not (it.id and pending and pending[it.id]) then return "details" end
    if it.inv then return "configure" end
    return "details"
end

function Rows.state(it, pending)
    local c, inv = it.cat, it.inv
    if it.id and pending and pending[it.id] then return "pending" end
    if it.paused then return "paused" end -- v2 story 11
    if it.revoked then return "revoked" end
    if c and c.state == "update" then
        return "update", Catalog.clean(c.installedVersion ~= "" and c.installedVersion or "-", Catalog.MAX_FIELD), Catalog.clean(c.version, Catalog.MAX_FIELD)
    end
    if inv then
        if inv.state == "off" then return "off" end
        return "installed"
    end
    if c.state == "installed" then return "installed" end
    if c.state == "conflict" then return "conflict" end
    if c.state == "other-build" then return "other-build" end
    return "available"
end

return Rows
