-- Mod Manager story 3 (story 6 adds its strings, story 8 RESTART NOW's): every string the player sees, per language, and the picker. The rule is core's
-- (mods/Nucleus/lua/pkg/ui/strings.lua): the game's language tag exactly, then its prefix before "-", then English,
-- all without regard to case. A language table may leave keys out; those come from English. English is required and
-- follows the capitalization rule (docs/ui-style.md in the workspace; UI design system story 18): buttons, hints, tabs and
-- the eyebrow in CAPS like the game's own menus (they have no case transform); window titles, field labels and choices in
-- Title Case; descriptions, tooltips, banners, notices and status words in sentence case.
-- The language is read from KismetInternationalizationLibrary:GetCurrentLanguage.
local S = {}

-- language -> key -> string. Add a language as one more table.
S.TABLES = {
    en = {
        manage = "MANAGE MODS",       -- the title-screen menu entry
        title = "Mod Manager",        -- the main window's title (the panel's, UI design system story 4)
        -- UI design system story 4: the panel's eyebrow, Configure's eyebrow, note line and key hints
        eyebrow = "FIELD TERMINAL MODIFICATIONS",
        configureEyebrow = "CONFIGURE",
        cfgNote = "Changes apply at once.",
        change = "CHANGE", resetRow = "RESET ROW", resetAll = "RESET ALL",
        version = "Version",          -- header, and the Configure window's version line
        on = "On",                    -- the toggle box's tooltips
        off = "Off",
        configure = "CONFIGURE",      -- the gear's tooltip
        nucleus = "Nucleus",          -- the Configure window's lines
        gameBuild = "Game Build",
        unmanaged = "Unmanaged",      -- the version of a pak with no mod folder
        unknown = "-",                -- a missing, wrong-typed or unreadable value
        -- story 6: the toggle, the status slot, the confirm and alert windows, Configure's settings
        pakFixed = "Blueprint mods can't be switched from the game yet", -- a pak's disabled box
        madeFor = "Made for game %s (build %s). This game: %s (build %s).", -- the build icon's tooltip
        -- game update V8.3.3 story 45: what Nucleus does with a mod made for another game (one line after madeFor)
        policyOptedIn = "It runs: its author expects it to keep working on other game versions.",
        policyAllow = "It runs: Nucleus's setting runs mods on unverified game versions.",
        policyAnswered = "It runs: you chose RUN IT for this game version.",
        policyBlock = "Held back: Nucleus's setting runs only verified mods. Change it on Nucleus's page.",
        policyOff = "Held back: you chose KEEP IT OFF for this game version.",
        policyAsk = "Waiting for your answer: Nucleus asks on the title menu.",
        policyNone = "Runs regardless: this mod doesn't use Nucleus, so the setting doesn't apply.", -- story 49: no dependsOn on core
        -- game update V8.3.3 story 57: Mod Manager applies the setting to mods that don't use Nucleus (mods.txt, at its open)
        turnedOffBlock = "Turned off: made for %s, setting Block.",
        turnedOffAsk = "Turned off: made for %s, you chose KEEP IT OFF.",
        waitingAsk = "Waiting for your answer: Mod Manager asks when it opens.",
        runAnyway = "RUN ANYWAY",
        askText = "%s was made for %s. You are running %s. Nobody has verified it on this game, so it may not work.\n\nRun it anyway? Your answer is kept for this game version.",
        runIt = "RUN IT",
        keepOff = "KEEP IT OFF",
        -- game update V8.3.3 story 58: the per-mod FORGET MY ANSWER button (details panel) and its confirm
        forgetAnswer = "FORGET MY ANSWER",
        forgetTitle = "Forget your answer for %s?",
        forgetText = "You are asked about it again.",
        forget = "FORGET",
        forgotten = "Forgot your answer for %s: you are asked again",
        couldNotForget = "Could not forget the answer",
        -- the dependency icon's lines (v2 story 13: each takes rows.lua's needText, the need in words)
        needsMissing = "Needs %s", needsOff = "Needs %s", needsVersion = "Needs %s",
        turnsOn = "Turns on after a restart",        -- the restart icon's lines
        turnsOff = "Turns off after a restart",
        settingRestart = "A setting applies after a restart",
        confirmTitle = "Turn off %s?",               -- the TURN OFF confirm, and its body below (one mod, several)
        needsIt = "%s needs it.", needIt = "%s need it.",
        andMore = "%s and %d more",
        turnOff = "TURN OFF",
        couldNotSave = "Could not save the change",  -- the main window's message line
        banner = "Changes apply after a restart.",   -- the message line's text while a change is pending (and no message)
        -- the same when RESTART NOW can't be offered (v2 story 26: there is no quit button, the game's menu has one)
        bannerQuit = "Changes apply after a restart. Quit from the game's menu, then start the game again.",
        -- story 8: Restart now (shown when the game can be started again the way it was launched)
        restart = "RESTART NOW",
        cantRestart = "Can't restart: quit from the game's menu and start the game again.", -- the message line when the helper can't start
        -- v2 story 3: the result of the last staged change (the message line, on the first open after it)
        applied = "The staged change was applied.",
        applyFailed = "A staged change could not be applied (%s). It is tried again at the next restart.",
        applyDropped = "A staged change could not be applied and was dropped.",
        -- v2 story 29: the one-time alert about Nucleus made for another game version (a heading, a table, a message)
        alertOutdated = "Nucleus is out of date",
        alertNotReady = "Nucleus isn't ready for this game version",
        alertHave = "Installed",
        alertNeed = "Needed",
        alertNucleus = "Nucleus",
        alertGame = "Made for game",
        alertNotOut = "Not out yet",
        alertUnknown = "Unknown",
        alertUpdate = "Some mods may not work until you update Nucleus.",
        alertWait = "Some mods may not work until Nucleus is updated.",
        alertOkay = "OKAY",
        gameAt = "%s (build %s)",                    -- a game version with its build
        appliesAfterRestart = "Applies after a restart", -- a restart setting's mark
        lobbyOnly = "Can only be changed in a lobby",
        setBy = "Set by %s",                         -- a setting with a source
        notSaved = "Not saved (%s)",                 -- Configure's message line
        noSettings = "No settings",
        -- story 12: where a mod runs (mod.json scope): the scope icon's tooltip is "<name> - <meaning>", and Configure's
        -- line is "RUNS ON: <name> - <meaning>"
        scopeLabel = "Runs On",
        scopeHost = "Host Only",
        scopeHostMeans = "Only the host needs it; players who join don't",
        scopeClient = "Just You",
        scopeClientMeans = "Works on its own, whether you host or join",
        scopeHostPlus = "Host, Players Optional",
        scopeHostPlusMeans = "The host needs it; players who have it get more",
        scopeBoth = "Host and Players",
        scopeBothMeans = "The host and every player need it",
        scopeUnknown = "Unknown",
        scopeUnknownMeans = "This mod doesn't say where it runs",
        -- v2 story 4: Browse (the catalog's mods for this game build) and its Details window
        searchHint = "Type to search",
        searchTip = "Words in the name or description",
        category = "Category",                       -- a filter's label and a header
        scopeFilter = "Scope",
        forFilter = "For",
        all = "All",                                 -- CATEGORY and SCOPE: every one
        forGame = "This Game", forReady = "Ready to Run", forAll = "All Builds",
        stInstalled = "Installed", stConflict = "Conflict", stAvailable = "Not installed",
        stOtherBuild = "Other build",
        needsCore = "Needs Nucleus %s",              -- the warning icon's tooltip
        details = "DETAILS",
        refresh = "REFRESH",
        -- v2 story 18: SAVE PROBLEM REPORT (the footer button; its hint: the pad's X, F3) and the message line after it
        saveReport = "SAVE PROBLEM REPORT",
        reportHint = "SAVE REPORT",
        reportSaved = "Drag this file into Discord: %s",
        reportFailed = "Could not save the report (%s)",
        catalogUpdated = "Catalog updated %s",
        revocationsChecked = "Revocations checked %s",
        justNow = "just now", hoursAgo = "%d hours ago", daysAgo = "%d days ago",
        offline = "Offline: saved catalog",
        checking = "Checking catalog...",
        unavailable = "Catalog unavailable. Check your connection and press REFRESH.",
        refused = "Catalog refused (%s)",
        tooNew = "Catalog needs a newer Mod Manager",
        catalogError = "Catalog error",
        busy = "Catalog busy",
        buildUnknown = "Game build unknown",
        noMatch = "No mods match",
        needsNone = "Nothing else",                  -- the NEEDS caption's value when a mod needs nothing (UI design system story 4)
        andMoreNeeds = "And %d more",
        -- v2 story 5: INSTALL (a Browse row's button and Details'), its confirm and the results
        install = "INSTALL",                         -- the buttons
        pendingRestart = "Pending restart",          -- a row staged this session
        installTitle = "Install %s %s?",             -- the confirm
        alsoInstalls = "Also installs:",
        -- catalogs by URL (ticket 10): the confirm's line for a mod from an added catalog
        fromAddedCatalog = "From \"%s\", a catalog you added.",
        -- game update V8.3.6 story 4: a version made for another game build that allows unverified use
        installUnverified = "%s was made for game %s and is not verified on this game.", -- a line of the confirm
        stAvailableUnverified = "Not verified here",   -- the state word of an installable row made for another game build
        whyBlock = "Not offered: made for %s (%s); this game is %s (%s). The setting is Block.",
        whyDep = "Not offered: a mod it needs can't be installed for this game.",
        whyRevoked = "Not offered: every version it could install here is revoked.",
        whyBuild = "Not offered: made for %s (%s); this game is %s (%s). It doesn't allow running on another version.",
        -- the same for an installed mod's newer version that is held back (the update's version first)
        whyUpdateBlock = "Update %s not offered: made for %s (%s); this game is %s (%s). The setting is Block.",
        whyUpdateDep = "Update %s not offered: a mod it needs can't be installed for this game.",
        whyUpdateRevoked = "Update %s not offered: it has been revoked.",
        whyUpdateBuild = "Update %s not offered: made for %s (%s); this game is %s (%s). It allows no other version.",
        alsoNew = "%s %s (new)",
        alsoUpdate = "%s %s (update from %s)",
        alsoMore = "And %d more",
        downloadSize = "Download %s",
        sizeKB = "%d KB", sizeMB = "%s MB",
        downloading = "Downloading %s...",            -- the message line while it runs
        installsOnRestart = "%s installs when the game restarts",
        installRefused = "Install refused (%s)",
        installFailed = "Install failed",
        cantInstallNeeds = "Can't install: %s needs %s %s",
        cantInstall = "Can't install %s (%s)",
        -- v2 story 6: UPDATE (the INSTALL slot's button on an update or a revoked mod with a fix, and in Details)
        update = "UPDATE",
        updateTitle = "Update %s %s → %s?",          -- the confirm
        updatesOnRestart = "%s updates when the game restarts",
        updateRefused = "Update refused (%s)",
        updateFailed = "Update failed",
        cantUpdateNeeds = "Can't update: %s needs %s %s",
        cantUpdate = "Can't update %s (%s)",
        -- revocations: the badge, the main window's notice line, the title-screen notice, the revoked window
        stRevoked = "Revoked",                        -- a Browse row's state
        revokedTip = "Revoked: %s",                   -- the red warning icon's tooltip (the reason)
        review = "REVIEW",
        oneRevoked = "%s %s was revoked",             -- the title-screen notice
        manyRevoked = "%d installed mods were revoked",
        revokedTitle = "Revoked Mods",                -- the revoked window
        updateTo = "UPDATE TO %s",
        noReason = "No reason given",
        -- UNINSTALL (Details, the revoked window) and its confirm
        uninstall = "UNINSTALL",
        uninstallTitle = "Uninstall %s %s?",
        uninstallLine = "Removes its files and its mods.txt line.",
        cantUninstall = "Can't uninstall %s: needed by %s",
        andMoreNames = "%s and %d more",
        removedOnRestart = "%s is removed when the game restarts",
        uninstallRefused = "Uninstall refused (%s)",
        uninstallFailed = "Uninstall failed",
        removing = "Removing %s...",                   -- the message line while the unstage job runs
        -- v2 story 9: the one window (layout D): its tabs, a row's state, the details panel, the prompt row
        tabInstalled = "INSTALLED", tabBrowse = "BROWSE",
        stUpdateArrow = "Update %s → %s",              -- a row's state: an update from the installed version
        stOff = "Off",
        dpFor = "For game %s",                         -- the panel's version line, joined by " · " with the state word
        -- UI design system story 4: the panel's captions (CATEGORY is category's), each beside its value
        whoNeedsCaption = "Who Needs It",              -- its value: story 12's scope words
        mapMarker = "Map: %s",                         -- the panel's category line for a map mod (its name in the MAP choice)
        mapCredits = "Credits: %s",                    -- the panel's description lines for a map mod: its credits file's text
        mapNoCredits = "Credits: not available",       -- a map mod whose credits file is missing or unreadable
        source = "Source: %s",                         -- the catalog's repo, text only
        noModSelected = "No mod selected",
        modListChanged = "Mod list changed",           -- a click on a mod the list no longer shows
        turnOn = "TURN ON",
        actions = "ACTIONS",                         -- story 16: A's key hint (into the details panel)
        fullText = "FULL TEXT",                      -- UI design system story 39: F1's key hint
        closeBox = "CLOSE",                          -- story 20: the one button of the full-description box (…more and F1)
        moreText = "…more",                          -- story 17: the panel's button under a cut description (opens the full text)
        search = "SEARCH", tabs = "TABS",            -- v2 story 13: Y's and LB/RB's key hints (core draws B BACK)
        searchLabel = "Search",                        -- the active-filter plate's label (the hint above is the key hint)
        -- v2 story 11, worded by v2 story 13 (user, 2026-11-23: "pause" is only the all-mods switch): the footer's PAUSE
        -- MODS, the notice slot's text and its RESUME MODS, a paused row's state, the title-screen notice (a button: it
        -- resumes), the message line
        pauseMods = "PAUSE MODS",
        resumeMods = "RESUME MODS",
        modsPaused = "MODS PAUSED (%d) · RESUME",
        pausedBanner = "Mods paused: only Nucleus and Mod Manager run.",
        paused = "Paused",
        pausedTip = "Paused: RESUME MODS turns it back on.",
        restartFirst = "Restart first: other changes wait for a restart.",
        switchStaged = "The mods switch at the next restart. Restart first.",
        pauseStaged = "%d mods pause when the game restarts.",
        resumeStaged = "%d mods resume when the game restarts.",
        nothingToPause = "No mods are on: nothing to pause",
        pauseRefused = "Could not switch the mods (%s)",
        -- v2 story 13: the INSTALLED tab's state column (a mark and one of these words), its one flag (an icon and a
        -- word; the tooltip says the whole sentence), the SHOW filter, UPDATE ALL, the count, the needs in words, the
        -- always-on line, UNDO
        stateAlways = "Always on", stateOn = "On", stateOff = "Off", statePaused = "Paused",
        stateOnAfter = "On after restart", stateOffAfter = "Off after restart",
        flagStaged = "After restart", flagRevoked = "Revoked", flagNeeds = "Needs", flagUpdate = "Update",
        flagStagedTip = "A staged install, update or uninstall applies after a restart.",
        flagUpdateTip = "Update available: %s → %s.",
        showFilter = "Show", showAll = "All", showOn = "On", showOff = "Off", showUpdates = "Updates", showProblems = "Problems",
        updateAll = "UPDATE ALL (%d)",
        updateAllTitle = "Update %d Mods?",                -- UPDATE ALL's confirm
        updateAllOnRestart = "%d mods update when the game restarts",
        countAll = "%d mods",                              -- UPDATE ALL's confirm (the filter line's SHOWING X OF Y is core's)
        plate = "%s: %s",                                  -- v2 story 14: an active filter's plate, <FILTER>: <CHOICE>
        needsHeading = "Needs",
        needOrLater = "%s %s or later", needHave = "%s · you have %s", needMissing = "%s · not installed",
        needOff = "%s · turned off", needUnknown = "%s · unknown version need",
        needFloor = "Made for an older Nucleus: this mod needs an update",
        handInstalled = "Not installed by Nucleus, so it can't be uninstalled here. Remove its folder yourself.",
        alwaysCore = "Always on: other mods need it. Remove it with the installer.",
        alwaysSelf = "Always on: it runs this window. Remove it with the installer.",
        undo = "UNDO",
        -- catalogs by URL (story 5; DESIGN-catalogs.md): the CATALOGS tab, the add flow, the accept prompt, remove, the
        -- marks on mod rows and what an installed mod of a gone or unreachable catalog says
        tabCatalogs = "CATALOGS",
        catAdd = "ADD CATALOG", catRefreshAll = "REFRESH ALL", catRemove = "REMOVE", catKeepIt = "KEEP IT", catCheck = "CHECK",
        catCancel = "CANCEL", catChoose = "CHOOSE", catDecline = "DECLINE", catAccept = "ACCEPT AND ADD", catOpen = "OPEN",
        installFrom = "INSTALL FROM %s", whyWrongSource = "it was installed from another catalog",
        whyUnavailable = "its catalog can't be used right now", whyNotOfficial = "it must come from the official catalog",
        whyError = "something went wrong, see the log",
        whyNotAdded = "it is no longer added", whyApplying = "an earlier change isn't finished yet",
        catBlocked = "%s can't be used right now, so nothing can be installed from it.",
        catDiffOther = "Two catalogs, two files. Both list %s %s with different files. %s: %s. %s: %s.",
        addHint = "ADD CATALOG", refreshHint = "REFRESH",
        catBuiltIn = "Built in", catAdded = "Added by you · %d of %d",
        catEmpty = "No catalogs added. Other mod authors can publish their own. Add one by its address to see its mods in BROWSE.",
        catOfficialName = "Official catalog", catOfficialOwner = "NuclearNightmare-Community",
        catOfficialKey = "Built into Nucleus", catOfficialUrl = "github.com/NuclearNightmare-Community/catalog",
        catBuiltInLine = "Built in. It can't be removed or changed.",
        catKeyCaption = "Key", catAcceptedKeyCaption = "Accepted key", catNewKeyCaption = "New key", catUrlCaption = "Address", catStateCaption = "State", catModsCaption = "Mods",
        catAddedCaption = "Added", catModsValue = "%d · %d installed",
        catStateOk = "OK", catStateUnreachable = "UNREACHABLE", catStateRekeyed = "KEY CHANGED", catStateRejected = "REFUSED",
        catStateChecking = "CHECKING", catStateUnknown = "NOT CHECKED", catStateAge = "%s · checked %s",
        catHelp = "Catalogs you add are checked against the key you accepted. The official catalog stays as it is.",
        catHelpAdded = "%s. Removing it keeps the mods you installed from it.",
        catHelpRekeyed = "%s is not used: it is signed by a different key than the one you accepted.",
        catBannerRekeyed = "Not used. It is now signed by a different key than the one you accepted. To trust the new key, remove it and add it again.",
        catBannerUnreachable = "Couldn't reach it. Mods installed from it keep working and get no updates until it answers.",
        catBannerRejected = "Not used: what it sent could not be verified.",
        catAddTitle = "Add a Catalog", catAddStep = "Catalogs · step 1 of 2", catAddLabel = "Catalog address (https only)",
        catAddHint = "https://",
        catTrustTitle = "Trust This Catalog?", catTrustStep = "Catalogs · step 2 of 2",
        catNameCaption = "Name", catOwnerCaption = "Owner", catSigningKey = "Signing key", catOffers = "Offers",
        catOffersValue = "%d mods",
        catOffersOne = "1 mod",
        catWarning = "Mods are programs. They run on your computer, and the game can't check what they do. Adding this catalog means you trust %s and everything they publish here, now and later.",
        catNotOfficial = "Not the official catalog", catSelfSays = "Name and owner are what the catalog says about itself.",
        catErrHttp = "That address starts with http. Catalogs must use https, so nothing was fetched.",
        catErrAddress = "That isn't an https address a catalog can have, so nothing was fetched.",
        catErrUnreachable = "Couldn't reach that address. Check it and try again.",
        catErrInvalid = "That address isn't a mod catalog the game can trust, so nothing was added.",
        catErrAlready = "You already added this catalog.",
        catErrOfficial = "That is the official catalog, which is already built in.",
        catErrFull = "You can add up to 16 catalogs. Remove one first.",
        catErrKeyChanged = "The catalog's key changed since you checked it. Nothing was added.",
        catErrChanged = "The catalog changed since you checked it. Nothing was added.",
        catErrOther = "Couldn't add it (%s). Nothing was added.",
        catRemoveTitle = "Remove %s?",
        catRemoveText = "Its address and the key you accepted are forgotten. %s To get its mods again, add the catalog again and accept its key.",
        catRemoveStays = "The %d mods you installed from it stay installed and keep working, marked catalog removed, with no updates.",
        catRemoveStaysOne = "The 1 mod you installed from it stays installed and keeps working, marked catalog removed, with no updates.",
        catRemoveNone = "No mods are installed from it.",
        catRefreshFailed = "Couldn't refresh %s (%s)",
        catRemoveFailed = "Couldn't remove it (%s)", catRemoved = "%s was removed", catAddedMessage = "%s was added",
        catFilterAll = "Catalog: All", catFilterOne = "Catalog: %s",
        markOfficial = "Official", markNone = "No catalog", markDiff = "Different file",
        catRemovedState = "Catalog removed", catUnreachableState = "Catalog unreachable",
        stElsewhere = "From another catalog",
        catDiff = "Two catalogs, two files. Both list %s %s with different files. %s: %s. %s: %s. This one installs the %s file.",
        catOrphanUnreachable = "Can't reach %s. %s keeps working. It gets no updates until the catalog answers.",
        catOrphanRekeyed = "%s now signs with a different key. %s keeps working but gets no updates.",
        catOrphanRejected = "%s can't be verified. %s keeps working but gets no updates.",
        catOrphanRemoved = "%s was removed. %s keeps working and gets no updates.",
        catFrom = "Installed from", catCatalog = "Catalog",
        -- the 14 categories (spec-mod-manager-v2/categories.md), cat.<id>
        ["cat.gameplay"] = "Gameplay", ["cat.content"] = "Content", ["cat.visuals"] = "Visuals", ["cat.audio"] = "Audio",
        ["cat.ui"] = "User Interface", ["cat.qol"] = "Quality of Life", ["cat.tools"] = "Utilities & Tools",
        ["cat.library"] = "Libraries & Frameworks", ["cat.performance"] = "Performance & Optimization",
        ["cat.multiplayer"] = "Multiplayer & Networking", ["cat.localization"] = "Localization", ["cat.overhaul"] = "Overhauls",
        ["cat.bug-fixes"] = "Bug Fixes", ["cat.maps"] = "Maps",
    },
}

local KIL = "/Script/Engine.Default__KismetInternationalizationLibrary"

-- The game's current language tag ("en", "zh-Hans", ...), or "en" when it can't be read. A class default object
-- (a hash hit, never a scan).
function S.language()
    local ok, lang = pcall(function()
        local kil = StaticFindObject(KIL)
        if kil == nil or not kil:IsValid() then return nil end
        local v = kil:GetCurrentLanguage()
        if type(v) == "string" then return v end
        return v:ToString()
    end)
    if ok and type(lang) == "string" and lang ~= "" and #lang <= 32 then return lang end
    return "en"
end

-- The key of tables matching tag without regard to case, or nil.
local function find(tables, tag)
    if tables[tag] then return tag end
    local lt = tag:lower()
    for k in pairs(tables) do
        if type(k) == "string" and k:lower() == lt then return k end
    end
    return nil
end

-- The language key to use for lang: the exact tag, then its prefix before "-", then "en".
function S.pick(lang, tables)
    tables = tables or S.TABLES
    if type(lang) ~= "string" or lang == "" then return "en" end
    local k = find(tables, lang)
    if k then return k end
    local prefix = lang:match("^([^-]+)%-")
    if prefix then
        k = find(tables, prefix)
        if k then return k end
    end
    return "en"
end

-- The string for key in lang (English when the language has no such key).
function S.get(key, lang, tables)
    tables = tables or S.TABLES
    local t = tables[S.pick(lang, tables)]
    local v = t and t[key]
    if type(v) == "string" then return v end
    return tables.en[key]
end

-- A string with %s/%d filled in: S.fmt(key, lang, ...). The values must already be sanitized and capped (the callers'
-- rule); a template that doesn't take them gives the bare template rather than raising.
function S.fmt(key, lang, ...)
    local t = S.get(key, lang) or key
    local ok, s = pcall(string.format, t, ...)
    return ok and s or t
end

-- A per-language table { en = ..., <lang> = ... } of one key, for core calls that pick the language themselves
-- (the menu entry's label).
function S.byLanguage(key, tables)
    tables = tables or S.TABLES
    local out = {}
    for lang, t in pairs(tables) do
        if type(t[key]) == "string" then out[lang] = t[key] end
    end
    return out
end

return S
