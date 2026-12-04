param([string]$JavaHome)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot

# Select an already installed JDK without modifying Flutter or Windows settings.
$javaCandidates = @()
if ($JavaHome) {
    $javaCandidates = @($JavaHome)
} else {
    if ($env:JAVA_HOME) { $javaCandidates += $env:JAVA_HOME }
    $userJdks = Join-Path $env:USERPROFILE '.jdks'
    if (Test-Path -LiteralPath $userJdks) {
        $javaCandidates += Get-ChildItem -LiteralPath $userJdks -Directory | Select-Object -ExpandProperty FullName
    }
    $javaCandidates += Join-Path $env:ProgramFiles 'Android\Android Studio\jbr'
}
$selectedJdk = $null
foreach ($candidate in ($javaCandidates | Select-Object -Unique)) {
    $releaseFile = Join-Path $candidate 'release'
    if ((Test-Path -LiteralPath $releaseFile) -and (Test-Path -LiteralPath (Join-Path $candidate 'bin\java.exe'))) {
        $versionLine = Get-Content -LiteralPath $releaseFile | Where-Object { $_ -match '^JAVA_VERSION=' } | Select-Object -First 1
        if ($versionLine -match '^JAVA_VERSION="(17|21)[.\"]') { $selectedJdk = $candidate; break }
    }
}
if (-not $selectedJdk) { throw 'JDK 17 or 21 is required. Run again with -JavaHome "path-to-jdk".' }

$previousJavaHome = $env:JAVA_HOME
Push-Location $projectRoot
try {
    flutter pub get
    if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency installation failed.' }
    $env:JAVA_HOME = $selectedJdk
    $lanDefine = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('LAN_TESTING=true'))
    Push-Location (Join-Path $projectRoot 'android')
    try {
        .\gradlew.bat :app:assembleRelease -PlanTesting=true "-Pdart-defines=$lanDefine" --no-daemon
        if ($LASTEXITCODE -ne 0) { throw 'LAN APK build failed.' }
    } finally { Pop-Location }
    $apkCandidates = @(
        (Join-Path $projectRoot 'build\app\outputs\flutter-apk\app-release.apk'),
        (Join-Path $projectRoot 'build\app\outputs\apk\release\app-release.apk')
    )
    $apk = $apkCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (-not $apk) { throw 'Gradle finished but the APK was not found.' }
    Write-Host "APK LAN : $apk"
} finally {
    $env:JAVA_HOME = $previousJavaHome
    Pop-Location
}
