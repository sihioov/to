# to

Quick directory navigation by alias for `bash`, `zsh`, and PowerShell.

```bash
to add dev ~/code/myapp     # register an alias
to dev                      # cd to ~/code/myapp
to ls                       # list aliases
```

## Install

### Linux / macOS

```bash
curl -fsSL https://raw.githubusercontent.com/sihioov/to/main/install.sh | bash
```

Then restart your shell (or `source ~/.zshrc` / `source ~/.bashrc`).

The installer:
- clones the repo to `~/.to`
- adds two `source` lines to your shell rc (one for the function, one for tab completion)
- supports `bash` and `zsh`

To install elsewhere, set `TO_INSTALL_DIR`:

```bash
TO_INSTALL_DIR=~/tools/to bash install.sh
```

### Windows (PowerShell)

Requires PowerShell 5.1+ and Git.

```powershell
iex (irm https://raw.githubusercontent.com/sihioov/to/main/install.ps1)
```

Then restart PowerShell (or `. $PROFILE`).

The installer clones the repo to `~\.to` and dot-sources `to.ps1` from your `$PROFILE`. Tab completion is included automatically.

To install elsewhere, set `TO_INSTALL_DIR`:

```powershell
$env:TO_INSTALL_DIR = "$HOME\tools\to"
iex (irm https://raw.githubusercontent.com/sihioov/to/main/install.ps1)
```

## Usage

| Command                 | Description                              |
| ----------------------- | ---------------------------------------- |
| `to <alias>`            | `cd` to the aliased path                 |
| `to add <alias> [path]` | register alias (path defaults to `$PWD`) |
| `to rm <alias>`         | remove alias                             |
| `to ls`                 | list all aliases                         |
| `to wk [branch]`        | `cd` to a git worktree by branch name    |
| `to update`             | update `to` itself to the latest version |
| `to help`               | show help                                |

Examples:

```bash
to add dev ~/code/myapp        # absolute path
to add cur                     # current dir as 'cur'
to dev                         # cd to ~/code/myapp
to ls
#   dev                  -> /home/you/code/myapp
# * cur                  -> /tmp                    (* = alias of the current dir)
to rm cur
```

Alias names are restricted to `[A-Za-z0-9_-]`.

### Resolution order

`to <arg>` resolves `<arg>` in this order:

1. **Exact alias match** — `to dev` always wins if alias `dev` exists, even if `./dev` is also a directory.
2. **Unique prefix match, ignoring case** — `to de` (or `to DE`) cd's to `dev` if it is the only alias starting with `de` in any case. An alias that equals `<arg>` but for case beats longer ones, so `to DEV` picks `dev` over `dev-api`. Prints `to: matched 'dev'` so you know which one matched.
3. **Ambiguous prefix** — if multiple aliases start with `<arg>` (ignoring case), prints all candidates with their paths and refuses to `cd`.
4. **Directory fallback** — if no alias (exact or prefix) matches and `<arg>` is an existing directory (absolute, relative, or `~`-expanded), `to` `cd`'s there.
5. **Otherwise** — errors with `to: not an alias and not a directory: <arg>`.

```bash
to ~/code        # cd to ~/code (no alias needed)
to ../sibling    # relative paths work
to dev           # alias wins over a literal ./dev directory
```

### Git worktrees

`to wk <branch>` cd's to the [git worktree](https://git-scm.com/docs/git-worktree) that has `<branch>` checked out, in whatever repo you are currently in. No alias needed: paths come from `git worktree list`, so it works from the main checkout or from any of its worktrees.

```bash
cd ~/code/oneagent
to wk                  # list worktrees of this repo (* = the one you're in)
# * main                 -> /home/you/code/oneagent
#   feature/pms          -> /home/you/code/oneagent-pms
#   feature/pms-api      -> /home/you/code/oneagent-pms-api
to wk feature/pms      # cd to /home/you/code/oneagent-pms
to wk main             # and back to the main checkout
```

`to wk <arg>` resolves `<arg>` in this order:

1. **Exact branch name** — `to wk feature/pms`.
2. **Exact segment** — branch names are split on `/`, so `to wk pms` matches `feature/pms` (and not `feature/pms-api`). Prints `to: matched '<branch>'`.
3. **Prefix** — of the whole name or of any segment, so `to wk log` matches `fix/login`. Prints `to: matched '<branch>'`.
4. **Ambiguous** — if step 2 or 3 matches more than one worktree (`to wk feature`, `to wk fea`), prints all candidates and refuses to `cd`.

Worktrees with a detached `HEAD` are not listed or matched. Since `wk` is a subcommand, an alias named `wk` can't be reached with `to wk` (same as `add`, `rm`, `ls`, `update`).

## Update

```bash
to update
# to: updated 27719af -> 1a2b3c4
#   1a2b3c4 feat(update): add `to update`
```

`to update` runs `git pull --ff-only` in the directory `to` was loaded from (`~/.to` by default) and lists the commits it brought in. In bash and zsh the new version is loaded into the current shell right away. In PowerShell, run `. $PROFILE` or open a new window afterwards. Your aliases are not touched.

If the install has local changes that block a fast-forward, `to update` stops and leaves it as it was.

It needs a git clone, which is what the one-line installers create. Running `bash install.sh` from a clone copies the files instead, and that copy can't update itself. Move it aside and reinstall once:

```bash
mv ~/.to ~/.to.old
curl -fsSL https://raw.githubusercontent.com/sihioov/to/main/install.sh | bash
```

## Tab completion

Pressing `<Tab>` after `to` lists registered aliases and subcommands:

```bash
to <Tab>           # → add  rm  ls  wk  update  help  dev  cur
to rm <Tab>        # → dev  cur            (only existing aliases)
to add foo <Tab>   # → directory completion
to wk <Tab>        # → main  feature/pms   (branches of this repo's worktrees)
```

The installer wires up completion for the detected shell automatically.

## Colors

When output goes to a terminal, `to` colors it: names in coral red, `->` in gray, a gold `*` on the alias or worktree you're currently in, a red `to:` on errors, gray `matched` notices, and yellow headers for ambiguous matches.

Colors are turned off when output is piped or redirected (so `to ls | grep dev` stays plain text) and whenever `NO_COLOR` is set. Set `CLICOLOR_FORCE=1` to keep them anyway, e.g. for `to ls | less -R`. The `*` marker is shown with or without color.

In PowerShell, piping (`to ls | Select-String dev`) is plain too, but a `>` redirect can't be detected from inside the function: PowerShell 7.2+ strips the colors itself, while Windows PowerShell 5.1 writes them into the file, so set `$env:NO_COLOR = 1` first there.

## Configuration

| Variable          | Default                       | Purpose                  |
| ----------------- | ----------------------------- | ------------------------ |
| `TO_CONFIG`       | `~/.config/to/aliases`        | alias storage file       |
| `TO_INSTALL_DIR`  | `~/.to`                       | install location         |
| `NO_COLOR`        | unset                         | set to disable colors    |
| `CLICOLOR_FORCE`  | unset                         | force colors when `1`    |

The config file is plain text, one `name=path` per line. Safe to edit by hand.

## Uninstall

**Linux / macOS:**

```bash
bash ~/.to/uninstall.sh           # remove install dir + rc lines
bash ~/.to/uninstall.sh --purge   # also delete ~/.config/to/aliases
```

**Windows (PowerShell):**

```powershell
pwsh -File ~\.to\uninstall.ps1          # remove install dir + profile lines
pwsh -File ~\.to\uninstall.ps1 -Purge   # also delete ~\.config\to\aliases
```

By default `~/.config/to/aliases` is preserved. Pass `--purge` / `-Purge` to remove it too.

## How it works

`to` is a shell function (not a binary). A subprocess can't change its parent shell's directory, so `to` must be sourced. On Linux/macOS, the installer adds `source "$INSTALL_DIR/to.sh"` to your shell rc. On Windows, it dot-sources `to.ps1` from `$PROFILE`. In both cases the function calls `cd` / `Set-Location` directly in your interactive shell.
