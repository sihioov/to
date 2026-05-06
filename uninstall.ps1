#!/usr/bin/env pwsh
# to - Windows uninstaller
# Usage:
#   pwsh -File ~/.to/uninstall.ps1           # remove install dir + profile lines
#   pwsh -File ~/.to/uninstall.ps1 -Purge    # also delete ~/.config/to/aliases

param([switch]$Purge)

$InstallDir = if ($env:TO_INSTALL_DIR) { $env:TO_INSTALL_DIR } else { "$HOME\.to" }
$profilePath = $PROFILE.CurrentUserCurrentHost
$cfg = if ($env:TO_CONFIG) { $env:TO_CONFIG } else { "$env:USERPROFILE\.config\to\aliases" }

if (Test-Path $InstallDir) {
    Remove-Item -Recurse -Force $InstallDir
    Write-Host "Removed $InstallDir"
} else {
    Write-Host "Not found: $InstallDir (already removed?)"
}

if (Test-Path $profilePath) {
    $escaped = [regex]::Escape($InstallDir)
    $filtered = Get-Content $profilePath | Where-Object { $_ -notmatch $escaped -and $_ -ne '# to - directory alias navigation' }
    $filtered | Set-Content $profilePath -Encoding UTF8
    Write-Host "Removed source lines from $profilePath"
}

if ($Purge) {
    if (Test-Path $cfg) {
        Remove-Item -Force $cfg
        Write-Host "Removed config file $cfg"
    }
} else {
    Write-Host "Config file preserved: $cfg"
    Write-Host "Run with -Purge to delete it."
}

Write-Host "Done."
