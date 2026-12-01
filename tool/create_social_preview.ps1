# Compose the sharing image from the original brand mark and captured Flutter UI.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$yusrivaRoot = Split-Path -Parent $PSScriptRoot
$yusrivaAssets = Join-Path $yusrivaRoot 'site/assets'
Copy-Item (Join-Path $yusrivaRoot 'macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_128.png') (Join-Path $yusrivaAssets 'logo.png') -Force
$yusrivaBitmap = [Drawing.Bitmap]::new(1200,630)
$yusrivaCanvas = [Drawing.Graphics]::FromImage($yusrivaBitmap)
$yusrivaCanvas.SmoothingMode = 'AntiAlias'
$yusrivaCanvas.InterpolationMode = 'HighQualityBicubic'
$yusrivaCanvas.TextRenderingHint = 'AntiAliasGridFit'
$yusrivaGradient = [Drawing.Drawing2D.LinearGradientBrush]::new(
  [Drawing.Rectangle]::new(0,0,1200,630),
  [Drawing.Color]::FromArgb(13,47,39),
  [Drawing.Color]::FromArgb(27,91,75),
  31.0
)
$yusrivaCanvas.FillRectangle($yusrivaGradient,0,0,1200,630)
$yusrivaGradient.Dispose()

function Add-YusrivaBitmap([string]$Asset, [int]$X, [int]$Y, [int]$Width, [int]$Height) {
  $yusrivaImage = [Drawing.Image]::FromFile((Join-Path $yusrivaAssets $Asset))
  try { $yusrivaCanvas.DrawImage($yusrivaImage,$X,$Y,$Width,$Height) } finally { $yusrivaImage.Dispose() }
}

function Add-YusrivaText([string]$Value, [int]$Size, [string]$Color, [int]$X, [int]$Y) {
  $yusrivaFont = [Drawing.Font]::new('Segoe UI', $Size, 'Bold', [Drawing.GraphicsUnit]::Pixel)
  $yusrivaBrush = [Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml($Color))
  try { $yusrivaCanvas.DrawString($Value,$yusrivaFont,$yusrivaBrush,$X,$Y) } finally {
    $yusrivaFont.Dispose()
    $yusrivaBrush.Dispose()
  }
}

Add-YusrivaBitmap 'logo.png' 58 62 62 62
Add-YusrivaText 'Yusriva' 34 '#F3FBF6' 132 65
Add-YusrivaText 'Progress,' 67 '#F4FBF7' 55 208
Add-YusrivaText 'made simple.' 66 '#A2DEC9' 55 292
Add-YusrivaText 'Make time for your projects.' 23 '#D4E8DE' 61 411

$yusrivaFrame = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(9,38,31))
try {
  $yusrivaCanvas.FillRectangle($yusrivaFrame,534,134,604,350)
  Add-YusrivaBitmap 'desktop.png' 543 143 586 332
  $yusrivaCanvas.FillRectangle($yusrivaFrame,975,276,164,320)
  Add-YusrivaBitmap 'mobile.png' 982 283 150 300
} finally { $yusrivaFrame.Dispose() }

$yusrivaCanvas.Dispose()
$yusrivaBitmap.Save((Join-Path $yusrivaAssets 'social.png'),[Drawing.Imaging.ImageFormat]::Png)
$yusrivaBitmap.Dispose()

