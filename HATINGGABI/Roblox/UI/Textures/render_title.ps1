# Renders the GASOLINAHAN loading title to title_gasolinahan_1.png (left) and _2.png (right).
# Roblox shrinks uploads to 1024 px, so the title is drawn 2048 px wide and cut into two tiles.
# Font: Bloodie Curse by Glotta Studio (glottastudio.com), SIL Open Font License.
# The .ttf is not kept in the repo.
# Usage: powershell -File render_title.ps1 -Font "path\to\BloodieCurse-Regular.ttf"
param([string]$Font = "$env:USERPROFILE\Downloads\bloodie-curse\BloodieCurse-Regular.ttf", [string]$OutDir = $PSScriptRoot)
Add-Type -AssemblyName System.Drawing

$fonts = New-Object System.Drawing.Text.PrivateFontCollection
$fonts.AddFontFile((Resolve-Path $Font).Path)

$path = New-Object System.Drawing.Drawing2D.GraphicsPath
$path.AddString("GASOLINAHAN", $fonts.Families[0], 0, 1200, (New-Object System.Drawing.PointF 0, 0), [System.Drawing.StringFormat]::GenericTypographic)
$b = $path.GetBounds()

$pad = 12
$width = 2048
$scale = ($width - 2 * $pad) / $b.Width
$height = [int][math]::Ceiling($b.Height * $scale + 2 * $pad)
$m = New-Object System.Drawing.Drawing2D.Matrix
$m.Translate($pad, $pad)
$m.Scale($scale, $scale)
$m.Translate(-$b.X, -$b.Y)
$path.Transform($m)

$bmp = New-Object System.Drawing.Bitmap $width, $height, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = 'AntiAlias'
$g.PixelOffsetMode = 'HighQuality'

# a thin, hard pale edge (no soft glow) keeps the dark red readable on the night picture
$pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(190, 232, 214, 200)), 7
$pen.LineJoin = 'Round'
$g.DrawPath($pen, $path)
$rect = New-Object System.Drawing.Rectangle 0, 0, $width, $height
$top = [System.Drawing.Color]::FromArgb(255, 158, 8, 8)
$bottom = [System.Drawing.Color]::FromArgb(255, 104, 0, 0)
$brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, $top, $bottom, 90.0
$g.FillPath($brush, $path)
$g.Dispose()

$half = $width / 2
foreach ($i in 0, 1) {
	$tile = $bmp.Clone((New-Object System.Drawing.Rectangle ($i * $half), 0, $half, $height), $bmp.PixelFormat)
	$tile.Save("$OutDir\title_gasolinahan_$($i + 1).png", [System.Drawing.Imaging.ImageFormat]::Png)
	$tile.Dispose()
}
$bmp.Dispose(); $path.Dispose()
"saved 2 tiles of ${half}x$height"
