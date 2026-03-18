param(
  [Parameter(Mandatory = $true)]
  [string]$KeystorePath,

  [Parameter(Mandatory = $true)]
  [string]$StorePassword,

  [Parameter(Mandatory = $true)]
  [string]$KeyAlias,

  [Parameter(Mandatory = $true)]
  [string]$KeyPassword,

  [string]$BuildName = "",
  [string]$BuildNumber = "",
  [string[]]$DartDefine = @(),
  [string]$OutputDir = "",
  [switch]$Clean
)

$ErrorActionPreference = "Stop"

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = (Resolve-Path (Join-Path $scriptRoot "..")).Path
$flutterBin = if ($env:FLUTTER_BIN -and $env:FLUTTER_BIN.Trim().Length -gt 0) {
  $env:FLUTTER_BIN.Trim()
} else {
  "D:\Flutter\flutter\bin\flutter.bat"
}

if (-not (Test-Path $KeystorePath)) {
  throw "Keystore not found: $KeystorePath"
}

$resolvedKeystore = (Resolve-Path $KeystorePath).Path -replace "\\", "/"
$keyPropertiesPath = Join-Path $projectRoot "android\key.properties"

$keyPropertiesContent = @(
  "storePassword=$StorePassword"
  "keyPassword=$KeyPassword"
  "keyAlias=$KeyAlias"
  "storeFile=$resolvedKeystore"
) -join [Environment]::NewLine

Set-Content -Path $keyPropertiesPath -Value $keyPropertiesContent -Encoding UTF8

Write-Host "[release-android] project: $projectRoot"
Write-Host "[release-android] key.properties: $keyPropertiesPath"

Push-Location $projectRoot
try {
  if ($Clean.IsPresent) {
    Write-Host "[release-android] flutter clean"
    & $flutterBin clean
  }

  Write-Host "[release-android] flutter pub get"
  & $flutterBin pub get

  $buildArgs = @("build", "appbundle", "--release")
  if ($BuildName.Trim().Length -gt 0) {
    $buildArgs += @("--build-name", $BuildName.Trim())
  }
  if ($BuildNumber.Trim().Length -gt 0) {
    $buildArgs += @("--build-number", $BuildNumber.Trim())
  }
  foreach ($define in $DartDefine) {
    if ($define -and $define.Trim().Length -gt 0) {
      $buildArgs += @("--dart-define", $define.Trim())
    }
  }

  Write-Host "[release-android] flutter $($buildArgs -join ' ')"
  & $flutterBin @buildArgs

  $aabPath = Join-Path $projectRoot "build\app\outputs\bundle\release\app-release.aab"
  if (-not (Test-Path $aabPath)) {
    throw "AAB not found: $aabPath"
  }

  $finalOutputDir = if ($OutputDir.Trim().Length -gt 0) {
    $OutputDir
  } else {
    Join-Path $projectRoot "build\releases\android"
  }
  New-Item -ItemType Directory -Force -Path $finalOutputDir | Out-Null

  $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
  $targetAab = Join-Path $finalOutputDir "xonovo-wallet-$timestamp.aab"
  Copy-Item -Path $aabPath -Destination $targetAab -Force

  Write-Host "[release-android] done"
  Write-Host "[release-android] source: $aabPath"
  Write-Host "[release-android] output: $targetAab"
}
finally {
  Pop-Location
}
