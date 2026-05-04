#!/usr/bin/env bash
# to - uninstaller
# Removes the install dir and the source lines added by install.sh.
# Aliases at $TO_CONFIG are preserved unless --purge is given.

set -e

INSTALL_DIR="${TO_INSTALL_DIR:-$HOME/.to}"
TO_CONFIG="${TO_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/to/aliases}"
PURGE=0

for arg in "$@"; do
    case "$arg" in
        --purge) PURGE=1 ;;
        -h|--help)
            cat <<EOF
Usage: uninstall.sh [--purge]
  --purge   also delete $TO_CONFIG and its parent dir if empty

Removes:
  - $INSTALL_DIR
  - the to source lines and comments from ~/.zshrc, ~/.bashrc, ~/.bash_profile
EOF
            exit 0 ;;
        *) echo "uninstall.sh: unknown arg: $arg" >&2; exit 1 ;;
    esac
done

remove_from_rc() {
    local rc="$1"
    [ -f "$rc" ] || return 0

    local tmp
    tmp="$(mktemp)"
    awk -v dir="$INSTALL_DIR" '
        index($0, dir "/to.sh")        > 0 { next }
        index($0, dir "/completions/") > 0 { next }
        $0 == "# to - directory alias navigation" { next }
        $0 == "# to - tab completion"             { next }
        { print }
    ' "$rc" > "$tmp"

    if cmp -s "$rc" "$tmp"; then
        rm -f "$tmp"
        echo "$rc: nothing to remove"
    else
        mv "$tmp" "$rc"
        echo "$rc: removed to source lines"
    fi
}

remove_from_rc "$HOME/.zshrc"
remove_from_rc "$HOME/.bashrc"
remove_from_rc "$HOME/.bash_profile"

if [ -d "$INSTALL_DIR" ]; then
    rm -rf "$INSTALL_DIR"
    echo "Removed $INSTALL_DIR"
else
    echo "$INSTALL_DIR: already gone"
fi

if [ "$PURGE" -eq 1 ]; then
    if [ -f "$TO_CONFIG" ]; then
        rm -f "$TO_CONFIG"
        rmdir "$(dirname "$TO_CONFIG")" 2>/dev/null || true
        echo "Removed $TO_CONFIG"
    else
        echo "$TO_CONFIG: already gone"
    fi
elif [ -f "$TO_CONFIG" ]; then
    echo "Preserved $TO_CONFIG (use --purge to delete)"
fi

echo "Done."
