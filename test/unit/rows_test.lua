-- Unit tests for Scripts/rows.lua (v2 story 9): what each tab lists, the joins (by id, else by folder), the filters
-- (search, category, scope on every tab; FOR on BROWSE only; a row without categories matches only ALL), UPDATES and its
-- count, the row's one action (INSTALL, UPDATE, CONFIGURE, DETAILS: the first that applies), the state (PENDING RESTART,
-- REVOKED, UPDATE a -> b, OFF, INSTALLED, NOT INSTALLED, OTHER BUILD, CONFLICT), the tile letter and colour.
-- Run from the repo root:  texlua test/unit/rows_test.lua
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]test[/\\]unit[/\\][^/\\]+$") or "."
package.path = ROOT .. "/Scripts/?.lua;" .. ROOT .. "/test/unit/?.lua;" .. package.path
dofile(ROOT .. "/test/unit/nucleus_pkg.lua")(ROOT)
local Rows = require("rows")
local Catalog = require("catalog")

local passed, failed = 0, 0
local function ok(cond, name, detail)
    if cond then passed = passed + 1 else failed = failed + 1; io.stdout:write("FAIL " .. name .. (detail ~= nil and (" -- " .. tostring(detail)) or "") .. "\n") end
end
local function eq(got, want, name) ok(got == want, name, "got " .. tostring(got) .. ", want " .. tostring(want)) end

local B = "26601774"
local function pkg(id, o)
    o = o or {}
    return { id = id, name = o.folder or id, kind = "mod", displayName = o.displayName, description = o.description or "",
        categories = o.categories or { "ui" }, repo = o.repo,
        versions = o.versions or { { version = o.version or "1.0.0", game = { version = "V8.2.3", build = o.build or B }, scope = o.scope or "client",
            dependsOn = o.deps or {}, sha256 = string.rep("a", 64) } } }
end
local function inv(folder, o)
    o = o or {}
    return { key = folder:lower(), folder = folder, name = o.name or folder, version = o.version, state = o.state or "on", id = o.id,
        settings = o.settings or false, deps = {}, scope = o.scope or "unknown", paks = {} }
end
local function ids(items) local t = {} for i, it in ipairs(items) do t[i] = it.logId end return table.concat(t, ",") end

local invRows = {
    inv("Alpha", { id = "x.alpha", version = "1.0.0" }),                 -- joined by id, installed
    inv("Beta", { version = "0.5.0" }),                                 -- no id: joined by folder (package name Beta), update
    inv("Gamma", { id = "x.gamma", version = "1.0.0", state = "off" }), -- joined, off
    inv("Lone", { version = "2.0.0" }),                                 -- not in the catalog
    inv("Taken", { id = "x.other", version = "1.0.0" }),                -- the folder of package x.taken holds another id
}
local pkgs = {
    pkg("x.alpha", { folder = "Alpha", displayName = "Alpha", categories = { "audio" }, description = "Plays a sound." }),
    pkg("x.beta", { folder = "Beta", displayName = "Beta", categories = { "qol" }, scope = "host" }),
    pkg("x.gamma", { folder = "Gamma", displayName = "Gamma" }),
    pkg("x.new", { folder = "New", displayName = "New", categories = { "maps" } }),
    pkg("x.taken", { folder = "Taken", displayName = "Taken" }),
    pkg("x.far", { folder = "Far", displayName = "Far", build = "1" }),
}
local rows = Catalog.model({ packages = pkgs }, nil, invRows, "1.0.0", B)
local d = { inv = invRows, cat = rows, rev = rows }

do -- INSTALLED: every inventory row in its order, joined by id, else by folder.
    local items, matched, total = Rows.tab("installed", d, {})
    eq(ids(items), "x.alpha,x.beta,x.gamma,Lone,x.other", "INSTALLED: inventory order; logId = the catalog id, else the folder")
    eq(matched, 5, "matched"); eq(total, 5, "total")
    ok(items[2].cat and items[2].cat.id == "x.beta", "Beta (no id) joined by folder")
    ok(items[4].cat == nil, "Lone: no catalog row")
    ok(items[5].cat == nil, "Taken (another id): not joined to x.taken")
    eq(items[1].desc, "Plays a sound.", "the description from the catalog")
    eq(items[4].desc, "", "not in the catalog: no description")
end

do -- Filters on INSTALLED: search, category (a row without categories matches only ALL), scope.
    eq(ids(Rows.tab("installed", d, { q = "SOUND" })), "x.alpha", "search on the description, without case")
    eq(ids(Rows.tab("installed", d, { cat = "audio" })), "x.alpha", "category")
    eq(ids(Rows.tab("installed", d, { cat = "ui" })), "x.gamma", "a row without categories (Lone) matches only ALL")
    eq(ids(Rows.tab("installed", d, { scope = "host" })), "x.beta", "scope: the catalog's when the installed is unknown")
    eq(ids(Rows.tab("installed", d, { ["for"] = "all" })), "x.alpha,x.beta,x.gamma,Lone,x.other", "FOR doesn't apply on INSTALLED")
end

do -- BROWSE: the offered rows (Catalog.filter), FOR, joined to the installed rows.
    local items, matched, total, all = Rows.tab("browse", d, {})
    eq(ids(items), "x.alpha,x.beta,x.gamma,x.new,x.taken", "BROWSE: this game's rows, by name")
    eq(matched, 5, "matched"); eq(total, 6, "total: every package"); eq(#all, 5, "all")
    ok(items[1].inv and items[1].inv.folder == "Alpha", "joined to the installed row")
    eq(ids(Rows.tab("browse", d, { ["for"] = "all" })), "x.alpha,x.beta,x.far,x.gamma,x.new,x.taken", "ALL BUILDS")
    eq(ids(Rows.tab("browse", d, { cat = "maps" })), "x.new", "category on BROWSE")
end

do -- UPDATES and its count; actions and states.
    eq(ids(Rows.tab("updates", d, {})), "x.beta", "UPDATES: Beta")
    eq(Rows.updatesCount(d, {}), 1, "count 1")
    eq(Rows.updatesCount(d, { ["x.beta"] = true }), 0, "staged: not counted")
    eq(ids(Rows.tab("updates", d, {})), "x.beta", "staged: still listed")
    local b = Rows.tab("browse", d, { ["for"] = "all" })
    local byId = {}
    for _, it in ipairs(b) do byId[it.id] = it end
    eq(Rows.action(byId["x.new"], {}), "install", "available: INSTALL")
    eq(Rows.action(byId["x.new"], { ["x.new"] = true }), "details", "pending: DETAILS")
    eq(Rows.action(byId["x.beta"], {}), "update", "update: UPDATE")
    eq(Rows.action(byId["x.alpha"], {}), "configure", "installed: CONFIGURE")
    eq(Rows.action(byId["x.far"], {}), "details", "other build: DETAILS")
    eq(Rows.action(byId["x.taken"], {}), "details", "conflict: DETAILS")
    eq((Rows.state(byId["x.new"], {})), "available", "NOT INSTALLED")
    eq((Rows.state(byId["x.new"], { ["x.new"] = true })), "pending", "PENDING RESTART")
    local k, a, z = Rows.state(byId["x.beta"], {})
    ok(k == "update" and a == "0.5.0" and z == "1.0.0", "UPDATE 0.5.0 -> 1.0.0")
    eq((Rows.state(byId["x.gamma"], {})), "off", "OFF")
    eq((Rows.state(byId["x.alpha"], {})), "installed", "INSTALLED")
    eq((Rows.state(byId["x.far"], {})), "other-build", "OTHER BUILD")
    eq((Rows.state(byId["x.taken"], {})), "conflict", "CONFLICT")
    local inst = Rows.tab("installed", d, {})
    eq(Rows.action(inst[4], {}), "configure", "not in the catalog: CONFIGURE")
    eq((Rows.state(inst[4], {})), "installed", "not in the catalog: INSTALLED")
end

do -- Revoked: REVOKED first; with a fix UPDATE (a revoked installed version with a fix).
    local rv = { revoked = { { id = "x.alpha", version = "1.0.0", sha256 = string.rep("a", 64), reason = "bad", action = "block" } } }
    local p2 = { pkg("x.alpha", { folder = "Alpha", versions = {
        { version = "1.0.0", game = { version = "V8.2.3", build = B }, sha256 = string.rep("a", 64) },
        { version = "0.9.0", game = { version = "V8.2.3", build = B }, sha256 = string.rep("c", 64) } } }) }
    local r2 = Catalog.model({ packages = p2 }, rv, { invRows[1] }, "1.0.0", B)
    local d2 = { inv = { invRows[1] }, cat = r2, rev = r2 }
    local items = Rows.tab("installed", d2, {})
    eq((Rows.state(items[1], {})), "revoked", "REVOKED")
    eq(Rows.action(items[1], {}), "update", "revoked with a fix: UPDATE")
    eq(ids(Rows.tab("updates", d2, {})), "x.alpha", "UPDATES lists a revoked mod")
    eq((Rows.state(items[1], { ["x.alpha"] = true })), "pending", "staged: PENDING RESTART first")
end

do -- Tile letter and colour.
    eq(Rows.letter("hud clock"), "H", "upper-cased")
    eq(Rows.letter("  3D maps"), "3", "a digit")
    eq(Rows.letter("..._x"), "X", "the first A-Z0-9")
    eq(Rows.letter("Ünïcode"), "N", "ASCII only")
    eq(Rows.letter("!!!"), "?", "none: ?")
    eq(Rows.letter(nil), "?", "nil: ?")
    local c = Rows.colour("x.alpha")
    ok(c >= 1 and c <= #Rows.PALETTE, "colour in the palette")
    eq(Rows.colour("x.alpha"), c, "stable")
    local seen = {}
    for i = 1, 60 do seen[Rows.colour("id" .. i)] = true end
    local n = 0 for _ in pairs(seen) do n = n + 1 end
    eq(n, #Rows.PALETTE, "every colour used across ids")
    eq(#Rows.PALETTE, 6, "six colours")
end

do -- v2 story 12: an item's icon: a catalog row's, an installed row's through its join, none without a catalog row.
    local ic = { sha256 = string.rep("ab", 32), size = 100 }
    local p = pkg("x.alpha", { folder = "Alpha" })
    p.versions[1].icon = { url = "u", sha256 = string.rep("AB", 32), size = 100 }
    local rows = Catalog.model({ packages = { p, pkg("x.beta", { folder = "Beta" }) } }, nil, { inv("Alpha", { id = "x.alpha", version = "1.0.0" }), inv("Lone", { version = "1.0.0" }) }, "1.0.0", B)
    local d = { inv = { inv("Alpha", { id = "x.alpha", version = "1.0.0" }), inv("Lone", { version = "1.0.0" }) }, cat = rows, rev = rows, pending = {}, state = "ok", catalog = true }
    local shown = Rows.tab("installed", d, { q = "", ["for"] = "game" })
    local a, lone
    for _, it in ipairs(shown) do if it.logId == "x.alpha" then a = it elseif it.name == "Lone" then lone = it end end
    ok(a and a.icon and a.icon.sha256 == ic.sha256 and a.icon.size == 100, "an installed row's icon: its catalog package's")
    ok(lone and lone.icon == nil, "an installed row outside the catalog: no icon")
    local b = Rows.tab("browse", d, { q = "", ["for"] = "game" })
    local ba, bb
    for _, it in ipairs(b) do if it.id == "x.alpha" then ba = it elseif it.id == "x.beta" then bb = it end end
    ok(ba and ba.icon and ba.icon.sha256 == ic.sha256, "a BROWSE row's icon")
    ok(bb and bb.icon == nil, "a package without an icon: none")
end


do -- v2 story 11: a paused mod (d.paused, by folder or a pak-only row's name, without case): PAUSED after PENDING RESTART, before REVOKED.
    local list = { inv("Alpha", { id = "x.alpha", version = "1.0.0", state = "off" }), inv("Beta", { version = "0.5.0", state = "off" }),
        { key = "pako", folder = nil, name = "PakO", pakOnly = true, state = "off", deps = {}, scope = "unknown", paks = { "PakO_P.pak.disabled" } },
        inv("Gamma", { id = "x.gamma", version = "1.0.0", state = "off" }) }
    list[2].revoked = { reason = "bad" }
    local dd = { inv = list, cat = rows, rev = rows, paused = { alpha = true, beta = true, pako = true } }
    local shown = Rows.tab("installed", dd, { q = "", ["for"] = "game" })
    local by = {}
    for _, it in ipairs(shown) do by[it.name] = it end
    ok(by.Alpha.paused and by.Beta.paused and by.PakO.paused and not by.Gamma.paused, "paused: the folders and the pak-only name in d.paused, without case")
    eq(Rows.state(by.Alpha, {}), "paused", "paused: state PAUSED (not OFF)")
    eq(Rows.state(by.Beta, {}), "paused", "paused before revoked")
    eq(Rows.state(by.Alpha, { ["x.alpha"] = true }), "pending", "pending before paused")
    eq(Rows.state(by.Gamma, {}), "off", "not paused: OFF")
    eq(Rows.action(by.Gamma, {}), Rows.action(by.Alpha, {}), "paused: the row's action as an unpaused row's")
    local b = Rows.tab("browse", dd, { q = "", ["for"] = "game" })
    local ba
    for _, it in ipairs(b) do if it.id == "x.alpha" then ba = it end end
    ok(ba and ba.paused == true, "paused on BROWSE too (the joined installed row)")
    ok(Rows.isPaused({}, list[1]) == false and Rows.isPaused({ paused = "x" }, list[1]) == false, "no paused set: nothing paused")
end
io.stdout:write(("rows_test: %d passed, %d failed\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
