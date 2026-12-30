<#
.SYNOPSIS
  The catalogs scenario's fixture (catalogs-by-url story 5; dot-source it): the official catalog's fixture and two
  catalogs added by URL, all made at deploy time and signed with throwaway keys.
.DESCRIPTION
  New-CatalogsFixture -Workspace <main checkout> -Out <folder> [-Minisign <exe>] [-GameCopy <folder name>] writes into
  -Out (deleted first):
    index.json, revoked.json (+ .minisig)   the official catalog (schema 2): HUD Clock at its own version, not installed
    site/a/   "Fixture Mods" by "Fixture Owner" (schema 3, with an icon): Fixture Alpha and Shared Gauge
    site/a-rekey/   the same catalog signed by another key, its catalog block naming that key (the driver copies these
                    over site/a/ and refreshes: the key changed)
    site/b/   a look-alike: the official catalog's name and tick icon (which the Mod Manager does not draw), by
              "Somebody": Shared Gauge with the same id and version as A's and another zip (DIFFERENT FILE)
    site/c/   a hostile name of 64 characters (quotes, format and markup characters core allows): Fixture Alpha
    site/d/   a name of 65 characters, which core refuses
    site/keys.txt   the key ids of A and A re-keyed, for the driver's checks of the re-keyed panel
    site/files/*.zip   installable Lua mods (mod.json and Scripts/main.lua)
    map.json  https-fixture-server.ps1's transport map (the built-in bases, https://catalogs.example/fixture/,
              https://other.example/catalog/ and every zip url)
    catalog-test.template.json  the release, backup and revoke public keys core's test main.dll trusts
  The keys are made with minisign -G -W in a temporary folder and deleted once signed; nothing of this is committed or
  packaged. Needs update-fixture.ps1's helpers (dot-sourced here).
#>
. (Join-Path $PSScriptRoot 'update-fixture.ps1')

function New-CatalogsFixture {
    param([Parameter(Mandatory)] [string] $Workspace, [Parameter(Mandatory)] [string] $Out, [string] $Minisign, [string] $GameCopy)
    $ErrorActionPreference = 'Stop'
    if (-not $Minisign) {
        $cmd = Get-Command minisign -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $cmd) { throw 'the catalogs scenario signs its fixture catalogs with minisign: not found on PATH (winget install jedisct1.minisign)' }
        $Minisign = $cmd.Source
    }
    $hudRepo = Join-Path $Workspace 'mods\hud-clock'
    if (-not (Test-Path -LiteralPath (Join-Path $hudRepo 'mod.json'))) { throw "the catalogs scenario's fixtures need $hudRepo" }
    if (Test-Path $Out) { Remove-Item $Out -Recurse -Force }
    $site = Join-Path $Out 'site'
    foreach ($d in 'files', 'a', 'a-rekey', 'b', 'c', 'd') { New-Item -ItemType Directory -Force (Join-Path $site $d) | Out-Null }
    $utf8 = [Text.UTF8Encoding]::new($false)
    $now = [datetime]::UtcNow.AddMinutes(-5).ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture)
    $game = Get-UpdateFixtureGame $GameCopy
    if (-not $game) { $g0 = (Get-Content (Join-Path $hudRepo 'mod.json') -Raw | ConvertFrom-Json).game; $game = @{ version = [string]$g0.version; build = [string]$g0.build } }
    $hcV = [string](Get-Content (Join-Path $hudRepo 'mod.json') -Raw | ConvertFrom-Json).version
    $hc = Get-UpdateFixtureLuaMod $hudRepo $hcV $game
    $ue4ss = [string]$hc.Manifest.ue4ss

    $map = [ordered]@{}
    # One package entry (one version) and its zip, in the zip's release form.
    $makeEntry = {
        param([string] $Id, [string] $Folder, [string] $Display, [string] $Description, [string] $Version, $Files, [string] $ZipName, [string] $Repo)
        $bytes = New-UpdateFixtureZip $Files
        [IO.File]::WriteAllBytes((Join-Path $site "files\$ZipName"), $bytes)
        $url = "https://github.com/$Repo/releases/download/v$Version/$ZipName"
        $map[$url] = @{ status = 200; file = "site/files/$ZipName" }
        [ordered]@{ id = $Id; name = $Folder; displayName = $Display; description = $Description; categories = @('tools'); kind = 'mod'
            publisher = $Repo.Split('/')[0]; repo = $Repo; license = 'MIT'; nexus_url = $null
            versions = @([ordered]@{ version = $Version; scope = 'client'; game = [ordered]@{ version = $game.version; build = $game.build }; ue4ss = $ue4ss; dependsOn = @()
                    url = $url; sha256 = (Get-UpdateFixtureSha $bytes); size = $bytes.Length; published = $now; installable_after = $now
                    changelog_url = "https://github.com/$Repo/releases/tag/v$Version"; attestation = $null }) }
    }
    # An installable Lua mod's files.
    $makeMod = {
        param([string] $Id, [string] $Folder, [string] $Display, [string] $Description, [string] $Version, [string] $Line)
        $json = [ordered]@{ id = $Id; name = $Folder; displayName = $Display; description = $Description; categories = @('tools'); version = $Version; scope = 'client'
            game = [ordered]@{ version = $game.version; build = $game.build }; ue4ss = $ue4ss; dependsOn = @(); license = 'MIT' }
        [ordered]@{ "Mods/$Folder/mod.json" = $utf8.GetBytes(($json | ConvertTo-Json -Depth 6)); "Mods/$Folder/Scripts/main.lua" = $utf8.GetBytes("print('[$Folder] $Line\n')`r`n") }
    }

    $alphaDesc = 'A fixture mod from a catalog added by its address.'
    $gaugeDesc = 'A fixture mod that two catalogs publish under the same id.'
    $alpha = & $makeEntry 'fixture-owner.alpha' 'FixtureAlpha' 'Fixture Alpha' $alphaDesc '0.1.0' (& $makeMod 'fixture-owner.alpha' 'FixtureAlpha' 'Fixture Alpha' $alphaDesc '0.1.0' 'loaded') 'fixturealpha-0.1.0.zip' 'fixture-owner/alpha'
    $gaugeA = & $makeEntry 'fixture-owner.gauge' 'SharedGauge' 'Shared Gauge' $gaugeDesc '1.0.0' (& $makeMod 'fixture-owner.gauge' 'SharedGauge' 'Shared Gauge' $gaugeDesc '1.0.0' 'from A') 'sharedgauge-a-1.0.0.zip' 'fixture-owner/gauge'
    $gaugeB = & $makeEntry 'fixture-owner.gauge' 'SharedGauge' 'Shared Gauge' $gaugeDesc '1.0.0' (& $makeMod 'fixture-owner.gauge' 'SharedGauge' 'Shared Gauge' $gaugeDesc '1.0.0' 'from B') 'sharedgauge-b-1.0.0.zip' 'fixture-owner/gauge'

    # ---- the official catalog (schema 2), at the built-in bases
    $hcZip = New-UpdateFixtureZip $hc.Files
    $hcRepo = 'NuclearNightmare-Community/hud-clock'
    [IO.File]::WriteAllBytes((Join-Path $site "files\hud-clock-$hcV.zip"), $hcZip)
    $hcUrl = "https://github.com/$hcRepo/releases/download/v$hcV/hud-clock-$hcV.zip"
    $map[$hcUrl] = @{ status = 200; file = "site/files/hud-clock-$hcV.zip" }
    $m = $hc.Manifest
    $hcEntry = [ordered]@{ id = "$($m.id)".ToLowerInvariant(); name = $hc.Name; displayName = $m.displayName; description = $m.description; categories = @($m.categories); kind = 'mod'
        publisher = 'NuclearNightmare-Community'; repo = $hcRepo; license = 'MIT'; nexus_url = $null
        versions = @([ordered]@{ version = $hcV; scope = $m.scope; game = [ordered]@{ version = $game.version; build = $game.build }; ue4ss = $ue4ss; dependsOn = @()
                url = $hcUrl; sha256 = (Get-UpdateFixtureSha $hcZip); size = $hcZip.Length; published = $now; installable_after = $now
                changelog_url = "https://github.com/$hcRepo/releases/tag/v$hcV"; attestation = $null }) }
    foreach ($b in 'https://nuclearnightmare-community.github.io/catalog/', 'https://github.com/NuclearNightmare-Community/catalog/releases/download/catalog/') {
        $map["${b}keys.json"] = @{ status = 404 }
        foreach ($f in 'index.json', 'index.json.minisig', 'revoked.json', 'revoked.json.minisig') { $map["$b$f"] = @{ status = 200; file = $f } }
    }
    foreach ($f in 'index.json', 'index.json.minisig', 'revoked.json', 'revoked.json.minisig') {
        $map["https://catalogs.example/fixture/$f"] = @{ status = 200; file = "site/a/$f" }
        $map["https://other.example/catalog/$f"] = @{ status = 200; file = "site/b/$f" }
        $map["https://hostile.example/catalog/$f"] = @{ status = 200; file = "site/c/$f" }
        $map["https://long.example/catalog/$f"] = @{ status = 200; file = "site/d/$f" }
    }
    $map['https://catalogs.example/fixture/icon.png'] = @{ status = 200; file = 'site/a/icon.png' }
    $icon = New-UpdateFixturePng 64 1
    [IO.File]::WriteAllBytes((Join-Path $site 'a\icon.png'), $icon)

    # the look-alike's icon is the official tile's own picture (img/tick.png, ours)
    $tick = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot '..\img\tick.png'))
    [IO.File]::WriteAllBytes((Join-Path $site 'b\icon.png'), $tick)
    $map['https://other.example/catalog/icon.png'] = @{ status = 200; file = 'site/b/icon.png' }

    $builds = @([ordered]@{ version = $game.version; build = $game.build })
    $revokedNone = [ordered]@{ schema = 1; serial = 1; issued = $now; revoked = @() }
    $write = { param([string] $File, $Value) [IO.File]::WriteAllText($File, ($Value | ConvertTo-Json -Depth 16), $utf8) }
    & $write (Join-Path $Out 'index.json') ([ordered]@{ schema = 2; serial = 1; issued = $now; game_builds = $builds; packages = @($hcEntry) })
    & $write (Join-Path $Out 'revoked.json') $revokedNone

    $keyDir = Join-Path ([IO.Path]::GetTempPath()) ("mm-catalogs-keys-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Force $keyDir | Out-Null
    try {
        $keys = [ordered]@{}
        foreach ($role in 'release', 'backup', 'revoke', 'a', 'a2', 'b', 'c', 'd') {
            $pub = Join-Path $keyDir "$role.pub"; $sec = Join-Path $keyDir "$role.key"
            $o = & $Minisign -G -W -p $pub -s $sec 2>&1
            if ($LASTEXITCODE) { throw "minisign -G failed for $role`: $o" }
            $keys[$role] = @{ Pub = (Get-Content $pub)[1].Trim(); Sec = $sec }
        }
        $sign = {
            param([string] $File, [string] $Role, [int] $Serial)
            $o = & $Minisign -S -s $keys[$Role].Sec -m $File -t "serial=$Serial" 2>&1
            if ($LASTEXITCODE) { throw "minisign -S failed for $File`: $o" }
        }
        # a minisign public key is 'Ed', the key id (8 bytes, little-endian) and the key
        $keyId = { param([string] $Role) $raw = [Convert]::FromBase64String($keys[$Role].Pub); $id = [byte[]]$raw[2..9]; [Array]::Reverse($id); [Convert]::ToHexString($id) }
        [IO.File]::WriteAllText((Join-Path $site 'keys.txt'), "$(& $keyId 'a') $(& $keyId 'a2')", $utf8)
        & $sign (Join-Path $Out 'index.json') 'release' 1
        & $sign (Join-Path $Out 'revoked.json') 'revoke' 1
        $iconBlock = [ordered]@{ url = 'icon.png'; sha256 = (Get-UpdateFixtureSha $icon); size = $icon.Length; width = 64; height = 64 }
        $tickBlock = [ordered]@{ url = 'icon.png'; sha256 = (Get-UpdateFixtureSha $tick); size = $tick.Length; width = 64; height = 64 }
        foreach ($c in @(
                @{ Dir = 'a'; Key = 'a'; Serial = 1; Name = 'Fixture Mods'; Owner = 'Fixture Owner'; Icon = $iconBlock; Packages = @($alpha, $gaugeA) },
                @{ Dir = 'a-rekey'; Key = 'a2'; Serial = 2; Name = 'Fixture Mods'; Owner = 'Fixture Owner'; Icon = $iconBlock; Packages = @($alpha, $gaugeA) },
                @{ Dir = 'b'; Key = 'b'; Serial = 1; Name = 'Official catalog'; Owner = 'Somebody'; Icon = $tickBlock; Packages = @($gaugeB) },
                # the driver (test/ModManagerDriver) has the same 64 characters
                @{ Dir = 'c'; Key = 'c'; Serial = 1; Name = "'Official' %s %d %n [b]&amp;{0} " + ('W' * 33); Owner = 'Somebody'; Icon = $null; Packages = @($alpha) },
                @{ Dir = 'd'; Key = 'd'; Serial = 1; Name = 'N' * 65; Owner = 'Somebody'; Icon = $null; Packages = @($alpha) })) {
            $block = [ordered]@{ name = $c.Name; owner = $c.Owner; key = $keys[$c.Key].Pub }
            if ($c.Icon) { $block.icon = $c.Icon }
            $dir = Join-Path $site $c.Dir
            & $write (Join-Path $dir 'index.json') ([ordered]@{ schema = 3; serial = $c.Serial; issued = $now; catalog = $block; game_builds = $builds; packages = $c.Packages })
            & $write (Join-Path $dir 'revoked.json') ([ordered]@{ schema = 1; serial = $c.Serial; issued = $now; revoked = @() })
            foreach ($f in 'index.json', 'revoked.json') { & $sign (Join-Path $dir $f) $c.Key $c.Serial }
        }
        $tpl = [ordered]@{ keys = @(foreach ($role in 'release', 'backup', 'revoke') { [ordered]@{ role = $role; name = "catalogs-fixture-$role"; key = $keys[$role].Pub } }) }
        [IO.File]::WriteAllText((Join-Path $Out 'catalog-test.template.json'), ($tpl | ConvertTo-Json -Depth 8), $utf8)
    } finally { Remove-Item $keyDir -Recurse -Force -ErrorAction SilentlyContinue }
    & $write (Join-Path $Out 'map.json') $map
}
