-- Unit tests for Scripts/strings.lua: the tables and the picker (core's rule: exact tag, then the prefix before "-",
-- then en, case-insensitive). Run from the repo root:  texlua test/unit/strings_test.lua
local ROOT = (arg and arg[0] or ""):match("^(.*)[/\\]test[/\\]unit[/\\][^/\\]+$") or "."
package.path = ROOT .. "/Scripts/?.lua;" .. package.path
local S = require("strings")

local passed, failed = 0, 0
local function ok(cond, name, detail)
    if cond then passed = passed + 1 else failed = failed + 1; io.stdout:write("FAIL " .. name .. (detail ~= nil and (" -- " .. tostring(detail)) or "") .. "\n") end
end
local function eq(got, want, name) ok(got == want, name, "got " .. tostring(got) .. ", want " .. tostring(want)) end

-- English: every string the spec names, spelled by the capitalization rule (below).
local want = { manage = "MANAGE MODS", title = "Mod Manager", version = "Version", on = "On", off = "Off",
    configure = "CONFIGURE", nucleus = "Nucleus", gameBuild = "Game Build", unmanaged = "Unmanaged", unknown = "-",
    -- story 6
    pakFixed = "Blueprint mods can't be switched from the game yet",
    madeFor = "Made for game %s (build %s). This game: %s (build %s).",
    policyOptedIn = "It runs: its author expects it to keep working on other game versions.",
    policyAllow = "It runs: Nucleus's setting runs mods on unverified game versions.",
    policyAnswered = "It runs: you chose RUN IT for this game version.",
    policyBlock = "Held back: Nucleus's setting runs only verified mods. Change it on Nucleus's page.",
    policyOff = "Held back: you chose KEEP IT OFF for this game version.",
    policyAsk = "Waiting for your answer: Nucleus asks on the title menu.",
    policyNone = "Runs regardless: this mod doesn't use Nucleus, so the setting doesn't apply.",
    turnedOffBlock = "Turned off: made for %s, setting Block.",
    turnedOffAsk = "Turned off: made for %s, you chose KEEP IT OFF.",
    waitingAsk = "Waiting for your answer: Mod Manager asks when it opens.",
    runAnyway = "RUN ANYWAY", runIt = "RUN IT", keepOff = "KEEP IT OFF",
    forgetAnswer = "FORGET MY ANSWER", forget = "FORGET", forgetTitle = "Forget your answer for %s?", forgetText = "You are asked about it again.",
    forgotten = "Forgot your answer for %s: you are asked again", couldNotForget = "Could not forget the answer",
    askText = "%s was made for %s. You are running %s. Nobody has verified it on this game, so it may not work.\n\nRun it anyway? Your answer is kept for this game version.",
    needsMissing = "Needs %s", needsOff = "Needs %s", needsVersion = "Needs %s",
    turnsOn = "Turns on after a restart", turnsOff = "Turns off after a restart", settingRestart = "A setting applies after a restart",
    confirmTitle = "Turn off %s?", needsIt = "%s needs it.", needIt = "%s need it.", andMore = "%s and %d more", turnOff = "TURN OFF",
    couldNotSave = "Could not save the change", banner = "Changes apply after a restart.",
    bannerQuit = "Changes apply after a restart. Quit from the game's menu, then start the game again.",
    alertOutdated = "Nucleus is out of date", alertNotReady = "Nucleus isn't ready for this game version",
    alertHave = "Installed", alertNeed = "Needed", alertNucleus = "Nucleus", alertGame = "Made for game",
    alertNotOut = "Not out yet", alertUnknown = "Unknown", alertUpdate = "Some mods may not work until you update Nucleus.",
    alertWait = "Some mods may not work until Nucleus is updated.", alertOkay = "OKAY",
    gameAt = "%s (build %s)", appliesAfterRestart = "Applies after a restart", lobbyOnly = "Can only be changed in a lobby",
    setBy = "Set by %s", notSaved = "Not saved (%s)", noSettings = "No settings",
    -- story 8
    restart = "RESTART NOW", cantRestart = "Can't restart: quit from the game's menu and start the game again.",
    -- v2 story 3
    applied = "The staged change was applied.",
    applyFailed = "A staged change could not be applied (%s). It is tried again at the next restart.",
    applyDropped = "A staged change could not be applied and was dropped.",
    -- story 12
    scopeLabel = "Runs On",
    scopeHost = "Host Only", scopeHostMeans = "Only the host needs it; players who join don't",
    scopeClient = "Just You", scopeClientMeans = "Works on its own, whether you host or join",
    scopeHostPlus = "Host, Players Optional", scopeHostPlusMeans = "The host needs it; players who have it get more",
    scopeBoth = "Host and Players", scopeBothMeans = "The host and every player need it",
    scopeUnknown = "Unknown", scopeUnknownMeans = "This mod doesn't say where it runs",
    -- v2 story 4: Browse and Details
    searchHint = "Type to search",
    searchTip = "Words in the name or description", category = "Category", scopeFilter = "Scope", forFilter = "For",
    all = "All",
    forGame = "This Game", forReady = "Ready to Run", forAll = "All Builds",
    stInstalled = "Installed", stConflict = "Conflict", stAvailable = "Not installed",
    stOtherBuild = "Other build", needsCore = "Needs Nucleus %s", details = "DETAILS", refresh = "REFRESH",
    saveReport = "SAVE PROBLEM REPORT", reportHint = "SAVE REPORT", reportSaved = "Drag this file into Discord: %s",
    reportFailed = "Could not save the report (%s)",
    catalogUpdated = "Catalog updated %s", revocationsChecked = "Revocations checked %s",
    justNow = "just now", hoursAgo = "%d hours ago", daysAgo = "%d days ago", offline = "Offline: saved catalog",
    checking = "Checking catalog...", unavailable = "Catalog unavailable. Check your connection and press REFRESH.",
    refused = "Catalog refused (%s)", tooNew = "Catalog needs a newer Mod Manager", catalogError = "Catalog error",
    busy = "Catalog busy", buildUnknown = "Game build unknown", noMatch = "No mods match",
    needsNone = "Nothing else", andMoreNeeds = "And %d more",

    ["cat.gameplay"] = "Gameplay", ["cat.content"] = "Content", ["cat.visuals"] = "Visuals", ["cat.audio"] = "Audio",
    ["cat.ui"] = "User Interface", ["cat.qol"] = "Quality of Life", ["cat.tools"] = "Utilities & Tools",
    ["cat.library"] = "Libraries & Frameworks", ["cat.performance"] = "Performance & Optimization",
    ["cat.multiplayer"] = "Multiplayer & Networking", ["cat.localization"] = "Localization", ["cat.overhaul"] = "Overhauls",
    ["cat.bug-fixes"] = "Bug Fixes", ["cat.maps"] = "Maps",
    -- v2 story 5: INSTALL
    install = "INSTALL", pendingRestart = "Pending restart", installTitle = "Install %s %s?", alsoInstalls = "Also installs:",
    alsoNew = "%s %s (new)", alsoUpdate = "%s %s (update from %s)", alsoMore = "And %d more", downloadSize = "Download %s",
    sizeKB = "%d KB", sizeMB = "%s MB", downloading = "Downloading %s...", installsOnRestart = "%s installs when the game restarts",
    installRefused = "Install refused (%s)", installFailed = "Install failed", cantInstallNeeds = "Can't install: %s needs %s %s",
    cantInstall = "Can't install %s (%s)",
    -- v2 story 6: UPDATE, revocations, UNINSTALL
    update = "UPDATE", updateTitle = "Update %s %s → %s?", updatesOnRestart = "%s updates when the game restarts",
    updateRefused = "Update refused (%s)", updateFailed = "Update failed", cantUpdateNeeds = "Can't update: %s needs %s %s",
    cantUpdate = "Can't update %s (%s)", stRevoked = "Revoked", revokedTip = "Revoked: %s",
    review = "REVIEW",
    oneRevoked = "%s %s was revoked", manyRevoked = "%d installed mods were revoked", revokedTitle = "Revoked Mods",
    updateTo = "UPDATE TO %s", noReason = "No reason given", uninstall = "UNINSTALL", uninstallTitle = "Uninstall %s %s?",
    uninstallLine = "Removes its files and its mods.txt line.", cantUninstall = "Can't uninstall %s: needed by %s",
    andMoreNames = "%s and %d more", removedOnRestart = "%s is removed when the game restarts",
    uninstallRefused = "Uninstall refused (%s)", uninstallFailed = "Uninstall failed", removing = "Removing %s...",
    -- v2 story 9: the one window (layout D)
    tabInstalled = "INSTALLED", tabBrowse = "BROWSE", stUpdateArrow = "Update %s → %s", stOff = "Off",
    dpFor = "For game %s", whoNeedsCaption = "Who Needs It",
    -- UI design system story 4: the panel's eyebrow, Configure's eyebrow, note line and key hints
    eyebrow = "FIELD TERMINAL MODIFICATIONS", configureEyebrow = "CONFIGURE", cfgNote = "Changes apply at once.",
    change = "CHANGE", resetRow = "RESET ROW", resetAll = "RESET ALL",
    source = "Source: %s", noModSelected = "No mod selected", modListChanged = "Mod list changed", turnOn = "TURN ON",
    actions = "ACTIONS", search = "SEARCH", tabs = "TABS", fullText = "FULL TEXT", moreText = "…more", closeBox = "CLOSE",
    -- v2 story 11, worded by v2 story 13: pausing mods
    pauseMods = "PAUSE MODS", resumeMods = "RESUME MODS", modsPaused = "MODS PAUSED (%d) · RESUME",
    pausedBanner = "Mods paused: only Nucleus and Mod Manager run.", paused = "Paused", pausedTip = "Paused: RESUME MODS turns it back on.",
    restartFirst = "Restart first: other changes wait for a restart.", switchStaged = "The mods switch at the next restart. Restart first.",
    pauseStaged = "%d mods pause when the game restarts.", resumeStaged = "%d mods resume when the game restarts.",
    nothingToPause = "No mods are on: nothing to pause", pauseRefused = "Could not switch the mods (%s)",
    -- v2 story 13: the state column, the flags, SHOW, UPDATE ALL, the count, the needs in words, the always-on lines, UNDO
    stateAlways = "Always on", stateOn = "On", stateOff = "Off", statePaused = "Paused",
    stateOnAfter = "On after restart", stateOffAfter = "Off after restart",
    flagStaged = "After restart", flagRevoked = "Revoked", flagNeeds = "Needs", flagUpdate = "Update",
    flagStagedTip = "A staged install, update or uninstall applies after a restart.", flagUpdateTip = "Update available: %s → %s.",
    showFilter = "Show", showAll = "All", showOn = "On", showOff = "Off", showUpdates = "Updates", showProblems = "Problems",
    updateAll = "UPDATE ALL (%d)", updateAllTitle = "Update %d Mods?", updateAllOnRestart = "%d mods update when the game restarts",
    countAll = "%d mods", plate = "%s: %s", needsHeading = "Needs",
    needOrLater = "%s %s or later", needHave = "%s · you have %s", needMissing = "%s · not installed",
    needOff = "%s · turned off", needUnknown = "%s · unknown version need",
    needFloor = "Made for an older Nucleus: this mod needs an update",
    handInstalled = "Not installed by Nucleus, so it can't be uninstalled here. Remove its folder yourself.",
    alwaysCore = "Always on: other mods need it. Remove it with the installer.",
    alwaysSelf = "Always on: it runs this window. Remove it with the installer.", undo = "UNDO", searchLabel = "Search",
    mapMarker = "Map: %s", mapCredits = "Credits: %s", mapNoCredits = "Credits: not available",
    installUnverified = "%s was made for game %s and is not verified on this game.", stAvailableUnverified = "Not verified here",
    whyBlock = "Not offered: made for %s (%s); this game is %s (%s). The setting is Block.",
    whyDep = "Not offered: a mod it needs can't be installed for this game.",
    whyRevoked = "Not offered: every version it could install here is revoked.",
    whyBuild = "Not offered: made for %s (%s); this game is %s (%s). It doesn't allow running on another version.",
    whyUpdateBlock = "Update %s not offered: made for %s (%s); this game is %s (%s). The setting is Block.",
    whyUpdateDep = "Update %s not offered: a mod it needs can't be installed for this game.",
    whyUpdateRevoked = "Update %s not offered: it has been revoked.",
    whyUpdateBuild = "Update %s not offered: made for %s (%s); this game is %s (%s). It allows no other version." }
-- catalogs by URL (story 5): the DESIGN-catalogs.md wording, checked word for word
for k, v in pairs({
    tabCatalogs = "CATALOGS", catAdd = "ADD CATALOG", catCheck = "CHECK", catDecline = "DECLINE", catAccept = "ACCEPT AND ADD",
    catKeepIt = "KEEP IT", installFrom = "INSTALL FROM %s", catBuiltIn = "Built in", catTrustTitle = "Trust This Catalog?",
    catBuiltInLine = "Built in. It can't be removed or changed.",
    catWarning = "Mods are programs. They run on your computer, and the game can't check what they do. Adding this catalog means you trust %s and everything they publish here, now and later.",
    catNotOfficial = "Not the official catalog", catSelfSays = "Name and owner are what the catalog says about itself.",
    catErrHttp = "That address starts with http. Catalogs must use https, so nothing was fetched.",
    catErrUnreachable = "Couldn't reach that address. Check it and try again.",
    catErrInvalid = "That address isn't a mod catalog the game can trust, so nothing was added.",
    catErrAlready = "You already added this catalog.", catErrOfficial = "That is the official catalog, which is already built in.",
    catErrFull = "You can add up to 16 catalogs. Remove one first.", catRemovedState = "Catalog removed",
    catUnreachableState = "Catalog unreachable", markNone = "No catalog", markDiff = "Different file", markOfficial = "Official",
    whyWrongSource = "it was installed from another catalog", whyUnavailable = "its catalog can't be used right now",
    whyNotOfficial = "it must come from the official catalog", whyError = "something went wrong, see the log",
    whyNotAdded = "it is no longer added", whyApplying = "an earlier change isn't finished yet", catOffersOne = "1 mod",
    -- ticket 10
    catAcceptedKeyCaption = "Accepted key", catNewKeyCaption = "New key",
    fromAddedCatalog = 'From "%s", a catalog you added.',
}) do want[k] = v end
-- the rest of the tab's strings (captions, state words, help and banners)
for k, v in pairs(S.TABLES.en) do
    if want[k] == nil and (k:match("^cat%u") or k:match("^installFrom") or k == "addHint" or k == "refreshHint" or k == "stElsewhere") then want[k] = v end
end
for k, v in pairs(want) do eq(S.TABLES.en[k], v, "en." .. k) end
for k, v in pairs(S.TABLES.en) do
    ok(want[k] ~= nil, "en." .. k .. " is a string the spec names")
    local _, n = v:gsub("%%", "")
    local _, m = v:gsub("%%[sd]", "")
    eq(n, m, "en." .. k .. ": only %s and %d")
end
-- UI design system story 18, the capitalization rule (docs/ui-style.md): buttons, hints, tabs, the menu entry and the
-- eyebrow are CAPS; window titles, field labels and choices are Title Case; everything else (descriptions, tooltips,
-- banners, notices, status words) is sentence case.
local CAPS = { manage = true, eyebrow = true, configureEyebrow = true, change = true, resetRow = true, resetAll = true,
    configure = true, turnOff = true, restart = true, details = true, refresh = true, install = true, saveReport = true, reportHint = true,
    update = true, review = true, updateTo = true, uninstall = true, tabInstalled = true, tabBrowse = true, turnOn = true,
    actions = true, search = true, tabs = true, fullText = true, closeBox = true, pauseMods = true, resumeMods = true,
    modsPaused = true, updateAll = true, undo = true, runAnyway = true, runIt = true, keepOff = true, forgetAnswer = true, forget = true, alertOkay = true,
    tabCatalogs = true, catAdd = true, catRefreshAll = true, catRemove = true, catKeepIt = true, catCheck = true, catCancel = true,
    catDecline = true, catAccept = true, catOpen = true, installFrom = true, addHint = true, refreshHint = true,
    catStateOk = true, catStateUnreachable = true, catStateRekeyed = true, catStateRejected = true, catStateChecking = true,
    catStateUnknown = true, catChoose = true }
local TITLE = { title = true, revokedTitle = true, installTitle = true, updateTitle = true, uninstallTitle = true,
    updateAllTitle = true, version = true, category = true, scopeFilter = true, forFilter = true, showFilter = true,
    scopeLabel = true, whoNeedsCaption = true, needsHeading = true, nucleus = true, gameBuild = true, all = true,
    forGame = true, forReady = true, forAll = true, showAll = true, showOn = true, showOff = true, showUpdates = true,
    showProblems = true, scopeHost = true, scopeClient = true, scopeHostPlus = true, scopeBoth = true, scopeUnknown = true,
    searchLabel = true, catAddTitle = true, catTrustTitle = true, catRemoveTitle = true }
local SMALL = { a = true, an = true, the = true, ["and"] = true, ["or"] = true, of = true, to = true, ["for"] = true, ["in"] = true, on = true }
local EXEMPT = { moreText = true, unknown = true, justNow = true, hoursAgo = true, daysAgo = true, sizeKB = true, sizeMB = true, plate = true, gameAt = true, catAddHint = true, catOfficialUrl = true,
    whyWrongSource = true, whyUnavailable = true, whyNotOfficial = true, whyError = true, whyNotAdded = true, whyApplying = true, catOffersOne = true } -- (these four are put inside a sentence's brackets) -- no letters to case, or units
local function isTitle(s)
    local i = 0
    for w in s:gsub("%%[sd]", "X"):gmatch("%S+") do
        i = i + 1
        local first = w:match("%a")
        if first and not (i > 1 and SMALL[w:lower():gsub("[^%a]", "")]) and first ~= first:upper() then return false end
    end
    return true
end
for k, v in pairs(S.TABLES.en) do
    local words = v:gsub("%%[sd]", "")
    local hasLetters = words:find("%a") ~= nil
    if k:match("^cat%.") then
        ok(isTitle(v), "en." .. k .. " is Title Case")
    elseif CAPS[k] then
        eq(words:upper(), words, "en." .. k .. " is CAPS (a button, hint, tab or eyebrow)")
    elseif TITLE[k] then
        ok(isTitle(v) and v ~= v:upper() or #words <= 3, "en." .. k .. " is Title Case")
    elseif not EXEMPT[k] and hasLetters then
        ok(v ~= v:upper() or #words <= 3, "en." .. k .. " is not all caps (sentence case)")
        local first = v:match("%a")
        ok(not v:match("^%a") or v:sub(1, 1) == v:sub(1, 1):upper(), "en." .. k .. " starts with a capital")
    end
end
-- fmt: filled in; a template without the values gives the bare template rather than raising
eq(S.fmt("needOff", "en", "MOD MANAGER BASE"), "MOD MANAGER BASE · turned off", "fmt: filled")
eq(S.fmt("andMore", "en", "A, B", 2), "A, B and 2 more", "fmt: %d")
eq(S.fmt("needOff", "en"), "%s · turned off", "fmt: a missing value gives the template")
eq(S.fmt("confirmTitle", "en", "100%"), "Turn off 100%?", "fmt: a % in a value is text")

-- The picker, with a test table set (a de table present, no zh).
local T = { en = { name = "NAME", title = "MOD MANAGER" }, de = { name = "NAME-DE" }, ["zh-Hant"] = { name = "NAME-ZHT" } }
eq(S.pick("de", T), "de", "de: exact")
eq(S.get("name", "de", T), "NAME-DE", "de: German")
eq(S.get("title", "de", T), "MOD MANAGER", "de: a key German lacks comes from English")
eq(S.pick("de-AT", T), "de", "de-AT: the prefix")
eq(S.pick("DE", T), "de", "DE: case-insensitive")
eq(S.pick("zh-Hans", T), "en", "zh-Hans with no zh table: English")
eq(S.get("name", "zh-Hans", T), "NAME", "zh-Hans: English string")
eq(S.pick("zh-hant", T), "zh-Hant", "zh-hant: the exact tag in any case")
eq(S.pick("fr", T), "en", "unknown: English")
eq(S.pick("", T), "en", "empty: English")
eq(S.pick(nil, T), "en", "nil: English")
eq(S.pick(3, T), "en", "a number: English")
eq(S.get("manage", "xx"), "MANAGE MODS", "the shipped tables: English for an unknown language")
do
    local b = S.byLanguage("name", T)
    ok(b.en == "NAME" and b.de == "NAME-DE" and b["zh-Hant"] == "NAME-ZHT", "byLanguage: one key across languages")
    local m = S.byLanguage("manage")
    ok(m.en == "MANAGE MODS", "byLanguage: the entry label has en")
end

-- The language read from the game (stubbed CDO).
do
    local cdo = { lang = "de", IsValid = function() return true end }
    function cdo:GetCurrentLanguage() if self.lang == "boom" then error("x") end return { ToString = function() return self.lang end } end
    StaticFindObject = function(p) return p:find("KismetInternationalizationLibrary", 1, true) and cdo or nil end
    eq(S.language(), "de", "language: GetCurrentLanguage's FString")
    cdo.lang = "boom"; eq(S.language(), "en", "language: a failing call reads as en")
    cdo.lang = ""; eq(S.language(), "en", "language: empty reads as en")
    StaticFindObject = function() return nil end
    eq(S.language(), "en", "language: no CDO reads as en")
    StaticFindObject = nil
    eq(S.language(), "en", "language: no UE4SS at all reads as en")
end

io.stdout:write(("strings_test: %d passed, %d failed\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
