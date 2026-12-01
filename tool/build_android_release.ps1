param([switch]$InitializeLocalKey)
$ErrorActionPreference = 'Stop'
$yusrivaRoot = Split-Path -Parent $PSScriptRoot
Push-Location $yusrivaRoot
try {
  if ([bool]$env:YUSRIVA_ANDROID_STORE_FILE -ne [bool]$env:YUSRIVA_ANDROID_STORE_PASSWORD) {
    throw 'Both signing inputs are required.'
  }
  if (!$env:YUSRIVA_ANDROID_STORE_FILE) {
    $yusrivaSigning = Join-Path $env:LOCALAPPDATA 'Yusriva/release-signing'
    $yusrivaKey = Join-Path $yusrivaSigning 'signing.p12'
    $yusrivaPasswordFile = Join-Path $yusrivaSigning 'password.dpapi'
    if (!(Test-Path -LiteralPath $yusrivaKey)) {
      if (!$InitializeLocalKey) { throw 'The permanent release key must be available before building an official APK.' }
      [void][IO.Directory]::CreateDirectory($yusrivaSigning)
      if (Test-Path -LiteralPath $yusrivaPasswordFile) { throw 'A signing credential exists without its keystore. Recover the original key before continuing.' }
      $yusrivaSecret = [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(36))
      $env:YUSRIVA_ANDROID_STORE_PASSWORD = $yusrivaSecret
      $yusrivaKeytool = Join-Path $env:JAVA_HOME 'bin/keytool.exe'
      & $yusrivaKeytool -genkeypair -keystore $yusrivaKey -storetype PKCS12 -storepass:env YUSRIVA_ANDROID_STORE_PASSWORD -alias release -keyalg RSA -keysize 4096 -validity 10000 -dname 'CN=Yusriva Release'
      if ($LASTEXITCODE -ne 0) { throw 'Release key generation failed' }
      ConvertTo-SecureString $yusrivaSecret -AsPlainText -Force |
        ConvertFrom-SecureString |
        Set-Content -LiteralPath $yusrivaPasswordFile -Encoding ascii
    } else {
      $yusrivaSecure = (Get-Content -Raw -LiteralPath $yusrivaPasswordFile).Trim() | ConvertTo-SecureString
      $env:YUSRIVA_ANDROID_STORE_PASSWORD = [Net.NetworkCredential]::new('', $yusrivaSecure).Password
    }
    $env:YUSRIVA_ANDROID_STORE_FILE = $yusrivaKey
  }
  if (!(Test-Path -LiteralPath $env:YUSRIVA_ANDROID_STORE_FILE)) { throw 'Release keystore is missing.' }

  & flutter --suppress-analytics --no-version-check build apk --release
  if ($LASTEXITCODE -ne 0) { throw 'Android release build failed.' }

  $yusrivaSdk = $env:ANDROID_SDK_ROOT
  if (!$yusrivaSdk) { $yusrivaSdk = $env:ANDROID_HOME }
  if (!$yusrivaSdk) { $yusrivaSdk = Join-Path $env:LOCALAPPDATA 'Android/sdk' }
  $yusrivaSdkTools = Get-ChildItem (Join-Path $yusrivaSdk 'build-tools') -Directory |
    Where-Object Name -Match '^\d+\.\d+\.\d+$' |
    Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
  $yusrivaApk = 'build/app/outputs/flutter-apk/app-release.apk'
  $yusrivaSignature = & (Join-Path $yusrivaSdkTools.FullName 'apksigner.bat') verify --print-certs $yusrivaApk
  if ($LASTEXITCODE -ne 0 -or ($yusrivaSignature -join ' ') -notmatch 'CN=Yusriva Release') {
    throw 'The APK did not verify with the Yusriva release certificate.'
  }
  $yusrivaMetadata = & (Join-Path $yusrivaSdkTools.FullName 'aapt.exe') dump badging $yusrivaApk
  if ($LASTEXITCODE -ne 0 -or ($yusrivaMetadata -join ' ') -notmatch "package: name='org\.yusriva\.yusriva'") {
    throw 'The APK application ID does not match the release.'
  }
  $yusrivaDist = New-Item -ItemType Directory -Force 'build/official'
  Copy-Item -LiteralPath $yusrivaApk -Destination (Join-Path $yusrivaDist.FullName 'Yusriva-Android.apk') -Force
  $yusrivaSignature | Where-Object { $_ -match 'certificate SHA-256 digest:' }
  $yusrivaMetadata | Where-Object { $_ -match '^(package:|sdkVersion:|targetSdkVersion:|application-label:|native-code:)' }
} finally {
  Remove-Item Env:YUSRIVA_ANDROID_STORE_PASSWORD,Env:YUSRIVA_ANDROID_STORE_FILE -ErrorAction SilentlyContinue
  Pop-Location
}

