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

# worktrees of the current repo that have a branch checked out, as { Branch, Path, Current }
function _to_worktrees {
    # git prints UTF-8; read it as such even on a legacy-codepage console (e.g. CP949)
    $enc = [Console]::OutputEncoding
    try { [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false) } catch { }
    $lines = @(git worktree list --porcelain 2>$null)
    $top = git rev-parse --show-toplevel 2>$null
    try { [Console]::OutputEncoding = $enc } catch { }
    if ($top) { $top = [System.IO.Path]::GetFullPath($top) }

    $path = $null
    foreach ($line in $lines) {
        if ($line -match '^worktree (.+)$') { $path = [System.IO.Path]::GetFullPath($Matches[1]) }
        elseif ($line -match '^branch refs/heads/(.+)$') {
            [pscustomobject]@{ Branch = $Matches[1]; Path = $path; Current = ($path -eq $top) }
        }
    }
}

# ANSI codes keyed R B Dim Red Grn Yel Acc Gld; all empty when NO_COLOR is set, or when the host
# can't render them or output is redirected/piped (CLICOLOR_FORCE overrides the latter)
function _to_palette {
    param([bool]$Piped = $false)
    $on = -not $env:NO_COLOR -and (
        ($env:CLICOLOR_FORCE -and $env:CLICOLOR_FORCE -ne '0') -or
        ($Host.UI.SupportsVirtualTerminal -and -not $Piped -and -not [Console]::IsOutputRedirected))
    $e = [char]27
    $codes = @{ R = '0'; B = '1'; Dim = '90'; Red = '31'; Grn = '32'; Yel = '33'; Acc = '38;5;203'; Gld = '38;5;220' }
    $p = @{}
    foreach ($k in $codes.Keys) { $p[$k] = if ($on) { "$e[$($codes[$k])m" } else { '' } }
    $p
}

# aligned "name -> path" rows (name from property $Key); rows with Current set get a '*' marker.
# Pass @{} as the palette for plain text.
function _to_rows {
    param($Rows, [string]$Key, [hashtable]$P)
    foreach ($row in $Rows) {
        $mark = if ($row.Current) { "$($P.Gld)*$($P.R)" } else { ' ' }
        '{0} {1}{2}{3,-20}{4} {5}->{4} {6}' -f $mark, $P.B, $P.Acc, $row.$Key, $P.R, $P.Dim, $row.Path
    }
}

function _to_matched {
    param([string]$Name)
    $p = _to_palette
    Write-Host "$($p.Dim)to: matched '$($p.Acc)$Name$($p.Dim)'$($p.R)"
}

function to {
    param(
        [Parameter(Position = 0)] [string]$Cmd = '',
        [Parameter(Position = 1)] [string]$Arg1 = '',
        [Parameter(Position = 2)] [string]$Arg2 = ''
    )

    $cfg = if ($env:TO_CONFIG) { $env:TO_CONFIG } else { "$env:USERPROFILE\.config\to\aliases" }
    $cfgDir = Split-Path $cfg
    # output piped into another command (e.g. `to ls | Select-String`) stays plain
    $piped = $MyInvocation.PipelinePosition -lt $MyInvocation.PipelineLength
    # the file this function was dot-sourced from: its directory is the git clone `to update` pulls
    $selfFile = $MyInvocation.MyCommand.ScriptBlock.File

    if (-not (Test-Path $cfgDir)) { New-Item -ItemType Directory -Path $cfgDir -Force | Out-Null }
    if (-not (Test-Path $cfg)) { New-Item -ItemType File -Path $cfg -Force | Out-Null }

    switch ($Cmd) {
        { $_ -in '', 'help', '-h', '--help' } {
            $p = _to_palette
            Write-Host @"
$($p.B)to$($p.R) - quick directory navigation by alias

$($p.B)Usage:$($p.R)
  $($p.Acc)to <alias>$($p.R)             cd to aliased path (exact match, then unique prefix)
  $($p.Acc)to <path>$($p.R)              cd to <path> if no alias matches and it is a directory
  $($p.Acc)to add <alias> [path]$($p.R)  register alias (default: current dir)
  $($p.Acc)to rm <alias>$($p.R)          remove alias
  $($p.Acc)to ls$($p.R)                  list all aliases
  $($p.Acc)to wk [branch]$($p.R)         cd to the git worktree of <branch> (no arg: list worktrees)
  $($p.Acc)to update$($p.R)              pull the latest version of to
  $($p.Acc)to help$($p.R)                show this help

$($p.Dim)Config file: $cfg$($p.R)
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
            $p = _to_palette
            Write-Host "$($p.B)$($p.Grn)to:$($p.R) added '$($p.Acc)$name$($p.R)' -> $dest"
        }
        { $_ -in 'rm', 'remove' } {
            $name = $Arg1
            if (-not $name) { Write-Error 'to: usage: to rm <alias>'; return }
            $map = _to_read $cfg
            if (-not $map.Contains($name)) { Write-Error "to: alias not found: $name"; return }
            $map.Remove($name)
            _to_write $cfg $map
            $p = _to_palette
            Write-Host "$($p.B)$($p.Grn)to:$($p.R) removed '$($p.Acc)$name$($p.R)'"
        }
        { $_ -in 'ls', 'list' } {
            $map = _to_read $cfg
            if ($map.Count -eq 0) {
                $p = _to_palette
                Write-Host "$($p.Dim)to: no aliases yet. try:$($p.R) $($p.Acc)to add <name> [path]$($p.R)"
                return
            }
            $rows = $map.GetEnumerator() | ForEach-Object {
                [pscustomobject]@{ Name = $_.Key; Path = [string]$_.Value; Current = ($_.Value -eq $PWD.Path) }
            }
            _to_rows $rows 'Name' (_to_palette $piped)
        }
        'wk' {
            git rev-parse --git-dir 2>$null | Out-Null
            if ($LASTEXITCODE -ne 0) { Write-Error 'to: not inside a git repository'; return }
            $wts = @(_to_worktrees)
            if (-not $Arg1) {
                _to_rows $wts 'Branch' (_to_palette $piped)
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
                _to_matched $wtMatches[0].Branch
                Set-Location -LiteralPath $wtMatches[0].Path
                return
            }
            if ($wtMatches.Count -gt 1) {
                $candidates = (_to_rows $wtMatches 'Branch' @{}) -join "`n"
                Write-Error "to: ambiguous worktree '$Arg1', candidates:`n$candidates"
                return
            }
            Write-Error "to: no worktree matching '$Arg1'"
        }
        'update' {
            $dir = if ($selfFile) { Split-Path -Parent $selfFile } else { '' }
            if (-not $dir -or -not (Test-Path -LiteralPath (Join-Path $dir 'to.ps1'))) {
                Write-Error "to: can't find the install dir; dot-source to.ps1 again or reinstall"
                return
            }
            if (-not (Test-Path -LiteralPath (Join-Path $dir '.git'))) {
                Write-Error "to: $dir is not a git clone, so it can't update itself; reinstall (see README)"
                return
            }
            if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
                Write-Error "to: git is required for 'to update'"
                return
            }
            $old = git -C $dir rev-parse --short HEAD
            git -C $dir pull --ff-only --quiet
            if ($LASTEXITCODE -ne 0) { Write-Error "to: update failed: 'git pull --ff-only' in $dir"; return }
            $new = git -C $dir rev-parse --short HEAD
            $p = _to_palette
            if ($old -eq $new) { Write-Host "$($p.Dim)to: already up to date ($new)$($p.R)"; return }
            Write-Host "$($p.B)$($p.Grn)to:$($p.R) updated $old -> $new"
            git --no-pager -C $dir log --format='  %h %s' "$old..$new" | Write-Host
            # a function can't re-dot-source to.ps1 into the global scope, so reload from the prompt
            Write-Host "$($p.Dim)to: run '. `$PROFILE' or open a new PowerShell to load it$($p.R)"
        }
        default {
            $map = _to_read $cfg

            # 1. exact alias match (case-sensitive; the map's own lookup ignores case)
            if ($map.Keys -ccontains $Cmd) { Set-Location ([string]$map[$Cmd]); return }

            # 2. prefix match, ignoring case; an alias equal to $Cmd but for case beats longer ones
            $prefixMatches = @($map.Keys | Where-Object { $_.StartsWith($Cmd, [System.StringComparison]::OrdinalIgnoreCase) })
            $sameName = @($prefixMatches | Where-Object { $_ -eq $Cmd })
            if ($sameName.Count -gt 0) { $prefixMatches = $sameName }
            if ($prefixMatches.Count -eq 1) {
                _to_matched $prefixMatches[0]
                Set-Location ([string]$map[$prefixMatches[0]])
                return
            }
            if ($prefixMatches.Count -gt 1) {
                $rows = $prefixMatches | ForEach-Object {
                    [pscustomobject]@{ Name = $_; Path = [string]$map[$_]; Current = ($map[$_] -eq $PWD.Path) }
                }
                $candidates = (_to_rows $rows 'Name' @{}) -join "`n"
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
    $subcommands = 'add', 'rm', 'ls', 'wk', 'update', 'help'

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
