-- Mod Manager story 3 (story 6 adds its strings, story 8 RESTART NOW's): every string the player sees, per language, and the picker. The rule is core's
-- (mods/Nucleus/lua/pkg/ui/strings.lua): the game's language tag exactly, then its prefix before "-", then English,
-- all without regard to case. A language table may leave keys out; those come from English. English is required and
-- upper case, like the game's own labels (the menu column's buttons have no case transform).
-- The language is read from KismetInternationalizationLibrary:GetCurrentLanguage.
local S = {}

-- language -> key -> string. Add a language as one more table.
S.TABLES = {
    en = {
        manage = "MANAGE MODS",       -- the title-screen menu entry
        title = "MOD MANAGER",        -- the main window's title (the panel's, UI design system story 4)
        -- UI design system story 4: the panel's eyebrow, Configure's eyebrow, note line and key hints
        eyebrow = "FIELD TERMINAL MODIFICATIONS",
        configureEyebrow = "CONFIGURE",
        cfgNote = "CHANGES APPLY AT ONCE.",
        change = "CHANGE", resetRow = "RESET ROW", resetAll = "RESET ALL",
        version = "VERSION",          -- header, and the Configure window's version line
        on = "ON",                    -- the toggle box's tooltips
        off = "OFF",
        configure = "CONFIGURE",      -- the gear's tooltip
        nucleus = "NUCLEUS",          -- the Configure window's lines
        gameBuild = "GAME BUILD",
        unmanaged = "UNMANAGED",      -- the version of a pak with no mod folder
        unknown = "-",                -- a missing, wrong-typed or unreadable value
        -- story 6: the toggle, the status slot, the confirm and alert windows, Quit, Configure's settings
        pakFixed = "BLUEPRINT MODS CAN'T BE SWITCHED FROM THE GAME YET", -- a pak's disabled box
        madeFor = "MADE FOR GAME %s (BUILD %s). THIS GAME: %s (BUILD %s).", -- the build icon's tooltip
        -- the dependency icon's lines (v2 story 13: each takes rows.lua's needText, the need in words)
        needsMissing = "NEEDS %s", needsOff = "NEEDS %s", needsVersion = "NEEDS %s",
        turnsOn = "TURNS ON AFTER A RESTART",        -- the restart icon's lines
        turnsOff = "TURNS OFF AFTER A RESTART",
        settingRestart = "A SETTING APPLIES AFTER A RESTART",
        confirm = "TURN OFF %s? %s NEED IT.",        -- the confirm window
        andMore = "%s AND %d MORE",
        turnOff = "TURN OFF",
        couldNotSave = "COULD NOT SAVE THE CHANGE",  -- the main window's message line
        banner = "CHANGES APPLY AFTER A RESTART.",   -- the message line's text while a change is pending (and no message)
        quit = "QUIT GAME",
        -- story 8: Restart now (shown beside QUIT GAME when the game can be started again the way it was launched)
        restart = "RESTART NOW",
        cantRestart = "CAN'T RESTART: USE QUIT GAME AND START THE GAME AGAIN.", -- the message line when the helper can't start
        -- v2 story 3: the result of the last staged change (the message line, on the first open after it)
        applied = "THE STAGED CHANGE WAS APPLIED.",
        applyFailed = "A STAGED CHANGE COULD NOT BE APPLIED (%s). IT IS TRIED AGAIN AT THE NEXT RESTART.",
        applyDropped = "A STAGED CHANGE COULD NOT BE APPLIED AND WAS DROPPED.",
        alert = "NUCLEUS %s WAS MADE FOR GAME %s. THIS GAME IS %s. MODS MAY NOT WORK UNTIL NUCLEUS IS UPDATED.",
        gameAt = "%s (BUILD %s)",                    -- a game in the alert
        appliesAfterRestart = "APPLIES AFTER A RESTART", -- a restart setting's mark
        lobbyOnly = "CAN ONLY BE CHANGED IN A LOBBY",
        setBy = "SET BY %s",                         -- a setting with a source
        notSaved = "NOT SAVED (%s)",                 -- Configure's message line
        noSettings = "NO SETTINGS",
        -- story 12: where a mod runs (mod.json scope): the scope icon's tooltip is "<name> - <meaning>", and Configure's
        -- line is "RUNS ON: <name> - <meaning>"
        scopeLabel = "RUNS ON",
        scopeHost = "HOST ONLY",
        scopeHostMeans = "ONLY THE HOST NEEDS IT; PLAYERS WHO JOIN DON'T",
        scopeClient = "JUST YOU",
        scopeClientMeans = "WORKS ON ITS OWN, WHETHER YOU HOST OR JOIN",
        scopeHostPlus = "HOST, PLAYERS OPTIONAL",
        scopeHostPlusMeans = "THE HOST NEEDS IT; PLAYERS WHO HAVE IT GET MORE",
        scopeBoth = "HOST AND PLAYERS",
        scopeBothMeans = "THE HOST AND EVERY PLAYER NEED IT",
        scopeUnknown = "UNKNOWN",
        scopeUnknownMeans = "THIS MOD DOESN'T SAY WHERE IT RUNS",
        -- v2 story 4: Browse (the catalog's mods for this game build) and its Details window
        searchHint = "TYPE TO SEARCH",
        searchTip = "WORDS IN THE NAME OR DESCRIPTION",
        category = "CATEGORY",                       -- a filter's label and a header
        scopeFilter = "SCOPE",
        forFilter = "FOR",
        all = "ALL",                                 -- CATEGORY and SCOPE: every one
        forGame = "THIS GAME", forReady = "READY TO RUN", forAll = "ALL BUILDS",
        stInstalled = "INSTALLED", stConflict = "CONFLICT", stAvailable = "NOT INSTALLED",
        stOtherBuild = "OTHER BUILD",
        needsCore = "NEEDS NUCLEUS %s",              -- the warning icon's tooltip
        details = "DETAILS",
        refresh = "REFRESH",
        catalogUpdated = "CATALOG UPDATED %s",
        revocationsChecked = "REVOCATIONS CHECKED %s",
        justNow = "JUST NOW", hoursAgo = "%d HOURS AGO", daysAgo = "%d DAYS AGO",
        offline = "OFFLINE: SAVED CATALOG",
        checking = "CHECKING CATALOG...",
        unavailable = "CATALOG UNAVAILABLE. CHECK YOUR CONNECTION AND PRESS REFRESH.",
        refused = "CATALOG REFUSED (%s)",
        tooNew = "CATALOG NEEDS A NEWER MOD MANAGER",
        catalogError = "CATALOG ERROR",
        busy = "CATALOG BUSY",
        buildUnknown = "GAME BUILD UNKNOWN",
        noMatch = "NO MODS MATCH",
        needsNone = "NOTHING ELSE",                  -- the NEEDS caption's value when a mod needs nothing (UI design system story 4)
        andMoreNeeds = "AND %d MORE",
        -- v2 story 5: INSTALL (a Browse row's button and Details'), its confirm window and the results
        install = "INSTALL",                         -- the buttons
        pendingRestart = "PENDING RESTART",          -- a row staged this session
        installTitle = "INSTALL %s %s?",             -- the confirm window
        alsoInstalls = "ALSO INSTALLS:",
        alsoNew = "%s %s (NEW)",
        alsoUpdate = "%s %s (UPDATE FROM %s)",
        alsoMore = "AND %d MORE",
        downloadSize = "DOWNLOAD %s",
        sizeKB = "%d KB", sizeMB = "%s MB",
        downloading = "DOWNLOADING %s...",            -- the message line while it runs
        installsOnRestart = "%s INSTALLS WHEN THE GAME RESTARTS",
        installRefused = "INSTALL REFUSED (%s)",
        installFailed = "INSTALL FAILED",
        cantInstallNeeds = "CAN'T INSTALL: %s NEEDS %s %s",
        cantInstall = "CAN'T INSTALL %s (%s)",
        -- v2 story 6: UPDATE (the INSTALL slot's button on an update or a revoked mod with a fix, and in Details)
        update = "UPDATE",
        updateTitle = "UPDATE %s %s → %s?",          -- the confirm window (id install)
        updatesOnRestart = "%s UPDATES WHEN THE GAME RESTARTS",
        updateRefused = "UPDATE REFUSED (%s)",
        updateFailed = "UPDATE FAILED",
        cantUpdateNeeds = "CAN'T UPDATE: %s NEEDS %s %s",
        cantUpdate = "CAN'T UPDATE %s (%s)",
        -- revocations: the badge, the main window's notice line, the title-screen notice, the revoked window
        stRevoked = "REVOKED",                        -- a Browse row's state
        revokedTip = "REVOKED: %s",                   -- the red warning icon's tooltip (the reason)
        review = "REVIEW",
        oneRevoked = "%s %s WAS REVOKED",             -- the title-screen notice
        manyRevoked = "%d INSTALLED MODS WERE REVOKED",
        revokedTitle = "REVOKED MODS",                -- the revoked window
        updateTo = "UPDATE TO %s",
        noReason = "NO REASON GIVEN",
        -- UNINSTALL (Details, the revoked window) and its confirm window (id uninstall)
        uninstall = "UNINSTALL",
        uninstallTitle = "UNINSTALL %s %s?",
        uninstallLine = "REMOVES ITS FILES AND ITS MODS.TXT LINE",
        cantUninstall = "CAN'T UNINSTALL %s: NEEDED BY %s",
        andMoreNames = "%s AND %d MORE",
        removedOnRestart = "%s IS REMOVED WHEN THE GAME RESTARTS",
        uninstallRefused = "UNINSTALL REFUSED (%s)",
        uninstallFailed = "UNINSTALL FAILED",
        removing = "REMOVING %s...",                   -- the message line while the unstage job runs
        -- v2 story 9: the one window (layout D): its tabs, a row's state, the details panel, the prompt row
        tabInstalled = "INSTALLED", tabBrowse = "BROWSE",
        stUpdateArrow = "UPDATE %s → %s",              -- a row's state: an update from the installed version
        stOff = "OFF",
        dpFor = "FOR GAME %s",                         -- the panel's version line, joined by " · " with the state word
        -- UI design system story 4: the panel's captions (CATEGORY is category's), each beside its value
        whoNeedsCaption = "WHO NEEDS IT",              -- its value: story 12's scope words
        source = "SOURCE: %s",                         -- the catalog's repo, text only
        noModSelected = "NO MOD SELECTED",
        modListChanged = "MOD LIST CHANGED",           -- a click on a mod the list no longer shows
        turnOn = "TURN ON",
        hideDetails = "HIDE DETAILS", showDetails = "SHOW DETAILS", -- X's caption
        search = "SEARCH", tabs = "TABS",            -- v2 story 13: Y's and LB/RB's key hints (core draws B BACK)
        -- v2 story 11, worded by v2 story 13 (user, 2026-11-23: "pause" is only the all-mods switch): the footer's PAUSE
        -- MODS, the notice slot's text and its RESUME MODS, a paused row's state, the title-screen notice (a button: it
        -- resumes), the message line
        pauseMods = "PAUSE MODS",
        resumeMods = "RESUME MODS",
        modsPaused = "MODS PAUSED (%d) · RESUME",
        pausedBanner = "MODS PAUSED: ONLY NUCLEUS AND MOD MANAGER RUN.",
        paused = "PAUSED",
        pausedTip = "PAUSED: RESUME MODS TURNS IT BACK ON.",
        restartFirst = "RESTART FIRST: OTHER CHANGES WAIT FOR A RESTART.",
        switchStaged = "THE MODS SWITCH AT THE NEXT RESTART. RESTART FIRST.",
        pauseStaged = "%d MODS PAUSE WHEN THE GAME RESTARTS.",
        resumeStaged = "%d MODS RESUME WHEN THE GAME RESTARTS.",
        nothingToPause = "NO MODS ARE ON: NOTHING TO PAUSE",
        pauseRefused = "COULD NOT SWITCH THE MODS (%s)",
        -- v2 story 13: the INSTALLED tab's state column (a mark and one of these words), its one flag (an icon and a
        -- word; the tooltip says the whole sentence), the SHOW filter, UPDATE ALL, the count, the needs in words, the
        -- always-on line, UNDO
        stateAlways = "ALWAYS ON", stateOn = "ON", stateOff = "OFF", statePaused = "PAUSED",
        stateOnAfter = "ON AFTER RESTART", stateOffAfter = "OFF AFTER RESTART",
        flagStaged = "AFTER RESTART", flagRevoked = "REVOKED", flagNeeds = "NEEDS", flagUpdate = "UPDATE",
        flagStagedTip = "A STAGED INSTALL, UPDATE OR UNINSTALL APPLIES AFTER A RESTART.",
        flagUpdateTip = "UPDATE AVAILABLE: %s → %s.",
        showFilter = "SHOW", showAll = "ALL", showOn = "ON", showOff = "OFF", showUpdates = "UPDATES", showProblems = "PROBLEMS",
        updateAll = "UPDATE ALL (%d)",
        updateAllTitle = "UPDATE %d MODS?",                -- UPDATE ALL's confirm window (id install)
        updateAllOnRestart = "%d MODS UPDATE WHEN THE GAME RESTARTS",
        countAll = "%d MODS",                              -- UPDATE ALL's confirm (the filter line's SHOWING X OF Y is core's)
        plate = "%s: %s",                                  -- v2 story 14: an active filter's plate, <FILTER>: <CHOICE>
        needsHeading = "NEEDS",
        needOrLater = "%s %s OR LATER", needHave = "%s · YOU HAVE %s", needMissing = "%s · NOT INSTALLED",
        needOff = "%s · TURNED OFF", needUnknown = "%s · UNKNOWN VERSION NEED",
        needFloor = "MADE FOR AN OLDER NUCLEUS: THIS MOD NEEDS AN UPDATE",
        alwaysCore = "ALWAYS ON: OTHER MODS NEED IT. REMOVE IT WITH THE INSTALLER.",
        alwaysSelf = "ALWAYS ON: IT RUNS THIS WINDOW. REMOVE IT WITH THE INSTALLER.",
        undo = "UNDO",
        -- the 14 categories (spec-mod-manager-v2/categories.md), cat.<id>
        ["cat.gameplay"] = "GAMEPLAY", ["cat.content"] = "CONTENT", ["cat.visuals"] = "VISUALS", ["cat.audio"] = "AUDIO",
        ["cat.ui"] = "USER INTERFACE", ["cat.qol"] = "QUALITY OF LIFE", ["cat.tools"] = "UTILITIES & TOOLS",
        ["cat.library"] = "LIBRARIES & FRAMEWORKS", ["cat.performance"] = "PERFORMANCE & OPTIMIZATION",
        ["cat.multiplayer"] = "MULTIPLAYER & NETWORKING", ["cat.localization"] = "LOCALIZATION", ["cat.overhaul"] = "OVERHAULS",
        ["cat.bug-fixes"] = "BUG FIXES", ["cat.maps"] = "MAPS",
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
