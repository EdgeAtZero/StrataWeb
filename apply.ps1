<#
.SYNOPSIS
  Build, download, deploy, or restore the Strata Material You single-file status monitor.
  Works both inside a cloned repository and as a standalone single-file script.
.EXAMPLE
  .\apply.ps1                          # Auto-detect Strata; use local dist\index.html or download latest GitHub Release
  .\apply.ps1 -Download                # Download the latest Release index.html from GitHub and deploy
  .\apply.ps1 -Download -Version v1.0.0
  .\apply.ps1 -Build                   # Rebuild locally via npm run build and deploy
  .\apply.ps1 -Restore                 # Restore original Strata index.html from backup
#>
param(
    [switch]$Build,
    [switch]$Download,
    [switch]$Restore,
    [string]$Version = "latest",
    [string]$Repo = "EdgeAtZero/StrataWeb",
    [string]$TargetDir = $env:STRATA_WEB_DIR
)

$ErrorActionPreference = "Stop"

# Support both normal script execution and piped `irm ... | iex`
$Root = if ($PSScriptRoot) { $PSScriptRoot } else { $null }
$IsRepo = $Root -and (Test-Path (Join-Path $Root "package.json"))
$DistHtml = if ($Root) { Join-Path $Root "dist\index.html" } else { $null }
$BackupDir = if ($Root) { Join-Path $Root "backup" } else { Join-Path $HOME ".strataweb\backup" }

function Find-StrataWebDir {
    $candidates = New-Object System.Collections.Generic.List[string]

    # 1. Resolve from `strata` on PATH (standard installer, Scoop, Chocolatey, Winget, manual PATH)
    $cmd = Get-Command strata -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) {
        $resolved = $cmd.Source
        # Follow Scoop .shim file if present
        if ($resolved -like "*.shim" -or (Test-Path ([IO.Path]::ChangeExtension($resolved, ".shim")))) {
            $shimPath = if ($resolved -like "*.shim") { $resolved } else { [IO.Path]::ChangeExtension($resolved, ".shim") }
            $shimLine = Get-Content $shimPath -ErrorAction SilentlyContinue | Where-Object { $_ -match '^path\s*=' } | Select-Object -First 1
            if ($shimLine -match '^path\s*=\s*"?([^"]+)"?') {
                $resolved = $Matches[1].Trim()
            }
        }
        # Follow Scoop / Chocolatey .cmd or .bat wrapper shim
        elseif ($resolved -like "*.cmd" -or $resolved -like "*.bat") {
            $cmdLines = Get-Content $resolved -ErrorAction SilentlyContinue
            foreach ($line in $cmdLines) {
                if ($line -match '([A-Za-z]:\\[^"\r\n]+strata(?:\.cmd|\.exe|\.bat))') {
                    $candidateExe = $Matches[1].Trim()
                    if (Test-Path $candidateExe) {
                        $resolved = $candidateExe
                        break
                    }
                }
            }
        }
        $binDir = Split-Path -Parent $resolved
        if ($binDir) {
            $candidates.Add((Join-Path $binDir "..\serve\web"))
            $candidates.Add((Join-Path $binDir "..\..\control\serve\web"))
            $candidates.Add((Join-Path $binDir "control\serve\web"))
        }
    }

    # 2. Standard Windows installer paths (Per-user & System-wide)
    if ($env:LOCALAPPDATA) {
        $candidates.Add((Join-Path $env:LOCALAPPDATA "Programs\Strata\control\serve\web"))
        $candidates.Add((Join-Path $env:LOCALAPPDATA "Strata\control\serve\web"))
    }
    if ($env:ProgramFiles) {
        $candidates.Add((Join-Path $env:ProgramFiles "Strata\control\serve\web"))
    }
    if (${env:ProgramFiles(x86)}) {
        $candidates.Add((Join-Path ${env:ProgramFiles(x86)} "Strata\control\serve\web"))
    }

    # 3. Scoop (custom env, user default, global default)
    if ($env:SCOOP) {
        $candidates.Add((Join-Path $env:SCOOP "apps\strata\current\control\serve\web"))
    }
    if ($env:SCOOP_GLOBAL) {
        $candidates.Add((Join-Path $env:SCOOP_GLOBAL "apps\strata\current\control\serve\web"))
    }
    if ($HOME) {
        $candidates.Add((Join-Path $HOME "scoop\apps\strata\current\control\serve\web"))
    }
    if ($env:ProgramData) {
        $candidates.Add((Join-Path $env:ProgramData "scoop\apps\strata\current\control\serve\web"))
    }

    # 4. Chocolatey
    $chocoRoot = if ($env:ChocolateyInstall) { $env:ChocolateyInstall } elseif ($env:ProgramData) { Join-Path $env:ProgramData "chocolatey" } else { $null }
    if ($chocoRoot) {
        $candidates.Add((Join-Path $chocoRoot "lib\strata\tools\control\serve\web"))
        $candidates.Add((Join-Path $chocoRoot "lib\strata\control\serve\web"))
    }

    # 5. Winget portable/package installs
    if ($env:LOCALAPPDATA) {
        $wingetPkgs = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
        if (Test-Path $wingetPkgs) {
            Get-ChildItem -Path $wingetPkgs -Directory -Filter "*Strata*" -ErrorAction SilentlyContinue | ForEach-Object {
                $candidates.Add((Join-Path $_.FullName "control\serve\web"))
                Get-ChildItem -Path $_.FullName -Directory -ErrorAction SilentlyContinue | ForEach-Object {
                    $candidates.Add((Join-Path $_.FullName "control\serve\web"))
                }
            }
        }
    }

    foreach ($dir in $candidates) {
        if ($dir -and (Test-Path $dir)) {
            return (Resolve-Path $dir).Path
        }
    }
    return $null
}

function Download-ReleaseHtml {
    param([string]$OutPath)
    $url = if ($Version -eq "latest") {
        "https://github.com/$Repo/releases/latest/download/index.html"
    } else {
        "https://github.com/$Repo/releases/download/$Version/index.html"
    }
    Write-Host "[INFO] Downloading index.html ($Version) from GitHub Releases..." -ForegroundColor Cyan
    Write-Host "       $url" -ForegroundColor DarkGray
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $url -OutFile $OutPath -UseBasicParsing -Headers @{ "User-Agent" = "StrataWeb-Deploy" }

    $head = (Get-Content -Path $OutPath -TotalCount 5 -ErrorAction SilentlyContinue) -join "`n"
    if (-not ($head -match '(?i)<!doctype\s+html|<html')) {
        Remove-Item $OutPath -Force -ErrorAction SilentlyContinue
        throw "Downloaded file does not appear to be valid HTML. Make sure Release '$Version' has an 'index.html' asset attached."
    }
}

if ([string]::IsNullOrWhiteSpace($TargetDir)) {
    $TargetDir = Find-StrataWebDir
}

if ([string]::IsNullOrWhiteSpace($TargetDir) -or -not (Test-Path $TargetDir)) {
    throw "Strata web directory not found. Pass -TargetDir <path> or set the STRATA_WEB_DIR environment variable."
}

if ($Restore) {
    $origIndex = Join-Path $BackupDir "index.html"
    if (-not (Test-Path $origIndex)) {
        throw "Backup file not found in $BackupDir"
    }
    Copy-Item $origIndex (Join-Path $TargetDir "index.html") -Force
    Write-Host "[OK] Restored original index.html -> $TargetDir" -ForegroundColor Green
    exit 0
}

$SourceHtml = $null
$TempFile = $null

try {
    if ($Build) {
        if (-not $IsRepo) {
            throw "-Build requires a cloned StrataWeb repository with package.json."
        }
        Write-Host "[INFO] Building single-file monitor bundle..." -ForegroundColor Cyan
        Push-Location $Root
        try {
            npm run build
            if ($LASTEXITCODE -ne 0) { throw "npm run build failed" }
        } finally {
            Pop-Location
        }
        $SourceHtml = $DistHtml
    } elseif ($Download -or -not ($DistHtml -and (Test-Path $DistHtml))) {
        if ($IsRepo -and -not $Download) {
            Write-Host "[INFO] dist\index.html not found; building locally..." -ForegroundColor Cyan
            Push-Location $Root
            try {
                npm run build
                if ($LASTEXITCODE -ne 0) { throw "npm run build failed" }
            } finally {
                Pop-Location
            }
            $SourceHtml = $DistHtml
        } else {
            $TempFile = Join-Path ([IO.Path]::GetTempPath()) ("strataweb-" + [Guid]::NewGuid().ToString("N") + ".html")
            Download-ReleaseHtml -OutPath $TempFile
            $SourceHtml = $TempFile
        }
    } else {
        $SourceHtml = $DistHtml
    }

    if (-not (Test-Path $BackupDir)) {
        New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
        $existing = Join-Path $TargetDir "index.html"
        if (Test-Path $existing) {
            Copy-Item $existing (Join-Path $BackupDir "index.html") -Force
            Write-Host "[INFO] Backed up original index.html to $BackupDir" -ForegroundColor Yellow
        }
    }

    Copy-Item $SourceHtml (Join-Path $TargetDir "index.html") -Force

    Write-Host "[OK] Deployed Material You status monitor to:" -ForegroundColor Green
    Write-Host "     - $(Join-Path $TargetDir 'index.html')"
} finally {
    if ($TempFile -and (Test-Path $TempFile)) {
        Remove-Item $TempFile -Force -ErrorAction SilentlyContinue
    }
}
