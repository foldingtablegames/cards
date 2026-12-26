<#
.SYNOPSIS
    Everyday Android commands for Folding Table: emulator, run, build, screenshots.

.DESCRIPTION
    Run tool\windows\setup-android.ps1 once first.

    Commands
      emulator [-Avd NAME]       Start an emulator (phone by default) and wait for it to boot
      run [-Server S] [-Avd N]   Start the emulator if needed and `flutter run` the app with hot reload
      server                     Start the local game server (port 8080) in a new window
      build [-Release] [-Bundle] Build an APK (or an .aab for Google Play with -Bundle); add -Flavor fdroid for F-Droid
      install                    Build a debug APK and install it on the running emulator/device
      screenshot [-Out FILE]     Save a PNG of the emulator screen (default: build\screenshots\)
      devices                    List emulators and connected devices
      doctor                     flutter doctor -v
      help                       Show this text

    -Flavor picks the store build (app\android\app\build.gradle.kts):
      play    Google Play (default)
      fdroid  F-Droid; release builds are unsigned unless android\key.properties exists

    -Server picks the build-time server address (app\config):
      local   http://10.0.2.2:8080, the server from `android.ps1 server` (default for run)
      prod    https://foldingtable.cards
      none    no server baked in; solo and bot games only

.EXAMPLE
    .\tool\windows\android.ps1 run
.EXAMPLE
    .\tool\windows\android.ps1 run -Avd FoldingTable_Tablet -Server prod
.EXAMPLE
    .\tool\windows\android.ps1 build -Release -Bundle
.EXAMPLE
    .\tool\windows\android.ps1 build -Release -Flavor fdroid
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('emulator', 'run', 'server', 'build', 'install', 'screenshot', 'devices', 'doctor', 'help')]
    [string]$Command = 'help',

    [string]$Avd = 'FoldingTable_Phone',

    [ValidateSet('local', 'prod', 'none')]
    [string]$Server,

    [ValidateSet('play', 'fdroid')]
    [string]$Flavor = 'play',

    [switch]$Release,
    [switch]$Bundle,
    [string]$Out
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$AppDir = Join-Path $RepoRoot 'app'

function Find-Tool([string]$Name, [string]$Relative) {
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $sdk = $env:ANDROID_HOME
    if (-not $sdk) { $sdk = [Environment]::GetEnvironmentVariable('ANDROID_HOME', 'User') }
    if (-not $sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
    $path = Join-Path $sdk $Relative
    if (Test-Path $path) { return $path }
    throw "$Name not found. Run tool\windows\setup-android.ps1 first, then open a new terminal."
}

function Get-Flutter {
    $cmd = Get-Command flutter -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    throw 'flutter not found. Run tool\windows\setup-android.ps1 first, then open a new terminal.'
}

function Invoke-Native([string]$Exe, [string[]]$Arguments) {
    & $Exe @Arguments
    if ($LASTEXITCODE -ne 0) { throw "'$(Split-Path -Leaf $Exe) $($Arguments -join ' ')' failed with exit code $LASTEXITCODE" }
}

function Get-RunningEmulator {
    $adb = Find-Tool 'adb' 'platform-tools\adb.exe'
    $lines = & $adb devices | Select-String -Pattern '^(emulator-\d+)\s+device$'
    foreach ($l in $lines) {
        $serial = $l.Matches[0].Groups[1].Value
        $name = ((& $adb -s $serial emu avd name 2>$null) | Select-Object -First 1)
        if ($name -and $name.Trim() -eq $Avd) { return $serial }
    }
    return $null
}

function Start-Emulator {
    $running = Get-RunningEmulator
    if ($running) { Write-Host "$Avd is already running ($running)."; return $running }

    $emulator = Find-Tool 'emulator' 'emulator\emulator.exe'
    $adb = Find-Tool 'adb' 'platform-tools\adb.exe'
    $avds = @(& $emulator -list-avds)
    if ($avds -notcontains $Avd) {
        throw "No emulator named '$Avd'. Available: $($avds -join ', '). Run setup-android.ps1 to create one."
    }
    Write-Host "Starting $Avd..."
    Start-Process -FilePath $emulator -ArgumentList @('-avd', $Avd, '-netdelay', 'none', '-netspeed', 'full') -WindowStyle Minimized
    & $adb start-server | Out-Null

    $deadline = (Get-Date).AddMinutes(4)
    $serial = $null
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 2
        if (-not $serial) { $serial = Get-RunningEmulator }
        if ($serial) {
            $booted = (& $adb -s $serial shell getprop sys.boot_completed 2>$null)
            if ("$booted".Trim() -eq '1') {
                Write-Host "$Avd is ready ($serial)." -ForegroundColor Green
                return $serial
            }
        }
    }
    throw "$Avd did not finish booting within 4 minutes. Try a cold boot from Android Studio's Device Manager, or check that Windows Hypervisor Platform is on."
}

function Get-DefineArgs([string]$Choice) {
    switch ($Choice) {
        'local' { return @('--dart-define-from-file=config/android-emulator.json') }
        'prod' { return @('--dart-define-from-file=config/production.json') }
        default { return @() }
    }
}

switch ($Command) {
    'help' {
        Get-Help $PSCommandPath -Detailed | Out-Host
    }

    'emulator' {
        Start-Emulator | Out-Null
    }

    'run' {
        $serial = Start-Emulator
        if (-not $Server) { $Server = 'local' }
        $flutter = Get-Flutter
        Push-Location $AppDir
        try {
            Write-Host "Running on $serial with server '$Server'. Press r to hot reload, R to restart, q to quit."
            Invoke-Native $flutter (@('run', '-d', $serial, '--flavor', $Flavor) + (Get-DefineArgs $Server))
        } finally { Pop-Location }
    }

    'server' {
        $dart = Get-Command dart -ErrorAction SilentlyContinue
        if (-not $dart) { throw 'dart not found (it comes with Flutter). Run setup-android.ps1 first.' }
        $serverDir = Join-Path $RepoRoot 'server'
        $script = "Set-Location '$serverDir'; dart pub get; Write-Host 'Server on http://localhost:8080 (emulator: http://10.0.2.2:8080)'; dart run bin/server.dart"
        Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoExit', '-NoProfile', '-Command', $script)
        Write-Host 'Started the server in a new window.'
    }

    'build' {
        if (-not $Server) { $Server = if ($Release) { 'prod' } else { 'local' } }
        $flutter = Get-Flutter
        $kind = if ($Bundle) { 'appbundle' } else { 'apk' }
        $mode = if ($Release) { '--release' } else { '--debug' }
        if ($Release -and -not (Test-Path (Join-Path $AppDir 'android\key.properties'))) {
            if ($Flavor -eq 'fdroid') {
                Write-Host 'android\key.properties not found: this F-Droid release build is unsigned, as F-Droid builds it.'
            } else {
                Write-Warning 'android\key.properties not found: this release build is signed with the DEBUG key and cannot be uploaded to Google Play.'
            }
        }
        Push-Location $AppDir
        try { Invoke-Native $flutter (@('build', $kind, $mode, '--flavor', $Flavor) + (Get-DefineArgs $Server)) } finally { Pop-Location }
        $outDir = if ($Bundle) { 'build\app\outputs\bundle' } else { 'build\app\outputs\flutter-apk' }
        Write-Host "Output: $(Join-Path $AppDir $outDir)" -ForegroundColor Green
    }

    'install' {
        $serial = Start-Emulator
        if (-not $Server) { $Server = 'local' }
        $flutter = Get-Flutter
        Push-Location $AppDir
        try {
            Invoke-Native $flutter (@('build', 'apk', '--debug', '--flavor', $Flavor) + (Get-DefineArgs $Server))
            Invoke-Native $flutter @('install', '-d', $serial, '--debug', '--flavor', $Flavor)
        } finally { Pop-Location }
    }

    'screenshot' {
        $adb = Find-Tool 'adb' 'platform-tools\adb.exe'
        $serial = Get-RunningEmulator
        if (-not $serial) { throw "$Avd isn't running. Start it with: android.ps1 emulator" }
        if (-not $Out) {
            $dir = Join-Path $RepoRoot 'build\screenshots'
            New-Item -ItemType Directory -Force -Path $dir | Out-Null
            $Out = Join-Path $dir ("$Avd-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.png')
        }
        # Pull the PNG through a file: piping binary through PowerShell corrupts it.
        $remote = '/sdcard/foldingtable-screenshot.png'
        Invoke-Native $adb @('-s', $serial, 'shell', 'screencap', '-p', $remote)
        Invoke-Native $adb @('-s', $serial, 'pull', $remote, $Out)
        & $adb -s $serial shell rm $remote | Out-Null
        Write-Host "Saved $Out" -ForegroundColor Green
    }

    'devices' {
        $flutter = Get-Flutter
        & $flutter emulators
        & $flutter devices
    }

    'doctor' {
        & (Get-Flutter) doctor -v
    }
}
