<#
.SYNOPSIS
  Draws the Mod Manager's own images: the paused mark (v2 story 13), img/paused.png, two white bars on transparent,
  128x128; and Configure's custom-value marker (UI design system story 4), img/custom.png, a white disc on
  transparent, 32x32, tinted #e8b84a at runtime.
.DESCRIPTION
  The INSTALLED tab's state column shows the paused mark for a paused mod, tinted yellow by core.ui.image (so it stays
  white here), through { file = "img/paused.png" } (core story 50: core checks the PNG and imports a copy); Configure
  shows the marker through { file = "img/custom.png", minPx = 32 } beside a setting that differs from its default. The
  CATALOGS tab draws the official catalog's tile from img/tick.png (catalogs-by-url story 5). Our own work: plain
  shapes drawn with System.Drawing, as core's art/icons/draw.ps1 draws its icons. deploy.ps1 and build.ps1 copy the
  folder's PNGs ($ModImages in deploy-lib.ps1). Re-running it rewrites the file.
.EXAMPLE
  pwsh -File img/draw.ps1
#>
param([string] $Out = $PSScriptRoot)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$N = 128
$bmp = [System.Drawing.Bitmap]::new($N, $N, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
try {
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)
    $brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::White)
    # two bars, 28 wide and 88 high, 20 apart, centred (the mockup's paused mark)
    foreach ($x in 26, 74) {
        $p = [System.Drawing.Drawing2D.GraphicsPath]::new()
        $r = 6; $d = 2 * $r; $y = 20; $w = 28; $h = 88
        $p.AddArc($x, $y, $d, $d, 180, 90)
        $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
        $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
        $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
        $p.CloseFigure()
        $g.FillPath($brush, $p)
        $p.Dispose()
    }
    $brush.Dispose()
} finally { $g.Dispose() }
$file = Join-Path $Out 'paused.png'
$bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "wrote $file"

# Catalogs by URL (story 5): the official catalog's tile, a white tick on the tile's blue, 64x64 (the game's font has no
# tick glyph)
$N = 64
$bmp = [System.Drawing.Bitmap]::new($N, $N, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
try {
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::FromArgb(255, 56, 89, 124))
    $pen = [System.Drawing.Pen]::new([System.Drawing.Color]::White, 7)
    $g.DrawLines($pen, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new(16, 33), [System.Drawing.PointF]::new(28, 45), [System.Drawing.PointF]::new(49, 20)))
    $pen.Dispose()
} finally { $g.Dispose() }
$file = Join-Path $Out 'tick.png'
$bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "wrote $file"

# UI design system story 4: the custom-value marker, a white disc filling 32x32 (drawn as an 8-unit dot)
$N = 32
$bmp = [System.Drawing.Bitmap]::new($N, $N, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
try {
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)
    $brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::White)
    $g.FillEllipse($brush, 1, 1, $N - 2, $N - 2)
    $brush.Dispose()
} finally { $g.Dispose() }
$file = Join-Path $Out 'custom.png'
$bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host "wrote $file"
