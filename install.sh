#!/usr/bin/env bash
# to - installer
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/sihioov/to/main/install.sh | bash
# or run locally:
#   bash install.sh

set -e

INSTALL_DIR="${TO_INSTALL_DIR:-$HOME/.to}"
REPO_URL="${TO_REPO_URL:-https://github.com/sihioov/to.git}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"

install_files() {
    if [ -f "$SCRIPT_DIR/to.sh" ] && [ "$SCRIPT_DIR" != "$INSTALL_DIR" ]; then
        # local install (running from a clone)
        echo "Installing from $SCRIPT_DIR to $INSTALL_DIR..."
        mkdir -p "$INSTALL_DIR/completions"
        cp "$SCRIPT_DIR/to.sh" "$INSTALL_DIR/to.sh"
        if [ -d "$SCRIPT_DIR/completions" ]; then
            cp "$SCRIPT_DIR/completions/"* "$INSTALL_DIR/completions/" 2>/dev/null || true
        fi
    elif [ -d "$INSTALL_DIR/.git" ]; then
        echo "Updating $INSTALL_DIR..."
        git -C "$INSTALL_DIR" pull --quiet
    else
        echo "Cloning $REPO_URL to $INSTALL_DIR..."
        git clone --quiet "$REPO_URL" "$INSTALL_DIR"
    fi
}

detect_shell() {
    basename "${SHELL:-bash}"
}

detect_rc() {
    case "$(detect_shell)" in
        zsh)  echo "$HOME/.zshrc" ;;
        bash) [ -f "$HOME/.bashrc" ] && echo "$HOME/.bashrc" || echo "$HOME/.bash_profile" ;;
        *)    return 1 ;;
    esac
}

completion_source_line() {
    case "$(detect_shell)" in
        bash) printf 'source "%s/completions/to.bash"\n' "$INSTALL_DIR" ;;
        zsh)  printf 'source "%s/completions/_to"\n' "$INSTALL_DIR" ;;
        *)    return 1 ;;
    esac
}

install_files

RC="$(detect_rc || true)"
SOURCE_LINE="source \"$INSTALL_DIR/to.sh\""
COMP_LINE="$(completion_source_line || true)"

if [ -z "$RC" ]; then
    echo
    echo "Unsupported shell. Add this line to your shell rc manually:"
    echo "  $SOURCE_LINE"
    exit 0
fi

added_anything=0

if grep -qF "$INSTALL_DIR/to.sh" "$RC" 2>/dev/null; then
    echo "Already wired up in $RC"
else
    {
        echo ""
        echo "# to - directory alias navigation"
        echo "$SOURCE_LINE"
    } >> "$RC"
    echo "Added source line to $RC"
    added_anything=1
fi

if [ -n "$COMP_LINE" ]; then
    if grep -qF "completions/to.bash" "$RC" 2>/dev/null || grep -qF "completions/_to" "$RC" 2>/dev/null; then
        : # already there
    else
        {
            echo "# to - tab completion"
            echo "$COMP_LINE"
        } >> "$RC"
        echo "Added completion source line to $RC"
        added_anything=1
    fi
fi

echo
if [ "$added_anything" -eq 1 ]; then
    echo "Done. Restart your shell, or run:"
    echo "  source \"$RC\""
else
    echo "Already installed."
fi
