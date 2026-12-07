@echo off
setlocal DisableDelayedExpansion
set "NEWPROJECT_LAUNCHER_PATH=%~f0"

powershell.exe -NoProfile -NonInteractive -Command "$source = [IO.File]::ReadAllText($env:NEWPROJECT_LAUNCHER_PATH); $parts = [regex]::Split($source, '(?m)^# POWERSHELL\r?$'); & ([scriptblock]::Create($parts[1]))"
if errorlevel 1 (
    echo Failed to download or start NewProject.
    pause
    exit /b 1
)
exit /b 0

# POWERSHELL
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'NewProject'
$versions = Join-Path $root 'versions'
$archiveName = 'NewProject-windows-x64.zip'
$files = 'Godot-LICENSE.txt', 'Godot-COPYRIGHT.txt', 'LegacyLauncher.exe', 'NewProject.exe'
$tagPattern = '^v[0-9]+\.[0-9]+\.[0-9]+$'

function Install-LatestRelease {
    $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/Artem016/new-project/releases/latest' -TimeoutSec 12
    $tag = $release.tag_name
    $asset = $release.assets | Where-Object name -eq $archiveName | Select-Object -First 1
    if ($tag -notmatch $tagPattern -or $asset.digest -notmatch '^sha256:[a-f0-9]{64}$') {
        throw 'GitHub did not return a valid Windows release and checksum.'
    }
    $directory = Join-Path $versions $tag
    if ([IO.File]::Exists((Join-Path $directory 'NewProject.exe'))) {
        return $directory
    }

    [IO.Directory]::CreateDirectory($directory) | Out-Null
    $archive = Join-Path $directory ([Guid]::NewGuid().ToString('N') + '.zip')
    try {
        Write-Host "Downloading NewProject $tag..."
        $download = "https://github.com/Artem016/new-project/releases/download/$tag/$archiveName"
        Invoke-WebRequest -UseBasicParsing -Uri $download -OutFile $archive -TimeoutSec 90
        if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $asset.digest.Substring(7)) {
            throw 'The download did not match the release checksum.'
        }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $zip = [IO.Compression.ZipFile]::OpenRead($archive)
        try {
            foreach ($name in $files) {
                $entry = $zip.GetEntry($name)
                if ($null -eq $entry) { throw "Missing release file: $name" }
                $destination = Join-Path $directory $name
                if ([IO.File]::Exists($destination)) { continue }
                $pending = $archive + '.' + $name
                try {
                    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $pending)
                    try { [IO.File]::Move($pending, $destination) } catch [IO.IOException] {
                        if (-not [IO.File]::Exists($destination)) { throw }
                    }
                } finally {
                    Remove-Item -LiteralPath $pending -ErrorAction SilentlyContinue
                }
            }
        } finally {
            $zip.Dispose()
        }
    } finally {
        Remove-Item -LiteralPath $archive -ErrorAction SilentlyContinue
    }
    return $directory
}

function Get-InstalledRelease {
    return Get-ChildItem -LiteralPath $versions -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match $tagPattern -and [IO.File]::Exists((Join-Path $_.FullName 'NewProject.exe')) } |
        Sort-Object { [Version]($_.Name.Substring(1)) } -Descending |
        Select-Object -First 1 -ExpandProperty FullName
}

function Install-FileCopy([string]$source, [string]$destination) {
    [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination)) | Out-Null
    $pending = $destination + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
    try {
        [IO.File]::Copy($source, $pending)
        if ([IO.File]::Exists($destination)) {
            [IO.File]::Replace($pending, $destination, $destination + '.previous')
        } else {
            [IO.File]::Move($pending, $destination)
        }
    } finally {
        Remove-Item -LiteralPath $pending -ErrorAction SilentlyContinue
    }
}

function Enable-LegacyLauncher([string]$directory) {
    $storedLauncher = Join-Path $root 'launcher\play.bat'
    if (-not [string]::Equals($env:NEWPROJECT_LAUNCHER_PATH, $storedLauncher, [StringComparison]::OrdinalIgnoreCase)) {
        Install-FileCopy $env:NEWPROJECT_LAUNCHER_PATH $storedLauncher
    }
    $bridge = Join-Path $directory 'LegacyLauncher.exe'
    $legacyGame = Join-Path $root 'releases\v0.1.0\NewProject.exe'
    if ([IO.File]::Exists($legacyGame) -and (Get-FileHash -LiteralPath $legacyGame).Hash -eq (Get-FileHash -LiteralPath $bridge).Hash) {
        return
    }
    Install-FileCopy $bridge $legacyGame
}

try {
    $install = Install-LatestRelease
} catch {
    $install = Get-InstalledRelease
    if (-not $install) { throw }
    Write-Warning 'Update unavailable. Launching the newest installed version.'
}

try {
    Enable-LegacyLauncher $install
} catch {
    Write-Warning 'Could not update the old launcher. Close any running copy of the old game and run this launcher again.'
}

$game = Join-Path $install 'NewProject.exe'
$gameStart = [Diagnostics.ProcessStartInfo]::new($game)
$gameStart.WorkingDirectory = $install
$gameStart.UseShellExecute = $false
$launchAttempts = 4
for ($attempt = 1; $attempt -le $launchAttempts; $attempt++) {
    try {
        [Diagnostics.Process]::Start($gameStart).Dispose()
        break
    } catch [ComponentModel.Win32Exception] {
        $launchError = $_.Exception.GetBaseException()
        if ($launchError.NativeErrorCode -ne 5 -or $attempt -eq $launchAttempts) {
            throw ('Windows could not start "{0}" (error {1}): {2}' -f $game, $launchError.NativeErrorCode, $launchError.Message)
        }
        Start-Sleep -Seconds 1
    }
}
