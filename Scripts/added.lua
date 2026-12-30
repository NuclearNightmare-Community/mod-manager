-- Catalogs by URL (story 5): the added catalogs' session state and their jobs: list, installed, the refresh of each in
-- turn, preview, accept, remove, and the copy of a catalog's verified icon into this mod's folder. No UI here (main.lua
-- and manager.lua draw). Every core call is pcall'd. Everything a catalog supplies is untrusted: it is cleaned and cut
-- here; the only file name it decides is <key id>.png, after the id is checked to be 16 hex digits.
--
--   Added.new{ api = core.catalog, log, warnOnce, schedule = fn(ms, fn) -> bool, decode = Catalog.decode,
--              fs = fn() -> fs, paths, onChange = fn(), onRefused = fn(catalog, why) } -> added
--   added.supported          core has list, installed, preview, accept and remove
--   added.list               the added catalogs, in core's order: { id, name, owner, key, url, accepted, state, outcome,
--                            decoded, icon, newKey }  (state "unknown" | "checking" | "ok" | "unreachable" |
--                            "re-keyed" | "rejected"; newKey: a re-keyed catalog's new key as shown, or nil)
--   added:reload() -> ok     list() again (states and data of the ids still there are kept)
--   added:ensureList() -> ok  list() once, when no reload has worked yet
--   added:sources() -> <Catalogs.sources map> | false   installed(); the last good one when it fails, false before one
--   added:refreshAll(after[, only])  each accepted catalog (or the one id) refreshed in turn (one job at a time); after()
--                            once done
--   added:busy() -> boolean  a refresh chain, preview or accept runs
--   added:preview(url, done) done(info | nil, why)   info = { name, owner, key, url, count }
--   added:accept(done)       done(true) | done(false, why)   the last preview, accepted
--   added:dropPreview()
--   added:remove(id) -> true | false, why
--   why is core's reason or outcome, cut.
local Catalog = require("catalog")
local Cats = require("catalogs")

local Added = {}
Added.__index = Added

Added.POLL_MS = 250
Added.MAX_POLLS = 2400
Added.MAX_ICON_BYTES = 65536
Added.ICON_DIR = "catalog-icons"
Added.OFFICIAL_PICTURE = "img/tick.png" -- the official catalog's tile: no added catalog is drawn with it
Added.MAX_MESSAGE = 4096                -- core's re-keyed message, read for the new key

local PNG = "\137PNG\r\n\26\n"

local function first(v) return (tostring(v):match("^[^\n]*")) end
local function word(v) return Catalog.clean(first(v), 96) end

-- Core gives a changed key only inside its re-keyed message (native/src/catalog/{added,verify,fetch}.cpp): one of four
-- reasons in the brackets that end it, led by "endpoint <address>: ". The catalog's own name comes first in the message,
-- so only the end is read.
local KEY_FORMS = {
    "()signed by key id (%x+), which is not a trusted release or backup key%)$",
    "()revoked list signed by key id (%x+), which is not a trusted revoke key%)$",
    "()field catalog%.key: key id (%x+) is not the key that signed the index %(%x+%)%)$",
    "()field catalog%.key: key id (%x+) is not the pinned key %x+%)$",
}
-- The new key as shown (four groups of four), or nil: anything but exactly 16 hex digits that differ from the accepted.
local function newKey(message, accepted)
    if type(message) ~= "string" or #message > Added.MAX_MESSAGE then return nil end
    for _, form in ipairs(KEY_FORMS) do
        local at, id = message:match(form)
        local head = at and message:sub(1, at - 1)
        if head and (head:sub(-1) == "(" or head:match("%(endpoint https://%S+: $")) then
            if Cats.isId(id) and id:lower() ~= accepted:lower() then return Cats.keyText(id) end
            return nil
        end
    end
    return nil
end

function Added.new(o)
    local api = o.api
    local has = type(api) == "table"
    for _, k in ipairs({ "list", "installed", "preview", "accept", "remove", "refresh", "poll" }) do
        has = has and type(api[k]) == "function"
    end
    return setmetatable({ api = api, supported = has and true or false, log = o.log, warnOnce = o.warnOnce,
        schedule = o.schedule, decode = o.decode or Catalog.decode, fs = o.fs, onChange = o.onChange or function() end, onRefused = o.onRefused or function() end,
        list = {}, lastSources = false, chain = nil, job = nil, previewJob = nil }, Added)
end

function Added:find(id)
    for _, c in ipairs(self.list) do if c.id == id then return c end end
end

function Added:busy() return self.chain ~= nil or self.job ~= nil end

function Added:reload()
    if not self.supported then return false end
    local ok, rows, why = pcall(self.api.list)
    if not ok or type(rows) ~= "table" then
        self.warnOnce("catalog-list", "core.catalog.list failed: %s", word(ok and why or rows))
        return false
    end
    local out, seen = {}, {}
    for i, r in ipairs(rows) do
        if i > 64 or #out >= Cats.MAX_ADDED then break end
        if type(r) == "table" and r.official ~= true and Cats.isId(r.id) and not seen[r.id] then
            seen[r.id] = true
            local c = self:find(r.id) or { id = r.id, state = "unknown" }
            c.name = Catalog.clean(r.name, Catalog.MAX_NAME)
            if c.name:match("^%s*$") then c.name = r.id end
            c.owner = Catalog.clean(r.owner, Cats.MAX_OWNER)
            c.key = Cats.keyText(r.id)
            c.url = Catalog.clean(r.url, Cats.MAX_URL)
            c.accepted = type(r.accepted) == "string" and r.accepted:match("^%d%d%d%d%-%d%d%-%d%d") or nil
            out[#out + 1] = c
        end
    end
    self.list, self.loaded = out, true
    return true
end

function Added:ensureList() return self.loaded == true or self:reload() end

function Added:sources()
    if not self.supported then return {} end
    local ok, rows, why = pcall(self.api.installed)
    if ok and type(rows) == "table" then
        self.lastSources = Cats.sources(rows)
    else
        self.warnOnce("catalog-installed", "core.catalog.installed failed: %s; no updates for added catalogs' mods", word(ok and why or rows))
    end
    return self.lastSources
end

-- Polls job until it is done: done(result) | done(nil, reason).
function Added:await(job, done)
    local polls = 0
    local step
    local function later()
        if not self.schedule(Added.POLL_MS, step) then done(nil, "the game thread can't be scheduled") end
    end
    step = function()
        polls = polls + 1
        local ok, st, res = pcall(self.api.poll, job)
        if not ok then done(nil, "poll failed") return end
        if st == "done" and type(res) == "table" then done(res) return end
        if st == nil then done(nil, word(res)) return end
        if polls >= Added.MAX_POLLS then done(nil, "no answer in 10 minutes") return end
        later()
    end
    later()
end

-- ---------------------------------------------------------------- icons
function Added:iconPath(id)
    local file = Cats.iconFile(id)
    if not file or not self.fs then return nil end
    local fs, paths = self.fs()
    if not fs or not paths or type(paths.mods) ~= "string" then return nil end
    return fs, paths.mods .. "\\ModManager\\" .. Added.ICON_DIR .. "\\" .. file, Added.ICON_DIR .. "/" .. file
end

function Added:dropIcon(c)
    c.icon = nil
    local fs, path = self:iconPath(c.id)
    if not fs then return end
    local okE, there = pcall(fs.exists, path)
    if okE and there then pcall(fs.remove, path) end
end

-- The official catalog's picture as shipped with this mod, or nil.
local function officialPicture(fs, paths)
    local ok, bytes = pcall(fs.readFile, paths.mods .. "\\ModManager\\" .. Added.OFFICIAL_PICTURE:gsub("/", "\\"),
        Added.MAX_ICON_BYTES + 1)
    if ok and type(bytes) == "string" and #bytes <= Added.MAX_ICON_BYTES and bytes:sub(1, 8) == PNG then return bytes end
    return nil
end

-- The catalog's verified icon (a file under core's data folder) copied into this mod's folder, where core.ui.image
-- may draw it: at most MAX_ICON_BYTES, a PNG, named <key id>.png, and not the official catalog's own picture (when
-- that can't be read, no added icon is drawn). Any failure: the name alone, logged once.
function Added:copyIcon(c, source, problem)
    if type(source) ~= "string" then
        if problem ~= nil then self.warnOnce("catalog-icon:" .. c.id, "catalog %s: its icon was refused (%s)", c.id, word(problem)) end
        self:dropIcon(c)
        return
    end
    local fs, path, rel = self:iconPath(c.id)
    if not fs then return self:dropIcon(c) end
    local okR, bytes = pcall(fs.readFile, source, Added.MAX_ICON_BYTES + 1)
    if not okR or type(bytes) ~= "string" or #bytes > Added.MAX_ICON_BYTES or bytes:sub(1, 8) ~= PNG then
        self.warnOnce("catalog-icon:" .. c.id, "catalog %s: its icon file couldn't be read", c.id)
        return self:dropIcon(c)
    end
    local _, paths = self.fs()
    local official = officialPicture(fs, paths)
    if not official then
        self.warnOnce("catalog-icon-official", "%s couldn't be read: no added catalog's icon is drawn", Added.OFFICIAL_PICTURE)
        return self:dropIcon(c)
    end
    if bytes == official then
        self.warnOnce("catalog-icon-official:" .. c.id, "catalog %s: its icon is the official catalog's picture; not drawn", c.id)
        return self:dropIcon(c)
    end
    local okW, res = pcall(fs.writeFile, path, bytes)
    if not okW or not res then
        self.warnOnce("catalog-icon:" .. c.id, "catalog %s: its icon couldn't be copied", c.id)
        return self:dropIcon(c)
    end
    c.icon = rel
end

-- ---------------------------------------------------------------- refresh
-- One finished refresh of c (result nil: the poll gave up).
function Added:apply(c, res, reason)
    local outcome = res and Catalog.token(res.outcome) or "error"
    local payload = res and type(res.payload) == "table" and res.payload or nil
    local decoded = payload and self.decode(payload) or nil
    c.outcome = outcome
    c.newKey = outcome == "re-keyed" and newKey(res.message, c.id) or nil
    if outcome == "ok" then c.checkedAt = os.time() end
    if outcome == "ok" then
        c.state, c.decoded = decoded and "ok" or "rejected", decoded
    elseif outcome == "unreachable" or outcome == "error" then
        c.state, c.decoded = "unreachable", decoded -- the last verified copy, when core had one
    elseif outcome == "re-keyed" then
        c.state, c.decoded = "re-keyed", nil
    else
        c.state, c.decoded = "rejected", nil
    end
    if payload and (outcome == "ok" or outcome == "unreachable") then
        if type(payload.catalog_name) == "string" then
            local n = Catalog.clean(payload.catalog_name, Catalog.MAX_NAME)
            if not n:match("^%s*$") then c.name = n end
        end
        if type(payload.catalog_owner) == "string" then c.owner = Catalog.clean(payload.catalog_owner, Cats.MAX_OWNER) end
        if outcome == "ok" or payload.icon_file ~= nil then self:copyIcon(c, payload.icon_file, payload.icon_problem) end
    end
    local message = res and Catalog.clean(res.message, 200) or word(reason)
    self.log.info("CATALOG added %s outcome=%s state=%s packages=%d%s", c.id, outcome, c.state,
        c.decoded and type(c.decoded.index.packages) == "table" and #c.decoded.index.packages or 0,
        outcome ~= "ok" and (" (" .. message .. ")") or "")
end

function Added:refreshAll(after, only)
    if not self.supported then if after then after() end return end
    if self.chain then
        if after then table.insert(self.chain.after, after) end
        return
    end
    self:reload()
    local queue = {}
    for _, c in ipairs(self.list) do
        if only == nil or c.id == only then queue[#queue + 1] = c.id end
    end
    local chain = { queue = queue, after = { after }, tries = 0 }
    self.chain = chain
    local function finish()
        self.chain = nil
        for _, f in ipairs(chain.after) do f() end
    end
    local nextOne
    nextOne = function()
        if self.chain ~= chain then return end
        local id = table.remove(chain.queue, 1)
        local c = id and self:find(id)
        if id and not c then return nextOne() end
        if not c then return finish() end
        local ok, job, why = pcall(self.api.refresh, c.id)
        if ok and math.type(job) == "integer" then
            chain.tries = 0
            if c.state == "unknown" then c.state = "checking" end
            self.log.info("CATALOG refresh %s job=%d", c.id, job)
            self:await(job, function(res, reason)
                self:apply(c, res, reason)
                self.onChange()
                nextOne()
            end)
            return
        end
        if ok and why == "busy" and chain.tries < 20 then
            -- another job holds core's worker: the same one again shortly
            chain.tries = chain.tries + 1
            table.insert(chain.queue, 1, id)
            if self.schedule(Added.POLL_MS, nextOne) then return end
        end
        self.log.info("CATALOG refresh %s refused %s", c.id, word(ok and why or job))
        if c.state == "checking" then c.state = "unknown" end
        self.onRefused(c, word(ok and why or job))
        nextOne()
    end
    nextOne()
end

-- ---------------------------------------------------------------- add and remove
-- A job started by fn(): done(result) or done(nil, reason); refused at once: done(nil, reason).
function Added:start(fn, done)
    local ok, job, why = pcall(fn)
    if not ok or math.type(job) ~= "integer" then
        done(nil, word(ok and why or job))
        return
    end
    self.job = job
    self:await(job, function(res, reason)
        self.job = nil
        done(res, reason)
    end)
end

function Added:dropPreview() self.previewJob = nil end

function Added:preview(url, done)
    self.previewJob = nil
    if not self.supported or self:busy() then done(nil, "busy") return end
    local job
    self:start(function()
        local j, why = self.api.preview(url)
        job = j
        return j, why
    end, function(res, reason)
        if not res then done(nil, reason) return end
        local p = type(res.payload) == "table" and res.payload or nil
        if res.outcome ~= "ok" or not p or type(p.fingerprint) ~= "string" then
            self.log.info("CATALOG preview refused %s (%s)", Catalog.token(res.outcome), Catalog.clean(res.message, 200))
            done(nil, Catalog.token(res.outcome))
            return
        end
        self.previewJob = job
        local name, owner = Catalog.clean(p.name, Catalog.MAX_NAME), Catalog.clean(p.owner, Cats.MAX_OWNER)
        done({ name = name ~= "" and name or "-", owner = owner ~= "" and owner or "-", key = Cats.keyText(p.fingerprint),
            url = Catalog.clean(p.url, Cats.MAX_URL), count = math.type(p.packages) == "integer" and p.packages >= 0 and p.packages or 0 })
    end)
end

function Added:accept(done)
    local pj = self.previewJob
    if not pj then done(false, "no pending preview") return end
    if self:busy() then done(false, "busy") return end
    self.previewJob = nil
    self:start(function() return self.api.accept(pj) end, function(res, reason)
        if not res then done(false, reason) return end
        if res.outcome ~= "ok" then
            self.log.info("CATALOG accept refused %s (%s)", Catalog.token(res.outcome), Catalog.clean(res.message, 200))
            done(false, Catalog.token(res.outcome))
            return
        end
        self:reload()
        local p = type(res.payload) == "table" and res.payload or {}
        local c = Cats.isId(p.catalog_id) and self:find(p.catalog_id) or nil
        if c then self:apply(c, res) end
        self.log.info("CATALOG accept ok %s", c and c.id or "-")
        done(true, c and c.id or nil)
    end)
end

function Added:remove(id)
    if not self.supported then return false, "not added" end
    local c = self:find(id)
    if not c then return false, "not added" end
    local ok, r, why = pcall(self.api.remove, id)
    if not ok or r ~= true then
        local reason = word(ok and why or r)
        self.log.info("CATALOG remove %s refused %s", c.id, reason)
        return false, reason
    end
    self:dropIcon(c)
    self.log.info("CATALOG remove ok %s", c.id)
    self:reload()
    return true
end

return Added
