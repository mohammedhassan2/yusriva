# Package an existing Windows x64 release build.
$ErrorActionPreference = 'Stop'
$yusrivaRoot = Split-Path -Parent $PSScriptRoot
$yusrivaRelease = Join-Path $yusrivaRoot 'build/windows/x64/runner/Release'
$yusrivaSource = Join-Path $yusrivaRoot 'windows/packaging'
$yusrivaDist = Join-Path $yusrivaRoot 'build/distribution'
if (!(Test-Path -LiteralPath (Join-Path $yusrivaRelease 'yusriva.exe'))) {
  throw 'Run flutter build windows --release before packaging.'
}
$yusrivaSdkBin = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits/10/bin'
$yusrivaMakeAppx = Get-ChildItem -LiteralPath $yusrivaSdkBin -Directory |
  Where-Object { $_.Name -match '^\d+\.\d+\.\d+\.\d+$' } |
  Sort-Object { [version]$_.Name } -Descending |
  ForEach-Object { Join-Path $_.FullName 'x64/MakeAppx.exe' } |
  Where-Object { Test-Path -LiteralPath $_ } |
  Select-Object -First 1
if (!$yusrivaMakeAppx) { throw 'MakeAppx.exe is required from the Windows SDK.' }

[void][IO.Directory]::CreateDirectory($yusrivaDist)
$yusrivaStage = Join-Path $yusrivaDist ('msix-layout-' + [Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($yusrivaStage)
try {
  Get-ChildItem -LiteralPath $yusrivaRelease -Force |
    Copy-Item -Destination $yusrivaStage -Recurse -Force
  # Flutter can leave a debug kernel in the assets copied by an incremental release build.
  $yusrivaDebugKernel = Join-Path $yusrivaStage 'data/flutter_assets/kernel_blob.bin'
  if (Test-Path -LiteralPath $yusrivaDebugKernel -PathType Leaf) {
    Remove-Item -LiteralPath $yusrivaDebugKernel
  }
  Copy-Item -LiteralPath (Join-Path (Split-Path -Parent $yusrivaRoot) 'LICENSE') -Destination $yusrivaStage
  $yusrivaZip = Join-Path $yusrivaDist 'Yusriva-Windows-x64.zip'
  Compress-Archive -Path (Join-Path $yusrivaStage '*') -DestinationPath $yusrivaZip -Force
  Get-ChildItem -LiteralPath $yusrivaSource |
    Copy-Item -Destination $yusrivaStage -Recurse -Force
  $yusrivaMsix = Join-Path $yusrivaDist 'Yusriva-Windows-x64-test.msix'
  & $yusrivaMakeAppx pack /d $yusrivaStage /p $yusrivaMsix /o
  if ($LASTEXITCODE -ne 0) { throw "MakeAppx exited with code $LASTEXITCODE." }
} finally {
  $yusrivaResolved = (Resolve-Path -LiteralPath $yusrivaStage).Path
  $yusrivaDistRoot = (Resolve-Path -LiteralPath $yusrivaDist).Path
  if ((Split-Path -Parent $yusrivaResolved) -eq $yusrivaDistRoot -and
      (Split-Path -Leaf $yusrivaResolved) -match '^msix-layout-[a-f0-9]{32}$') {
    Remove-Item -LiteralPath $yusrivaResolved -Recurse -Force
  }
}

