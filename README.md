# to

Quick directory navigation by alias for `bash` and `zsh`.

```bash
to add dev ~/code/myapp     # register an alias
to dev                      # cd to ~/code/myapp
to ls                       # list aliases
```

## Install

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

## Usage

| Command                 | Description                              |
| ----------------------- | ---------------------------------------- |
| `to <alias>`            | `cd` to the aliased path                 |
| `to add <alias> [path]` | register alias (path defaults to `$PWD`) |
| `to rm <alias>`         | remove alias                             |
| `to ls`                 | list all aliases                         |
| `to help`               | show help                                |

Examples:

```bash
to add dev ~/code/myapp        # absolute path
to add cur                     # current dir as 'cur'
to dev                         # cd to ~/code/myapp
to ls
#   dev                  -> /home/you/code/myapp
#   cur                  -> /tmp
to rm cur
```

Alias names are restricted to `[A-Za-z0-9_-]`.

### Resolution order

`to <arg>` resolves `<arg>` in this order:

1. **Exact alias match** — `to dev` always wins if alias `dev` exists, even if `./dev` is also a directory.
2. **Unique prefix match** — `to de` cd's to `dev` if it is the only alias starting with `de`. Prints `to: matched 'dev'` so you know which one matched.
3. **Ambiguous prefix** — if multiple aliases start with `<arg>`, prints all candidates and refuses to `cd`.
4. **Directory fallback** — if no alias (exact or prefix) matches and `<arg>` is an existing directory (absolute, relative, or `~`-expanded), `to` `cd`'s there.
5. **Otherwise** — errors with `to: not an alias and not a directory: <arg>`.

```bash
to ~/code        # cd to ~/code (no alias needed)
to ../sibling    # relative paths work
to dev           # alias wins over a literal ./dev directory
```

## Tab completion

Pressing `<Tab>` after `to` lists registered aliases and subcommands:

```bash
to <Tab>           # → add  rm  ls  help  dev  cur
to rm <Tab>        # → dev  cur            (only existing aliases)
to add foo <Tab>   # → directory completion
```

The installer wires up completion for the detected shell automatically.

## Configuration

| Variable          | Default                       | Purpose                  |
| ----------------- | ----------------------------- | ------------------------ |
| `TO_CONFIG`       | `~/.config/to/aliases`        | alias storage file       |
| `TO_INSTALL_DIR`  | `~/.to`                       | install location         |

The config file is plain text, one `name=path` per line. Safe to edit by hand.

## Uninstall

```bash
bash ~/.to/uninstall.sh           # remove install dir + rc lines
bash ~/.to/uninstall.sh --purge   # also delete ~/.config/to/aliases
```

By default `~/.config/to/aliases` is preserved. Pass `--purge` to remove it too.

## How it works

`to` is a shell function (not a binary). A subprocess can't change its parent shell's directory, so `to` must be sourced. The installer adds `source "$INSTALL_DIR/to.sh"` to your shell rc; the function calls `cd` directly in your interactive shell.
