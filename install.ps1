#!/usr/bin/env pwsh
# to - Windows installer
# One-liner:
#   iex (irm https://raw.githubusercontent.com/sihioov/to/main/install.ps1)
# Or run locally:
#   pwsh -ExecutionPolicy Bypass -File install.ps1

param([string]$InstallDir = '')

$InstallDir = if ($InstallDir) { $InstallDir } `
    elseif ($env:TO_INSTALL_DIR) { $env:TO_INSTALL_DIR } `
    else { "$HOME\.to" }
$RepoUrl = 'https://github.com/sihioov/to.git'

if (Test-Path "$InstallDir\.git") {
    Write-Host "Updating $InstallDir..."
    git -C $InstallDir pull --quiet
} else {
    Write-Host "Cloning $RepoUrl to $InstallDir..."
    git clone --quiet $RepoUrl $InstallDir
}

$profilePath = $PROFILE.CurrentUserCurrentHost
$profileDir = Split-Path $profilePath

if (-not (Test-Path $profileDir)) { New-Item -ItemType Directory -Path $profileDir -Force | Out-Null }
if (-not (Test-Path $profilePath)) { New-Item -ItemType File -Path $profilePath -Force | Out-Null }

$sourceLine = ". `"$InstallDir\to.ps1`""
if (Select-String -Path $profilePath -Pattern ([regex]::Escape("$InstallDir\to.ps1")) -Quiet 2>$null) {
    Write-Host "Already wired up in $profilePath"
} else {
    Add-Content -Path $profilePath -Value "`n# to - directory alias navigation`n$sourceLine" -Encoding UTF8
    Write-Host "Added source line to $profilePath"
}

Write-Host ""
Write-Host "Done. Restart PowerShell, or run:"
Write-Host "  . `"$profilePath`""
