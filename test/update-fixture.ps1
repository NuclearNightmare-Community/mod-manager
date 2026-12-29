<#
.SYNOPSIS
  The update scenario's fixture catalog (Mod Manager v2 story 6; dot-source it): release zips, a signed index and
  revoked list, the fixture server's transport map and the catalog-test template, all made at deploy time.
.DESCRIPTION
  New-UpdateFixture -Workspace <main checkout> -Out <folder> [-Minisign <exe>] writes into -Out (deleted first):
    site/hud-clock-0.3.0.zip, site/hud-clock-0.3.1.zip   from mods/hud-clock (mod.json, Scripts/<its $ModScripts>), the
                                                         version patched into the zip's mod.json; 0.3.0 also has
                                                         Scripts/old-0.3.0.txt, a file only it has
    site/whistle-mute-0.2.1.zip                          from mods/whistle-mute, as it is
    site/waypoints-<its version>.zip                     from mods/waypoints, as it is (v2 story 9's layout scenario
                                                         installs it: in the catalog, not installed)
    site/nucleus-<core patch + 1>.zip                    <CoreName>'s build/package (a normal build) with the version patched
    index.json(.minisig)   schema 2, game_builds and every version for the build in the mods' mod.json, each url in
                           the real release form (https://github.com/NuclearNightmare-Community/<mod>/releases/...)
    revoked.json(.minisig) HUD Clock 0.3.0 revoked (its index sha256, action disable), signed with the revoke key
    map.json               https-fixture-server.ps1's transport map: both built-in bases (keys.json 404, index,
                           revoked and their signatures) and every zip url
    catalog-test.template.json  {"keys": [release, backup, revoke]}: the public keys core's test main.dll trusts
  -Icons (Mod Manager v2 story 12's icons scenario) adds version icons: PNGs drawn here with System.Drawing (never
  committed) as site/icon-hud-clock.png (128x128, HUD Clock 0.3.1), site/icon-waypoints.png (64x64, Waypoints) and
  site/icon-whistle-mute.png (600x600: core's image check refuses it), each url in the release form
  (.../releases/download/v<version>/icon.png); HUD Clock's answer is held while hold-hud-clock.txt exists in -Out
  (the fixture server's holdFile: the driver deletes it once its INSTALL met the running icon job). And one more
  package, IconMismatch 0.1.0 (a tiny zip, catalog only), whose icon the index names by a 64x64 PNG of its own
  (SHA-256 and size) while the server answers that PNG with one byte changed (site/icon-mismatch.png): hash-mismatch.
  Core's newer version has no icon (a letter tile).
  -UnverifiedAllow (game update V8.3.6 story 4's update scenario) adds one more catalog-only package, Unverified Allow
  0.1.0 (nuclearnightmare-community.unv-allow, scope client, no needs), whose one version names a game build other than
  the fixture's (the one in HUD Clock's mod.json) and has "unverified": "allow" in the index; unv-allow.txt names that
  game version for the driver.
  -GameCopy <folder name of the game copy under test> (v<maj>.<min>[.<patch>]-build<N>) makes the whole fixture for that
  game (V<maj>.<min>[.<patch>], N): every package's game in the index, game_builds (the VM copy has no appmanifest, so this is
  the only place Mod Manager learns the running build) and the installed fixtures' mod.json game; without it, or when the
  name doesn't parse, the game in HUD Clock's mod.json. BROWSE offers it as "Not verified here"; its install confirm adds the unverified line.
  -CoreStep <n> (default 1; Mod Manager v2 story 29's alert scenario passes 10) offers core's version patch + n, so the
  alert scenario has versions between the installed one and the offered one.
  -WhistleUpdate (Mod Manager v2 story 13's update scenario) also offers WhistleMute one patch above its own version
  (site/whistle-mute-<v + 1>.zip; the installed copy stays at its own version, and the deploy leaves it off), and
  writes whistle-old.txt (the installed version) for the driver.
  -PanelCases (Mod Manager v2 story 28, the update scenario) adds three installed packages whose mod.json (0.9.0, the
  fixture's game, core >=<core's major.minor>.0) differs from their one catalog version, made for another game build
  without unverified use and needing core >=0.1.0: PanelAhead (catalog 0.8.0), PanelEven (0.9.0) and PanelHeld (1.0.0,
  an update that is held back).
  The keys are made with minisign -G -W in a temporary folder and deleted with their secret halves once signed; nothing
  of this is ever committed or packaged (the deploy writes it into the VM run's stage only). Zips are built like
  tools/release/release.ps1's (sorted entries, Deflate, release layout). Returns @{ Core; Files } (the new core
  version, and the installer-layout files of the installed fixtures: HudClock 0.3.0 and WhistleMute 0.2.1, as
  relative path -> bytes, for the deploy to put in the copy; with -PanelCases, the three panel mods' mod.json too).
#>
Add-Type -AssemblyName System.IO.Compression

function Get-UpdateFixtureSha([byte[]] $b) { [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($b)).ToLowerInvariant() }

# A mod.json's text with its first "version" (the mod's own, above dependsOn) set to $Version.
function Set-UpdateFixtureVersion([string] $Text, [string] $Version) {
    $new = [regex]::new('("version"\s*:\s*")[^"]*(")').Replace($Text, "`${1}$Version`${2}", 1)
    if ($new -eq $Text -and $Text -notmatch [regex]::Escape("`"$Version`"")) { throw 'no "version" in the mod.json' }
    $new
}

# Release-layout entry name for a build/package-style relative path (Mods/<Name>/..., LogicMods/<X>.pak, <X>_P.pak).
function Get-UpdateFixtureZipName([string] $Rel) {
    $r = $Rel -replace '\\', '/'
    if ($r -like 'Mods/*') { return "NuclearNightmare/Binaries/Win64/ue4ss/$r" }
    if ($r -like 'LogicMods/*') { return "NuclearNightmare/Content/Paks/$r" }
    if ($r -notmatch '/') { return "NuclearNightmare/Content/Paks/$r" }
    throw "not a package path: $Rel"
}

# Zip bytes from @{ <relative package path> = <bytes> } (sorted, Deflate).
function New-UpdateFixtureZip([System.Collections.IDictionary] $Files) {
    $ms = [IO.MemoryStream]::new()
    $za = [IO.Compression.ZipArchive]::new($ms, [IO.Compression.ZipArchiveMode]::Create, $true)
    foreach ($k in @($Files.Keys | Sort-Object { Get-UpdateFixtureZipName $_ } -CaseSensitive)) {
        $e = $za.CreateEntry((Get-UpdateFixtureZipName $k), [IO.Compression.CompressionLevel]::Optimal)
        $e.LastWriteTime = [DateTimeOffset]::new(2026, 11, 21, 0, 0, 0, [TimeSpan]::Zero)
        $b = [byte[]]$Files[$k]
        $s = $e.Open(); $s.Write($b, 0, $b.Length); $s.Dispose()
    }
    $za.Dispose()
    , $ms.ToArray()
}

# v2 story 12: a PNG drawn at run time (System.Drawing): a dark square of $Size px with a coloured disc and a band;
# $Hue picks the colours. Returns the bytes.
function New-UpdateFixturePng([int] $Size, [int] $Hue) {
    Add-Type -AssemblyName System.Drawing
    $bmp = [Drawing.Bitmap]::new($Size, $Size, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    try {
        $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.Clear([Drawing.Color]::FromArgb(255, 24, 28, 32))
        $c = [Drawing.Color]::FromArgb(255, (60 + $Hue * 70) % 256, (200 - $Hue * 50) % 256, (90 + $Hue * 40) % 256)
        $b = [Drawing.SolidBrush]::new($c)
        $m = [int]($Size / 8)
        $g.FillEllipse($b, $m, $m, $Size - 2 * $m, $Size - 2 * $m)
        $w = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(255, 235, 235, 225))
        $g.FillRectangle($w, [int]($Size * 0.42), [int]($Size * 0.2), [int]($Size * 0.16), [int]($Size * 0.6))
        $b.Dispose(); $w.Dispose()
    } finally { $g.Dispose() }
    $ms = [IO.MemoryStream]::new()
    $bmp.Save($ms, [Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    , $ms.ToArray()
}

# The game the fixture is made for, from the game copy's folder name (v<maj>.<min>[.<patch>]-build<N> -> V<maj>.<min>[.<patch>]
# and N; the VM copy has no appmanifest, so Mod Manager learns the build only from the index's game_builds), or $null.
function Get-UpdateFixtureGame([string] $GameCopy) {
    if ($GameCopy -match '^v(\d+\.\d+(?:\.\d+)?)-build(\d+)$') { return @{ version = "V$($Matches[1])"; build = $Matches[2] } }
    $null
}

# A Lua mod's package files (mod.json with $Version, Scripts/<its deploy-lib $ModScripts>). $Game (@{ version; build }, or
# $null): the mod.json's game.version and game.build are set to it, the rest of the file kept.
function Get-UpdateFixtureLuaMod([string] $Repo, [string] $Version, $Game = $null) {
    $manifest = Get-Content (Join-Path $Repo 'mod.json') -Raw | ConvertFrom-Json
    if ($Game) { $manifest.game.version = $Game.version; $manifest.game.build = $Game.build }
    $name = $manifest.name
    $libText = Get-Content (Join-Path $Repo 'deploy-lib.ps1') -Raw
    if ($libText -notmatch '(?m)^\$ModScripts\s*=\s*(.+)$') { throw "no `$ModScripts in $Repo/deploy-lib.ps1" }
    $scripts = @([regex]::Matches($Matches[1], "'([A-Za-z0-9_.-]+\.lua)'") | ForEach-Object { $_.Groups[1].Value })
    if (-not $scripts) { throw "no scripts in $Repo/deploy-lib.ps1's `$ModScripts" }
    $files = [ordered]@{}
    $json = Set-UpdateFixtureVersion ([IO.File]::ReadAllText((Join-Path $Repo 'mod.json'))) $Version
    if ($Game) {
        $json = [regex]::new('("game"\s*:\s*\{[^}]*\})').Replace($json, {
                param($m)
                $g = [regex]::new('("version"\s*:\s*")[^"]*(")').Replace($m.Value, "`${1}$($Game.version)`${2}", 1)
                [regex]::new('("build"\s*:\s*")[^"]*(")').Replace($g, "`${1}$($Game.build)`${2}", 1)
            }, 1)
    }
    $files["Mods/$name/mod.json"] = [Text.UTF8Encoding]::new($false).GetBytes($json)
    foreach ($s in $scripts) { $files["Mods/$name/Scripts/$s"] = [IO.File]::ReadAllBytes((Join-Path $Repo "Scripts\$s")) }
    @{ Manifest = $manifest; Name = $name; Files = $files }
}

function New-UpdateFixture {
    param([Parameter(Mandatory)] [string] $Workspace, [Parameter(Mandatory)] [string] $Out, [Parameter(Mandatory)] [string] $CoreName, [string] $Minisign,
        [switch] $Icons, [switch] $WhistleUpdate, [switch] $UnverifiedAllow, [switch] $PanelCases, [string] $GameCopy, [ValidateRange(1, 99)] [int] $CoreStep = 1)
    $ErrorActionPreference = 'Stop'
    if (-not $Minisign) {
        $cmd = Get-Command minisign -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $cmd) { throw 'the update scenario signs its fixture catalog with minisign: not found on PATH (winget install jedisct1.minisign)' }
        $Minisign = $cmd.Source
    }
    $corePkg = Join-Path $Workspace "mods\$CoreName\build\package"
    $coreJsonFile = Join-Path $corePkg "Mods\$CoreName\mod.json"
    foreach ($p in (Join-Path $Workspace 'mods\hud-clock\mod.json'), (Join-Path $Workspace 'mods\whistle-mute\mod.json'), (Join-Path $Workspace 'mods\waypoints\mod.json'), $coreJsonFile) {
        if (-not (Test-Path -LiteralPath $p)) { throw "the update scenario's fixtures need $p" }
    }
    if (Test-Path $Out) { Remove-Item $Out -Recurse -Force }
    $site = Join-Path $Out 'site'
    New-Item -ItemType Directory -Force $site | Out-Null
    $utf8 = [Text.UTF8Encoding]::new($false)
    $now = [datetime]::UtcNow.AddMinutes(-5).ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture)

    # ---- the zips
    # The game: the copy under test's (-GameCopy, its folder name), else the one in HUD Clock's mod.json.
    $game = Get-UpdateFixtureGame $GameCopy
    if (-not $game) { $g0 = (Get-Content (Join-Path $Workspace 'mods\hud-clock\mod.json') -Raw | ConvertFrom-Json).game; $game = @{ version = [string]$g0.version; build = [string]$g0.build } }
    $hc0 = Get-UpdateFixtureLuaMod (Join-Path $Workspace 'mods\hud-clock') '0.3.0' $game
    $hc0.Files["Mods/$($hc0.Name)/Scripts/old-0.3.0.txt"] = $utf8.GetBytes("Only HUD Clock 0.3.0 (the update fixture) has this file.`r`n")
    $hc1 = Get-UpdateFixtureLuaMod (Join-Path $Workspace 'mods\hud-clock') '0.3.1' $game
    $wm = Get-UpdateFixtureLuaMod (Join-Path $Workspace 'mods\whistle-mute') ([string](Get-Content (Join-Path $Workspace 'mods\whistle-mute\mod.json') -Raw | ConvertFrom-Json).version) $game
    # v2 story 9: Waypoints at its own version, in the catalog but not installed (the layout scenario installs it)
    $wp = Get-UpdateFixtureLuaMod (Join-Path $Workspace 'mods\waypoints') ([string](Get-Content (Join-Path $Workspace 'mods\waypoints\mod.json') -Raw | ConvertFrom-Json).version) $game
    $coreManifest = Get-Content $coreJsonFile -Raw | ConvertFrom-Json
    $cv = [string]$coreManifest.version
    if ($cv -notmatch '^(\d+)\.(\d+)\.(\d+)$') { throw "core's build/package version '$cv' is not plain semver" }
    $coreNew = "$($Matches[1]).$($Matches[2]).$([int]$Matches[3] + $CoreStep)"
    $coreFiles = [ordered]@{}
    foreach ($f in Get-ChildItem -LiteralPath $corePkg -Recurse -File) {
        $rel = $f.FullName.Substring($corePkg.Length + 1) -replace '\\', '/'
        $coreFiles[$rel] = if ($rel -eq "Mods/$CoreName/mod.json") { $utf8.GetBytes((Set-UpdateFixtureVersion ([IO.File]::ReadAllText($f.FullName)) $coreNew)) } else { [IO.File]::ReadAllBytes($f.FullName) }
    }
    # v2 story 13 (-WhistleUpdate, the update scenario): WhistleMute one patch newer in the catalog too (the installed one
    # stays at its own version, off: UPDATE ALL leaves it out); whistle-old.txt names the installed version
    $wmNew = $null
    if ($WhistleUpdate) {
        $wv = [string]$wm.Manifest.version
        if ($wv -notmatch '^(\d+)\.(\d+)\.(\d+)$') { throw "WhistleMute's version '$wv' is not plain semver" }
        $wmNewV = "$($Matches[1]).$($Matches[2]).$([int]$Matches[3] + 1)"
        $wmNew = Get-UpdateFixtureLuaMod (Join-Path $Workspace 'mods\whistle-mute') $wmNewV $game
    }
    $zips = [ordered]@{
        'hud-clock|0.3.0'                    = @{ Mod = $hc0; Bytes = (New-UpdateFixtureZip $hc0.Files) }
        'hud-clock|0.3.1'                    = @{ Mod = $hc1; Bytes = (New-UpdateFixtureZip $hc1.Files) }
        "whistle-mute|$($wm.Manifest.version)" = @{ Mod = $wm; Bytes = (New-UpdateFixtureZip $wm.Files) }
        "waypoints|$($wp.Manifest.version)"   = @{ Mod = $wp; Bytes = (New-UpdateFixtureZip $wp.Files) }
        "$($CoreName.ToLowerInvariant())|$coreNew"                   = @{ Mod = @{ Manifest = $coreManifest; Name = $coreManifest.name }; Bytes = (New-UpdateFixtureZip $coreFiles) }
    }
    if ($wmNew) { $zips["whistle-mute|$wmNewV"] = @{ Mod = $wmNew; Bytes = (New-UpdateFixtureZip $wmNew.Files) } }
    # v2 story 12: IconMismatch, a catalog-only package (never installed) whose icon is answered with other bytes
    if ($Icons) {
        $imJson = '{ "id": "nuclearnightmare-community.icon-mismatch", "name": "IconMismatch", "displayName": "Icon Mismatch", "description": "A fixture package whose icon the server answers with other bytes (Mod Manager icons scenario).", "categories": ["tools"], "version": "0.1.0", "scope": "client", "game": ' +
            ($hc1.Manifest.game | ConvertTo-Json -Compress) + ', "ue4ss": "' + $hc1.Manifest.ue4ss + '", "dependsOn": [], "license": "MIT" }'
        $imFiles = [ordered]@{ 'Mods/IconMismatch/mod.json' = $utf8.GetBytes($imJson); 'Mods/IconMismatch/Scripts/main.lua' = $utf8.GetBytes("print('[IconMismatch] fixture')`n") }
        $zips['icon-mismatch|0.1.0'] = @{ Mod = @{ Manifest = ($imJson | ConvertFrom-Json); Name = 'IconMismatch' }; Bytes = (New-UpdateFixtureZip $imFiles) }
    }

    # V8.3.6 story 4: Unverified Allow, a catalog-only package made for another game build than the fixture's, which allows
    # unverified use (the index's game.unverified). The other build is the first of these that differs from the fixture's.
    $unvGame = $null
    if ($UnverifiedAllow) {
        $unvGame = @(@('V8.3.5', '27253792'), @('V8.3.4', '27195472')) | Where-Object { $_[1] -ne [string]$game.build } | Select-Object -First 1
        if (-not $unvGame) { throw "-UnverifiedAllow needs a fallback build that differs from the fixture's build ($($hc1.Manifest.game.build))" }
        $uaGame = [ordered]@{ version = $unvGame[0]; build = $unvGame[1]; unverified = 'allow' }
        $uaJson = '{ "id": "nuclearnightmare-community.unv-allow", "name": "UnvAllow", "displayName": "Unverified Allow", "description": "A fixture package made for another game build that allows unverified use (Mod Manager update scenario).", "categories": ["tools"], "version": "0.1.0", "scope": "client", "game": ' +
            ($uaGame | ConvertTo-Json -Compress) + ', "ue4ss": "' + $hc1.Manifest.ue4ss + '", "dependsOn": [], "license": "MIT" }'
        $uaFiles = [ordered]@{ 'Mods/UnvAllow/mod.json' = $utf8.GetBytes($uaJson); 'Mods/UnvAllow/Scripts/main.lua' = $utf8.GetBytes("print('[UnvAllow] fixture')`n") }
        $zips['unv-allow|0.1.0'] = @{ Mod = @{ Manifest = ($uaJson | ConvertFrom-Json); Name = 'UnvAllow'; IndexUnverified = 'allow' }; Bytes = (New-UpdateFixtureZip $uaFiles) }
    }

    # v2 story 28: the details panel's installed values against a catalog version made for another build (never offered)
    $panelFiles = [ordered]@{}
    if ($PanelCases) {
        $other = @(@('V8.3.5', '27253792'), @('V8.3.4', '27195472')) | Where-Object { $_[1] -ne [string]$game.build } | Select-Object -First 1
        if (-not $other) { throw "-PanelCases needs a build that differs from the fixture's ($($game.build))" }
        $coreMinor = ($cv -replace '\.\d+$', '') + '.0'
        foreach ($c in @(@('Ahead', '0.8.0'), @('Even', '0.9.0'), @('Held', '1.0.0'))) {
            $word, $catVersion = $c
            $folder = "Panel$word"
            $id = "nuclearnightmare-community.panel-$($word.ToLowerInvariant())"
            $make = {
                param([string] $Version, [string] $GameVersion, [string] $Build, [string] $Need)
                '{ "id": "' + $id + '", "name": "' + $folder + '", "displayName": "Z Panel ' + $word + '", "description": "A fixture mod for the details panel (Mod Manager update scenario).", "categories": ["tools"], "version": "' + $Version + '", "scope": "client", "game": { "version": "' + $GameVersion + '", "build": "' + $Build + '" }, "ue4ss": "' + $hc1.Manifest.ue4ss + '", "dependsOn": [{ "id": "nuclearnightmare-community.' + $CoreName.ToLowerInvariant() + '", "version": ">=' + $Need + '" }], "license": "MIT" }'
            }
            $panelFiles["Mods/$folder/mod.json"] = $utf8.GetBytes((& $make '0.9.0' $game.version $game.build $coreMinor))
            $catJson = & $make $catVersion $other[0] $other[1] '0.1.0'
            $catFiles = [ordered]@{ "Mods/$folder/mod.json" = $utf8.GetBytes($catJson) }
            $zips["panel-$($word.ToLowerInvariant())|$catVersion"] = @{ Mod = @{ Manifest = ($catJson | ConvertFrom-Json); Name = $folder; OtherGame = $true }; Bytes = (New-UpdateFixtureZip $catFiles) }
        }
    }

    # ---- the index, the map
    $map = [ordered]@{}
    $bases = 'https://nuclearnightmare-community.github.io/catalog/', 'https://github.com/NuclearNightmare-Community/catalog/releases/download/catalog/'
    foreach ($b in $bases) {
        $map["${b}keys.json"] = @{ status = 404 }
        foreach ($f in 'index.json', 'index.json.minisig', 'revoked.json', 'revoked.json.minisig') { $map["$b$f"] = @{ status = 200; file = $f } }
    }
    $iconOf = @{}
    if ($Icons) {
        $png64 = New-UpdateFixturePng 64 2
        # IconMismatch's own picture (its sha must differ from every other icon's: icons are kept by sha), served with
        # one byte changed
        $pngM = New-UpdateFixturePng 64 4
        $flip = [byte[]]$pngM.Clone(); $flip[$flip.Length - 20] = $flip[$flip.Length - 20] -bxor 0xFF
        $iconOf['hud-clock|0.3.1'] = @{ File = 'icon-hud-clock.png'; Bytes = (New-UpdateFixturePng 128 1); Hold = 'hold-hud-clock.txt' }
        $iconOf['hud-clock|0.3.1'].Served = $iconOf['hud-clock|0.3.1'].Bytes
        $iconOf["waypoints|$($wp.Manifest.version)"] = @{ File = 'icon-waypoints.png'; Bytes = $png64; Served = $png64 }
        $big = New-UpdateFixturePng 600 3
        $iconOf["whistle-mute|$($wm.Manifest.version)"] = @{ File = 'icon-whistle-mute.png'; Bytes = $big; Served = $big }
        $iconOf['icon-mismatch|0.1.0'] = @{ File = 'icon-mismatch.png'; Bytes = $pngM; Served = $flip }
    }
    $pkgs = [ordered]@{}
    foreach ($k in $zips.Keys) {
        $mod, $v = $k -split '\|'
        $z = $zips[$k]; $m = $z.Mod.Manifest
        $file = "$mod-$v.zip"
        [IO.File]::WriteAllBytes((Join-Path $site $file), $z.Bytes)
        $repo = "NuclearNightmare-Community/$mod"
        $url = "https://github.com/$repo/releases/download/v$v/$file"
        $map[$url] = @{ status = 200; file = "site/$file" }
        $deps = @(@($m.dependsOn) | Where-Object { $_ } | ForEach-Object { [ordered]@{ id = "$($_.id)".ToLowerInvariant(); version = $_.version } })
        $ver = [ordered]@{ version = $v; scope = $m.scope; game = [ordered]@{ version = $(if ($z.Mod.IndexUnverified -or $z.Mod.OtherGame) { $m.game.version } else { $game.version }); build = $(if ($z.Mod.IndexUnverified -or $z.Mod.OtherGame) { $m.game.build } else { $game.build }) }; ue4ss = $m.ue4ss
            dependsOn = $deps; url = $url; sha256 = (Get-UpdateFixtureSha $z.Bytes); size = $z.Bytes.Length; published = $now; installable_after = $now
            changelog_url = "https://github.com/$repo/releases/tag/v$v"; attestation = $null }
        if ($z.Mod.IndexUnverified) { $ver.game.unverified = $z.Mod.IndexUnverified }
        # v2 story 12: the icons (HUD Clock 0.3.1, WhistleMute, Waypoints, IconMismatch); 0.3.0 and core have none
        if ($Icons -and $iconOf.Contains($k)) {
            $ic = $iconOf[$k]
            $iconUrl = "https://github.com/$repo/releases/download/v$v/icon.png"
            [IO.File]::WriteAllBytes((Join-Path $site $ic.File), $ic.Served)
            $entry = @{ status = 200; file = "site/$($ic.File)" }
            if ($ic.Hold) { $entry.holdFile = $ic.Hold; [IO.File]::WriteAllText((Join-Path $Out $ic.Hold), "held until the driver deletes this file`r`n", $utf8) }
            $map[$iconUrl] = $entry
            $ver.icon = [ordered]@{ url = $iconUrl; sha256 = (Get-UpdateFixtureSha $ic.Bytes); size = $ic.Bytes.Length }
        }
        if (-not $pkgs.Contains($mod)) {
            $p = [ordered]@{ id = "$($m.id)".ToLowerInvariant(); name = $z.Mod.Name }
            if ($m.displayName) { $p.displayName = $m.displayName }
            $p.description = $m.description; $p.categories = @($m.categories); $p.kind = 'mod'
            $p.publisher = 'NuclearNightmare-Community'; $p.repo = $repo; $p.license = $(if ($m.license) { $m.license } else { 'MIT' }); $p.nexus_url = $null
            $p.versions = [Collections.Generic.List[object]]::new()
            $pkgs[$mod] = $p
        }
        $pkgs[$mod].versions.Insert(0, $ver) # newest first (each package's versions above are listed oldest first)
    }
    $build = $game
    # Serials 1 and 1: session 2 runs the normal core against the live catalog (index serial 2, revoked list serial 1)
    # with the state session 1 left, so the fixture must not be higher, or the live catalog is refused as a rollback.
    $ix = [ordered]@{ schema = 2; serial = 1; issued = $now; game_builds = @([ordered]@{ version = $build.version; build = $build.build })
        packages = @($pkgs.Values | ForEach-Object { $_.versions = $_.versions.ToArray(); $_ }) }
    $hcSha = Get-UpdateFixtureSha $zips['hud-clock|0.3.0'].Bytes
    $rv = [ordered]@{ schema = 1; serial = 1; issued = $now; revoked = @([ordered]@{ id = "$($hc0.Manifest.id)".ToLowerInvariant(); version = '0.3.0'; sha256 = $hcSha
                reason = 'Fixture revocation: crashes on map load (update scenario).'; action = 'disable' }) }
    [IO.File]::WriteAllText((Join-Path $Out 'index.json'), ($ix | ConvertTo-Json -Depth 16), $utf8)
    [IO.File]::WriteAllText((Join-Path $Out 'revoked.json'), ($rv | ConvertTo-Json -Depth 16), $utf8)
    [IO.File]::WriteAllText((Join-Path $Out 'map.json'), ($map | ConvertTo-Json -Depth 8), $utf8)

    # ---- keys (made, used and deleted here), signatures, the template
    $keyDir = Join-Path ([IO.Path]::GetTempPath()) ("mm-update-keys-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Force $keyDir | Out-Null
    try {
        $keys = [ordered]@{}
        foreach ($role in 'release', 'backup', 'revoke') {
            $pub = Join-Path $keyDir "$role.pub"; $sec = Join-Path $keyDir "$role.key"
            $o = & $Minisign -G -W -p $pub -s $sec 2>&1
            if ($LASTEXITCODE) { throw "minisign -G failed for $role`: $o" }
            $keys[$role] = @{ Pub = (Get-Content $pub)[1].Trim(); Sec = $sec }
        }
        foreach ($s in @(@('index.json', 'release'), @('revoked.json', 'revoke'))) {
            $o = & $Minisign -S -s $keys[$s[1]].Sec -m (Join-Path $Out $s[0]) -t 'mod-manager update fixture' 2>&1
            if ($LASTEXITCODE) { throw "minisign -S failed for $($s[0]): $o" }
        }
        $tpl = [ordered]@{ keys = @(foreach ($role in $keys.Keys) { [ordered]@{ role = $role; name = "update-fixture-$role"; key = $keys[$role].Pub } }) }
        [IO.File]::WriteAllText((Join-Path $Out 'catalog-test.template.json'), ($tpl | ConvertTo-Json -Depth 8), $utf8)
    } finally { Remove-Item $keyDir -Recurse -Force -ErrorAction SilentlyContinue }

    [IO.File]::WriteAllText((Join-Path $Out 'whistle-old.txt'), "$($wm.Manifest.version)`r`n", $utf8)
    if ($unvGame) { [IO.File]::WriteAllText((Join-Path $Out 'unv-allow.txt'), "$($unvGame[0])`r`n", $utf8) }
    $installed = [ordered]@{}
    foreach ($src in $hc0.Files, $wm.Files, $panelFiles) { foreach ($k in $src.Keys) { $installed[$k] = $src[$k] } }
    @{ Core = $coreNew; Files = $installed; HudClockSha = $hcSha }
}
