<#
.SYNOPSIS
  Pure helpers for deploy.ps1 (dot-source it), testable on their own (test/unit/deploy_test.ps1).
  Version needs use the same rule as core's nucleus.semver (api-contract.md, "Versioning"; core story 18): a need is
  a minimum. ">=X.Y.Z", the old caret form "^X.Y.Z" and a bare "X.Y.Z" all mean "this version or newer", and a need
  below the installed core's compatibility floor (its mod.json "compat.floor") is refused. Versions are plain
  MAJOR.MINOR.PATCH; anything else is not a version.
.EXAMPLE
  . ./deploy-lib.ps1; Test-VersionNeed -Version '0.4.0' -Need '>=0.2.0'   # ok
#>

# The Scripts/ files a deploy installs and a release ships under ue4ss/Mods/<name>/Scripts/ (deploy.ps1 and
# build.ps1 both use this list).
$ModScripts = 'main.lua', 'json.lua', 'inventory.lua', 'strings.lua', 'screen.lua', 'status.lua', 'modstxt.lua', 'files.lua', 'state.lua', 'catalog.lua', 'browse.lua', 'rows.lua', 'report.lua', 'manager.lua', 'catalogs.lua', 'added.lua', 'catview.lua', 'catdialog.lua', 'need.lua'
# v2 story 13: the img/ files a deploy installs and a release ships under ue4ss/Mods/<name>/img/ (our own art: img/draw.ps1).
$ModImages = 'paused.png', 'custom.png', 'tick.png'
# Catalogs by URL: Lua can't create a folder, so the one added catalogs' icons are copied into ships with this file.
$ModIconsDir, $ModIconsFile = 'catalog-icons', 'readme.txt'

# Core's id (distribution story 13, mod-ids.md).
$CoreId = 'nuclearnightmare-community.nucleus'

# ConvertTo-ModId <id> -> the normalized id, or $null (dev-only; no message): the rule of core's nucleus.modid
# (mod-ids.md "Normalizer"): lowercase; github.com/<owner>.<mod> -> <owner>.<mod>; [a-z0-9-] owner and mod part;
# other hosts, www./http(s):// and a bare id refused; at most 200 characters. test/unit/deploy_test.ps1 runs it over
# the workspace's shared cases (tools/release/tests/modid-cases.json).
function ConvertTo-ModId {
    param([AllowNull()] [AllowEmptyString()] [object] $Id)
    if ($Id -isnot [string] -or $Id.Length -eq 0 -or $Id.Length -gt 200) { return $null }
    # Non-ASCII is never part of an id; refusing it first keeps ToLowerInvariant from mapping, say, the Kelvin sign to k.
    if ($Id -cnotmatch '\A[\x00-\x7F]*\z') { return $null }
    $s = $Id.ToLowerInvariant()
    if ($s.StartsWith('github.com/')) { $s = $s.Substring(11) }
    if ($s.StartsWith('www.')) { return $null }
    if ($s -cnotmatch '\A[a-z0-9-]+\.[a-z0-9-]+\z') { return $null }
    return $s
}

# Test-CoreId <id> -> $true when the id names Nucleus (through the normalizer).
function Test-CoreId {
    param([AllowNull()] [AllowEmptyString()] [object] $Id)
    return (ConvertTo-ModId $Id) -eq $CoreId
}

# ConvertTo-Semver '0.2.0' -> @{ Major = 0; Minor = 2; Patch = 0 }, or $null when the text isn't plain semver
# (ASCII digits only, 1-9 per part, nothing after the patch, not even a newline).
function ConvertTo-Semver {
    param([AllowNull()] [AllowEmptyString()] [object] $Text)
    if ($Text -isnot [string]) { return $null }
    if ($Text -notmatch '\A([0-9]{1,9})\.([0-9]{1,9})\.([0-9]{1,9})\z') { return $null }
    return @{ Major = [int]$Matches[1]; Minor = [int]$Matches[2]; Patch = [int]$Matches[3] }
}

# ConvertFrom-VersionNeed '>=0.2.0' -> the minimum as ConvertTo-Semver gives it, or $null when the text isn't
# ">=X.Y.Z", "^X.Y.Z" or "X.Y.Z" (at most 64 bytes, as core's semver.parseNeed).
function ConvertFrom-VersionNeed {
    param([AllowNull()] [AllowEmptyString()] [object] $Need)
    if ($Need -isnot [string] -or $Need.Length -eq 0 -or $Need.Length -gt 64) { return $null }
    $body = if ($Need.StartsWith('>=')) { $Need.Substring(2) } elseif ($Need.StartsWith('^')) { $Need.Substring(1) } else { $Need }
    return ConvertTo-Semver $body
}

# Compare-Semver a b -> -1 | 0 | 1 for two ConvertTo-Semver results.
function Compare-Semver {
    param([Parameter(Mandatory)] $A, [Parameter(Mandatory)] $B)
    foreach ($k in 'Major', 'Minor', 'Patch') { if ($A[$k] -ne $B[$k]) { return $(if ($A[$k] -lt $B[$k]) { -1 } else { 1 }) } }
    return 0
}

# Test-VersionNeed -Version <have> -Need <need> [-Floor <floor>] -> 'ok' | 'core-too-old' | 'mod-too-old' | 'bad-have',
# as core's semver.check: 'bad-have' when the installed version isn't plain semver (an installed mod.json we don't
# control: simply not compatible), 'core-too-old' when it is below the need's minimum, 'mod-too-old' when the minimum
# is below the floor. A floor that is missing or not plain semver means no floor. A need that isn't ">=X.Y.Z",
# "^X.Y.Z" or "X.Y.Z" throws (it's our own mod.json, so that's a bug to fix, not a reason to refuse an install).
function Test-VersionNeed {
    param(
        [AllowNull()] [AllowEmptyString()] [object] $Version,
        [Parameter(Mandatory)] [AllowEmptyString()] [string] $Need,
        [AllowNull()] [AllowEmptyString()] [object] $Floor
    )
    $n = ConvertFrom-VersionNeed $Need
    if (-not $n) { throw "unsupported version need '$Need' (only >=MAJOR.MINOR.PATCH, ^MAJOR.MINOR.PATCH or MAJOR.MINOR.PATCH)" }
    $h = ConvertTo-Semver $Version
    if (-not $h) { return 'bad-have' }
    if ((Compare-Semver $h $n) -lt 0) { return 'core-too-old' }
    $f = ConvertTo-Semver $Floor
    if ($f -and (Compare-Semver $n $f) -lt 0) { return 'mod-too-old' }
    return 'ok'
}

# Edit-ModsTxt -Lines <mods.txt lines> -Remove <names> -Add <names in order> [-Disabled <names>] -After <name> -> new
# lines. Drops every line of each name in -Remove, -Add and -Disabled (enabled or not), then inserts "<name> : 1" for
# each of -Add and "<name> : 0" for each of -Disabled, in that order: right below -After's line when that line is
# above "Keybinds : 1"; otherwise right above Keybinds (AGENTS.md: never appended at the end), or at the end only when
# there is no Keybinds line at all. Other lines keep their order.
function Edit-ModsTxt {
    param(
        [AllowEmptyCollection()] [string[]] $Lines = @(),
        [string[]] $Remove = @(),
        [string[]] $Add = @(),
        [string[]] $Disabled = @(),
        [string] $After
    )
    $names = @($Remove) + @($Add) + @($Disabled) | Where-Object { $_ }
    $kept = [Collections.Generic.List[string]]::new()
    foreach ($l in $Lines) {
        $drop = $false
        foreach ($n in $names) { if ($l -match ('^\s*' + [regex]::Escape($n) + '\s*:')) { $drop = $true; break } }
        if (-not $drop) { $kept.Add($l) }
    }
    $Add = @($Add | Where-Object { $_ }); $Disabled = @($Disabled | Where-Object { $_ })
    if (-not $Add -and -not $Disabled) { return , $kept.ToArray() }
    $k = -1; $a = -1
    for ($i = 0; $i -lt $kept.Count; $i++) {
        if ($k -lt 0 -and $kept[$i] -match '^\s*Keybinds\s*:') { $k = $i }
        if ($After -and $a -lt 0 -and $kept[$i] -match ('^\s*' + [regex]::Escape($After) + '\s*:')) { $a = $i }
    }
    $at = if ($a -ge 0 -and ($k -lt 0 -or $a -lt $k)) { $a + 1 } elseif ($k -ge 0) { $k } else { $kept.Count }
    $kept.InsertRange($at, [string[]](@($Add | ForEach-Object { "$_ : 1" }) + @($Disabled | ForEach-Object { "$_ : 0" })))
    return , $kept.ToArray()
}

# Get-ModsTxtState -Lines <lines> -Name <name> -> 'enabled' | 'disabled' | 'absent' (the first line for that name).
function Get-ModsTxtState {
    param([AllowEmptyCollection()] [string[]] $Lines = @(), [Parameter(Mandatory)] [string] $Name)
    foreach ($l in $Lines) {
        if ($l -match ('^\s*' + [regex]::Escape($Name) + '\s*:\s*(\d+)')) { return $(if ($Matches[1] -eq '1') { 'enabled' } else { 'disabled' }) }
    }
    return 'absent'
}

# Read-ModsTxt <path> -> @{ Lines; Newline; Trailing; Bom }: the lines plus how the file ends them, so
# Write-ModsTxt writes back byte-identical text when the lines are unchanged.
function Read-ModsTxt {
    param([Parameter(Mandatory)] [string] $Path)
    $bytes = [IO.File]::ReadAllBytes($Path)
    $bom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    $text = [Text.Encoding]::UTF8.GetString($bytes, $(if ($bom) { 3 } else { 0 }), $bytes.Length - $(if ($bom) { 3 } else { 0 }))
    $nl = if ($text -match "`r`n") { "`r`n" } else { "`n" }
    $trailing = $text.EndsWith("`n")
    $body = if ($trailing) { $text.Substring(0, $text.Length - $(if ($text.EndsWith("`r`n")) { 2 } else { 1 })) } else { $text }
    $lines = if ($body.Length) { [string[]]($body -split "`r?`n") } else { [string[]]@() }
    return @{ Lines = $lines; Newline = $nl; Trailing = $trailing; Bom = $bom }
}
function Write-ModsTxt {
    param([Parameter(Mandatory)] [string] $Path, [Parameter(Mandatory)] $File, [AllowEmptyCollection()] [string[]] $Lines = @())
    $text = ($Lines -join $File.Newline) + $(if ($File.Trailing -and $Lines.Count) { $File.Newline } else { '' })
    [IO.File]::WriteAllText($Path, $text, [Text.UTF8Encoding]::new([bool]$File.Bom))
}

# ---- Mod Manager v2 story 3: the apply scenario's staged changes (deploy.ps1 stages plan A; run.ps1's "stage B" and
# "stage C" requests stage the others in the VM). Written by core's own plan writer (Nucleus's
# native/test/New-StagedPlan.ps1), never by hand here: the plan format is core's.
# The fixtures' mod folders, in order: A, B, C.
function Get-ApplyFixtures([Parameter(Mandatory)] [string] $Name) { "${Name}ApplyA", "${Name}ApplyB", "${Name}ApplyC" }
# Where the game folder's mods are, as a plan target says it (relative to the folder holding NuclearNightmare\).
$ApplyModsRel = 'NuclearNightmare\Binaries\Win64\ue4ss\Mods'
# The file of A that the runner locks in session 3 and plan C tries to overwrite (relative to the game folder; the
# path core's result names).
function Get-ApplyLockTarget([Parameter(Mandatory)] [string] $Name) { "$ApplyModsRel\${Name}ApplyA\Scripts\main.lua" }
# Get-ApplyPlanOps -Repo <this repo> -Name <mod.json name> -Plan A|B|C -> New-StagedPlan's -Ops.
#   A, B: the fixture's mod.json and Scripts\main.lua, then "<fixture> on" in mods.txt.
#   C:    C's own two files first, then a different Scripts\main.lua over A's (the locked file), then "C on": the locked
#         put fails after C's files were written, so the rollback is observable (C's files gone, A's byte-identical).
function Get-ApplyPlanOps {
    param([Parameter(Mandatory)] [string] $Repo, [Parameter(Mandatory)] [string] $Name, [Parameter(Mandatory)] [ValidateSet('A', 'B', 'C')] [string] $Plan)
    $mod = "${Name}Apply$Plan"
    $src = Join-Path $Repo "test\$mod"
    $ops = @(
        @{ Op = 'put'; Owner = $mod; Target = "$ApplyModsRel\$mod\mod.json"; Source = (Join-Path $src 'mod.json') }
        @{ Op = 'put'; Owner = $mod; Target = "$ApplyModsRel\$mod\Scripts\main.lua"; Source = (Join-Path $src 'Scripts\main.lua') }
    )
    if ($Plan -eq 'C') {
        $ops += @{ Op = 'put'; Owner = $mod; Target = (Get-ApplyLockTarget $Name); Text = "-- Written by plan C of the Mod Manager's apply scenario: never applied (the file is locked).`nprint(`"[${Name}ApplyA] overwritten by plan C\n`")`n" }
    }
    $ops + @(@{ Op = 'modstxt'; Name = $mod; Value = 'on' })
}
# New-ApplyPlan -Writer <New-StagedPlan.ps1> -Data <ue4ss\<Core>Data> -Repo -Name -Plan -> the plan's txn.
function New-ApplyPlan {
    param([Parameter(Mandatory)] [string] $Writer, [Parameter(Mandatory)] [string] $Data, [Parameter(Mandatory)] [string] $Repo,
        [Parameter(Mandatory)] [string] $Name, [Parameter(Mandatory)] [ValidateSet('A', 'B', 'C')] [string] $Plan)
    if (-not (Test-Path -LiteralPath $Writer)) { throw "core's plan writer is missing: $Writer (Nucleus 0.24.0's native/test/New-StagedPlan.ps1)" }
    & $Writer -Data $Data -Ops (Get-ApplyPlanOps -Repo $Repo -Name $Name -Plan $Plan)
}
# Test-ApplyPlanOurs -Plan <staged\plan.txt> -Name <mod.json name> -> $true when every operation of that plan names
# only the apply scenario's fixtures (owner, modstxt name, and a target in their folders): a plan deploy.ps1 may clear.
function Test-ApplyPlanOurs {
    param([Parameter(Mandatory)] [string] $Plan, [Parameter(Mandatory)] [string] $Name)
    if (-not (Test-Path -LiteralPath $Plan -PathType Leaf)) { return $false }
    $ours = Get-ApplyFixtures $Name
    $ops = 0
    foreach ($l in [IO.File]::ReadAllLines($Plan)) {
        $f = $l -split "`t"
        switch ($f[0]) {
            { $_ -in 'nucleus-plan', 'txn', '' } { continue }
            'put' { $ops++; if ($f.Count -ne 5 -or $f[1] -cnotin $ours -or $f[4] -notmatch ('^' + [regex]::Escape($ApplyModsRel) + '\\(' + ($ours -join '|') + ')\\')) { return $false } }
            'delete' { $ops++; if ($f.Count -ne 4 -or $f[1] -cnotin $ours -or $f[3] -notmatch ('^' + [regex]::Escape($ApplyModsRel) + '\\(' + ($ours -join '|') + ')\\')) { return $false } }
            'modstxt' { $ops++; if ($f.Count -ne 3 -or $f[1] -cnotin $ours) { return $false } }
            default { return $false }
        }
    }
    return $ops -gt 0
}

# The FILES check of run.ps1 (the Mod Manager writes nothing in story 3).
# The state of a copy: mods.txt's SHA-256 and the file names under Content/Paks and Content/Paks/LogicMods.
function Get-FileState([string] $instance) {
    $mt = Join-Path $instance 'NuclearNightmare\Binaries\Win64\ue4ss\Mods\mods.txt'
    $pk = Join-Path $instance 'NuclearNightmare\Content\Paks'
    $names = { param($d) if (Test-Path $d) { (@(Get-ChildItem -LiteralPath $d -File -Force | ForEach-Object Name | Sort-Object) -join '|') } else { '' } }
    [pscustomobject]@{
        ModsTxt = if (Test-Path $mt) { (Get-FileHash -LiteralPath $mt -Algorithm SHA256).Hash } else { 'missing' }
        Paks = & $names $pk
        LogicMods = & $names (Join-Path $pk 'LogicMods')
    }
}
# "[run.ps1] FILES unchanged" or "[run.ps1] FILES changed: <what>" (or "not recorded"), appended to the kept log.
function Get-FilesLine($before, $after) {
    if (-not $before -or -not $after) { return '[run.ps1] FILES not recorded' }
    $what = @()
    if ($before.ModsTxt -ne $after.ModsTxt) { $what += "mods.txt sha256 $($before.ModsTxt) -> $($after.ModsTxt)" }
    foreach ($k in 'Paks', 'LogicMods') {
        if ($before.$k -ne $after.$k) {
            $b = @($before.$k -split '\|' | Where-Object { $_ }); $a = @($after.$k -split '\|' | Where-Object { $_ })
            $gone = @($b | Where-Object { $_ -notin $a }); $new = @($a | Where-Object { $_ -notin $b })
            $what += "$k$(if ($gone) { ' removed ' + ($gone -join ',') })$(if ($new) { ' added ' + ($new -join ',') })"
        }
    }
    if ($what) { return "[run.ps1] FILES changed: $($what -join '; ')" }
    return '[run.ps1] FILES unchanged'
}

# Update-NeedLua <repo>: the core version this mod needs is mod.json's dependsOn; Scripts/need.lua (generated, committed)
# carries it to the Lua. When the workspace's tools/release/need.ps1 is found (<ws>/mods/<name>[/.worktrees/<x>] by git's
# common dir), run it so need.lua matches mod.json. Not found (CI, a clone at a release tag): touch nothing. Either way,
# throw when mod.json depends on core and Scripts/need.lua is missing.
function Update-NeedLua {
    param([Parameter(Mandatory)] [string] $Repo)
    $tool = $null
    $common = git -C $Repo rev-parse --path-format=absolute --git-common-dir 2>$null
    if ($LASTEXITCODE -eq 0 -and $common) {
        $main = Split-Path -Parent ($common | Select-Object -First 1)
        $mods = Split-Path -Parent $main
        if ($mods -and (Split-Path -Leaf $mods) -eq 'mods') {
            $cand = Join-Path (Join-Path (Split-Path -Parent $mods) 'tools\release') 'need.ps1'
            if (Test-Path -LiteralPath $cand -PathType Leaf) { $tool = $cand }
        }
    }
    if ($tool) {
        $out = & pwsh -NoProfile -NonInteractive -File $tool -Repo $Repo 2>&1
        if ($LASTEXITCODE -ne 0) { throw "need.ps1 failed: $($out -join ' ')" }
    }
    $mj = Join-Path $Repo 'mod.json'
    if (Test-Path -LiteralPath $mj -PathType Leaf) {
        $mod = Get-Content -LiteralPath $mj -Raw | ConvertFrom-Json
        $dep = @($mod.dependsOn | Where-Object { Test-CoreId $_.id })
        if ($dep.Count -gt 0 -and -not (Test-Path -LiteralPath (Join-Path $Repo 'Scripts\need.lua') -PathType Leaf)) {
            throw "Scripts/need.lua is missing: mod.json depends on core. Run tools/release/need.ps1 -Repo <repo> and commit it."
        }
    }
}
