$ErrorActionPreference = 'Stop'

Push-Location -LiteralPath $PSScriptRoot
try {
    & npx --package=factoriomod-debug fmtk package
    if ($LASTEXITCODE -ne 0) {
        throw "Packaging failed with exit code $LASTEXITCODE."
    }

    $manifest = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'info.json') | ConvertFrom-Json
    $modArchive = '{0}_{1}.zip' -f $manifest.name, $manifest.version
    $archivePath = Join-Path $PSScriptRoot $modArchive
    if (-not (Test-Path -LiteralPath $archivePath -PathType Leaf)) {
        throw "Packager did not create the expected archive: $archivePath"
    }

    if ([string]::IsNullOrWhiteSpace($env:FACTORIO_MODS_DIR)) {
        if ([string]::IsNullOrWhiteSpace($env:APPDATA)) {
            throw 'APPDATA is not set; set FACTORIO_MODS_DIR to the Factorio mods folder.'
        }
        $modsDirectory = Join-Path $env:APPDATA 'Factorio\mods'
    }
    else {
        $modsDirectory = $env:FACTORIO_MODS_DIR
    }

    New-Item -ItemType Directory -Path $modsDirectory -Force | Out-Null
    Move-Item -LiteralPath $archivePath -Destination $modsDirectory -Force

    $steamCommand = Get-Command 'steam.exe' -ErrorAction SilentlyContinue
    if ($steamCommand) {
        $steamExecutable = $steamCommand.Source
    }
    else {
        $steamCandidates = @()
        $steamPath = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam' -Name SteamPath -ErrorAction SilentlyContinue).SteamPath
        if ($steamPath) {
            $steamCandidates += Join-Path $steamPath 'steam.exe'
        }
        if (${env:ProgramFiles(x86)}) {
            $steamCandidates += Join-Path ${env:ProgramFiles(x86)} 'Steam\steam.exe'
        }
        if ($env:ProgramFiles) {
            $steamCandidates += Join-Path $env:ProgramFiles 'Steam\steam.exe'
        }

        $steamExecutable = $steamCandidates |
            Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } |
            Select-Object -First 1
        if (-not $steamExecutable) {
            throw 'Could not find steam.exe. Add it to PATH or install Steam in its default location.'
        }
    }

    & $steamExecutable -applaunch 427520
    if ($LASTEXITCODE -ne 0) {
        throw "Steam launch failed with exit code $LASTEXITCODE."
    }
}
finally {
    Pop-Location
}
