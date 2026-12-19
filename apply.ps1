<#
.SYNOPSIS
  Build, deploy, or restore the Strata Material You single-file status monitor.
.EXAMPLE
  .\apply.ps1           # Deploy existing dist\index.html to Strata's web directory
  .\apply.ps1 -Build    # Rebuild single-file HTML and deploy
  .\apply.ps1 -Restore  # Restore original Strata index.html from backup\
#>
param(
    [switch]$Build,
    [switch]$Restore,
    [string]$TargetDir = $env:STRATA_WEB_DIR
)

$ErrorActionPreference = "Stop"
$Root = $PSScriptRoot
$DistHtml = Join-Path $Root "dist\index.html"
$BackupDir = Join-Path $Root "backup"

if ([string]::IsNullOrWhiteSpace($TargetDir)) {
    $candidates = @()
    if ($env:SCOOP) {
        $candidates += Join-Path $env:SCOOP "apps\strata\current\control\serve\web"
    }
    if ($env:SCOOP_GLOBAL) {
        $candidates += Join-Path $env:SCOOP_GLOBAL "apps\strata\current\control\serve\web"
    }
    $candidates += Join-Path $HOME "scoop\apps\strata\current\control\serve\web"
    $candidates += Join-Path $env:ProgramData "scoop\apps\strata\current\control\serve\web"

    foreach ($dir in $candidates) {
        if ($dir -and (Test-Path $dir)) {
            $TargetDir = $dir
            break
        }
    }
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

if ($Build -or -not (Test-Path $DistHtml)) {
    Write-Host "[INFO] Building single-file monitor bundle..." -ForegroundColor Cyan
    Push-Location $Root
    try {
        npm run build
        if ($LASTEXITCODE -ne 0) { throw "npm run build failed" }
    } finally {
        Pop-Location
    }
}

if (-not (Test-Path $BackupDir)) {
    New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
    Copy-Item (Join-Path $TargetDir "index.html") (Join-Path $BackupDir "index.html") -Force
    Write-Host "[INFO] Backed up original index.html to $BackupDir" -ForegroundColor Yellow
}

Copy-Item $DistHtml (Join-Path $TargetDir "index.html") -Force

Write-Host "[OK] Deployed Material You status monitor to:" -ForegroundColor Green
Write-Host "     - $(Join-Path $TargetDir 'index.html')"
