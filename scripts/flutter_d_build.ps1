param(
  [string]$Command = '--version'
)

$cacheRoot = $env:XONOVO_CACHE_ROOT
if ([string]::IsNullOrWhiteSpace($cacheRoot)) {
  $cacheRoot = 'D:\WEB3_AI\.xonovo-cache'
}

$pubCache = Join-Path $cacheRoot 'pub-cache'
$gradleHome = Join-Path $cacheRoot 'gradle'
$tempDir = Join-Path $cacheRoot 'tmp'

New-Item -ItemType Directory -Path $pubCache -Force | Out-Null
New-Item -ItemType Directory -Path $gradleHome -Force | Out-Null
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

$env:PUB_CACHE = $pubCache
$env:GRADLE_USER_HOME = $gradleHome
$env:TMP = $tempDir
$env:TEMP = $tempDir

$disableGradleDaemon = $env:XONOVO_GRADLE_NO_DAEMON
if (
  ![string]::IsNullOrWhiteSpace($disableGradleDaemon) -and (
  $disableGradleDaemon -eq '1' -or
  $disableGradleDaemon.Equals('true', [System.StringComparison]::OrdinalIgnoreCase)
  )
) {
  $existingGradleOpts = $env:GRADLE_OPTS
  if ([string]::IsNullOrWhiteSpace($existingGradleOpts)) {
    $env:GRADLE_OPTS = '-Dorg.gradle.daemon=false'
  } else {
    $env:GRADLE_OPTS = "$existingGradleOpts -Dorg.gradle.daemon=false"
  }
}

$flutterBin = $env:FLUTTER_BIN
if ([string]::IsNullOrWhiteSpace($flutterBin)) {
  $flutterBin = 'D:\Flutter\flutter\bin\flutter.bat'
}

if (!(Test-Path $flutterBin)) {
  throw "Flutter binary not found: $flutterBin"
}

if ([string]::IsNullOrWhiteSpace($Command)) {
  $Command = '--version'
}
$flutterArgs = $Command.Split(' ', [System.StringSplitOptions]::RemoveEmptyEntries)
if ($flutterArgs.Count -eq 0) {
  $flutterArgs = @('--version')
}

if ($flutterArgs[0] -eq 'test') {
  $hasConcurrencyArg = $false
  foreach ($arg in $flutterArgs) {
    if ($arg.StartsWith('--concurrency=')) {
      $hasConcurrencyArg = $true
      break
    }
  }
  if (-not $hasConcurrencyArg) {
    $flutterArgs = $flutterArgs + @('--concurrency=1')
  }
}

Write-Host "XONOVO cache root: $cacheRoot"
Write-Host "PUB_CACHE: $pubCache"
Write-Host "GRADLE_USER_HOME: $gradleHome"
Write-Host "TEMP: $tempDir"
Write-Host "GRADLE_OPTS: $env:GRADLE_OPTS"
Write-Host "Flutter args: $($flutterArgs -join ' ')"

& $flutterBin @flutterArgs
exit $LASTEXITCODE
