param(
  [string]$MakeNsis = 'makensis.exe',
  [switch]$SkipBuild
)
$ErrorActionPreference = 'Stop'
$yusrivaRoot = Split-Path -Parent $PSScriptRoot
$yusrivaNsis = (Get-Command $MakeNsis -ErrorAction Stop).Source
$yusrivaCompilerData = Join-Path (Split-Path -Parent (Split-Path -Parent $yusrivaNsis)) 'share/nsis'
$yusrivaOldNsisDir = $env:NSISDIR
if (Test-Path -LiteralPath $yusrivaCompilerData) { $env:NSISDIR = $yusrivaCompilerData }
Push-Location $yusrivaRoot
try {
  if (!$SkipBuild) {
    & flutter --suppress-analytics --no-version-check build windows --release
    if ($LASTEXITCODE -ne 0) { throw 'Windows release build failed.' }
  }
  $yusrivaRelease = (Resolve-Path 'build/windows/x64/runner/Release').Path
  $yusrivaExecutable = Get-Item (Join-Path $yusrivaRelease 'yusriva.exe')
  $yusrivaVersion = $yusrivaExecutable.VersionInfo.ProductVersion -split '\+' | Select-Object -First 1
  if ($yusrivaVersion -notmatch '^\d+\.\d+\.\d+$') { throw 'Unexpected Windows product version.' }

  $yusrivaDist = (New-Item -ItemType Directory -Force 'build/official').FullName
  $yusrivaStage = (New-Item (Join-Path $yusrivaDist ('windows-stage-' + [Guid]::NewGuid().ToString('N'))) -ItemType Directory).FullName
  try {
    Copy-Item -Path (Join-Path $yusrivaRelease '*') -Destination $yusrivaStage -Recurse
    $yusrivaKernel = Join-Path $yusrivaStage 'data/flutter_assets/kernel_blob.bin'
    if (Test-Path -LiteralPath $yusrivaKernel) { Remove-Item -LiteralPath $yusrivaKernel }
    Copy-Item -LiteralPath @('../LICENSE', 'THIRD_PARTY_NOTICES.md') -Destination $yusrivaStage

    $yusrivaVswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
    $yusrivaVs = & $yusrivaVswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    $yusrivaVc = Get-ChildItem (Join-Path $yusrivaVs 'VC/Redist/MSVC') -Directory |
      Where-Object Name -Match '^\d+\.\d+\.\d+$' |
      Sort-Object { [version]$_.Name } -Descending |
      ForEach-Object {
        Get-ChildItem (Join-Path $_.FullName 'x64') -Directory -Filter 'Microsoft.VC*.CRT' -ErrorAction SilentlyContinue
      } | Select-Object -First 1
    if (!$yusrivaVc) { throw 'Visual C++ redistributable runtime files not found.' }
    Copy-Item -Path (Join-Path $yusrivaVc.FullName '*.dll') -Destination $yusrivaStage
    foreach ($yusrivaRequired in @('vcruntime140.dll','msvcp140.dll','flutter_windows.dll','sqlite3.dll','data/app.so')) {
      if (!(Test-Path -LiteralPath (Join-Path $yusrivaStage $yusrivaRequired))) { throw "Missing runtime file $yusrivaRequired" }
    }

    $yusrivaNotices = [IO.File]::OpenRead((Join-Path $yusrivaStage 'data/flutter_assets/NOTICES.Z'))
    try {
      $yusrivaText = [IO.File]::Create((Join-Path $yusrivaStage 'DEPENDENCY-LICENSES.txt'))
      try {
        $yusrivaMagic = $yusrivaNotices.ReadByte()
        $yusrivaNotices.Position = 0
        $yusrivaDecoder = if ($yusrivaMagic -eq 31) {
          [IO.Compression.GZipStream]::new($yusrivaNotices, [IO.Compression.CompressionMode]::Decompress)
        } else {
          [IO.Compression.ZLibStream]::new($yusrivaNotices, [IO.Compression.CompressionMode]::Decompress)
        }
        try { $yusrivaDecoder.CopyTo($yusrivaText) } finally { $yusrivaDecoder.Dispose() }
      } finally { $yusrivaText.Dispose() }
    } finally { $yusrivaNotices.Dispose() }

    $yusrivaZip = Join-Path $yusrivaDist 'Yusriva-Windows-Portable.zip'
    Compress-Archive -Path (Join-Path $yusrivaStage '*') -DestinationPath $yusrivaZip -Force
    $yusrivaPayload = Get-ChildItem -LiteralPath $yusrivaStage -Recurse
    $yusrivaRemovalLines = foreach ($yusrivaFile in ($yusrivaPayload | Where-Object { !$_.PSIsContainer })) {
      $yusrivaFileName = [IO.Path]::GetRelativePath($yusrivaStage,$yusrivaFile.FullName)
      'Delete "$INSTDIR\' + $yusrivaFileName + '"'
    }
    $yusrivaRemovalLines += foreach ($yusrivaFolder in ($yusrivaPayload | Where-Object PSIsContainer | Sort-Object { $_.FullName.Length } -Descending)) {
      $yusrivaFolderName = [IO.Path]::GetRelativePath($yusrivaStage,$yusrivaFolder.FullName)
      'RMDir "$INSTDIR\' + $yusrivaFolderName + '"'
    }
    $yusrivaIncludes = Join-Path $yusrivaDist ('uninstall-' + [Guid]::NewGuid().ToString('N') + '.nsh')
    Set-Content -LiteralPath $yusrivaIncludes -Value $yusrivaRemovalLines -Encoding utf8
    try {
      $yusrivaOutput = Join-Path $yusrivaDist 'Yusriva-Windows-Setup.exe'
      & $yusrivaNsis /V2 "/DOUTPUT=$yusrivaOutput" "/DPAYLOAD=$yusrivaStage" "/DREMOVALS=$yusrivaIncludes" "/DVERSION=$yusrivaVersion" "/DFILE_VERSION=$yusrivaVersion.0" "/DICON=$yusrivaRoot\windows\runner\resources\app_icon.ico" windows/packaging/Yusriva.nsi
      if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $yusrivaOutput)) { throw 'NSIS installer build failed.' }
    } finally {
      Remove-Item -LiteralPath $yusrivaIncludes
    }
    Get-Item -LiteralPath $yusrivaOutput,$yusrivaZip | Select-Object Name,Length
  } finally {
    $yusrivaResolved = (Resolve-Path -LiteralPath $yusrivaStage).Path
    if ((Split-Path -Parent $yusrivaResolved) -eq $yusrivaDist -and
        (Split-Path -Leaf $yusrivaResolved) -match '^windows-stage-[a-f0-9]{32}$') {
      Remove-Item -LiteralPath $yusrivaResolved -Recurse -Force
    }
  }
} finally {
  $env:NSISDIR = $yusrivaOldNsisDir
  Pop-Location
}

