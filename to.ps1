# to - quick directory navigation by alias
# Dot-source this file from your PowerShell profile:
#   . "$HOME\.to\to.ps1"

function _to_read {
    param([string]$cfg)
    $map = [ordered]@{}
    Get-Content $cfg -ErrorAction SilentlyContinue | ForEach-Object {
        if ($_ -match '^([A-Za-z0-9_-]+)=(.+)$') { $map[$Matches[1]] = $Matches[2] }
    }
    $map
}

function _to_write {
    param([string]$cfg, [System.Collections.Specialized.OrderedDictionary]$map)
    $lines = @($map.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" })
    [System.IO.File]::WriteAllLines($cfg, $lines, [System.Text.UTF8Encoding]::new($false))
}

# worktrees of the current repo that have a branch checked out, as { Branch, Path }
function _to_worktrees {
    # git prints UTF-8; read it as such even on a legacy-codepage console (e.g. CP949)
    $enc = [Console]::OutputEncoding
    try { [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false) } catch { }
    $lines = @(git worktree list --porcelain 2>$null)
    try { [Console]::OutputEncoding = $enc } catch { }

    $path = $null
    foreach ($line in $lines) {
        if ($line -match '^worktree (.+)$') { $path = $Matches[1] }
        elseif ($line -match '^branch refs/heads/(.+)$') {
            [pscustomobject]@{ Branch = $Matches[1]; Path = [System.IO.Path]::GetFullPath($path) }
        }
    }
}

function to {
    param(
        [Parameter(Position = 0)] [string]$Cmd = '',
        [Parameter(Position = 1)] [string]$Arg1 = '',
        [Parameter(Position = 2)] [string]$Arg2 = ''
    )

    $cfg = if ($env:TO_CONFIG) { $env:TO_CONFIG } else { "$env:USERPROFILE\.config\to\aliases" }
    $cfgDir = Split-Path $cfg

    if (-not (Test-Path $cfgDir)) { New-Item -ItemType Directory -Path $cfgDir -Force | Out-Null }
    if (-not (Test-Path $cfg)) { New-Item -ItemType File -Path $cfg -Force | Out-Null }

    switch ($Cmd) {
        { $_ -in '', 'help', '-h', '--help' } {
            Write-Host @"
to - quick directory navigation by alias

Usage:
  to <alias>             cd to aliased path (exact match, then unique prefix)
  to <path>              cd to <path> if no alias matches and it is a directory
  to add <alias> [path]  register alias (default: current dir)
  to rm <alias>          remove alias
  to ls                  list all aliases
  to wk [branch]         cd to the git worktree of <branch> (no arg: list worktrees)
  to help                show this help

Config file: $cfg
"@
        }
        'add' {
            $name = $Arg1
            $dest = if ($Arg2) { $Arg2 } else { $PWD.Path }
            if (-not $name) { Write-Error 'to: usage: to add <alias> [path]'; return }
            if ($name -notmatch '^[A-Za-z0-9_-]+$') {
                Write-Error 'to: alias name must match [A-Za-z0-9_-]+'
                return
            }
            if (-not (Test-Path -PathType Container $dest)) {
                Write-Error "to: not a directory: $dest"
                return
            }
            $dest = (Resolve-Path $dest).Path
            $map = _to_read $cfg
            $map[$name] = $dest
            _to_write $cfg $map
            Write-Host "to: added '$name' -> $dest"
        }
        { $_ -in 'rm', 'remove' } {
            $name = $Arg1
            if (-not $name) { Write-Error 'to: usage: to rm <alias>'; return }
            $map = _to_read $cfg
            if (-not $map.Contains($name)) { Write-Error "to: alias not found: $name"; return }
            $map.Remove($name)
            _to_write $cfg $map
            Write-Host "to: removed '$name'"
        }
        { $_ -in 'ls', 'list' } {
            $map = _to_read $cfg
            if ($map.Count -eq 0) { Write-Host 'to: no aliases yet. try: to add <name> [path]'; return }
            $map.GetEnumerator() | ForEach-Object { '  {0,-20} -> {1}' -f $_.Key, $_.Value }
        }
        'wk' {
            git rev-parse --git-dir 2>$null | Out-Null
            if ($LASTEXITCODE -ne 0) { Write-Error 'to: not inside a git repository'; return }
            $wts = @(_to_worktrees)
            if (-not $Arg1) {
                $wts | ForEach-Object { '  {0,-20} -> {1}' -f $_.Branch, $_.Path }
                return
            }

            # 1. exact branch match
            $exact = @($wts | Where-Object { $_.Branch -ceq $Arg1 })
            if ($exact.Count -gt 0) { Set-Location -LiteralPath $exact[0].Path; return }

            # 2. exact '/'-segment match, else 3. prefix of the name or of any segment
            $wtMatches = @($wts | Where-Object { ($_.Branch -split '/') -ccontains $Arg1 })
            if ($wtMatches.Count -eq 0) {
                $wtMatches = @($wts | Where-Object {
                    @(@($_.Branch) + ($_.Branch -split '/') |
                        Where-Object { $_.StartsWith($Arg1, [System.StringComparison]::Ordinal) }).Count -gt 0
                })
            }
            if ($wtMatches.Count -eq 1) {
                Write-Host "to: matched '$($wtMatches[0].Branch)'" -ForegroundColor DarkGray
                Set-Location -LiteralPath $wtMatches[0].Path
                return
            }
            if ($wtMatches.Count -gt 1) {
                $candidates = ($wtMatches | ForEach-Object { '  {0,-20} -> {1}' -f $_.Branch, $_.Path }) -join "`n"
                Write-Error "to: ambiguous worktree '$Arg1', candidates:`n$candidates"
                return
            }
            Write-Error "to: no worktree matching '$Arg1'"
        }
        default {
            $map = _to_read $cfg

            # 1. exact alias match
            if ($map.Contains($Cmd)) { Set-Location ([string]$map[$Cmd]); return }

            # 2. prefix match
            $prefixMatches = @($map.Keys | Where-Object { $_.StartsWith($Cmd) })
            if ($prefixMatches.Count -eq 1) {
                Write-Host "to: matched '$($prefixMatches[0])'" -ForegroundColor DarkGray
                Set-Location ([string]$map[$prefixMatches[0]])
                return
            }
            if ($prefixMatches.Count -gt 1) {
                $candidates = ($prefixMatches | ForEach-Object { "  $_" }) -join "`n"
                Write-Error "to: ambiguous prefix '$Cmd', candidates:`n$candidates"
                return
            }

            # 3. directory fallback
            if (Test-Path -PathType Container $Cmd) { Set-Location $Cmd; return }

            Write-Error "to: not an alias and not a directory: $Cmd"
        }
    }
}

Register-ArgumentCompleter -CommandName 'to' -ScriptBlock {
    param($wordToComplete, $commandAst, $cursorPosition)

    $cfg = if ($env:TO_CONFIG) { $env:TO_CONFIG } else { "$env:USERPROFILE\.config\to\aliases" }
    $tokens = $commandAst.CommandElements
    $subcommands = 'add', 'rm', 'ls', 'wk', 'help'

    $aliases = @()
    if (Test-Path $cfg) {
        $aliases = @(Get-Content $cfg | ForEach-Object {
            if ($_ -match '^([A-Za-z0-9_-]+)=') { $Matches[1] }
        })
    }

    $complete = {
        param($items)
        $items | Where-Object { $_ -like "$wordToComplete*" } |
            ForEach-Object { [System.Management.Automation.CompletionResult]::new($_, $_, 'ParameterValue', $_) }
    }

    if ($tokens.Count -le 2) {
        & $complete ($subcommands + $aliases)
    } elseif ($tokens.Count -eq 3 -and $tokens[1].ToString() -eq 'rm') {
        & $complete $aliases
    } elseif ($tokens.Count -eq 3 -and $tokens[1].ToString() -eq 'wk') {
        & $complete @(_to_worktrees | ForEach-Object { $_.Branch })
    } elseif ($tokens[1].ToString() -eq 'add' -and $tokens.Count -ge 4) {
        Get-ChildItem -Directory -Filter "$wordToComplete*" -ErrorAction SilentlyContinue |
            ForEach-Object { [System.Management.Automation.CompletionResult]::new($_.Name, $_.Name, 'ParameterValue', $_.FullName) }
    }
}
