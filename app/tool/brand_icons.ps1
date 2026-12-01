# Regenerate the native icons from Yusriva's in-app mark on Windows.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function New-YusrivaIcon([int] $Pixels, [bool] $Rounded) {
  $yusrivaBitmap = [Drawing.Bitmap]::new($Pixels, $Pixels)
  $yusrivaCanvas = [Drawing.Graphics]::FromImage($yusrivaBitmap)
  $yusrivaCanvas.SmoothingMode = 'AntiAlias'
  $yusrivaCanvas.ScaleTransform($Pixels / 100.0, $Pixels / 100.0)
  $yusrivaGreen = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(22,109,96))
  if ($Rounded) {
    $yusrivaShape = [Drawing.Drawing2D.GraphicsPath]::new()
    $yusrivaShape.AddArc(3, 3, 48, 48, 180, 90)
    $yusrivaShape.AddArc(49, 3, 48, 48, 270, 90)
    $yusrivaShape.AddArc(49, 49, 48, 48, 0, 90)
    $yusrivaShape.AddArc(3, 49, 48, 48, 90, 90)
    $yusrivaShape.CloseFigure()
    $yusrivaCanvas.FillPath($yusrivaGreen, $yusrivaShape)
    $yusrivaShape.Dispose()
  } else {
    $yusrivaCanvas.FillRectangle($yusrivaGreen, 0, 0, 100, 100)
  }
  $yusrivaStem = [Drawing.Pen]::new([Drawing.Color]::White, 5)
  $yusrivaStem.StartCap = 'Round'
  $yusrivaStem.EndCap = 'Round'
  $yusrivaCanvas.DrawBezier($yusrivaStem, 37, 77, 39, 63, 51, 49, 65, 36)
  $yusrivaLeaves = [Drawing.Drawing2D.GraphicsPath]::new()
  $yusrivaLeaves.AddBezier(50,55,47,39,56,29,76,24)
  $yusrivaLeaves.AddBezier(76,24,73,42,66,53,50,55)
  $yusrivaLeaves.CloseFigure()
  $yusrivaLeaves.StartFigure()
  $yusrivaLeaves.AddBezier(43,64,33,62,25,53,24,39)
  $yusrivaLeaves.AddBezier(24,39,39,42,46,49,43,64)
  $yusrivaLeaves.CloseFigure()
  $yusrivaCanvas.FillPath([Drawing.Brushes]::White, $yusrivaLeaves)
  $yusrivaLeaves.Dispose()
  $yusrivaStem.Dispose()
  $yusrivaGreen.Dispose()
  $yusrivaCanvas.Dispose()
  return $yusrivaBitmap
}

function Save-YusrivaIcon([int] $Pixels, [string] $Path, [bool] $Rounded = $false) {
  $yusrivaBitmap = New-YusrivaIcon $Pixels $Rounded
  if (!$Rounded) {
    $yusrivaOpaque = $yusrivaBitmap.Clone(
      [Drawing.Rectangle]::new(0, 0, $Pixels, $Pixels),
      [Drawing.Imaging.PixelFormat]::Format24bppRgb
    )
    $yusrivaBitmap.Dispose()
    $yusrivaBitmap = $yusrivaOpaque
  }
  $yusrivaBitmap.Save($Path, [Drawing.Imaging.ImageFormat]::Png)
  $yusrivaBitmap.Dispose()
}

$yusrivaRoot = Split-Path -Parent $PSScriptRoot
$yusrivaAndroidSizes = @{mdpi=48; hdpi=72; xhdpi=96; xxhdpi=144; xxxhdpi=192}
foreach ($yusrivaDensity in $yusrivaAndroidSizes.Keys) {
  Save-YusrivaIcon $yusrivaAndroidSizes[$yusrivaDensity] (Join-Path $yusrivaRoot "android/app/src/main/res/mipmap-$yusrivaDensity/ic_launcher.png")
}
$yusrivaIosDir = Join-Path $yusrivaRoot 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
foreach ($yusrivaFile in Get-ChildItem -LiteralPath $yusrivaIosDir -Filter '*.png') {
  if ($yusrivaFile.Name -match '^Icon-App-(\d+(\.\d+)?)x.+@(\d)x\.png$') {
    Save-YusrivaIcon ([int]([double]$Matches[1] * [int]$Matches[3])) $yusrivaFile.FullName
  }
}
$yusrivaMacDir = Join-Path $yusrivaRoot 'macos/Runner/Assets.xcassets/AppIcon.appiconset'
foreach ($yusrivaFile in Get-ChildItem -LiteralPath $yusrivaMacDir -Filter '*.png') {
  if ($yusrivaFile.BaseName -match 'app_icon_(\d+)') {
    Save-YusrivaIcon ([int]$Matches[1]) $yusrivaFile.FullName $true
  }
}

$yusrivaSizes = @(16, 24, 32, 48, 64, 128, 256)
$yusrivaWindowsAssets = Join-Path $yusrivaRoot 'windows/packaging/Assets'
[void][IO.Directory]::CreateDirectory($yusrivaWindowsAssets)
Save-YusrivaIcon 44 (Join-Path $yusrivaWindowsAssets 'Square44.png') $true
Save-YusrivaIcon 150 (Join-Path $yusrivaWindowsAssets 'Square150.png') $true
Save-YusrivaIcon 50 (Join-Path $yusrivaWindowsAssets 'StoreLogo.png') $true
$yusrivaImages = foreach ($yusrivaSize in $yusrivaSizes) {
  $yusrivaBitmap = New-YusrivaIcon $yusrivaSize $true
  $yusrivaStream = [IO.MemoryStream]::new()
  $yusrivaBitmap.Save($yusrivaStream, [Drawing.Imaging.ImageFormat]::Png)
  @{ Size = $yusrivaSize; Data = $yusrivaStream.ToArray() }
  $yusrivaStream.Dispose()
  $yusrivaBitmap.Dispose()
}
$yusrivaIcoPath = Join-Path $yusrivaRoot 'windows/runner/resources/app_icon.ico'
$yusrivaOutput = [IO.BinaryWriter]::new([IO.File]::Create($yusrivaIcoPath))
try {
  $yusrivaOutput.Write([uint16]0)
  $yusrivaOutput.Write([uint16]1)
  $yusrivaOutput.Write([uint16]$yusrivaImages.Count)
  $yusrivaOffset = 6 + 16 * $yusrivaImages.Count
  foreach ($yusrivaImage in $yusrivaImages) {
    $yusrivaOutput.Write([byte]($yusrivaImage.Size % 256))
    $yusrivaOutput.Write([byte]($yusrivaImage.Size % 256))
    $yusrivaOutput.Write([uint16]0)
    $yusrivaOutput.Write([uint16]1)
    $yusrivaOutput.Write([uint16]32)
    $yusrivaOutput.Write([uint32]$yusrivaImage.Data.Length)
    $yusrivaOutput.Write([uint32]$yusrivaOffset)
    $yusrivaOffset += $yusrivaImage.Data.Length
  }
  foreach ($yusrivaImage in $yusrivaImages) { $yusrivaOutput.Write([byte[]]$yusrivaImage.Data) }
} finally {
  $yusrivaOutput.Dispose()
}

