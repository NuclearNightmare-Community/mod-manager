-- Unit tests for Scripts/rows.lua (v2 story 9): what each tab lists, the joins (by id, else by folder), the filters
-- (v2 story 14: each tab only its own: the search, SHOW and category on INSTALLED; the search, category, scope and FOR
-- on BROWSE; a row without categories matches only ALL; the faceted counts and the base), UPDATES and its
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

do -- Filters on INSTALLED: search, category (a row without categories matches only ALL); v2 story 14: never SCOPE or FOR.
    eq(ids(Rows.tab("installed", d, { q = "SOUND" })), "x.alpha", "search on the description, without case")
    eq(ids(Rows.tab("installed", d, { cat = "audio" })), "x.alpha", "category")
    eq(ids(Rows.tab("installed", d, { cat = "ui" })), "x.gamma", "a row without categories (Lone) matches only ALL")
    eq(ids(Rows.tab("installed", d, { scope = "host" })), "x.alpha,x.beta,x.gamma,Lone,x.other", "v2 story 14: SCOPE doesn't apply on INSTALLED (a SCOPE picked on BROWSE no longer filters it)")
    eq(Rows.tab("installed", d, { scope = "host" })[2].scope, "host", "the item's scope is still the catalog's when the installed is unknown (the panel's WHO NEEDS IT)")
    eq(ids(Rows.tab("installed", d, { ["for"] = "all" })), "x.alpha,x.beta,x.gamma,Lone,x.other", "FOR doesn't apply on INSTALLED")
end

do -- BROWSE: the offered rows (Catalog.filter), FOR, joined to the installed rows.
    local items, matched, total, all = Rows.tab("browse", d, {})
    eq(ids(items), "x.alpha,x.beta,x.gamma,x.new,x.taken", "BROWSE: this game's rows, by name")
    eq(matched, 5, "matched"); eq(total, 6, "total: every package"); eq(#all, 5, "all")
    ok(items[1].inv and items[1].inv.folder == "Alpha", "joined to the installed row")
    eq(ids(Rows.tab("browse", d, { ["for"] = "all" })), "x.alpha,x.beta,x.far,x.gamma,x.new,x.taken", "ALL BUILDS")
    eq(ids(Rows.tab("browse", d, { cat = "maps" })), "x.new", "category on BROWSE")
    eq(ids(Rows.tab("browse", d, { scope = "host" })), "x.beta", "scope on BROWSE")
    eq(ids(Rows.tab("browse", d, { show = "updates" })), "x.alpha,x.beta,x.gamma,x.new,x.taken", "v2 story 14: SHOW doesn't apply on BROWSE")
end

do -- v2 story 14: faceted counts (each value with every other filter and the search unchanged) and the base.
    eq(table.concat(Rows.FILTERS.installed, ","), "show,cat,src", "INSTALLED's filters")
    eq(table.concat(Rows.FILTERS.browse, ","), "cat,scope,for,src", "BROWSE's filters")
    local cats = { false, "audio", "qol", "ui", "maps" }
    eq(table.concat(Rows.counts("installed", d, {}, "cat", cats), ","), "5,1,1,1,0", "INSTALLED CATEGORY: ALL 5, audio 1, qol 1, ui 1, maps 0")
    eq(table.concat(Rows.counts("installed", d, { q = "sound" }, "cat", cats), ","), "1,1,0,0,0", "with the search: within it")
    eq(table.concat(Rows.counts("installed", d, { cat = "qol" }, "cat", cats), ","), "5,1,1,1,0", "a key's own value doesn't narrow its counts")
    eq(table.concat(Rows.counts("installed", d, { cat = "qol", scope = "host" }, "show", Rows.SHOW), ","), "1,1,0,1,0",
        "SHOW within CATEGORY qol (SCOPE ignored): all 1, on 1, off 0, updates 1, problems 0")
    eq(table.concat(Rows.counts("browse", d, {}, "for", { "game", "ready", "all" }), ","), "5,5,6", "BROWSE FOR: this game 5, ready 5, all builds 6")
    eq(table.concat(Rows.counts("browse", d, { ["for"] = "all" }, "cat", cats), ","), "6,1,1,3,1", "BROWSE CATEGORY under ALL BUILDS (three without categories of their own: ui)")
    eq(table.concat(Rows.counts("browse", d, { show = "updates" }, "scope", { false, "host" }), ","), "5,1", "BROWSE SCOPE (SHOW ignored)")
    eq(Rows.base("installed", d, { cat = "audio", q = "x" }), 5, "INSTALLED base: every installed item")
    eq(Rows.base("browse", d, { cat = "audio", q = "x" }), 5, "BROWSE base: the rows THIS GAME admits")
    eq(Rows.base("browse", d, { ["for"] = "all" }), 6, "BROWSE base under ALL BUILDS: every package")
    local many = {}
    for i = 1, 130 do many[i] = pkg(("x.m%03d"):format(i), { folder = ("M%03d"):format(i), displayName = ("M%03d"):format(i) }) end
    local dm = { inv = {}, cat = Catalog.model({ packages = many }, nil, {}, "1.0.0", B), rev = {} }
    eq(#Rows.tab("browse", dm, {}), 120, "BROWSE lists at most 120")
    eq(Rows.counts("browse", dm, {}, "cat", { false })[1], 130, "a count is before the 120-row cap")
end

do -- SHOW UPDATES (v2 story 13: the UPDATES tab's rule) and the badge's count; actions and states.
    eq(ids(Rows.tab("installed", d, { show = "updates" })), "x.beta", "SHOW UPDATES: Beta")
    eq(Rows.updatesCount(d, {}), 1, "count 1")
    eq(Rows.updatesCount(d, { ["x.beta"] = true }), 0, "staged: not counted")
    eq(ids(Rows.tab("installed", { inv = d.inv, cat = d.cat, rev = d.rev, pending = { ["x.beta"] = true } }, { show = "updates" })), "", "SHOW UPDATES: a staged update is not listed")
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
    eq(ids(Rows.tab("installed", d2, { show = "updates" })), "x.alpha", "SHOW UPDATES lists a revoked mod")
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

-- ---------------------------------------------------------------- v2 story 13
local function st(o) return { kinds = o and o.kinds or {}, tips = o and o.tips or {}, lines = {}, pending = o and o.pending } end

do -- The state column: always, paused, onAfter / offAfter, on / off (a pending setting changes nothing).
    local list = {
        inv("Nucleus", { id = "nuclearnightmare-community.nucleus", version = "0.36.0", state = "locked" }),
        inv("ModManager", { id = "nuclearnightmare-community.mod-manager", version = "0.12.0", state = "locked" }),
        inv("On", { version = "1.0.0" }), inv("Off", { version = "1.0.0", state = "off" }),
        inv("Later", { version = "1.0.0" }), inv("Gone", { version = "1.0.0", state = "off" }),
        inv("Paused", { version = "1.0.0", state = "off" }), inv("WasOff", { version = "1.0.0", state = "off" }),
        inv("Setting", { version = "1.0.0" }),
        { key = "pak", name = "Pak", pakOnly = true, state = "on", deps = {}, scope = "unknown", paks = { "Pak_P.pak" } },
    }
    list[5].st = st({ pending = "on" })
    list[6].st = st({ pending = "off" })
    list[9].st = st({ pending = "setting" })
    local dd = { inv = list, cat = {}, rev = {}, paused = { paused = true, nucleus = true } }
    local shown = Rows.tab("installed", dd, {})
    local got = {}
    for _, it in ipairs(shown) do got[#got + 1] = it.name .. "=" .. tostring(it.stateKey) end
    eq(table.concat(got, ","), "Nucleus=always,ModManager=always,On=on,Off=off,Later=onAfter,Gone=offAfter,Paused=paused,WasOff=off,Setting=on,Pak=on",
        "state keys: Nucleus and the Mod Manager always (never paused), on, off, onAfter, offAfter, paused, an off mod outside the set off, a pending setting on, a pak on")
    eq(Rows.stateColumn({ cat = {} }), nil, "not installed: no state column")
    eq(Rows.stateColumn(shown[1], {}), "always", "ctx is optional")
end

do -- The flag: one at most, staged > revoked > needs > update; its tooltip is a sentence.
    local rv = { revoked = { { id = "x.beta", version = "0.5.0", sha256 = string.rep("a", 64), reason = "bad", action = "block" } } }
    local list = { inv("Beta", { id = "x.beta", version = "0.5.0" }), inv("Alpha", { id = "x.alpha", version = "1.0.0" }) }
    local p2 = { pkg("x.beta", { folder = "Beta", version = "0.6.0" }), pkg("x.alpha", { folder = "Alpha", version = "2.0.0" }) }
    local r2 = Catalog.model({ packages = p2 }, rv, list, "1.0.0", B)
    local dd = { inv = list, cat = r2, rev = r2, pending = {} }
    local items = Rows.tab("installed", dd, {})
    local beta, alpha = items[1], items[2]
    ok(beta.revoked ~= nil, "Beta's installed version is revoked")
    local k, tip = Rows.flag(beta, st(), {})
    eq(k, "revoked", "revoked + update: revoked")
    eq(tip, "Revoked: bad", "revoked: the reason in the tooltip")
    k, tip = Rows.flag(alpha, st({ kinds = { "dep" }, tips = { dep = "NEEDS X 1.0.0 OR LATER · NOT INSTALLED" } }), {})
    eq(k, "needs", "needs + update: needs")
    eq(tip, "NEEDS X 1.0.0 OR LATER · NOT INSTALLED", "needs: the status tooltip")
    k, tip = Rows.flag(alpha, st(), {})
    eq(k, "update", "an update alone: update")
    eq(tip, "Update available: 1.0.0 → 2.0.0.", "update: the sentence, from → to")
    eq((Rows.flag(beta, st(), { ["x.beta"] = true })), "staged", "staged first, over revoked")
    eq((Rows.flag(alpha, st({ kinds = { "dep" } }), { ["x.alpha"] = true })), "staged", "staged first, over needs")
    eq((Rows.flag({ inv = list[2] }, st({ kinds = { "build", "restart" } }), {})), nil, "a build or restart status alone: no flag")
    eq(Rows.flag(beta, st(), {}, function(key) return key end), "revoked", "a formatter: the key stays")
    -- revoked rows sort first under SHOW ALL, and only there
    eq(ids(Rows.tab("installed", { inv = { list[2], list[1] }, cat = r2, rev = r2, pending = {} }, {})), "x.beta,x.alpha", "ALL: the revoked row first")
    eq(ids(Rows.tab("installed", { inv = { list[2], list[1] }, cat = r2, rev = r2, pending = {} }, { show = "updates" })), "x.alpha,x.beta", "SHOW UPDATES: inventory order")
end

do -- SHOW: all, on (on, always, onAfter), off (off, offAfter, paused), updates, problems (revoked, needs).
    local list = {
        inv("Nucleus", { id = "nuclearnightmare-community.nucleus", version = "0.36.0", state = "locked" }),
        inv("Alpha", { id = "x.alpha", version = "1.0.0" }), inv("Beta", { version = "0.5.0", state = "off" }),
        inv("Gamma", { id = "x.gamma", version = "1.0.0", state = "off" }), inv("Lone", { version = "2.0.0" }),
        inv("Taken", { id = "x.other", version = "1.0.0" }),
    }
    list[5].st = st({ pending = "on", kinds = { "dep" }, tips = { dep = "NEEDS X" } })
    list[6].st = st({ pending = "off" })
    list[4].st = nil
    local dd = { inv = list, cat = rows, rev = rows, paused = { gamma = true }, pending = {} }
    local function show(v) return ids(Rows.tab("installed", dd, { show = v })) end
    eq(show("all"), "nuclearnightmare-community.nucleus,x.alpha,x.beta,x.gamma,Lone,x.other", "ALL")
    eq(show(nil), show("all"), "no SHOW: ALL")
    eq(show("on"), "nuclearnightmare-community.nucleus,x.alpha,Lone", "ON: always, on, onAfter")
    eq(show("off"), "x.beta,x.gamma,x.other", "OFF: off, paused, offAfter")
    eq(show("updates"), "x.beta", "UPDATES: Beta's update")
    eq(show("problems"), "Lone", "PROBLEMS: a need")
    local items, matched, total = Rows.tab("installed", dd, { show = "on", q = "alpha" })
    eq(ids(items), "x.alpha", "SHOW and the search together")
    ok(matched == 1 and total == 6, "matched and total")
end

do -- UPDATE ALL: the updates of mods that are on (paused and always-on in), off and offAfter skipped, staged left out.
    local list = {
        inv("Nucleus", { id = "nuclearnightmare-community.nucleus", version = "0.1.0", state = "locked" }),
        inv("Alpha", { id = "x.alpha", version = "0.9.0", state = "off" }),
        inv("Beta", { id = "x.beta", version = "0.9.0" }),
        inv("Gamma", { id = "x.gamma", version = "0.9.0", state = "off" }),
        inv("Delta", { id = "x.delta", version = "0.9.0" }),
        inv("Eps", { id = "x.eps", version = "0.9.0" }),
    }
    list[5].st = st({ pending = "off" })
    local p3 = { pkg("nuclearnightmare-community.nucleus", { folder = "Nucleus", version = "0.2.0" }), pkg("x.alpha", { folder = "Alpha" }),
        pkg("x.beta", { folder = "Beta" }), pkg("x.gamma", { folder = "Gamma" }), pkg("x.delta", { folder = "Delta" }), pkg("x.eps", { folder = "Eps" }) }
    local r3 = Catalog.model({ packages = p3 }, nil, list, "1.0.0", B)
    local dd = { inv = list, cat = r3, rev = r3, paused = { gamma = true }, pending = { ["x.eps"] = true } }
    local up, skipped = Rows.updateAll(dd)
    eq(table.concat(up, ","), "nuclearnightmare-community.nucleus,x.beta,x.gamma", "the always-on, the on and the paused updates")
    eq(table.concat(skipped, ","), "x.alpha,x.delta", "skipped: off and offAfter")
    eq(Rows.updatesCount(dd, dd.pending), 5, "the badge keeps the off ones (not the staged one)")
    eq(#(Rows.updateAll({})), 0, "no data: none")
end

do -- A need in words, never the raw need string.
    local function nt(...) return (Rows.needText(...)) end
    eq(nt("Nucleus (Mod Core)", "^0.31.0", "0.34.0"), "Nucleus (Mod Core) 0.31.0 or later · you have 0.34.0", "met")
    eq(select(2, Rows.needText("Nucleus (Mod Core)", "^0.31.0", "0.34.0")), true, "met: true")
    eq(nt("Nucleus (Mod Core)", ">=0.31.0", "0.28.0"), "Nucleus (Mod Core) 0.31.0 or later · you have 0.28.0", "too old")
    eq(select(2, Rows.needText("x", ">=0.31.0", "0.28.0")), false, "too old: not met")
    eq(nt("HUD Clock", "0.2.0", nil), "HUD Clock 0.2.0 or later · not installed", "missing")
    eq(nt("HUD Clock", ">=0.2.0", "0.3.0", { off = true }), "HUD Clock · turned off", "off")
    eq(nt("HUD Clock", "", "0.3.0"), "HUD Clock", "no version given")
    eq(nt("HUD Clock", nil, "0.3.0"), "HUD Clock", "no version given (nil)")
    eq(nt("HUD Clock", nil, nil), "HUD Clock · not installed", "no version given, missing")
    eq(nt("Nucleus", ">=0.1.0", "0.36.0", { floor = "0.5.0" }), "Made for an older Nucleus: this mod needs an update", "the floor refuses it")
    eq(nt("Nucleus", ">=0.6.0", "0.36.0", { floor = "0.5.0" }), "Nucleus 0.6.0 or later · you have 0.36.0", "above the floor: met")
    eq(nt("HUD Clock", "~~", "0.3.0"), "HUD Clock · unknown version need", "unparseable")
    for _, n in ipairs({ "^0.31.0", ">=0.31.0", "~~" }) do
        local t = nt("x", n, "0.1.0")
        ok(not t:find("^", 1, true) and not t:find(">=", 1, true) and not t:find("MET", 1, true), "no raw need or MET: " .. n)
    end
    eq(#nt(string.rep("a", 600), ">=1.0.0", "1.0.0"), 512, "cut to the tooltip cap")
    eq(nt(nil, ">=1.0.0", "1.0.0"), "- 1.0.0 or later · you have 1.0.0", "no name: -")
    eq(nt("x", ">=1.0.0", "1.0.0", { fmt = function(k) return k end }), "needHave", "a formatter")
end

do -- An installed item's needs: its mod.json's, against the installed rows (off, missing).
    local list = { inv("Nucleus", { id = "nuclearnightmare-community.nucleus", name = "Nucleus (Mod Core)", version = "0.34.0", state = "locked" }),
        inv("Off", { id = "x.off", version = "1.0.0", state = "off" }), inv("Mine", { id = "x.mine", version = "1.0.0" }) }
    list[1].floor = "0.1.0"
    list[3].deps = { { id = "nuclearnightmare-community.nucleus", need = "^0.31.0" }, { id = "x.off", need = ">=1.0.0" }, { id = "x.none", need = ">=2.0.0" } }
    local dd = { inv = list, cat = {}, rev = {} }
    local items = Rows.tab("installed", dd, {})
    local n = Rows.needs(items[3], dd)
    eq(#n, 3, "three needs")
    eq(n[1].text, "Nucleus (Mod Core) 0.31.0 or later · you have 0.34.0", "core, met"); eq(n[1].met, true, "met")
    eq(n[2].text, "Off · turned off", "off"); eq(n[2].met, false, "off: not met")
    eq(n[3].text, "x.none 2.0.0 or later · not installed", "missing: the id"); eq(n[3].met, false, "missing: not met")
    eq(#Rows.needs(items[2], dd), 0, "no needs")
end

do -- An installed need without a version (on and off), and core's compat floor refusing a need.
    local list = { inv("Nucleus", { id = "nuclearnightmare-community.nucleus", name = "Nucleus (Mod Core)", version = "0.36.0", state = "locked" }),
        inv("NoVer", { id = "x.nover" }), inv("NoVerOff", { id = "x.noveroff", state = "off" }), inv("Mine", { id = "x.mine", version = "1.0.0" }) }
    list[1].floor = "0.5.0"
    list[4].deps = { { id = "nuclearnightmare-community.nucleus", need = ">=0.1.0" }, { id = "x.nover", need = ">=1.0.0" }, { id = "x.noveroff", need = ">=1.0.0" } }
    local dd = { inv = list, cat = {}, rev = {} }
    local items = Rows.tab("installed", dd, {})
    local n = Rows.needs(items[4], dd)
    eq(n[1].text, "Made for an older Nucleus: this mod needs an update", "core's floor refuses the need"); eq(n[1].met, false, "the floor: not met")
    eq(n[2].text, "NoVer 1.0.0 or later · you have -", "installed without a version: YOU HAVE -, not NOT INSTALLED")
    eq(n[3].text, "NoVerOff · turned off", "installed without a version and off: TURNED OFF"); eq(n[3].met, false, "off: not met")
end
do -- R10: an installed item never takes the catalog's needs; not installed takes them; a missing need borrows the name.
    local list = { inv("Nucleus", { id = "nuclearnightmare-community.nucleus", name = "Nucleus (Mod Core)", version = "0.57.0", state = "locked" }),
        inv("Mine", { id = "x.mine", version = "0.9.0" }), inv("Bare", { id = "x.bare", version = "0.9.0" }) }
    list[2].deps = { { id = "nuclearnightmare-community.nucleus", need = ">=0.57.0" }, { id = "x.gone", need = ">=1.0.0" } }
    local dd = { inv = list, cat = {}, rev = {} }
    local cat = { deps = { { id = "nuclearnightmare-community.nucleus", need = ">=0.53.0" }, { id = "x.gone", need = ">=9.0.0", name = "Gone Mod" },
        { id = "x.extra", need = ">=1.0.0", name = "Extra" } } }
    local n = Rows.needs({ inv = list[2], cat = cat }, dd)
    eq(#n, 2, "installed: only the mod.json's needs")
    eq(n[1].text, "Nucleus (Mod Core) 0.57.0 or later \u{B7} you have 0.57.0", "installed: the mod.json's version need")
    eq(n[2].text, "Gone Mod 1.0.0 or later \u{B7} not installed", "installed: the missing need's name from the catalog, its version from mod.json")
    eq(#Rows.needs({ inv = list[3], cat = cat }, dd), 0, "installed with no needs: never the catalog's")
    local m = Rows.needs({ cat = cat }, dd)
    eq(#m, 3, "not installed: the catalog's needs")
    eq(m[1].text, "Nucleus (Mod Core) 0.53.0 or later \u{B7} you have 0.57.0", "not installed: the catalog's version need")
end

io.stdout:write(("rows_test: %d passed, %d failed\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
