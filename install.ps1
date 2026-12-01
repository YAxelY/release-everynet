# Installs everynet for the current user: the release and debug apps, and two
# Start menu entries, "everynet" and "everynet (debug)". Needs no administrator
# rights and changes nothing outside those two places.
#
#   From the unzipped package:  double-click install.cmd
#   From a source checkout:     .\packaging\windows\build.ps1, then this script
#   From the internet:          irm https://raw.githubusercontent.com/YAxelY/release-everynet/main/install.ps1 | iex
#                               (uses the latest GitHub release)
[CmdletBinding()]
param(
    [string]$Destination = (Join-Path $env:LOCALAPPDATA 'Programs\everynet'),
    [string]$StartMenu = [Environment]::GetFolderPath('Programs'),
    # A folder holding the package, to skip looking for one.
    [string]$Source = ''
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
# The public repo that carries only the releases; the source stays private.
$repo = 'YAxelY/release-everynet'
$here = $PSScriptRoot

function Test-Package([string]$dir) {
    $dir -and (Test-Path (Join-Path $dir 'everynet-gui.exe')) -and
    (Test-Path (Join-Path $dir 'wintun.dll')) -and
    (Test-Path (Join-Path $dir 'debug\everynet-gui.exe'))
}

function Get-FromGitHub {
    [Net.ServicePointManager]::SecurityProtocol = 'Tls12'
    Write-Host "Looking for the latest everynet release..."
    try {
        $release = Invoke-RestMethod -UseBasicParsing -Headers @{ 'User-Agent' = 'everynet-install' } `
            "https://api.github.com/repos/$repo/releases/latest"
    } catch {
        throw "No release found on github.com/$repo. Ask for the everynet zip and run install.cmd from it."
    }
    $zip = $release.assets | Where-Object name -Like '*-windows-x64.zip' | Select-Object -First 1
    $sum = $release.assets | Where-Object name -Like '*-windows-x64.zip.sha256' | Select-Object -First 1
    if (-not $zip -or -not $sum) { throw "Release $($release.tag_name) has no Windows package." }
    $temp = Join-Path ([IO.Path]::GetTempPath()) "everynet-install-$PID"
    New-Item -ItemType Directory -Force $temp | Out-Null
    $file = Join-Path $temp $zip.name
    Write-Host "Downloading $($zip.name)..."
    Invoke-WebRequest -UseBasicParsing $zip.browser_download_url -OutFile $file
    $expected = ((Invoke-WebRequest -UseBasicParsing $sum.browser_download_url).Content | Out-String).Trim().Split()[0]
    $actual = (Get-FileHash $file -Algorithm SHA256).Hash
    if ($actual -ne $expected) { throw "The download is damaged (checksum mismatch). Nothing was installed." }
    Expand-Archive $file (Join-Path $temp 'package')
    Join-Path $temp 'package'
}

function Find-Package {
    if ($Source) {
        if (Test-Package $Source) { return $Source }
        throw "$Source does not hold an everynet package."
    }
    if (Test-Package $here) { return $here }
    if ($here) {
        $built = Join-Path $here '..\..\target\dist'
        $newest = Get-ChildItem $built -Directory -ErrorAction SilentlyContinue |
            Where-Object { Test-Package $_.FullName } |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($newest) { return $newest.FullName }
    }
    Get-FromGitHub
}

function New-Shortcut([string]$name, [string]$target, [string]$about) {
    $shell = New-Object -ComObject WScript.Shell
    $link = $shell.CreateShortcut((Join-Path $StartMenu "$name.lnk"))
    $link.TargetPath = $target
    $link.WorkingDirectory = Split-Path $target
    $link.Description = $about
    $link.IconLocation = "$(Join-Path $Destination 'everynet.ico'),0"
    $link.Save()
}

if (-not [Environment]::Is64BitOperatingSystem) { throw 'everynet needs 64-bit Windows.' }
$build = [Environment]::OSVersion.Version.Build
if ($build -lt 19041) {
    Write-Warning "Windows build $build is older than 19041 (Windows 10 2004). All apps mode won't work."
}

$package = Find-Package
$signature = Get-AuthenticodeSignature (Join-Path $package 'wintun.dll')
if ($signature.Status -ne 'Valid') { throw "wintun.dll is not properly signed: $($signature.Status)" }

New-Item -ItemType Directory -Force $Destination, (Join-Path $Destination 'debug'), $StartMenu | Out-Null
try {
    foreach ($file in 'everynet.exe', 'everynet-gui.exe', 'wintun.dll') {
        Copy-Item (Join-Path $package $file) $Destination -Force
        Copy-Item (Join-Path $package "debug\$file") (Join-Path $Destination 'debug') -Force
    }
} catch [System.IO.IOException] {
    throw "everynet is running from $Destination. Quit it (tray icon, Quit), then run this again."
}
foreach ($file in 'README.md', 'LICENSE', 'ICONS-LICENSE.md', 'everynet.ico', 'uninstall.ps1', 'uninstall.cmd') {
    Copy-Item (Join-Path $package $file) $Destination -Force
}
# Files from a downloaded zip are marked as coming from the internet.
Get-ChildItem $Destination -Recurse -File | Unblock-File

New-Shortcut 'everynet' (Join-Path $Destination 'everynet-gui.exe') 'Use your phone''s internet'
New-Shortcut 'everynet (debug)' (Join-Path $Destination 'debug\everynet-gui.exe') 'everynet with detailed logs'

Write-Host ''
Write-Host "everynet is installed in $Destination"
Write-Host 'Find it by typing "everynet" in the Start menu. To remove it, run uninstall.cmd in that folder.'
