<#
.SYNOPSIS
    Sets up a Windows 11 PC to build and run Folding Table on Android.

.DESCRIPTION
    Installs (or reuses) everything needed to build the Flutter app for
    Android and preview it in the Android Emulator:

      1. Git, Microsoft OpenJDK 21 and (optionally) Android Studio, via winget
      2. The Flutter SDK (stable channel), cloned with git
      3. The Android SDK command-line tools, platform tools, emulator,
         SDK platform, build tools and an emulator system image
      4. Windows Hypervisor Platform, which the emulator needs for speed
      5. Android Virtual Devices: a phone and (optionally) a tablet
      6. User environment variables (JAVA_HOME, ANDROID_HOME, PATH)
      7. `flutter pub get` for this repository, then `flutter doctor`

    Safe to run again: steps that are already done are skipped. Run it from
    a normal (not elevated) PowerShell window; it asks for administrator
    rights only for the steps that need them (winget installers and the
    Hypervisor Platform feature).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tool\windows\setup-android.ps1

.EXAMPLE
    # No Android Studio, no tablet emulator, accept SDK licenses unattended.
    .\tool\windows\setup-android.ps1 -NoAndroidStudio -NoTablet -AcceptLicenses
#>
[CmdletBinding()]
param(
    # Where the Flutter SDK goes. Avoid paths with spaces or that need admin.
    [string]$FlutterRoot = (Join-Path $env:USERPROFILE 'dev\flutter'),

    # Android SDK location. This is Android Studio's default too, so both share it.
    [string]$SdkRoot = (Join-Path $env:LOCALAPPDATA 'Android\Sdk'),

    # Android API level for the SDK platform and emulator images.
    [string]$ApiLevel = '36',

    # Build tools version installed up front (Gradle fetches others it needs).
    [string]$BuildTools = '36.0.0',

    # Skip installing Android Studio. The command line is enough to build and
    # run, but Studio gives you the layout inspector and Device Manager.
    [switch]$NoAndroidStudio,

    # Skip the tablet emulator (saves about 2 GB of disk).
    [switch]$NoTablet,

    # Accept the Android SDK licenses without showing them.
    [switch]$AcceptLicenses
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is very slow with the progress bar on

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$PhoneAvd = 'FoldingTable_Phone'
$TabletAvd = 'FoldingTable_Tablet'

function Write-Step([string]$Text) { Write-Host ""; Write-Host "==> $Text" -ForegroundColor Cyan }
function Write-Ok([string]$Text) { Write-Host "    $Text" -ForegroundColor Green }
function Write-Note([string]$Text) { Write-Host "    $Text" -ForegroundColor Yellow }

function Invoke-Native {
    # Runs a native command and stops the script if it fails.
    param([Parameter(Mandatory)][string]$Exe, [string[]]$Arguments = @())
    & $Exe @Arguments
    if ($LASTEXITCODE -ne 0) { throw "'$Exe $($Arguments -join ' ')' failed with exit code $LASTEXITCODE" }
}

function Update-SessionPath {
    # Pick up PATH changes made by installers without opening a new window.
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = (@($machine, $user) | Where-Object { $_ }) -join ';'
}

function Set-UserEnv([string]$Name, [string]$Value) {
    if ([Environment]::GetEnvironmentVariable($Name, 'User') -ne $Value) {
        [Environment]::SetEnvironmentVariable($Name, $Value, 'User')
        Write-Ok "Set $Name = $Value"
    }
    Set-Item -Path "Env:$Name" -Value $Value
}

function Add-UserPath([string]$Dir) {
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    $parts = @()
    if ($user) { $parts = $user -split ';' | Where-Object { $_ } }
    if ($parts -notcontains $Dir) {
        [Environment]::SetEnvironmentVariable('Path', (($parts + $Dir) -join ';'), 'User')
        Write-Ok "Added to PATH: $Dir"
    }
    if (($env:Path -split ';') -notcontains $Dir) { $env:Path = "$env:Path;$Dir" }
}

function Install-WingetPackage([string]$Id, [string]$Name) {
    & winget list --id $Id --exact --accept-source-agreements *> $null
    if ($LASTEXITCODE -eq 0) { Write-Ok "$Name already installed"; return }
    Write-Host "    Installing $Name ($Id)..."
    & winget install --id $Id --exact --source winget --silent `
        --accept-package-agreements --accept-source-agreements
    # -1978335189 = APPINSTALLER_CLI_ERROR_UPDATE_NOT_APPLICABLE (already up to date)
    if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne -1978335189) {
        throw "winget could not install $Name ($Id), exit code $LASTEXITCODE"
    }
    Write-Ok "$Name installed"
}

# ---------------------------------------------------------------------------
Write-Step 'Checking this PC'
if ($env:OS -ne 'Windows_NT') { throw 'This script is for Windows.' }
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw 'winget not found. Install "App Installer" from the Microsoft Store, then run this again.'
}
$isArm = ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64')
$abi = if ($isArm) { 'arm64-v8a' } else { 'x86_64' }
Write-Ok "Repository: $RepoRoot"
Write-Ok "CPU: $env:PROCESSOR_ARCHITECTURE (emulator images: $abi)"
$freeGb = [math]::Round((Get-PSDrive -Name ($env:LOCALAPPDATA.Substring(0, 1))).Free / 1GB)
if ($freeGb -lt 20) { Write-Note "Only $freeGb GB free. The SDK, emulator images and Gradle caches need about 15-20 GB." }

# ---------------------------------------------------------------------------
Write-Step 'Installing tools with winget'
Install-WingetPackage 'Git.Git' 'Git'
Install-WingetPackage 'Microsoft.OpenJDK.21' 'Microsoft Build of OpenJDK 21'
if (-not $NoAndroidStudio) { Install-WingetPackage 'Google.AndroidStudio' 'Android Studio' }
Update-SessionPath

# ---------------------------------------------------------------------------
Write-Step 'Java (JDK 21)'
$jdk = Get-ChildItem -Path "$env:ProgramFiles\Microsoft" -Directory -Filter 'jdk-21*' -ErrorAction SilentlyContinue |
    Sort-Object Name -Descending | Select-Object -First 1
if (-not $jdk) { throw "JDK 21 not found under $env:ProgramFiles\Microsoft. Re-run, or install Microsoft.OpenJDK.21 by hand." }
Set-UserEnv 'JAVA_HOME' $jdk.FullName
Add-UserPath (Join-Path $jdk.FullName 'bin')

# ---------------------------------------------------------------------------
Write-Step 'Flutter SDK'
$flutterBat = Join-Path $FlutterRoot 'bin\flutter.bat'
if (Test-Path $flutterBat) {
    Write-Ok "Found Flutter at $FlutterRoot"
} elseif (Get-Command flutter -ErrorAction SilentlyContinue) {
    $FlutterRoot = Split-Path (Split-Path (Get-Command flutter).Source)
    $flutterBat = Join-Path $FlutterRoot 'bin\flutter.bat'
    Write-Ok "Using the Flutter already on PATH: $FlutterRoot"
} else {
    New-Item -ItemType Directory -Force -Path (Split-Path $FlutterRoot) | Out-Null
    Write-Host '    Cloning Flutter (stable)...'
    Invoke-Native git @('clone', '--branch', 'stable', 'https://github.com/flutter/flutter.git', $FlutterRoot)
    Write-Ok "Flutter cloned to $FlutterRoot"
}
Add-UserPath (Join-Path $FlutterRoot 'bin')

# ---------------------------------------------------------------------------
Write-Step 'Android SDK command-line tools'
$cmdlineBin = Join-Path $SdkRoot 'cmdline-tools\latest\bin'
$sdkmanager = Join-Path $cmdlineBin 'sdkmanager.bat'
$avdmanager = Join-Path $cmdlineBin 'avdmanager.bat'
if (Test-Path $sdkmanager) {
    Write-Ok "Found in $SdkRoot"
} else {
    # Ask Google's SDK repository for the current Windows download, so the
    # script doesn't go stale. Fall back to a known build if that fails.
    $repo = 'https://dl.google.com/android/repository/'
    $zipName = 'commandlinetools-win-14742923_latest.zip'
    try {
        [xml]$xml = (Invoke-WebRequest -UseBasicParsing -Uri ($repo + 'repository2-3.xml')).Content
        $pkg = $xml.SelectNodes('//remotePackage') | Where-Object { $_.path -eq 'cmdline-tools;latest' } | Select-Object -First 1
        $url = $pkg.archives.archive | Where-Object { $_.'host-os' -eq 'windows' } | ForEach-Object { $_.complete.url } | Select-Object -First 1
        if ($url) { $zipName = $url }
    } catch {
        Write-Note "Couldn't read the SDK repository index; using $zipName"
    }
    $tmp = Join-Path $env:TEMP ('android-cmdline-' + [guid]::NewGuid())
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    $zip = Join-Path $tmp 'cmdline-tools.zip'
    Write-Host "    Downloading $zipName..."
    Invoke-WebRequest -UseBasicParsing -Uri ($repo + $zipName) -OutFile $zip
    Expand-Archive -Path $zip -DestinationPath $tmp -Force
    New-Item -ItemType Directory -Force -Path (Join-Path $SdkRoot 'cmdline-tools') | Out-Null
    $dest = Join-Path $SdkRoot 'cmdline-tools\latest'
    if (Test-Path $dest) { Remove-Item -Recurse -Force $dest }
    Move-Item -Path (Join-Path $tmp 'cmdline-tools') -Destination $dest
    Remove-Item -Recurse -Force $tmp
    Write-Ok "Installed to $dest"
}

Set-UserEnv 'ANDROID_HOME' $SdkRoot
Add-UserPath $cmdlineBin
Add-UserPath (Join-Path $SdkRoot 'platform-tools')
Add-UserPath (Join-Path $SdkRoot 'emulator')

# ---------------------------------------------------------------------------
Write-Step 'Android SDK licenses'
if ($AcceptLicenses) {
    $yes = (1..40 | ForEach-Object { 'y' }) -join "`n"
    $yes | & $sdkmanager --licenses --sdk_root=$SdkRoot | Out-Null
} else {
    Write-Host '    Read and accept the licenses below (answer y).'
    & $sdkmanager --licenses --sdk_root=$SdkRoot
}

# ---------------------------------------------------------------------------
Write-Step "Android SDK packages (API $ApiLevel)"
$image = "system-images;android-$ApiLevel;google_apis_playstore;$abi"
$packages = @(
    'platform-tools',
    'emulator',
    "platforms;android-$ApiLevel",
    "build-tools;$BuildTools",
    $image
)
Invoke-Native $sdkmanager (@("--sdk_root=$SdkRoot", '--install') + $packages)
Write-Ok 'SDK packages installed'

# ---------------------------------------------------------------------------
Write-Step 'Emulator acceleration'
$emulatorExe = Join-Path $SdkRoot 'emulator\emulator.exe'
$accel = (& $emulatorExe -accel-check 2>&1) -join "`n"
if ($accel -match 'is installed and usable|WHPX.*usable|AEHD.*usable') {
    Write-Ok 'Hardware acceleration is available'
} else {
    Write-Note 'The emulator needs Windows Hypervisor Platform. Asking for administrator rights to turn it on...'
    $cmd = 'Enable-WindowsOptionalFeature -Online -FeatureName HypervisorPlatform -All -NoRestart | Out-Null'
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -Wait `
            -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $cmd)
        Write-Note 'Windows Hypervisor Platform turned on. RESTART Windows before starting the emulator.'
        Write-Note 'Also check that virtualization (Intel VT-x / AMD-V / SVM) is enabled in the BIOS/UEFI.'
    } catch {
        Write-Note 'Not turned on. Do it later: Settings > System > Optional features > More Windows features > Windows Hypervisor Platform.'
    }
}

# ---------------------------------------------------------------------------
Write-Step 'Android Virtual Devices'
$existing = @(& $emulatorExe -list-avds 2>$null)
$devices = (& $avdmanager list device -c 2>$null) -join "`n"

function New-Avd([string]$Name, [string[]]$Candidates) {
    if ($existing -contains $Name) { Write-Ok "$Name already exists"; return }
    $device = $Candidates | Where-Object { $devices -match "(?m)^$([regex]::Escape($_))$" } | Select-Object -First 1
    if (-not $device) { $device = $Candidates[-1] }
    Write-Host "    Creating $Name ($device, API $ApiLevel)..."
    'no' | & $avdmanager create avd --name $Name --package $image --device $device --sdcard 512M
    if ($LASTEXITCODE -ne 0) { throw "Could not create emulator $Name" }
    # Use the PC keyboard and the GPU; cold boot is slow, so keep snapshots on.
    $ini = Join-Path $env:USERPROFILE ".android\avd\$Name.avd\config.ini"
    if (Test-Path $ini) {
        $lines = Get-Content $ini | Where-Object { $_ -notmatch '^(hw\.keyboard|hw\.gpu\.enabled|hw\.gpu\.mode|showDeviceFrame)=' }
        $lines += 'hw.keyboard=yes', 'hw.gpu.enabled=yes', 'hw.gpu.mode=auto', 'showDeviceFrame=yes'
        Set-Content -Path $ini -Value $lines -Encoding ASCII
    }
    Write-Ok "$Name created"
}

New-Avd $PhoneAvd @('pixel_9', 'pixel_8', 'pixel_7', 'pixel')
if (-not $NoTablet) { New-Avd $TabletAvd @('pixel_tablet', 'Nexus 10') }

# ---------------------------------------------------------------------------
Write-Step 'Configuring Flutter'
Invoke-Native $flutterBat @('config', '--android-sdk', $SdkRoot, '--jdk-dir', $env:JAVA_HOME)
if ($AcceptLicenses) {
    $yes = (1..40 | ForEach-Object { 'y' }) -join "`n"
    $yes | & $flutterBat doctor --android-licenses | Out-Null
}
Invoke-Native $flutterBat @('precache', '--android')

# ---------------------------------------------------------------------------
Write-Step 'Fetching Dart packages for this repository'
Push-Location (Join-Path $RepoRoot 'app')
try { Invoke-Native $flutterBat @('pub', 'get') } finally { Pop-Location }

# ---------------------------------------------------------------------------
Write-Step 'flutter doctor'
& $flutterBat doctor
& $flutterBat emulators

Write-Host ''
Write-Host 'Done. Open a NEW terminal so the PATH changes apply, then:' -ForegroundColor Green
Write-Host '    .\tool\windows\android.ps1 run          # start the phone emulator and run the app'
Write-Host '    .\tool\windows\android.ps1 help         # other commands'
Write-Host ''
Write-Host 'See docs/android-development.md for details.'
