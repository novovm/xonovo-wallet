param(
  [Parameter(Mandatory = $true)]
  [string]$ProjectRoot,
  [string]$BuildName = "",
  [string]$BuildNumber = "",
  [string[]]$DartDefine = @(),
  [string]$KeystorePath = "",
  [string]$StorePassword = "",
  [string]$KeyAlias = "",
  [string]$KeyPassword = "",
  [switch]$BuildReleaseArtifacts,
  [switch]$Clean
)

$ErrorActionPreference = "Stop"

function Invoke-FlutterCommand(
  [string]$CommandLine
) {
  Write-Host "[ready-check] flutter $CommandLine"
  $commandToRun = $CommandLine
  if ($CommandLine.Trim() -eq 'analyze') {
    $commandToRun = 'analyze --no-fatal-infos'
  }
  & "$PSScriptRoot\flutter_d_build.ps1" -Command $commandToRun
  if ($LASTEXITCODE -ne 0) {
    throw "flutter command failed: $commandToRun (exit=$LASTEXITCODE)"
  }
}

$resolvedRoot = (Resolve-Path $ProjectRoot).Path
Push-Location $resolvedRoot
try {
  Write-Host "[ready-check] project root: $resolvedRoot"
  Invoke-FlutterCommand "pub get"
  Invoke-FlutterCommand "analyze"
  Invoke-FlutterCommand "test"

  Invoke-FlutterCommand "build apk --debug"
  Invoke-FlutterCommand "build appbundle --debug"

  if ($BuildReleaseArtifacts.IsPresent) {
    Write-Host "[ready-check] release artifact generation requested"
    if ([string]::IsNullOrWhiteSpace($KeystorePath) `
        -or [string]::IsNullOrWhiteSpace($StorePassword) `
        -or [string]::IsNullOrWhiteSpace($KeyAlias) `
        -or [string]::IsNullOrWhiteSpace($KeyPassword)) {
      throw "Release artifacts requested but keystore args incomplete."
    }
    & "$PSScriptRoot\release_android_aab.ps1" `
      -KeystorePath $KeystorePath `
      -StorePassword $StorePassword `
      -KeyAlias $KeyAlias `
      -KeyPassword $KeyPassword `
      -BuildName $BuildName `
      -BuildNumber $BuildNumber `
      -DartDefine $DartDefine `
      -Clean:$Clean

    if ($LASTEXITCODE -ne 0) {
      throw "release_android_aab.ps1 failed (exit=$LASTEXITCODE)"
    }
  }

  $reportTime = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
  $report = "[ready-check] completed: $reportTime" | Out-String
  Write-Host $report.Trim()
}
finally {
  Pop-Location
}
