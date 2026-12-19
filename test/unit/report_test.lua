-- Unit tests for Scripts/report.lua (v2 story 18, SAVE PROBLEM REPORT): the scrubber (account name, profile path, Steam IDs,
-- IP addresses, other players' names), the caps (a line, a section, the file), the tails, the crash XML and the choice of
-- the newest crash, and the assembled report for each row of the story's edge-case matrix. Run from the repo root:
--   texlua test/unit/report_test.lua
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]test[/\\]unit[/\\][^/\\]+$") or "."
package.path = ROOT .. "/Scripts/?.lua;" .. ROOT .. "/test/unit/?.lua;" .. package.path
local R = require("report")

local passed, failed = 0, 0
local function ok(cond, name, detail)
    if cond then passed = passed + 1 else failed = failed + 1; io.stdout:write("FAIL " .. name .. (detail ~= nil and (" -- " .. tostring(detail)) or "") .. "\n") end
end
local function eq(got, want, name) ok(got == want, name, "got " .. tostring(got) .. ", want " .. tostring(want)) end
local function has(s, sub, name) ok(s:find(sub, 1, true) ~= nil, name, "missing " .. sub) end
local function lacks(s, sub, name) ok(s:lower():find(sub:lower(), 1, true) == nil, name, "found " .. sub) end

local ID = { user = "Zoltan", profile = "C:\\Users\\Zoltan", computer = "ZOLTAN-PC" }

-- ---------------------------------------------------------------- the scrubber
do
    local c = R.context(ID)
    eq(c:scrubLine("loaded C:\\Users\\Zoltan\\AppData\\Local\\NuclearNightmare\\Saved\\x.log"), "loaded %USERPROFILE%\\AppData\\Local\\NuclearNightmare\\Saved\\x.log", "profile path")
    eq(c:scrubLine("c:/users/zoltan/OneDrive/Desktop/f.txt"), "%USERPROFILE%/OneDrive/Desktop/f.txt", "profile path, forward slashes, any case")
    eq(c:scrubLine("C:\\\\Users\\\\Zoltan\\\\x"), "%USERPROFILE%\\\\x", "profile path, escaped backslashes")
    eq(c:scrubLine("D:\\Users\\Someone Else\\x"), "%USERPROFILE% Else\\x", "another account's profile path: the folder name up to a blank")
    eq(c:scrubLine("hello zoltan, this is ZOLTAN"), "hello %USERNAME%, this is %USERNAME%", "the account name, any case")
    eq(c:scrubLine("host ZOLTAN-PC up"), "host %USERNAME%-PC up", "the account name inside a machine name")
    eq(c:scrubLine("steam 76561198012345678 and 765611900000000011"), "steam [steamid] and 765611900000000011", "Steam ID: 17 digits only, not inside a longer run")
    eq(c:scrubLine("76561198012345678"), "[steamid]", "Steam ID alone")
    eq(c:scrubLine("from 192.168.1.20:7777 to 8.8.8.8."), "from [ip] to [ip].", "IPv4 with a port and at a sentence end")
    eq(c:scrubLine("version 1.2.3 and 300.1.1.1"), "version 1.2.3 and 300.1.1.1", "not an IP: three parts, an octet over 255")
    eq(c:scrubLine("peer fe80::1ff:fe23:4567:890a here"), "peer [ip] here", "IPv6")
    eq(c:scrubLine("time 06:05:36 and 10:11:12:123"), "time 06:05:36 and 10:11:12:123", "a clock is no address")
    eq(c:scrubLine("LogX: Foo::Bar called"), "LogX: Foo::Bar called", "C++ scope is no address")
    eq(c:scrubLine("a\rb\1c\td"), "ab c\td", "carriage returns dropped, controls as spaces, tab kept")
    local long = string.rep("x", 5000)
    local cut = c:scrubLine(long)
    ok(#cut <= R.LINE_MAX + 20 and cut:sub(-10) == "[line cut]", "a huge line is cut with a marker", #cut)
    -- the account name hidden past the cut is gone with it
    eq(c:scrubLine(string.rep("y", R.LINE_MAX) .. "Zoltan"):find("Zoltan"), nil, "a name past the cut is gone")
end
do -- a short account name matches whole words only; a profile path teaches the name
    local c = R.context({ user = "al", profile = "C:\\Users\\al" })
    eq(c:scrubLine("al said all is well"), "%USERNAME% said all is well", "a 2-letter name: whole words")
    local c2 = R.context({})
    c2:learn("opened D:\\Users\\Mallory\\x.txt")
    eq(c2:scrubLine("Mallory logged in"), "%USERNAME% logged in", "an account seen in a path is masked everywhere")
    eq(c2:scrubLine("C:\\Users\\Public\\x"), "%USERPROFILE%\\x", "any profile path")
end
do -- other players' names, from lobby and chat lines, the same number everywhere
    local text = table.concat({
        "LogNet: Join succeeded: Alice_99",
        "[Lobby] Bobby Tables has joined the crew...",
        "Chat: Carol: hello Alice_99",
        "[Chat] <Dave> hi",
        "PlayerState username=Erin Hill ping=30",
        "bobby tables was seen near the generator",
        "LogTemp: ordinary line mentioning Alice_99's score",
        "LogChat: Warning: nothing",
    }, "\n")
    local out = R.scrub(text, ID)
    for _, n in ipairs({ "Alice_99", "Bobby Tables", "Carol", "Dave", "Erin Hill" }) do lacks(out, n, "name gone: " .. n) end
    has(out, "player1", "player1")
    has(out, "player2", "player2")
    local first = out:match("([^\n]*)")
    eq(first, "LogNet: Join succeeded: player1", "the first name is player1")
    ok(out:find("hello player1", 1, true) ~= nil, "the same name keeps its number on another line")
    ok(out:find("ordinary line mentioning player1's score", 1, true) ~= nil, "a name is masked on lines with no lobby words too")
    has(out, "LogChat: Warning: nothing", "a stop word is no name")
    has(out, "ping=30", "the rest of the line stays")
    -- ordinary lines are not mistaken for names
    local plain = R.scrub("LogUObjectHash: name=BP_Thing_C player controller spawned\nLogTemp: Warning: x", ID)
    eq(plain, "LogUObjectHash: name=BP_Thing_C player controller spawned\nLogTemp: Warning: x", "an ordinary line is left alone")
end
do -- at most MAX_NAMES players; the file stays usable
    local ls = {}
    for i = 1, 200 do ls[#ls + 1] = ("[Lobby] Pilot%03d has joined the crew"):format(i) end
    local out = R.scrub(table.concat(ls, "\n"), ID)
    has(out, "player64", "64 players numbered")
    lacks(out, "player65", "no 65th")
    lacks(out, "Pilot001", "a name is gone")
end

do -- a secret split by the line cut is scrubbed before the cut
    local c = R.context(ID)
    local out = c:scrubLine(string.rep("y", R.LINE_MAX - 3) .. "10.20.30.40 and Zoltan")
    ok(not out:find("10.2", 1, true) and not out:lower():find("zol", 1, true), "cut: no fragment of an address or name at the cut", out:sub(-20))
    out = c:scrubLine(string.rep("y", R.LINE_MAX - 4) .. " 76561198012345678")
    ok(not out:find("7656", 1, true), "cut: no fragment of a Steam ID at the cut")
    ok(#out <= R.LINE_MAX + 12, "cut: still cut")
end
do -- one byte over the cap drops the partial first line and marks the cut
    local t, cut = R.tail("part-of-a-secret\nline2\nline3", 8)
    ok(cut and t == "line3", "tail: starts at a line start", t)
    t, cut = R.tail("0123456789\nabc\n", 4)
    ok(cut and t == "", "tail: a cap inside the last line leaves nothing, not a fragment", t)
end
-- ---------------------------------------------------------------- tails, heads, crash XML
do
    local t, cut = R.tail("a\nbb\nccc\ndddd", 9, nil)
    eq(t, "ccc\ndddd", "tail: from a line start")
    ok(cut, "tail: cut")
    t, cut = R.tail("a\nb\nc\nd\n", 100, 2)
    eq(t, "c\nd", "tail: last lines")
    ok(cut, "tail: cut by lines")
    t, cut = R.tail("short", 100, 10)
    eq(t, "short", "tail: short text whole")
    ok(not cut, "tail: not cut")
    eq((R.head("a\nbb\nccc\ndddd", 7)), "a\nbb", "head: to a line end")
    eq((R.head("a\nb\nc", 100, 2)), "a\nb", "head: first lines")
    eq((R.tail(nil, 5)), "", "tail: nil")
end
local function xml(time, msg, stack)
    return "<?xml?>\n<FGenericCrashContext>\n\t<RuntimeProperties>\n\t\t<ErrorMessage>" .. msg .. "</ErrorMessage>\n\t\t<CallStack>modlist\nmodlist2</CallStack>\n"
        .. (stack and ("\t\t<PCallStack>\n" .. stack .. "\n</PCallStack>\n") or "") .. "\t\t<TimeOfCrash>" .. time .. "</TimeOfCrash>\n\t</RuntimeProperties>\n</FGenericCrashContext>"
end
do
    local c = R.crashFromXml(xml("639326121787150000", "Fatal &lt;boom&gt; &amp; more\nline2", "frame1\nframe2"))
    eq(c.time, 639326121787150000, "crash: time")
    eq(c.message, "Fatal <boom> & more\nline2", "crash: message, entities decoded")
    eq(c.stack, "frame1\nframe2", "crash: the crash thread's stack, not the module list")
    c = R.crashFromXml(xml("5", "m", nil))
    eq(c.stack, "modlist\nmodlist2", "crash: the first call stack when there is no PCallStack")
    eq(R.crashFromXml("<nothing/>"), nil, "crash: no message or stack")
    eq(R.crashFromXml(nil), nil, "crash: nil")
    eq(R.crashFromXml("<ErrorMessage>x</ErrorMessage>").time, nil, "crash: no time")
    -- the greatest TimeOfCrash wins, whatever the modification times say
    local best = R.pickCrash({
        { name = "old", mtime = 300, xml = xml("100", "old", "s") },
        { name = "new", mtime = 100, xml = xml("200", "new", "s") },
        { name = "junk", mtime = 999, xml = "<x/>" },
    })
    eq(best.name, "new", "pickCrash: the greatest TimeOfCrash")
    best = R.pickCrash({
        { name = "a", mtime = 100, xml = "<ErrorMessage>a</ErrorMessage>" },
        { name = "b", mtime = 200, xml = "<ErrorMessage>b</ErrorMessage>" },
    })
    eq(best.name, "b", "pickCrash: no times, the newest mtime")
    best = R.pickCrash({
        { name = "a", mtime = 900, xml = "<ErrorMessage>a</ErrorMessage>" },
        { name = "b", mtime = 100, xml = xml("7", "b", "s") },
    })
    eq(best.name, "b", "pickCrash: one with a time beats one without")
    eq(R.pickCrash({}), nil, "pickCrash: empty")
    eq(R.pickCrash(nil), nil, "pickCrash: nil")
end
do
    ok(R.endedAbnormally("LogX: running\nLogY: more"), "abnormal: no exit line")
    ok(not R.endedAbnormally("LogPakFile: Destroying\nLogExit: Exiting.\nLog file closed"), "normal: the exit line")
    ok(not R.endedAbnormally(""), "empty: not judged abnormal")
    eq(R.fileName("20261219-120000"), "NN-problem-report-20261219-120000.txt", "file name")
    eq(R.fileName("../x"), "NN-problem-report-unknown.txt", "file name: only digits and dashes survive")
end

-- ---------------------------------------------------------------- the report (the matrix)
local MODS = { { id = "nuclearnightmare-community.nucleus", version = "0.57.0", state = "on" },
    { id = "nuclearnightmare-community.bunker", version = "1.0.0", state = "off", map = true },
    { name = "OnlyPak", state = "on" } }
local function input(extra)
    local i = { time = "2026-12-19 12:00:00", identity = ID, game = { version = "V8.3.8", build = "27470737" }, ue4ss = "v3.0.1 Beta #0 - Git SHA #83330635",
        nucleus = { coreVersion = "0.57.0", version = "0.57.0", devBuild = nil, madeFor = "V8.3.8 (27470737)", running = "V8.3.8 (27470737)", otherBuild = false },
        mods = MODS, ue4ssLog = { text = "[2026-12-19 11:59:00.1] [Nucleus] READY\n[2026-12-19 11:59:01.2] user C:\\Users\\Zoltan\\x connected from 10.0.0.5" },
        previous = { included = true, name = "NuclearNightmare-backup-2026.12.19-11.00.00.log", text = "LogA: x\nLogB: crashing" },
        crash = { name = "UECC-Windows-ABC_0000", message = "Assertion failed: x at C:\\Users\\Zoltan\\src.cpp", stack = "NuclearNightmare 0x1 + 2\nKERNEL32 0x3 + 4" } }
    for k, v in pairs(extra or {}) do i[k] = v end
    return i
end
do -- normal save: every section, scrubbed, the privacy statement at the top
    local t = R.build(input())
    for _, s in ipairs({ "NUCLEAR NIGHTMARE PROBLEM REPORT", "Report time: 2026-12-19 12:00:00", "== Game ==", "Game version: V8.3.8", "Game build: 27470737",
        "UE4SS: v3.0.1", "== Nucleus ==", "Core version (as loaded): 0.57.0", "Made for another game build: no", "== Installed mods (3) ==",
        "nuclearnightmare-community.bunker | 1.0.0 | off | map", "OnlyPak | - | on | no", "== UE4SS.log", "READY", "== Previous session ==",
        "NuclearNightmare-backup-2026.12.19-11.00.00.log", "LogB: crashing", "== Latest crash ==", "UECC-Windows-ABC_0000", "Assertion failed", "NuclearNightmare 0x1 + 2",
        "== End of report ==" }) do has(t, s, "section text: " .. s) end
    ok(t:find("PRIVACY", 1, true) < t:find("== Game ==", 1, true), "the privacy statement is above the first section")
    lacks(t, "Zoltan", "the account name appears nowhere")
    lacks(t, "10.0.0.5", "the IP address appears nowhere")
    has(t, "%USERPROFILE%", "the profile path is replaced")
    ok(#t <= R.MAX_FILE, "within 2 MB")
end
do -- no crash, no backup log
    local t = R.build(input({ previous = { included = false }, crash = {} }))
    has(t, "none: the last session ended normally", "no previous session: none")
    has(t, "none: no crash folder", "no crash: none")
end
do -- core.fs missing: those sections say why, the rest is written
    local t = R.build(input({ previous = { why = "core.fs is missing (an older Nucleus)" }, crash = { why = "core.fs is missing (an older Nucleus)" } }))
    has(t, "unavailable: core.fs is missing", "unavailable sections")
    has(t, "== Installed mods (3) ==", "the rest is there")
    has(t, "READY", "the UE4SS.log tail is there")
    local t2 = R.build(input({ ue4ssLog = { why = "UE4SS.log could not be read" } }))
    has(t2, "unavailable: UE4SS.log could not be read", "the UE4SS.log section says why")
end
do -- Nucleus missing; a dev build; bad input never raises
    has(R.build(input({ nucleus = { missing = true } })), "Nucleus is not installed", "no Nucleus")
    has(R.build(input({ nucleus = { devBuild = "true", version = "0.58.0" } })), "Dev build: true", "dev build")
    ok(type(R.build(nil)) == "string", "nil input still gives a report")
    ok(type(R.build({ mods = "x", nucleus = 5, game = 3, ue4ssLog = 4, previous = {}, crash = false })) == "string", "wrong types still give a report")
end
do -- hostile content: scrubbed, each part and the file capped
    local huge = string.rep("A", 4 * 1024 * 1024)
    local lines = {}
    for i = 1, 20000 do lines[#lines + 1] = ("line %d Zoltan 76561198012345678 192.168.0.%d C:\\Users\\Zoltan\\a"):format(i, i % 255) end
    local t = R.build(input({ ue4ssLog = { text = huge .. "\n" .. table.concat(lines, "\n") },
        previous = { included = true, name = "p.log", text = table.concat(lines, "\n") .. "\n" .. huge },
        crash = { name = "c", message = huge, stack = huge } }))
    ok(#t <= R.MAX_FILE, "hostile: at most 2 MB", #t)
    lacks(t, "Zoltan", "hostile: no account name")
    lacks(t, "76561198012345678", "hostile: no Steam ID")
    lacks(t, "192.168.0.", "hostile: no address")
    has(t, "cut:", "hostile: a cut marker")
    local small = R.build(input({ ue4ssLog = { text = string.rep("0123456789\n", 5000) } }), { maxBytes = 2000 })
    ok(#small <= 2000, "a small cap holds", #small)
    has(small, "report cut here", "the whole-file cut has its marker")
    local many = {}
    for i = 1, 3000 do many[i] = { id = "m" .. i, version = "1.0.0", state = "on" } end
    local t3 = R.build(input({ mods = many }))
    has(t3, "more mods left out", "a huge mod list is cut")
    has(t3, "== Installed mods (3000) ==", "the count is the real one")
end
do -- the names in the lobby lines are masked in the report, and the crash text is scrubbed too
    local t = R.build(input({ ue4ssLog = { text = "[Lobby] Quentin Q has joined the crew...\nChat: Rosa: hi" },
        crash = { name = "c", message = "player Quentin Q crashed", stack = "s" } }))
    lacks(t, "Quentin", "lobby name gone everywhere")
    lacks(t, "Rosa", "chat name gone")
end

io.stdout:write(("report_test: %d passed, %d failed\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
