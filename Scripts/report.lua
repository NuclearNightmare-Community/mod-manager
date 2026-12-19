-- Mod Manager v2 story 18 (finishes story 15): SAVE PROBLEM REPORT. The pure part: the privacy scrubber, the section caps and
-- the assembly of one plain-text report. No game, no file system and no core here: main.lua gathers the raw texts (the
-- logs' tails, the crash folder's XML, the installed mods) and writes the result; every test drives this module alone.
--
--   Report.context(identity) -> ctx          identity = { user, profile, computer } (the Windows account, from the
--                                            environment); every field optional
--   ctx:learn(text)                          reads the names in lobby / chat lines and the account names in profile paths
--   ctx:scrubLine(line) -> line              cut to LINE_MAX, control characters as spaces, then
--   ctx:scrub(text) -> text                  every line scrubbed: the profile path and user name -> %USERPROFILE% /
--                                            %USERNAME% / %COMPUTERNAME%, Steam IDs -> [steamid], IP addresses -> [ip],
--                                            other players' names (lobby / chat lines) -> player1, player2, ...
--   Report.scrub(text, identity) -> text     the two in one call
--   Report.tail(text, maxBytes, maxLines) -> text, cut      the end of a text, from a line start
--   Report.head(text, maxBytes, maxLines) -> text, cut      the start of a text, to a line end
--   Report.crashFromXml(xml) -> { time, message, stack }    a CrashContext.runtime-xml (never a .dmp)
--   Report.pickCrash(list) -> entry | nil    list of { name, mtime, xml }: the greatest TimeOfCrash, else the newest mtime
--   Report.endedAbnormally(tail) -> boolean  a previous session's log that lacks the engine's "LogExit: Exiting." line
--   Report.fileName(stamp) -> "NN-problem-report-<stamp>.txt"
--   Report.build(input [, opts]) -> text     the report; at most opts.maxBytes (default MAX_FILE) bytes
--
-- Everything read from a file is untrusted text: it is only cut, scrubbed and copied. Nothing here loads it, runs it or
-- turns it into a path.
local R = {}

R.MAX_FILE = 2 * 1024 * 1024  -- the whole file
R.LINE_MAX = 1500             -- one line, then "[line cut]"
R.SCRUB_MAX = 65536          -- a line is scrubbed up to here, then cut to LINE_MAX
R.MAX_NAMES = 64              -- other players' names remembered
R.MAX_NAME = 32
R.CAP_LOG = 512 * 1024        -- the UE4SS.log tail and the previous session's tail
R.CAP_LOG_LINES = 6000
R.CAP_MESSAGE = 8 * 1024
R.CAP_STACK = 64 * 1024
R.CAP_MODS = 128 * 1024
R.MAX_MODS = 1024
R.MAX_FIELD = 200

local LINE_CUT = " [line cut]"

-- ---------------------------------------------------------------- tails and heads

local function lines(text)
    local out = {}
    for l in (text .. "\n"):gmatch("([^\n]*)\n") do out[#out + 1] = l end
    if out[#out] == "" then out[#out] = nil end
    return out
end

function R.tail(text, maxBytes, maxLines)
    if type(text) ~= "string" then return "", false end
    local cut = false
    if #text > maxBytes then
        text = text:sub(#text - maxBytes + 1)
        local nl = text:find("\n", 1, true)
        text = nl and text:sub(nl + 1) or ""
        cut = true
    end
    if maxLines then
        local ls = lines(text)
        if #ls > maxLines then
            local keep = {}
            for i = #ls - maxLines + 1, #ls do keep[#keep + 1] = ls[i] end
            text = table.concat(keep, "\n")
            cut = true
        end
    end
    return text, cut
end

function R.head(text, maxBytes, maxLines)
    if type(text) ~= "string" then return "", false end
    local cut = false
    if #text > maxBytes then
        text = text:sub(1, maxBytes)
        local nl = text:match("^.*()\n")
        text = nl and text:sub(1, nl - 1) or text
        cut = true
    end
    if maxLines then
        local ls = lines(text)
        if #ls > maxLines then
            local keep = {}
            for i = 1, maxLines do keep[i] = ls[i] end
            text = table.concat(keep, "\n")
            cut = true
        end
    end
    return text, cut
end

-- ---------------------------------------------------------------- the scrubber

-- Words that are never a player's name (a lobby line like "Player: unknown" or "Name: true").
local STOP = {}
for w in ("user username userprofile computername name player players host server none unknown null nil true false you someone "
    .. "steamid ip warning error info display log verbose lobby chat session message ok fail failed the and for with from has "
    .. "joined left"):gmatch("%S+") do STOP[w] = true end

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- Plain, case-insensitive replacement of name (lower case). word: only whole words (a letter, digit or _ on neither side).
local function replaceName(line, low, name, repl, word)
    local s0 = low:find(name, 1, true)
    if not s0 then return line, low end
    local out, pos = {}, 1
    local changed = false
    local init = s0
    while init do
        local s, e = low:find(name, init, true)
        if not s then break end
        local okB = true
        if word then
            local b, a = line:sub(s - 1, s - 1), line:sub(e + 1, e + 1)
            okB = not b:match("[%w_]") and not a:match("[%w_]")
        end
        if okB then
            out[#out + 1] = line:sub(pos, s - 1)
            out[#out + 1] = repl
            pos = e + 1
            changed = true
        end
        init = e + 1
    end
    if not changed then return line, low end
    out[#out + 1] = line:sub(pos)
    local res = table.concat(out)
    return res, res:lower()
end

local PROFILE_WORDS = { public = true, default = true, ["default user"] = true, ["all users"] = true, ["%userprofile%"] = true }

local Ctx = {}
Ctx.__index = Ctx

function R.context(id)
    id = type(id) == "table" and id or {}
    local c = setmetatable({ users = {}, userSet = {}, players = {}, playerOrder = {}, profiles = {}, computer = nil }, Ctx)
    local function addUser(n)
        if type(n) ~= "string" then return end
        n = trim(n)
        if #n >= 2 and #n <= 64 and not c.userSet[n:lower()] and not PROFILE_WORDS[n:lower()] and #c.users < 16 then
            c.userSet[n:lower()] = true
            c.users[#c.users + 1] = n:lower()
        end
    end
    c.addUser = addUser
    addUser(id.user)
    if type(id.profile) == "string" and #id.profile >= 3 and #id.profile <= 260 then
        local p = id.profile:gsub("/", "\\"):gsub("\\+$", ""):lower()
        c.profiles[#c.profiles + 1] = p
        c.profiles[#c.profiles + 1] = (p:gsub("\\", "/"))
        c.profiles[#c.profiles + 1] = (p:gsub("\\", "\\\\"))
        local last = p:match("([^\\]+)$")
        addUser(last)
    end
    if type(id.computer) == "string" and #id.computer >= 3 and #id.computer <= 64 then c.computer = id.computer:lower() end
    return c
end

local function addPlayer(c, name)
    if type(name) ~= "string" then return end
    name = trim(name):gsub("^[%[<\"']+", ""):gsub("[%]>\"']+$", "")
    name = trim(name)
    if #name < 3 or #name > R.MAX_NAME then return end
    local low = name:lower()
    if STOP[low] or c.players[low] or #c.playerOrder >= R.MAX_NAMES then return end
    if low:match("^[%d%.%-:_ ]+$") then return end -- numbers and punctuation only
    if c.userSet[low] then return end
    c.playerOrder[#c.playerOrder + 1] = low
    c.players[low] = "player" .. #c.playerOrder
end

local KEYS = { "username", "playername", "player name", "user name", "sender", "nickname", "persona" }
local ENDERS = { "has", "joined", "left", "is", "was", "said", "says", "connected", "disconnected", "logged" }
local LOBBY = { "chat", "lobby", "joined", "join succeeded", "has left", "left the", "login", "logout", "welcome", "crew", "kick", "disconnect",
    "username", "playername", "player name", "user name", "nickname", "persona", "sender", "party" }

local function lobbyish(low)
    for _, k in ipairs(LOBBY) do if low:find(k, 1, true) then return true end end
    return false
end

local function valueAt(line, from)
    local v = line:sub(from):gsub("^[\"']", "")
    v = v:match("^([^\"',;|%)%]}<>]*)") or ""
    local mid = v:match("^(.-)%s+[%w_]+=")
    if mid then v = mid end
    local lowV = v:lower()
    for _, w in ipairs(ENDERS) do
        local p = lowV:find("%s" .. w .. "%f[%W]")
        if p then v = v:sub(1, p - 1); lowV = v:lower() end
    end
    return trim(v)
end

function Ctx:learnLine(line)
    if #line > R.SCRUB_MAX then line = line:sub(1, R.SCRUB_MAX) end
    local low = line:lower()
    -- account names in profile paths
    if low:find("users", 1, true) then
        for name in line:gmatch("%a:[\\/]+[Uu][Ss][Ee][Rr][Ss][\\/]+([^\\/\"'<>|:*?%s]+)") do self.addUser(name) end
    end
    if not lobbyish(low) then return end
    -- key = value
    for _, key in ipairs(KEYS) do
        local init = 1
        while true do
            local s, e = low:find("%f[%w]" .. key .. "%f[%W]%s*[=:]%s*", init)
            if not s then break end
            addPlayer(self, valueAt(line, e + 1))
            init = e + 1
        end
    end
    -- "<name> has joined", "<name> left the crew", "Join succeeded: <name>"
    for _, phrase in ipairs({ " has joined", " has left", " joined the ", " left the ", " joined$", " left$", " disconnected" }) do
        local s = low:find(phrase)
        if s then
            local name = line:sub(1, s - 1):match("([^%]:>]+)$")
            if name then addPlayer(self, name) end
        end
    end
    local js = low:match("join succeeded:%s*(.+)$")
    if js then addPlayer(self, valueAt(line:sub(#line - #js + 1), 1)) end
    -- chat lines: <name> text, Chat: name: text, chat from name: text
    local cs, ce = low:find("chat", 1, true)
    if cs then
        for name in line:gmatch("<([^<>]+)>") do addPlayer(self, name) end
        local rest = line:sub(ce + 1)
        addPlayer(self, rest:match("^[^:]*:%s*([^:]+):%s"))
        addPlayer(self, rest:match("^%]?%s*([^:%]]+):%s"))
        addPlayer(self, rest:match("%f[%w][Ff]rom%s+([^:,;%(%)]+)[:,;%(]"))
    end
end

function Ctx:learn(text)
    if type(text) ~= "string" then return end
    for l in (text .. "\n"):gmatch("([^\n]*)\n") do self:learnLine(l) end
end

local function ipOk(a, b, c, d) return tonumber(a) <= 255 and tonumber(b) <= 255 and tonumber(c) <= 255 and tonumber(d) <= 255 end

local function v6(tok)
    if not tok:match("^[%x:]+$") or not tok:find(":", 1, true) then return false end
    local _, colons = tok:gsub(":", "")
    if colons >= 4 then return true end
    return tok:find("::", 1, true) ~= nil and colons >= 2 and tok:find("%d") ~= nil and #tok >= 4
        and not tok:find("%x%x%x%x%x") and tok:match("^[%x:]+$") ~= nil and not tok:match("^:+$")
end

function Ctx:scrubLine(line)
    if #line > R.SCRUB_MAX then line = line:sub(1, R.SCRUB_MAX) end
    line = line:gsub("%c", function(ch) if ch == "\t" then return ch end return ch == "\r" and "" or " " end)
    local low = line:lower()
    -- the profile path and the account name
    for _, p in ipairs(self.profiles) do
        if low:find(p, 1, true) then line, low = replaceName(line, low, p, "%USERPROFILE%", false) end
    end
    if low:find("users", 1, true) then
        line = line:gsub("%a:[\\/]+[Uu][Ss][Ee][Rr][Ss][\\/]+[^\\/\"'<>|:*?%s]+", function() return "%USERPROFILE%" end)
        low = line:lower()
    end
    for _, u in ipairs(self.users) do
        if low:find(u, 1, true) then
            line, low = replaceName(line, low, u, "%USERNAME%", #u < 4)
        end
    end
    if self.computer and low:find(self.computer, 1, true) then line, low = replaceName(line, low, self.computer, "%COMPUTERNAME%", true) end
    -- other players' names, longest first
    if #self.playerOrder > 0 then
        local names = {}
        for _, n in ipairs(self.playerOrder) do if low:find(n, 1, true) then names[#names + 1] = n end end
        table.sort(names, function(a, b) if #a ~= #b then return #a > #b end return a < b end)
        for _, n in ipairs(names) do line, low = replaceName(line, low, n, self.players[n], true) end
    end
    -- addresses
    if low:find("%d%.%d+%.%d+%.%d") then
        line = line:gsub("%f[%d](%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)%f[%D]", function(a, b, c, d)
            if ipOk(a, b, c, d) then return "[ip]" end
        end)
        line = line:gsub("%[ip%]:%d+", "[ip]")
    end
    if line:find(":.*:") then
        line = line:gsub("[%w:]+", function(tok) if v6(tok) then return "[ip]" end end)
    end
    -- Steam IDs
    if line:find("7656119", 1, true) then
        line = line:gsub("%f[%d]7656119%d%d%d%d%d%d%d%d%d%d%f[%D]", "[steamid]")
    end
    -- the whole line is scrubbed first, then cut: a secret split at the cut can not survive it
    if #line > R.LINE_MAX then line = line:sub(1, R.LINE_MAX) .. LINE_CUT end
    return line
end

function Ctx:scrub(text)
    if type(text) ~= "string" then return "" end
    local out = {}
    for l in (text .. "\n"):gmatch("([^\n]*)\n") do out[#out + 1] = self:scrubLine(l) end
    if out[#out] == "" then out[#out] = nil end
    return table.concat(out, "\n")
end

function R.scrub(text, identity)
    local c = R.context(identity)
    c:learn(text)
    return c:scrub(text)
end

-- ---------------------------------------------------------------- the crash folder

local ENTITIES = { lt = "<", gt = ">", amp = "&", quot = '"', apos = "'" }
local function unxml(s)
    s = s:gsub("<!%[CDATA%[(.-)%]%]>", "%1")
    return (s:gsub("&(#?%w+);", function(e)
        if ENTITIES[e] then return ENTITIES[e] end
        local n = e:match("^#(%d+)$") or (e:match("^#x(%x+)$") and tonumber(e:match("^#x(%x+)$"), 16))
        n = tonumber(n)
        if n and n < 128 then return string.char(n) end
        return " "
    end))
end

function R.crashFromXml(xml)
    if type(xml) ~= "string" then return nil end
    local time = xml:match("<TimeOfCrash>%s*(%d+)%s*</TimeOfCrash>")
    local msg = xml:match("<ErrorMessage>(.-)</ErrorMessage>")
    local stack = xml:match("<PCallStack>(.-)</PCallStack>") or xml:match("<CallStack>(.-)</CallStack>")
    if not (msg or stack) then return nil end
    return { time = time and #time <= 19 and math.tointeger(tonumber(time)) or nil, message = msg and trim(unxml(msg)) or nil,
        stack = stack and trim(unxml(stack)) or nil }
end

-- list of { name, mtime, xml }; the entry with the greatest TimeOfCrash, else (no time anywhere, or a tie) the newest mtime.
function R.pickCrash(list)
    local best, bestTime, bestM
    for _, e in ipairs(list or {}) do
        local c = type(e.xml) == "string" and R.crashFromXml(e.xml) or nil
        if c then
            local t, m = c.time, math.type(e.mtime) == "integer" and e.mtime or 0
            local better
            if best == nil then better = true
            elseif t and bestTime then better = t > bestTime or (t == bestTime and m > bestM)
            elseif t and not bestTime then better = true
            elseif bestTime and not t then better = false
            else better = m > bestM end
            if better then best, bestTime, bestM = { name = e.name, mtime = e.mtime, message = c.message, stack = c.stack, time = t }, t, m end
        end
    end
    return best
end

function R.endedAbnormally(tail)
    if type(tail) ~= "string" or tail == "" then return false end
    return not tail:find("LogExit: Exiting.", 1, true)
end

function R.fileName(stamp)
    stamp = tostring(stamp or ""):gsub("[^%d%-]", "")
    if stamp == "" then stamp = "unknown" end
    return "NN-problem-report-" .. stamp .. ".txt"
end

-- ---------------------------------------------------------------- the report

local function clip(s, n)
    s = tostring(s == nil and "-" or s)
    s = s:gsub("%c", " ")
    if #s > n then s = s:sub(1, n) .. "..." end
    return s
end

function R.build(inp, opts)
    inp = type(inp) == "table" and inp or {}
    opts = type(opts) == "table" and opts or {}
    local maxBytes = math.tointeger(opts.maxBytes) or R.MAX_FILE
    if maxBytes > R.MAX_FILE then maxBytes = R.MAX_FILE end
    local ctx = R.context(inp.identity)
    local function sect(x) return type(x) == "table" and x or {} end
    local ue, prev, crash = sect(inp.ue4ssLog), sect(inp.previous), sect(inp.crash)

    -- names first: every text is read before any is written, so player1 is the same person everywhere
    ctx:learn(ue.text)
    ctx:learn(prev.text)
    ctx:learn(crash.message)
    ctx:learn(crash.stack)

    local out = {}
    local function add(s) out[#out + 1] = s end
    local function field(label, v) add(label .. ": " .. ctx:scrubLine(clip(v, R.MAX_FIELD))) end
    local function body(text, cap, fromEnd, maxLines)
        local t, cut = (fromEnd and R.tail or R.head)(text or "", cap, maxLines)
        local s = ctx:scrub(t)
        if cut then
            local m = "[... cut: " .. (fromEnd and "the start" or "the end") .. " of this part was left out ...]"
            s = fromEnd and (m .. "\n" .. s) or (s .. "\n" .. m)
        end
        add(s)
    end

    add("NUCLEAR NIGHTMARE PROBLEM REPORT")
    field("Report time", inp.time or "unknown")
    add("")
    add("PRIVACY: this file was made on your PC and cleaned before it was written. Your Windows user name and profile folder are")
    add("shown as %USERPROFILE% (or %USERNAME%), Steam IDs are shown as [steamid], IP addresses as [ip], and the names of other")
    add("players in lobby and chat lines as player1, player2 and so on. The cleaning looks for known patterns: read the file once")
    add("before you share it, and cut anything you don't want to send.")
    add("")
    add("== Game ==")
    local g = sect(inp.game)
    field("Game version", g.version or "unknown")
    field("Game build", g.build or "unknown")
    field("UE4SS", inp.ue4ss or "unknown")
    add("")
    add("== Nucleus ==")
    local n = sect(inp.nucleus)
    if n.missing then
        add("Nucleus is not installed (no folder found).")
    else
        field("Core version (as loaded)", n.coreVersion or "unknown")
        field("Installed version", n.version or "unknown")
        field("Dev build", n.devBuild or "no")
        field("Made for", n.madeFor or "unknown")
        field("Running", n.running or "unknown")
        field("Unverified game builds (mod.json game.unverified)", n.unverified or "unknown")
        field("Made for another game build", n.otherBuild == nil and "unknown" or (n.otherBuild and "yes" or "no"))
    end
    add("")
    local mods = type(inp.mods) == "table" and inp.mods or {}
    add("== Installed mods (" .. #mods .. ") ==")
    add("id | version | on/off | map")
    do
        local rows, bytes = {}, 0
        for i, m in ipairs(mods) do
            if i > R.MAX_MODS or bytes > R.CAP_MODS then rows[#rows + 1] = "[... " .. (#mods - i + 1) .. " more mods left out ...]" break end
            local line = ctx:scrubLine(clip(m.id or m.name or "?", 128)) .. " | " .. ctx:scrubLine(clip(m.version or "-", 64)) .. " | "
                .. ctx:scrubLine(clip(m.state or "?", 16)) .. " | " .. (m.map and "map" or "no")
            rows[#rows + 1] = line
            bytes = bytes + #line + 1
        end
        add(table.concat(rows, "\n"))
    end
    add("")
    add("== UE4SS.log (end of the current session) ==")
    if type(ue.text) == "string" then
        if ue.text == "" then add("(empty)") else body(ue.text, R.CAP_LOG, true, R.CAP_LOG_LINES) end
    else
        add("unavailable: " .. ctx:scrubLine(clip(ue.why or "not read", R.MAX_FIELD)))
    end
    add("")
    add("== Previous session ==")
    if prev.included and type(prev.text) == "string" then
        field("Log", prev.name or "?")
        body(prev.text, R.CAP_LOG, true, R.CAP_LOG_LINES)
    elseif prev.unavailable or prev.why then
        add("unavailable: " .. ctx:scrubLine(clip(prev.why or "not read", R.MAX_FIELD)))
    else
        add("none: the last session ended normally, or there is no earlier log")
    end
    add("")
    add("== Latest crash ==")
    if crash.message or crash.stack then
        field("Crash folder", crash.name or "?")
        add("Message:")
        body(crash.message or "(none)", R.CAP_MESSAGE, false)
        add("Call stack:")
        body(crash.stack or "(none)", R.CAP_STACK, false)
    elseif crash.why then
        add("unavailable: " .. ctx:scrubLine(clip(crash.why, R.MAX_FIELD)))
    else
        add("none: no crash folder")
    end
    add("")
    add("== End of report ==")

    local text = table.concat(out, "\n") .. "\n"
    if #text > maxBytes then
        local marker = "\n[... report cut here: the file is limited to " .. maxBytes .. " bytes ...]\n"
        if #marker >= maxBytes then return text:sub(1, maxBytes) end
        text = text:sub(1, maxBytes - #marker) .. marker
    end
    return text
end

return R
