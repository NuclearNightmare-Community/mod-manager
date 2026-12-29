-- Catalogs by URL (story 5): the official catalog and the added ones side by side. Pure: no UE call, no file, no core
-- call (main.lua passes core.catalog.resolve in). Everything an added catalog supplies (its name, owner, key, address,
-- entries) is untrusted: it is cleaned and cut here, shown as text, and never becomes a path, a pattern, a command or a
-- format string.
--
--   Catalogs.OFFICIAL = "official"
--   Catalogs.sources(installedRows) -> { [lower-case folder] = { catalog, recorded, state, name } } from core.catalog's
--       installed() (catalog is "official" or a 16-hex key id; anything else is left out)
--   Catalogs.build(a) -> rows, warns, total, orphans
--       a = { cats = <specs, the official one first>, inv = <inventory rows>, sources = <Catalogs.sources | false>,
--             coreVersion, build, policy }; spec = { id, official, name, owner, state, index, revoked, icon }.
--       sources false = the installed mods' catalogs are unknown (no updates, no revocations). Rows are never merged:
--       one row per (catalog, mod id), Catalog.model's, plus catalog, catalogOrder, uid, mark and diff. An installed
--       mod's updates and revocation come only from the catalog it was installed from, and only while that one is usable;
--       the same id in another catalog is "elsewhere".
--   Catalogs.mark(inv, a, officialIds) -> mark, catalog, srcState, srcName   an installed row's mark ({ kind =
--       "official" | "third" | "none", name, icon }), the catalog its CATALOG filter matches, and why its catalog gives no
--       updates ("unreachable" | "re-keyed" | "rejected" | "removed" | nil)
--   Catalogs.installSet(a) -> set | nil, why, info   INSTALL / UPDATE / UPDATE ALL from core.catalog.resolve
--       a = { resolve, cats, rows, inv, sources, build, targets = { { id, catalog }, ... } }; set = { { id, version,
--       catalog, name, size, flag, from, unverified, gameVersion }, ... }, dependencies first. why: "unsatisfiable",
--       "conflict", "downgrade", "too-many", "wrong-source", "catalog-unavailable", "error"; info = { name, dep, need }
--   Catalogs.keyText(hex) -> "ab12 cd34 ef56 7890"; Catalogs.isId(v); Catalogs.iconFile(id) -> "<id>.png" | nil
local CORE = "Nucleus"
local Catalog = require("catalog")
local MID = require(CORE:lower() .. ".modid")
local SV = require(CORE:lower() .. ".semver")

local Cats = {}
Cats.OFFICIAL = "official"
Cats.MAX_ADDED = 16
Cats.MARK_NAME = 12          -- a third-party mark's name, in characters
Cats.MAX_URL = 256
Cats.MAX_OWNER = 64
Cats.MAX_INSTALLED = 1024    -- rows of installed() read

local BASE_IDS = { [Catalog.CORE_ID] = true, [Catalog.MM_ID] = true }
Cats.BASE_IDS = BASE_IDS

function Cats.isId(v) return type(v) == "string" and #v == 16 and v:find("^%x+$") ~= nil end

-- The only file name an added catalog's icon copy ever gets: its key id, checked first.
function Cats.iconFile(id)
    if not Cats.isId(id) then return nil end
    return id .. ".png"
end

-- The key as DESIGN-catalogs shows it: four groups of four.
function Cats.keyText(v)
    local s = Catalog.clean(v, 32)
    if Cats.isId(s) then return (s:gsub("(%x%x%x%x)", "%1 "):sub(1, -2)) end
    return s
end

-- The words the official mark and "no catalog" are drawn with.
local RESERVED = { ["official"] = true, ["no catalog"] = true }
-- An added catalog's name where it stands alone (a mark, the filter, INSTALL FROM, the banners): quoted when it is one
-- of those words, so it can't be read as them.
function Cats.plainName(name)
    local s = Catalog.clean(name, Catalog.MAX_NAME)
    if RESERVED[(s:match("^%s*(.-)%s*$") or ""):lower()] then return "\"" .. s .. "\"" end
    return s
end

-- A catalog's name in a mark: at most MARK_NAME characters, "..." when cut.
function Cats.markName(name)
    local s = Cats.plainName(name)
    local cut = Catalog.cutChars(s, Cats.MARK_NAME)
    if cut ~= s then cut = Catalog.cutChars(s, Cats.MARK_NAME - 1) .. "\226\128\166" end
    return cut
end

function Cats.sources(rows)
    local out = {}
    for i, r in ipairs(type(rows) == "table" and rows or {}) do
        if i > Cats.MAX_INSTALLED then break end
        if type(r) == "table" and type(r.folder) == "string" and (r.catalog == Cats.OFFICIAL or Cats.isId(r.catalog)) then
            out[r.folder:lower()] = { catalog = r.catalog, recorded = r.recorded == true,
                state = type(r.state) == "string" and r.state or nil,
                name = type(r.catalog_name) == "string" and Catalog.clean(r.catalog_name, Catalog.MAX_NAME) or nil }
        end
    end
    return out
end

-- The catalog an inventory row was installed from: "official" without a record; nil when the sources are unknown.
local function sourceOf(sources, inv)
    if sources == false then return nil end
    local e = type(inv) == "table" and type(inv.folder) == "string" and type(sources) == "table" and sources[inv.folder:lower()] or nil
    return e and e.catalog or Cats.OFFICIAL, e
end
Cats.sourceOf = sourceOf

-- Whether a catalog may offer updates and revocations for the mods installed from it.
local function updatesAllowed(c) return c.official == true or c.state == "ok" end
Cats.updatesAllowed = updatesAllowed

-- Whether a catalog's mods are listed and installable at all: a re-keyed or refused one never.
local function listed(c)
    return type(c.index) == "table" and c.state ~= "re-keyed" and c.state ~= "rejected"
end
Cats.listed = listed

-- The installed row of a package row (Catalog.model's installedOf rule).
local function invIndex(inv)
    local byId, byFolder = {}, {}
    for _, r in ipairs(inv or {}) do
        if type(r) == "table" and type(r.folder) == "string" then
            byFolder[r.folder:lower()] = r
            if type(r.id) == "string" then byId[MID.normalize(r.id) or r.id] = r end
        end
    end
    return function(row)
        local r = byId[row.id]
        if r then return r end
        r = byFolder[row.folder:lower()]
        if r and r.id == nil then return r end
        return nil
    end
end

-- { [id] = { [version] = sha256 } } of one catalog's index, for the ids in want.
local function shas(index, want)
    local out = {}
    for i, p in ipairs(type(index.packages) == "table" and index.packages or {}) do
        if i > Catalog.MAX_PACKAGES then break end
        local id = type(p) == "table" and MID.normalize(p.id) or nil
        if id and want[id] and type(p.versions) == "table" then
            out[id] = out[id] or {}
            for k, v in ipairs(p.versions) do
                if k > Catalog.MAX_VERSIONS then break end
                if type(v) == "table" and type(v.version) == "string" and type(v.sha256) == "string" then
                    out[id][v.version] = v.sha256:lower()
                end
            end
        end
    end
    return out
end

-- The same id and version with another SHA-256 in two catalogs: the rows of every catalog that lists that version say
-- so (neither is preferred). row.diff = { version = <string>, { catalog, name, sha }, ... }; a row's shown version when
-- it disagrees, else the newest one that does.
local function markDiffs(rows, cats)
    local groups = {}
    for _, row in ipairs(rows) do
        groups[row.id] = groups[row.id] or {}
        table.insert(groups[row.id], row)
    end
    local want, any = {}, false
    for id, g in pairs(groups) do if #g > 1 then want[id], any = true, true end end
    if not any then return end
    local byCat, names = {}, {}
    for _, c in ipairs(cats) do
        names[c.id] = c.official and c.name or Cats.plainName(c.name)
        if listed(c) then byCat[c.id] = shas(c.index, want) end
    end
    for id in pairs(want) do
        local g = groups[id]
        local versions = {}
        for _, row in ipairs(g) do
            for v, sha in pairs(byCat[row.catalog] and byCat[row.catalog][id] or {}) do
                versions[v] = versions[v] or {}
                table.insert(versions[v], { catalog = row.catalog, name = names[row.catalog], sha = sha })
            end
        end
        local differing = {}
        for v, list in pairs(versions) do
            for _, x in ipairs(list) do
                if x.sha ~= list[1].sha then differing[#differing + 1] = v break end
            end
        end
        table.sort(differing, function(x, y)
            local c = SV.compare(x, y)
            if c and c ~= 0 then return c > 0 end
            return x > y
        end)
        for _, row in ipairs(g) do
            local pick
            for _, v in ipairs(differing) do
                for _, x in ipairs(versions[v]) do
                    if x.catalog == row.catalog and (v == row.version or not pick) then pick = v end
                end
            end
            if pick then
                local diff = { version = pick }
                for i, x in ipairs(versions[pick]) do
                    diff[i] = { catalog = x.catalog, name = x.name, sha = Catalog.clean(x.sha, 8) }
                end
                row.diff = diff
            end
        end
    end
end

function Cats.build(a)
    local rows, warns, total, orphans = {}, {}, 0, {}
    local invOf = invIndex(a.inv)
    local external = {}
    for order, c in ipairs(a.cats or {}) do
        if listed(c) then
            local opts = { policy = a.policy }
            if not c.official then opts.external, opts.skip = external, BASE_IDS end
            local r, w, t, o = Catalog.model(c.index, c.revoked, a.inv, a.coreVersion, a.build, opts)
            for _, x in ipairs(w) do
                if not c.official then x = { key = c.id .. ":" .. x.key, msg = "added catalog " .. c.id .. ": " .. x.msg } end
                warns[#warns + 1] = x
            end
            total = total + t
            local may = updatesAllowed(c)
            for _, row in ipairs(r) do
                row.catalog, row.catalogOrder = c.id, order
                row.uid = c.official and row.id or (c.id .. "/" .. row.id)
                if c.official then
                    row.mark = { kind = "official" }
                    if row.offered then external[row.id] = { version = row.offered.version, name = row.name } end
                else
                    row.mark = { kind = "third", name = c.name, icon = c.icon }
                end
                if row.installedVersion ~= nil then
                    local src = sourceOf(a.sources, invOf(row))
                    if src ~= nil and src ~= c.id then
                        row.installedVersion, row.revoked, row.elsewhere = nil, nil, true
                        if row.offered then row.state = "elsewhere" end
                    elseif src == nil or not may then
                        row.revoked = nil
                        if row.state == "update" then row.state = "installed" end
                    end
                end
                -- core installs from an added catalog only while it is ok (Catalog.action offers nothing)
                if not may then row.blocked = true end
                rows[#rows + 1] = row
            end
            if may then
                for _, x in ipairs(o) do
                    local inv = invOf(x)
                    if inv and sourceOf(a.sources, inv) == c.id then
                        x.catalog, x.catalogOrder = c.id, order
                        x.mark = c.official and { kind = "official" } or { kind = "third", name = c.name, icon = c.icon }
                        orphans[#orphans + 1] = x
                    end
                end
            end
        end
    end
    markDiffs(rows, a.cats or {})
    return rows, warns, total, orphans
end

function Cats.mark(inv, a, officialIds)
    if type(inv) ~= "table" or type(inv.folder) ~= "string" then return { kind = "none" }, nil end
    local src, e = sourceOf(a.sources, inv)
    if src == nil then return { kind = "none" }, nil end
    local id = type(inv.id) == "string" and (MID.normalize(inv.id) or inv.id) or nil
    if src == Cats.OFFICIAL then
        -- installed by hand (no record) and unknown to the official catalog: no catalog's
        local own = (e and e.recorded) or inv.state == "locked" or (id ~= nil and BASE_IDS[id])
            or (id ~= nil and officialIds ~= nil and officialIds[id])
        if own then return { kind = "official" }, Cats.OFFICIAL end
        return { kind = "none" }, nil
    end
    for _, c in ipairs(a.cats or {}) do
        if c.id == src then
            local state = (c.state == "unreachable" or c.state == "re-keyed" or c.state == "rejected") and c.state or nil
            return { kind = "third", name = c.name, icon = c.icon }, src, state, c.name
        end
    end
    return { kind = "none" }, nil, "removed", e and e.name or nil
end

-- ---------------------------------------------------------------- the install set (core.catalog.resolve)
local function rowOf(rows, id, catalog)
    for _, r in ipairs(rows or {}) do
        if r.id == id and (r.catalog or Cats.OFFICIAL) == (catalog or Cats.OFFICIAL) then return r end
    end
end
Cats.rowOf = rowOf

-- A catalog's index for resolve: its mods only (Nucleus and the Mod Manager never from an added one), each with the
-- versions the rows offer from: this build's, not revoked, or exactly the unverified one its row offers (V8.3.6: the
-- player's setting is already in the row). Returns the index and the version entries by id .. "\0" .. version.
local function forResolve(c, rows, build)
    local rset = Catalog.revokedSet(c.revoked)
    local pkgs, byVersion = {}, {}
    local offeredBy = {}
    for _, r in ipairs(rows or {}) do if (r.catalog or Cats.OFFICIAL) == c.id then offeredBy[r.id] = r end end
    for i, p in ipairs(type(c.index.packages) == "table" and c.index.packages or {}) do
        if i > Catalog.MAX_PACKAGES then break end
        local id = type(p) == "table" and MID.normalize(p.id) or nil
        local row = id and offeredBy[id] or nil
        if row and p.kind == "mod" and (c.official or not BASE_IDS[id]) and type(p.versions) == "table" then
            local versions = {}
            for k, v in ipairs(p.versions) do
                if k > Catalog.MAX_VERSIONS then break end
                if type(v) == "table" and type(v.version) == "string" and type(v.game) == "table" then
                    local dead = type(v.sha256) == "string" and rset[id .. "\0" .. v.version .. "\0" .. v.sha256:lower()]
                    local keep
                    if row.unverified then keep = v.version == row.offered.version
                    else keep = v.game.build == build end
                    if keep and not dead then
                        versions[#versions + 1] = v
                        byVersion[id .. "\0" .. v.version] = v
                    end
                end
            end
            pkgs[#pkgs + 1] = { id = p.id, name = p.name, kind = p.kind, versions = versions }
        end
    end
    return { packages = pkgs }, byVersion
end

function Cats.installSet(a)
    local indexes, versions, official = {}, {}, {}
    for _, c in ipairs(a.cats or {}) do
        if listed(c) and updatesAllowed(c) then
            indexes[c.id], versions[c.id] = forResolve(c, a.rows, a.build)
        end
    end
    local function nameOf(id, catalog)
        local r = rowOf(a.rows, id, catalog) or rowOf(a.rows, id, Cats.OFFICIAL)
        if not r then for _, x in ipairs(a.rows or {}) do if x.id == id then r = x break end end end
        return r and r.name ~= "" and r.name or Catalog.token(id)
    end
    local installed = {}
    for _, r in ipairs(a.inv or {}) do
        local id = type(r) == "table" and type(r.id) == "string" and MID.normalize(r.id) or nil
        if id and type(r.version) == "string" and r.version ~= "" then
            local src = sourceOf(a.sources, r)
            local may = false
            for _, c in ipairs(a.cats or {}) do if c.id == src then may = updatesAllowed(c) end end
            installed[#installed + 1] = { id = id, version = r.version, catalog = src or Cats.OFFICIAL, updates = may }
        end
    end
    local have = {}
    for _, r in ipairs(installed) do have[r.id] = r end
    local set, chosen, needers = {}, {}, {}
    for _, t in ipairs(a.targets or {}) do
        local row = rowOf(a.rows, t.id, t.catalog)
        if not row or not row.offered then return nil, "unsatisfiable", { name = nameOf(t.id, t.catalog) } end
        if row.state == "conflict" then return nil, "conflict", { name = row.name } end
        if row.state == "elsewhere" then return nil, "wrong-source", { name = row.name } end
        local list, fixFrom = installed, nil
        if row.revoked and row.revoked.fix and have[row.id] then
            -- away from a revoked version, even to an older one (core checks that again against its own list)
            list, fixFrom = {}, have[row.id].version
            for _, x in ipairs(installed) do if x.id ~= row.id then list[#list + 1] = x end end
        end
        local revoked = {}
        for _, c in ipairs(a.cats or {}) do revoked[c.id] = c.revoked end
        local ok, one, why, info = pcall(a.resolve, { id = row.id, catalog = row.catalog or Cats.OFFICIAL, version = row.offered.version },
            indexes, list, { revoked = revoked })
        if not ok then return nil, "error", { name = row.name } end
        if not one then
            if why == "installed" or why == "bad arguments" then why = "error" end
            info = type(info) == "table" and info or {}
            -- resolve names a package by its index name: the rows' display name, when one matches
            local function shown(pname)
                for _, r in ipairs(a.rows) do if r.folder == pname or r.id == pname then return r.name end end
                return Catalog.token(pname)
            end
            local dep = type(info.dep) == "string" and nameOf(info.dep, row.catalog) or nil
            local name = row.name
            if dep and type(info.name) == "string" then
                name = shown(info.name)
            elseif type(info.name) == "string" and info.name ~= row.id and info.name ~= row.folder then
                dep = shown(info.name)
            end
            return nil, why or "error", { name = name, dep = dep, need = type(info.need) == "string" and Catalog.clean(info.need, Catalog.MAX_FIELD) or nil }
        end
        for _, e in ipairs(one) do
            local cat = e.catalog or Cats.OFFICIAL
            local prior = chosen[e.id]
            if prior then
                if prior.catalog ~= cat then return nil, "wrong-source", { name = nameOf(e.id, cat) } end
            else
                local v = versions[cat] and versions[cat][e.id .. "\0" .. e.version] or {}
                local from = e.from
                local flag = e.flag
                if fixFrom and e.id == row.id then from, flag = fixFrom, "update" end
                local entry = { id = e.id, version = e.version, catalog = cat, name = nameOf(e.id, cat),
                    size = (math.type(v.size) == "integer" and v.size >= 0) and v.size or nil, flag = flag,
                    from = flag == "update" and (from or "-") or nil,
                    unverified = type(v.game) == "table" and v.game.build ~= a.build or false,
                    gameVersion = type(v.game) == "table" and type(v.game.version) == "string" and v.game.version or nil }
                local r = rowOf(a.rows, e.id, cat)
                if r and r.state == "conflict" then return nil, "conflict", { name = r.name, dep = r.name } end
                if entry.from and not (fixFrom and e.id == row.id) and (SV.compare(e.version, entry.from) or 0) < 0 then
                    return nil, "downgrade", { name = row.name, dep = entry.name }
                end
                chosen[e.id] = entry
                set[#set + 1] = entry
                needers[entry] = v.dependsOn
            end
        end
    end
    -- every need of everything chosen, against what else was chosen
    for _, e in ipairs(set) do
        for _, d in ipairs(type(needers[e]) == "table" and needers[e] or {}) do
            local did = type(d) == "table" and MID.normalize(d.id)
            local c = did and chosen[did]
            if c and not SV.satisfies(c.version, d.version) then
                return nil, "unsatisfiable", { name = e.name, dep = c.name, need = Catalog.clean(d.version, Catalog.MAX_FIELD) }
            end
        end
    end
    if #set > Catalog.MAX_SET then return nil, "too-many", { name = set[#set].name } end
    return set
end

return Cats
