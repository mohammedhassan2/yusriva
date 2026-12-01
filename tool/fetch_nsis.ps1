$ErrorActionPreference = 'Stop'
$yusrivaRoot = Split-Path -Parent $PSScriptRoot
$yusrivaTools = (New-Item -ItemType Directory -Force (Join-Path $yusrivaRoot 'build/launch-tools')).FullName
$yusrivaPackage = 'mingw-w64-x86_64-nsis-3.13-2-any.pkg.tar.zst'
$yusrivaHash = '92e4d39fff5acad5c314babc696d85cd94475831a84371bafff59f285a7a9aff'
$yusrivaArchive = Join-Path $yusrivaTools $yusrivaPackage
$yusrivaFolder = (New-Item -ItemType Directory -Force (Join-Path $yusrivaTools 'nsis-mingw64')).FullName
$yusrivaCompiler = Join-Path $yusrivaFolder 'mingw64/bin/makensis.exe'

# MSYS2 publishes a dependency-free portable compiler and its SHA-256.
if (!(Test-Path -LiteralPath $yusrivaArchive) -or (Get-FileHash -LiteralPath $yusrivaArchive).Hash -ine $yusrivaHash) {
  Invoke-WebRequest -Uri "https://repo.msys2.org/mingw/mingw64/$yusrivaPackage" -OutFile $yusrivaArchive -TimeoutSec 45
}
if ((Get-FileHash -LiteralPath $yusrivaArchive).Hash -ine $yusrivaHash) {
  throw 'NSIS package digest did not match MSYS2 metadata.'
}
if (!(Test-Path -LiteralPath $yusrivaCompiler)) {
  & tar.exe -xf $yusrivaArchive -C $yusrivaFolder
  if ($LASTEXITCODE -ne 0) { throw 'Failed to extract the NSIS package.' }
}
if (!(Test-Path -LiteralPath $yusrivaCompiler)) { throw 'NSIS compiler is missing.' }
$yusrivaCompiler

