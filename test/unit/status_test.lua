-- Unit tests for Scripts/status.lua: the session baseline and pending, the build compare, dependency problems, the
-- dependents of a mod, the confirm names, the alert key. Run from the repo root:  texlua test/unit/status_test.lua
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]test[/\\]unit[/\\][^/\\]+$") or "."
package.path = ROOT .. "/Scripts/?.lua;" .. package.path
dofile(ROOT .. "/test/unit/nucleus_pkg.lua")(ROOT) -- nucleus.semver from the Nucleus repo
package.loaded.status = nil -- texlua preloads its own "status" library; ours is Scripts/status.lua
local Status = require("status")
local S = require("strings")

local passed, failed = 0, 0
local function ok(cond, name, detail)
    if cond then passed = passed + 1 else failed = failed + 1; io.stdout:write("FAIL " .. name .. (detail ~= nil and (" -- " .. tostring(detail)) or "") .. "\n") end
end
local function eq(got, want, name) ok(got == want, name, "got " .. tostring(got) .. ", want " .. tostring(want)) end
local function fmt(k, ...) return S.fmt(k, "en", ...) end

local CORE = "nuclearnightmare-community.nucleus"
local BASE = "nuclearnightmare-community.mod-manager-base"
local function row(t)
    return { key = t.folder:lower(), folder = t.folder, name = t.name or t.folder, version = t.version, state = t.state or "on",
        id = t.id, deps = t.deps or {}, gameVersion = t.gv, gameBuild = t.gb, paks = {} }
end
local function rows()
    return {
        row{ folder = "Nucleus", version = "0.12.1", state = "locked", id = CORE, gv = "V8.2.3", gb = "26601774" },
        row{ folder = "ModManager", name = "Mod Manager", version = "0.2.0", state = "locked", id = "nuclearnightmare-community.mod-manager",
            deps = { { id = CORE, need = ">=0.12.0" } }, gv = "V8.2.3", gb = "26601774" },
        row{ folder = "ModManagerBase", name = "Mod Manager Base", version = "1.0.0", id = BASE, deps = { { id = CORE, need = ">=0.12.0" } }, gv = "V8.2.3", gb = "26601774" },
        row{ folder = "ModManagerDep", name = "Mod Manager Dep", version = "1.0.0", id = "nuclearnightmare-community.mod-manager-dep",
            deps = { { id = BASE, need = ">=1.0.0" } }, gv = "V8.2.3", gb = "26601774" },
        row{ folder = "ModManagerFixture", version = "9.9.9", state = "off", id = "nuclearnightmare-community.mod-manager-fixture", gv = "V0.0.0", gb = "1",
            deps = { { id = CORE, need = ">=0.1.0" }, { id = "nuclearnightmare-community.mod-manager-missing", need = ">=1.0.0" }, { id = BASE, need = ">=2.0.0" } } },
        row{ folder = "ModManagerBare", state = "off" },
        { key = "modmanagerpak", name = "ModManagerPak", pakOnly = true, state = "on", deps = {}, paks = { "ModManagerPak_P.pak" } },
    }
end
local RUN = { version = "V8.2.3", build = nil }

do -- the matrix: healthy rows none; the fixture build + dependency (two lines); a pak none
    local r = rows()
    local b = Status.baseline(r)
    local st = Status.compute(r, { baseline = b, running = RUN, settingsPending = {}, fmt = fmt })
    for _, k in ipairs({ "nucleus", "modmanager", "modmanagerbase", "modmanagerdep", "modmanagerbare", "modmanagerpak" }) do
        eq(#st[k].kinds, 0, k .. ": no icon")
        eq(Status.logText(st[k]), "none | ", k .. ": the log text")
    end
    local f = st.modmanagerfixture
    eq(table.concat(f.kinds, ","), "build,dep", "fixture: build, then dependency")
    eq(f.tips.build, "Made for game V0.0.0 (build 1). This game: V8.2.3 (build -).", "build tooltip: both games, build unknown as -")
    eq(f.tips.dep, "Needs nuclearnightmare-community.mod-manager-missing 1.0.0 or later · not installed\nNeeds Mod Manager Base 2.0.0 or later · you have 1.0.0", "one dependency icon, two lines in words (v2 story 13)")
    eq(#f.lines, 3, "three problem lines")
    eq(Status.logText(f), "build,dep | Made for game V0.0.0 (build 1). This game: V8.2.3 (build -). / Needs nuclearnightmare-community.mod-manager-missing 1.0.0 or later · not installed / Needs Mod Manager Base 2.0.0 or later · you have 1.0.0", "the STATUS text")
end
do -- the build compare: build when both known, else version; unknown on either side: none
    local r = rows()
    local function kinds(running, gv, gb)
        r[1].gameVersion, r[1].gameBuild = gv, gb
        local st = Status.compute(r, { baseline = {}, running = running, fmt = fmt })
        return table.concat(st.nucleus.kinds, ",")
    end
    eq(kinds({ version = "V8.2.3", build = "26601774" }, "V8.2.3", "26601774"), "", "same build: none")
    eq(kinds({ version = "V9.0.0", build = "26601774" }, "V8.2.3", "26601774"), "", "the build decides when both are known")
    eq(kinds({ version = "V8.2.3", build = "27000000" }, "V8.2.3", "26601774"), "build", "another build: the icon")
    eq(kinds({ version = "V9.0.0" }, "V8.2.3", "26601774"), "build", "running build unknown: the version decides")
    eq(kinds({ version = nil, build = nil }, "V8.2.3", "26601774"), "", "the running game unknown: none")
    eq(kinds({ version = "V9.0.0" }, nil, nil), "", "the mod's game unknown: none")
    eq(kinds({ build = "1" }, "V8.2.3", nil), "", "mod has a version only, game a build only: none")
end
do -- pending: on/off differs from the session baseline; a setting's restart
    local r = rows()
    local b = Status.baseline(r)
    r[4].state = "off" -- Dep turned off this session
    r[6].state = "on"  -- Bare turned on
    local st = Status.compute(r, { baseline = b, running = RUN, settingsPending = { modmanagerbase = true }, fmt = fmt })
    eq(st.modmanagerdep.pending, "off", "Dep: pending off")
    eq(st.modmanagerdep.tips.restart, "Turns off after a restart", "its tooltip")
    eq(table.concat(st.modmanagerdep.kinds, ","), "restart", "restart only")
    eq(st.modmanagerbare.tips.restart, "Turns on after a restart", "Bare: turns on")
    eq(st.modmanagerbase.tips.restart, "A setting applies after a restart", "a setting pending")
    r[4].state = "on"
    st = Status.compute(r, { baseline = b, running = RUN, fmt = fmt })
    ok(st.modmanagerdep.pending == nil and #st.modmanagerdep.kinds == 0, "back on: not pending")
    -- turned off and a setting pending: both lines in one icon
    r[4].state = "off"
    st = Status.compute(r, { baseline = b, running = RUN, settingsPending = { modmanagerdep = true }, fmt = fmt })
    eq(st.modmanagerdep.tips.restart, "Turns off after a restart\nA setting applies after a restart", "both restart lines")
    -- a row first seen later becomes part of the baseline as it is
    local later = row{ folder = "Later", state = "on" }
    r[#r + 1] = later
    Status.baseline(r, b)
    eq(b.later, true, "a new row: its state is its baseline")
    eq(b.modmanagerdep, true, "existing baselines unchanged")
end
do -- dependencies: turned off, unknown version, legacy alias handled upstream (inventory.depId)
    local r = rows()
    r[3].state = "off"
    local st = Status.compute(r, { baseline = {}, running = RUN, fmt = fmt })
    eq(st.modmanagerdep.tips.dep, "Needs Mod Manager Base · turned off", "the needed mod off: TURNED OFF")
    r[3].state = "on"; r[3].version = nil
    st = Status.compute(r, { baseline = {}, running = RUN, fmt = fmt })
    eq(st.modmanagerdep.tips.dep, "Needs Mod Manager Base 1.0.0 or later · you have -", "unknown version: a problem")
    r[3].version = "1.0.0"
    r[4].deps = { { id = BASE } }
    st = Status.compute(r, { baseline = {}, running = RUN, fmt = fmt })
    eq(#st.modmanagerdep.kinds, 0, "no need given: installed and on is enough")
    r[4].deps = { { id = r[4].id, need = ">=9.0.0" } }
    st = Status.compute(r, { baseline = {}, running = RUN, fmt = fmt })
    eq(#st.modmanagerdep.kinds, 0, "a mod depending on itself: ignored")
    -- a long tooltip is cut at 512 bytes
    local many = {}
    for i = 1, 40 do many[i] = { id = "owner.missing-mod-" .. i } end
    r[4].deps = many
    st = Status.compute(r, { baseline = {}, running = RUN, fmt = fmt })
    ok(#st.modmanagerdep.tips.dep <= 512 and #st.modmanagerdep.lines == 40, "tooltip at most 512 bytes; every line kept for Configure")
end
do -- dependents and the confirm names
    local r = rows()
    local d = Status.dependents(r, r[3])
    eq(table.concat(d, ","), "Mod Manager Dep", "Base: Dep needs it (the fixture is off)")
    r[5].state = "on"
    eq(table.concat(Status.dependents(r, r[3]), ","), "Mod Manager Dep,ModManagerFixture", "an on fixture counts too")
    eq(#Status.dependents(r, r[6]), 0, "Bare (no id): none")
    local core = Status.dependents(r, r[1])
    ok(#core >= 3, "Nucleus: many (locked ModManager counts as on)")
    eq(Status.confirmNames({ "A" }, fmt), "A", "one name")
    eq(Status.confirmNames({ "A", "B", "C", "D", "E" }, fmt), "A, B, C, D, E", "five names")
    eq(Status.confirmNames({ "A", "B", "C", "D", "E", "F", "G" }, fmt), "A, B, C, D, E and 2 more", "then AND n MORE")
    eq(Status.needText({ "Mod Manager Dep" }, fmt), "Mod Manager Dep needs it.", "v2 story 23: one dependent")
    eq(Status.needText({ "A", "B" }, fmt), "A, B need it.", "v2 story 23: two dependents")
    eq(Status.needText({ "A", "B", "C", "D", "E", "F", "G" }, fmt), "A, B, C, D, E and 2 more need it.", "v2 story 23: more than five")
end
do -- the alert key
    local n = rows()[1]
    eq(Status.alertKey(n, { version = "V9.0.0" }), "nucleus-build 0.12.1 V9.0.0", "version when the build is unknown")
    eq(Status.alertKey(n, { version = "V9.0.0", build = "27000000" }), "nucleus-build 0.12.1 27000000", "the build when known")
    n.version = "0.1\1"
    eq(Status.alertKey(n, {}), "nucleus-build 0.1? -", "printable ASCII only")
end
do -- v2 story 29: what the alert's table says
    local function nuc(t) return { version = t.v, gameVersion = t.gv, gameBuild = t.gb } end
    local function cat(offered, unverified) return { loaded = true, build = "27470737", rows = {
        { id = "nuclearnightmare-community.other", offered = { version = "9.0.0" } },
        { id = CORE, offered = offered and { version = offered } or nil, unverified = unverified } } } end
    local run = { version = "V8.3.8", build = "27470737" }
    local function line(c)
        return table.concat({ tostring(c.outdated), c.have.nucleus or "-", c.have.game or "-", c.have.build or "-",
            c.need.state, c.need.nucleus or "-", c.need.game or "-", c.need.build or "-" }, " ")
    end
    local old = nuc{ v = "0.57.0", gv = "V8.1.0", gb = "26000000" }
    eq(line(Status.alertContent(old, run, cat("0.58.0"))), "true 0.57.0 V8.1.0 - offered 0.58.0 V8.3.8 -", "a newer one offered")
    eq(line(Status.alertContent(old, run, cat(nil))), "false 0.57.0 V8.1.0 - none - V8.3.8 -", "nothing offered")
    eq(line(Status.alertContent(old, run, cat("0.57.0"))), "false 0.57.0 V8.1.0 - none - V8.3.8 -", "the same version")
    eq(line(Status.alertContent(old, run, cat("0.56.9"))), "false 0.57.0 V8.1.0 - none - V8.3.8 -", "an older one")
    eq(line(Status.alertContent(old, run, cat("0.58.0", true))), "false 0.57.0 V8.1.0 - none - V8.3.8 -", "only an unverified other-build release")
    eq(line(Status.alertContent(old, run, { loaded = true, build = "27470737", rows = {} })), "false 0.57.0 V8.1.0 - none - V8.3.8 -", "no Nucleus in the catalog")
    local unknown = "false 0.57.0 V8.1.0 - unknown - V8.3.8 -"
    local c = cat("0.58.0"); c.loaded = false
    eq(line(Status.alertContent(old, run, c)), unknown, "catalog not loaded")
    c = cat("0.58.0"); c.build = nil
    eq(line(Status.alertContent(old, run, c)), unknown, "this game's build unknown")
    eq(line(Status.alertContent(old, run, nil)), unknown, "no catalog at all")
    local same = nuc{ v = "0.57.0", gv = "V8.3.8", gb = "26000000" }
    eq(line(Status.alertContent(same, run, cat("0.58.0"))), "true 0.57.0 V8.3.8 26000000 offered 0.58.0 V8.3.8 27470737", "same version strings: builds")
    same.gameBuild = nil
    eq(line(Status.alertContent(same, run, cat("0.58.0"))), "true 0.57.0 V8.3.8 - offered 0.58.0 V8.3.8 27470737", "a missing build left out")
    eq(line(Status.alertContent(nuc{}, run, cat("0.58.0"))), "false - - - unknown - V8.3.8 -", "no version and no game in mod.json")
    eq(line(Status.alertContent(nuc{ v = "0.57.0" }, {}, cat(nil))), "false 0.57.0 - - none - - -", "unknown running game")
    local bad = Status.alertContent(nuc{ v = string.rep("9", 200), gv = "V8\1.\n1\194\133.0\255", gb = "1" }, run, cat("0.58.0"))
    eq(bad.have.nucleus, string.rep("9", 12) .. "...", "a long version is cut")
    eq(bad.have.game, "V8.1.0?", "control characters out, a bad byte as ?")
    eq(Status.alertContent(nuc{ v = "\1\2", gv = 7 }, run, cat(nil)).have.nucleus, nil, "nothing but control characters: unknown")
end
eq(Status.cut("ab\226\130\172cd", 4), "ab", "cut never splits a character")
eq(Status.cut("abc", 5), "abc", "short: unchanged")

do -- v2 story 6: a revoked installed version is the kind revoked, last, with its reason; it only flags.
    local rs = rows()
    rs[3].revoked = { reason = "crash on map load" }
    rs[4].revoked = { reason = "" }
    local st = Status.compute(rs, { baseline = Status.baseline(rs), running = { version = "V8.2.3", build = "26601774" }, fmt = fmt })
    local s3 = st[rs[3].key]
    eq(table.concat(s3.kinds, ","), "revoked", "revoked: the kind")
    eq(s3.tips.revoked, "Revoked: crash on map load", "revoked: its tooltip")
    eq(s3.lines[#s3.lines], "Revoked: crash on map load", "revoked: a problem line")
    eq(st[rs[4].key].tips.revoked, "Revoked: No reason given", "revoked: no reason")
    eq(s3.pending, nil, "revoked: nothing pending (only flagged)")
    eq(rs[3].state, "on", "revoked: the row stays on")
end

do -- v2 story 13: core's compat floor end to end: a need below it is a dependency problem, said in words.
    local core = row{ folder = "Nucleus", version = "0.36.0", state = "locked", id = CORE }
    core.floor = "0.5.0"
    local old = row{ folder = "OldMod", name = "Old Mod", version = "1.0.0", id = "x.old", deps = { { id = CORE, need = ">=0.1.0" } } }
    local st = Status.compute({ core, old }, { baseline = {}, running = RUN, fmt = fmt })
    eq(table.concat(st.oldmod.kinds, ","), "dep", "below the floor: kind dep")
    eq(st.oldmod.tips.dep, "Needs Made for an older Nucleus: this mod needs an update", "the floor sentence in the tip")
    -- Rows.MAX_TIP is a copy of Status.MAX_TIP (status.lua requires rows.lua, so rows.lua can't read it)
    eq(require("rows").MAX_TIP, Status.MAX_TIP, "Rows.MAX_TIP equals Status.MAX_TIP")
end

do -- game update V8.3.3 story 45: core's unverified-state reply (strict words) and the policy line after the build line
    local P = Status.parsePolicy
    eq(P("unverified ask ask not asked yet").decision, "ask", "parse: ask")
    eq(P("opted-in run allow x").class, "opted-in", "parse: opted-in")
    ok(P("verified run core-exempt core is never held back") == nil, "parse: core's own reply has no setting word")
    ok(P("evil run ask") == nil and P("unverified go ask") == nil and P("unverified run maybe") == nil, "parse: a word off the lists")
    ok(P("unverified ask ask-x") == nil and P("unverified ask askew") == nil and P("unverified ask ask") ~= nil, "parse: the setting is a whole word")
    ok(P(nil) == nil and P(5) == nil and P("") == nil and P(("a"):rep(600)) == nil, "parse: not a string, empty, too long")
    local function tipFor(reply, state)
        local r = rows()
        for _, x in ipairs(r) do if x.folder == "ModManagerBase" then x.gv, x.gameVersion = "V0.0.0", "V0.0.0"; x.gameBuild = "1"; x.state = state or "on" end end
        local st = Status.compute(r, { baseline = {}, running = RUN, policy = { modmanagerbase = P(reply) }, fmt = fmt })
        return st.modmanagerbase
    end
    local base = tipFor("unverified ask ask x")
    eq(table.concat(base.kinds, ","), "build", "kinds stay build only")
    ok(base.tips.build:find("Made for game V0.0.0 (build 1)", 1, true) and base.tips.build:find("Waiting for your answer", 1, true), "ask: tip names the build and the wait", base.tips.build)
    eq(#base.lines, 2, "ask: two lines")
    ok(tipFor("unverified hold block x").tips.build:find("Held back: Nucleus's setting runs only verified", 1, true), "block")
    ok(tipFor("unverified hold ask x").tips.build:find("Held back: you chose KEEP IT OFF", 1, true), "answered off")
    ok(tipFor("opted-in run ask x").tips.build:find("It runs: its author expects", 1, true), "opted in")
    ok(tipFor("unverified run allow x").tips.build:find("It runs: Nucleus's setting runs mods", 1, true), "allow")
    ok(tipFor("unverified run ask x").tips.build:find("It runs: you chose RUN IT", 1, true), "RUN IT")
    eq(#tipFor("unknown run ask x").lines, 1, "class unknown: no policy line")
    eq(#tipFor("verified run ask x").lines, 1, "class verified: no policy line")
    eq(#tipFor("unverified ask ask x", "off").lines, 1, "an off mod: no policy line")
    eq(#tipFor(nil).lines, 1, "no policy: today's line")
    -- story 49: a mod whose dependsOn doesn't name core can't be held or asked: it says it runs regardless
    local function depTip(state)
        local r = rows()
        for _, x in ipairs(r) do if x.folder == "ModManagerDep" then x.gv, x.gameVersion = "V0.0.0", "V0.0.0"; x.gameBuild = "1"; x.state = state or "on" end end
        -- a policy for it would be a mistake: it must be ignored
        return Status.compute(r, { baseline = {}, running = RUN, policy = { modmanagerdep = P("unverified hold block x") }, fmt = fmt }).modmanagerdep
    end
    local dt = depTip()
    eq(#dt.lines, 2, "no core: madeFor line plus the regardless line")
    ok(dt.lines[2] == "Runs regardless: this mod doesn't use Nucleus, so the setting doesn't apply." and dt.tips.build:find("Runs regardless", 1, true), "no core: the line, in the tip too", dt.tips.build)
    ok(not dt.tips.build:find("Held back", 1, true), "no core: no Held back")
    eq(#depTip("off").lines, 1, "no core, off: no policy line")
    ok(Status.usesCore({ deps = { { id = CORE, need = ">=1" } } }) and not Status.usesCore({ deps = { { id = BASE } } })
        and not Status.usesCore({ deps = {} }) and not Status.usesCore({}) and not Status.usesCore(nil), "usesCore: only a dependsOn naming core")
    ok(Status.usesCore({ usesCore = true, deps = {} }) and not Status.usesCore({ deps = { "x", 5 } }), "usesCore: the inventory's flag counts; a non-table entry is skipped")
    do -- a wrong-typed dependsOn: neither a policy line nor 'runs regardless'
        local r = rows()
        for _, x in ipairs(r) do if x.folder == "ModManagerDep" then x.gv, x.gameVersion = "V0.0.0", "V0.0.0"; x.gameBuild = "1"; x.depsWrong = true end end
        eq(#Status.compute(r, { baseline = {}, running = RUN, fmt = fmt }).modmanagerdep.lines, 1, "depsWrong: the madeFor line only")
    end
    do
        local r = rows()
        for _, x in ipairs(r) do if x.folder == "Nucleus" then x.gv, x.gameVersion = "V0.0.0", "V0.0.0"; x.gameBuild = "1" end end
        local n = Status.compute(r, { baseline = {}, running = RUN, fmt = fmt }).nucleus
        ok(n and not (n.tips.build or ""):find("Runs regardless", 1, true), "core's own row never says it runs regardless")
    end
    ok(Status.differs({ gameVersion = "V1", gameBuild = "2" }, { version = "V1", build = "3" }) and not Status.differs({ gameVersion = "V1" }, { version = "V1" })
        and not Status.differs({}, RUN) and not Status.differs({ gameVersion = "V1" }, nil), "differs: build wins when both known, version else, nothing known = no")
end

-- game update V8.3.3 story 57: the decision table and who Mod Manager applies it to
do
    local H = Status.heldBy
    eq(H("allow", nil), "run", "heldBy allow"); eq(H("allow", "off"), "run", "heldBy allow ignores an off answer")
    eq(H("block", nil), "hold", "heldBy block, no answer"); eq(H("block", "off"), "hold", "heldBy block, off"); eq(H("block", "run"), "run", "heldBy block, run")
    eq(H("ask", nil), "ask", "heldBy ask, no answer"); eq(H("ask", "off"), "hold", "heldBy ask, off"); eq(H("ask", "run"), "run", "heldBy ask, run")
    eq(H("nonsense", nil), "run", "heldBy: an unknown setting holds nothing")
    local OTHER = { version = "V8.2.3", build = nil }
    local function dep(t)
        local r = row{ folder = "Foo", gv = "V8.1.0", gb = "1" }
        for k, v in pairs(t or {}) do r[k] = v end
        return r
    end
    ok(Status.eligible(dep(), OTHER), "eligible: another game, no core, no opt-in")
    ok(not Status.eligible(dep{ gameUnverified = true }, OTHER), "not eligible: opted in")
    ok(not Status.eligible(dep{ usesCore = true }, OTHER), "not eligible: uses Nucleus")
    ok(not Status.eligible(dep{ depsWrong = true }, OTHER), "not eligible: wrong-typed dependsOn")
    ok(not Status.eligible(dep{ gameVersion = "V8.2.3", gameBuild = nil }, OTHER), "not eligible: the same game")
    ok(not Status.eligible(dep{ gameVersion = false, gameBuild = false }, OTHER), "not eligible: nothing known")
    ok(not Status.eligible(dep{ pakOnly = true, folder = nil }, OTHER), "not eligible: a pak-only row")
    ok(not Status.eligible(row{ folder = "Nucleus", gv = "V1" }, OTHER) and not Status.eligible(row{ folder = "ModManager", gv = "V1" }, OTHER), "not eligible: Nucleus, Mod Manager")
    ok(Status.eligible(dep{ state = "off" }, OTHER), "eligible does not look at on/off")
    -- the marks give the row's line
    local r = { dep() }
    local st = Status.compute(r, { baseline = {}, running = OTHER, fmt = fmt, mmPolicy = { foo = "wait" } }).foo
    ok(st.tips.build:find("Waiting for your answer: Mod Manager asks when it opens.", 1, true) and not st.tips.build:find("Runs regardless", 1, true), "wait: the waiting line replaces Runs regardless")
    r[1].state = "off"
    st = Status.compute(r, { baseline = {}, running = OTHER, fmt = fmt, mmPolicy = { foo = "block" } }).foo
    ok(st.tips.build:find("Turned off: made for 1, setting Block.", 1, true), "block: the turned-off line (an off row says it too)", st.tips.build)
    st = Status.compute(r, { baseline = {}, running = OTHER, fmt = fmt, mmPolicy = { foo = "ask" } }).foo
    ok(st.tips.build:find("Turned off: made for 1, you chose KEEP IT OFF.", 1, true), "ask: the answered-off line")
    st = Status.compute(r, { baseline = {}, running = OTHER, fmt = fmt }).foo
    ok(not st.tips.build:find("Turned off", 1, true), "no mark: no line (an off row has no policy line)")
end

io.stdout:write(("status_test: %d passed, %d failed\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
