@echo off
setlocal
set "NEWPROJECT_RELEASE=https://github.com/Artem016/new-project/releases/download/v0.1.0/NewProject-windows-x64.zip"
set "NEWPROJECT_SHA256=4B1652DD3EFF9ED63DCA8061BD5E49EB4C67D1A1055E57817A7328CB6775839B"

powershell.exe -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';" ^
    "$install = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'NewProject\releases\v0.1.0';" ^
    "$game = Join-Path $install 'NewProject.exe';" ^
    "if (-not [IO.File]::Exists($game)) {" ^
    "    [IO.Directory]::CreateDirectory($install) | Out-Null;" ^
    "    $archive = Join-Path $install ([Guid]::NewGuid().ToString('N') + '.zip');" ^
    "    try {" ^
    "        Write-Host 'Downloading NewProject v0.1.0...';" ^
    "        Invoke-WebRequest -UseBasicParsing -Uri $env:NEWPROJECT_RELEASE -OutFile $archive;" ^
    "        if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $env:NEWPROJECT_SHA256) { throw 'The downloaded archive did not match the release checksum.' }" ^
    "        Add-Type -AssemblyName System.IO.Compression.FileSystem;" ^
    "        $zip = [IO.Compression.ZipFile]::OpenRead($archive);" ^
    "        try {" ^
    "            foreach ($name in @('Godot-LICENSE.txt', 'Godot-COPYRIGHT.txt', 'NewProject.exe')) {" ^
    "                $entry = $zip.GetEntry($name);" ^
    "                if ($null -eq $entry) { throw ('Missing release file: ' + $name) }" ^
    "                $destination = Join-Path $install $name;" ^
    "                $pending = $archive + '.' + $name;" ^
    "                try {" ^
    "                    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $pending);" ^
    "                    try { [IO.File]::Move($pending, $destination) } catch [IO.IOException] { if (-not [IO.File]::Exists($destination)) { throw } }" ^
    "                } finally { Remove-Item -LiteralPath $pending -ErrorAction SilentlyContinue }" ^
    "            }" ^
    "        } finally { $zip.Dispose() }" ^
    "    } finally { Remove-Item -LiteralPath $archive -ErrorAction SilentlyContinue }" ^
    "}" ^
    "Start-Process -FilePath $game -WorkingDirectory $install"

if errorlevel 1 (
    echo Failed to download or start NewProject.
    pause
    exit /b 1
)
