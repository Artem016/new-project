@echo off
setlocal DisableDelayedExpansion
set "NEWPROJECT_DOWNLOAD_SCRIPT=%~f0"

powershell.exe -NoProfile -NonInteractive -Command "$source = [IO.File]::ReadAllText($env:NEWPROJECT_DOWNLOAD_SCRIPT); $parts = [regex]::Split($source, '(?m)^# POWERSHELL\r?$'); & ([scriptblock]::Create($parts[1]))"
if errorlevel 1 (
    echo Failed to download NewProject.
    pause
    exit /b 1
)
exit /b 0

# POWERSHELL
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$directory = [IO.Path]::GetDirectoryName($env:NEWPROJECT_DOWNLOAD_SCRIPT)
$game = Join-Path $directory 'NewProject.exe'
$archiveName = 'NewProject-windows-x64.zip'
$repo = 'Artem016/new-project'

$release = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -TimeoutSec 30
$tag = $release.tag_name
$asset = $release.assets | Where-Object name -eq $archiveName | Select-Object -First 1
if ($tag -notmatch '^v[0-9]+\.[0-9]+\.[0-9]+$' -or $asset.digest -notmatch '^sha256:[a-f0-9]{64}$') {
    throw 'GitHub did not return a valid Windows release and checksum.'
}

$temporary = Join-Path $directory ('.newproject-download-' + [Guid]::NewGuid().ToString('N'))
$archive = $temporary + '.zip'
$pending = $temporary + '.tmp'
try {
    Write-Host "Downloading NewProject $tag..."
    $download = "https://github.com/$repo/releases/download/$tag/$archiveName"
    Invoke-WebRequest -UseBasicParsing -Uri $download -OutFile $archive -TimeoutSec 300
    if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $asset.digest.Substring(7)) {
        throw 'The download did not match the release checksum.'
    }

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($archive)
    try {
        $entry = $zip.GetEntry('NewProject.exe')
        if ($null -eq $entry -or $entry.Length -eq 0) {
            throw 'NewProject.exe is missing from the release archive.'
        }
        [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $pending)
    } finally {
        $zip.Dispose()
    }

    if ([IO.File]::Exists($game)) {
        [IO.File]::Replace($pending, $game, [NullString]::Value)
    } else {
        [IO.File]::Move($pending, $game)
    }
    Write-Host "Saved NewProject $tag to $game"
} finally {
    Remove-Item -LiteralPath $archive, $pending -ErrorAction SilentlyContinue
}
