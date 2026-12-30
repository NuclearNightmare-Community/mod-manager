-- Mod Manager story 6: what each row's status slot shows, and who depends on whom. Pure: rows from inventory.lua, the
-- running game, the session baseline and the settings' restart marks in; icons, tooltips and lines out.
--
--   Status.isOn(row) -> boolean                    on or locked
--   Status.baseline(rows[, into]) -> { [key] = on } each folder row's on/off at the first scan (what UE4SS started);
--                                                   rows first seen later are added as they are
--   Status.compute(rows, ctx) -> { [key] = st }     ctx = { baseline, running = { version, build }, settingsPending =
--                                                   { [key] = true }, policy = { [key] = Status.parsePolicy(..) }, fmt = function(key, ...) -> string }
--     st = { kinds = { "build" | "dep" | "restart" | "revoked", ... } (in that order; v2 story 6: revoked when
--            row.revoked = { reason } is set), tips = { build =, dep =, restart =, revoked = },
--            lines = { <every problem line, in order> }, pending = "on" | "off" | "setting" | nil }
--   Status.dependents(rows, row) -> { name, ... }   other folder rows that are on and list row's id in dependsOn
--   Status.confirmNames(names, fmt) -> text          at most 5 names, then "AND <n> MORE"
--   Status.differs(row, running) -> boolean        made for another game than the running one
--   Status.usesCore(row) -> boolean                the row's dependsOn names core (only such a mod can be held or asked; story 49)
--   Status.parsePolicy(reply) -> { class, decision, setting } | nil   core's unverified-state reply, fixed words only
--   Status.heldBy(setting, answer) -> "run" | "hold" | "ask"   story 57: core's decision table for an unverified mod (setting
--                                                   ask | allow | block, answer run | off | nil), for the mods core can't reach
--   Status.eligible(row, running) -> boolean       story 57: a folder row with a mod.json made for another game, no opt-in
--                                                   (game.unverified), not using Nucleus, not Nucleus or Mod Manager (on or off)
--   ctx.mmPolicy = { [key] = "wait" | "block" | "ask" }   story 57: Mod Manager's own handling of a row (waiting for the
--                                                   answer; turned off for setting Block; turned off by the answer KEEP IT OFF)
--   Status.alertKey(nucleusRow, running) -> key
--   Status.alertContent(nucleusRow, running, catalogState) -> { outdated, have, need }   v2 story 29: what the alert's
--        table says. catalogState = { loaded (a verified catalog is in use), build (this game's build in it), rows
--        (Catalog.model's) }. have = { nucleus, game, build }, need = { nucleus, state = "offered" | "none" (none out
--        for this build) | "unknown", game, build }; a nil value is unknown. Builds only when both game texts are equal.
--   Status.cut(s, max) -> s                          at most max bytes, on a UTF-8 boundary
--
-- Pak-only rows never get an icon. Nothing here turns anything off: the slot flags, it never acts.
local Status = {}

local CORE_FOLDER = "Nucleus"
local SV = require(CORE_FOLDER:lower() .. ".semver") -- core's pure semver module (nucleus.semver), as modid in inventory.lua
local Rows = require("rows") -- v2 story 13: a need in words (Rows.needText)
local Inv = require("inventory") -- Inv.CORE_ID: core's mod id (story 49)

Status.MAX_TIP = 512     -- core's tooltip cap (bytes)
Status.MAX_SHOWN = 64    -- an id or a version inside a text (bytes)
Status.MAX_CONFIRM_NAMES = 5

function Status.cut(s, max)
    s = tostring(s)
    if #s <= max then return s end
    local i = max
    -- back off continuation bytes so the cut never splits a character
    while i > 0 and (s:byte(i + 1) or 0) >= 0x80 and (s:byte(i + 1) or 0) < 0xC0 do i = i - 1 end
    return s:sub(1, i)
end

-- A value inside a text: control characters as spaces, at most MAX_SHOWN bytes.
local function shown(v) return Status.cut((tostring(v):gsub("[%z\1-\31\127]", " ")), Status.MAX_SHOWN) end

function Status.isOn(row) return row.state ~= "off" end

function Status.baseline(rows, into)
    local b = into or {}
    for _, r in ipairs(rows) do
        if r.folder and b[r.key] == nil then b[r.key] = Status.isOn(r) end
    end
    return b
end

-- Whether the row was made for another game than the running one: the build when both sides know it, else the version.
function Status.differs(row, running)
    local rv, rb = running and running.version, running and running.build
    local mv, mb = row.gameVersion, row.gameBuild
    if mb and rb then return mb ~= rb end
    if mv and rv then return mv ~= rv end
    return false
end

-- Game update V8.3.3 story 45: core's reply to unverified-state:<Folder> (core.call's "ok:" already cut):
-- "<class> <decision> <setting> <reason>". Fixed words only; anything else is nil (no policy line).
local CLASSES = { verified = true, ["opted-in"] = true, unverified = true, unknown = true }
local DECISIONS = { run = true, hold = true, ask = true }
local SETTINGS = { ask = true, allow = true, block = true }
function Status.parsePolicy(reply)
    if type(reply) ~= "string" or #reply > 512 then return nil end
    local class, decision, setting, rest = reply:match("^([%a%-]+) (%a+) (%a+)(.*)$")
    if not (class and CLASSES[class] and DECISIONS[decision] and SETTINGS[setting]) then return nil end
    if rest ~= "" and rest:sub(1, 1) ~= " " then return nil end -- the setting is a whole word
    return { class = class, decision = decision, setting = setting }
end

-- Game update V8.3.3 story 49: core can hold or ask only a mod that connects to it, i.e. whose dependsOn names core's id.
function Status.usesCore(row)
    if type(row) ~= "table" then return false end
    if row.usesCore == true then return true end -- set by the inventory before its dependency cap
    for _, d in ipairs(type(row.deps) == "table" and row.deps or {}) do
        if type(d) == "table" and d.id == Inv.CORE_ID then return true end
    end
    return false
end

-- Game update V8.3.3 story 57: core's table (lua/pkg/unverified.lua, decide) for class "unverified".
function Status.heldBy(setting, answer)
    if setting == "allow" then return "run" end
    if setting == "block" then return answer == "run" and "run" or "hold" end
    if setting ~= "ask" then return "run" end
    if answer == "run" then return "run" end
    if answer == "off" then return "hold" end
    return "ask"
end

-- A row Mod Manager (not core) applies the setting to. Whether it is on is the caller's question.
function Status.eligible(row, running)
    if type(row) ~= "table" or not row.folder or row.pakOnly then return false end
    if row.key == CORE_FOLDER:lower() or row.key == Inv.SELF_FOLDER:lower() then return false end
    if row.state == "locked" or row.gameUnverified == true or row.depsWrong then return false end
    if Status.usesCore(row) then return false end
    return Status.differs(row, running)
end

-- The one line that says what core does with a mod made for another game, or nil (verified or unknown: nothing to say).
local function policyLine(p, fmt)
    if type(p) ~= "table" or (p.class ~= "unverified" and p.class ~= "opted-in") then return nil end
    if p.decision == "ask" then return fmt("policyAsk") end
    if p.decision == "hold" then return fmt(p.setting == "block" and "policyBlock" or "policyOff") end
    if p.class == "opted-in" then return fmt("policyOptedIn") end
    return fmt(p.setting == "allow" and "policyAllow" or "policyAnswered")
end

local function buildTip(row, running, fmt)
    if not Status.differs(row, running) then return nil end
    local rv, rb = running and running.version, running and running.build
    local mv, mb = row.gameVersion, row.gameBuild
    return fmt("madeFor", shown(mv or "-"), shown(mb or "-"), shown(rv or "-"), shown(rb or "-"))
end

local function byIdOf(rows)
    local byId = {}
    for _, r in ipairs(rows) do
        if r.folder and r.id and not byId[r.id] then byId[r.id] = r end
    end
    return byId
end

-- v2 story 13: each line is "NEEDS " and the need in words (Rows.needText), never the raw need string.
local function depLines(row, byId, fmt)
    local out = {}
    for _, d in ipairs(row.deps or {}) do
        if d.id ~= row.id then
            local t = byId[d.id]
            local floor = t and t.state == "locked" and t.folder and t.folder:lower() == CORE_FOLDER:lower() and t.floor or nil
            if not t then
                out[#out + 1] = fmt("needsMissing", (Rows.needText(shown(d.id), d.need, nil, { fmt = fmt })))
            elseif not Status.isOn(t) then
                out[#out + 1] = fmt("needsOff", (Rows.needText(shown(t.name), d.need, t.version or "-", { off = true, fmt = fmt })))
            elseif d.need and not (t.version and SV.check(t.version, d.need, floor)) then
                out[#out + 1] = fmt("needsVersion", (Rows.needText(shown(t.name), d.need, t.version or "-", { floor = floor, fmt = fmt })))
            end
        end
    end
    return out
end

local function tip(lines) return Status.cut(table.concat(lines, "\n"), Status.MAX_TIP) end

function Status.compute(rows, ctx)
    local fmt = ctx.fmt
    local byId = byIdOf(rows)
    local out = {}
    for _, row in ipairs(rows) do
        local st = { kinds = {}, tips = {}, lines = {} }
        if row.folder then
            local b = buildTip(row, ctx.running, fmt)
            if b then
                -- story 45: what core does with it (an off mod runs nothing, and core itself is never held)
                -- story 49: a mod that doesn't use core is never held or asked, so it says so instead
                local pl
                local mk = ctx.mmPolicy and ctx.mmPolicy[row.key]
                if mk and row.key ~= CORE_FOLDER:lower() then
                    -- story 57: Mod Manager applies the setting to this mod itself
                    if mk == "wait" then pl = fmt("waitingAsk")
                    else pl = fmt(mk == "block" and "turnedOffBlock" or "turnedOffAsk", shown(row.gameBuild or row.gameVersion or "-")) end
                elseif row.state ~= "off" and row.key ~= CORE_FOLDER:lower() then
                    if Status.usesCore(row) then pl = policyLine(ctx.policy and ctx.policy[row.key] or nil, fmt)
                    elseif not row.depsWrong then pl = fmt("policyNone") end -- a wrong-typed dependsOn says nothing either way
                end
                st.kinds[#st.kinds + 1] = "build"; st.tips.build = tip(pl and { b, pl } or { b }); st.lines[#st.lines + 1] = b
                if pl then st.lines[#st.lines + 1] = pl end
            end
            local d = depLines(row, byId, fmt)
            if #d > 0 then
                st.kinds[#st.kinds + 1] = "dep"; st.tips.dep = tip(d)
                for _, l in ipairs(d) do st.lines[#st.lines + 1] = l end
            end
            local r = {}
            local base = ctx.baseline and ctx.baseline[row.key]
            if base ~= nil and base ~= Status.isOn(row) then
                st.pending = Status.isOn(row) and "on" or "off"
                r[#r + 1] = fmt(st.pending == "on" and "turnsOn" or "turnsOff")
            end
            if ctx.settingsPending and ctx.settingsPending[row.key] then
                st.pending = st.pending or "setting"
                r[#r + 1] = fmt("settingRestart")
            end
            if #r > 0 then
                st.kinds[#st.kinds + 1] = "restart"; st.tips.restart = tip(r)
                for _, l in ipairs(r) do st.lines[#st.lines + 1] = l end
            end
            -- v2 story 6: the installed version is revoked (main.lua sets row.revoked from the verified catalog)
            if type(row.revoked) == "table" then
                local why = type(row.revoked.reason) == "string" and row.revoked.reason ~= "" and row.revoked.reason or fmt("noReason")
                local l = fmt("revokedTip", Status.cut((why:gsub("[%z\1-\31\127]", " ")), Status.MAX_TIP - 16))
                st.kinds[#st.kinds + 1] = "revoked"; st.tips.revoked = tip({ l }); st.lines[#st.lines + 1] = l
            end
        end
        out[row.key] = st
    end
    return out
end

-- The one-line log form: "<build,dep,restart | none> | <lines joined with ' / '>".
function Status.logText(st)
    local kinds = #st.kinds > 0 and table.concat(st.kinds, ",") or "none"
    return kinds .. " | " .. table.concat(st.lines, " / ")
end

function Status.dependents(rows, row)
    local names = {}
    if not row.id then return names end
    for _, r in ipairs(rows) do
        if r ~= row and r.folder and Status.isOn(r) then
            for _, d in ipairs(r.deps or {}) do
                if d.id == row.id then names[#names + 1] = r.name break end
            end
        end
    end
    return names
end

function Status.confirmNames(names, fmt)
    local shownNames = {}
    for i = 1, math.min(#names, Status.MAX_CONFIRM_NAMES) do shownNames[i] = shown(names[i]) end
    local text = table.concat(shownNames, ", ")
    if #names > Status.MAX_CONFIRM_NAMES then text = fmt("andMore", text, #names - Status.MAX_CONFIRM_NAMES) end
    return text
end

-- v2 story 23: the TURN OFF confirm's body.
function Status.needText(names, fmt)
    return fmt(#names == 1 and "needsIt" or "needIt", Status.confirmNames(names, fmt))
end

-- v2 story 29: a version text from mod.json or the catalog (untrusted) as the alert's table shows it: control
-- characters out, bytes that aren't UTF-8 as "?", at most max bytes (and "..."); nil when there's nothing to show.
Status.ALERT_VERSION = 12
Status.ALERT_BUILD = 10
local function alertValue(v, max)
    if type(v) ~= "string" then return nil end
    v = v:sub(1, 256):gsub("[%z\1-\31\127]", ""):gsub("\194[\128-\159]", "")
    if not utf8.len(v) then v = v:gsub("[\128-\255]", "?") end
    if v == "" then return nil end
    if #v > max then v = Status.cut(v, max) .. "..." end
    return v
end

function Status.alertContent(nucleusRow, running, catalogState)
    local row, run, cat = nucleusRow or {}, running or {}, catalogState or {}
    local have = { nucleus = alertValue(row.version, Status.ALERT_VERSION), game = alertValue(row.gameVersion, Status.ALERT_VERSION) }
    local need = { state = "unknown", game = alertValue(run.version, Status.ALERT_VERSION) }
    if have.game and have.game == need.game then
        have.build = alertValue(row.gameBuild, Status.ALERT_BUILD)
        need.build = alertValue(run.build, Status.ALERT_BUILD)
    end
    -- the catalog's answer: only a Nucleus of this game build (not an unverified one of another) newer than installed
    if cat.loaded and cat.build and SV.parse(row.version) then
        need.state = "none"
        for _, p in ipairs(cat.rows or {}) do
            local o = p.id == Inv.CORE_ID and not p.unverified and p.offered
            if o and SV.compare(o.version, row.version) == 1 then
                need.state, need.nucleus = "offered", alertValue(o.version, Status.ALERT_VERSION)
                break
            end
        end
    end
    return { outdated = need.state == "offered", have = have, need = need }
end

function Status.alertKey(nucleusRow, running)
    local r = running and (running.build or running.version) or "-"
    local key = "nucleus-build " .. tostring(nucleusRow.version or "-") .. " " .. tostring(r)
    return Status.cut((key:gsub("[^\32-\126]", "?")), 128)
end

return Status
