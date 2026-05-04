# to - quick directory navigation by alias
# Source this file from your shell rc (~/.bashrc or ~/.zshrc):
#   source ~/.to/to.sh

: "${TO_CONFIG:=${XDG_CONFIG_HOME:-$HOME/.config}/to/aliases}"

to() {
    local _cfg="$TO_CONFIG"
    mkdir -p "$(dirname "$_cfg")" 2>/dev/null
    [ -f "$_cfg" ] || touch "$_cfg"

    local cmd="$1"
    case "$cmd" in
        ""|help|-h|--help)
            cat <<'EOF'
to - quick directory navigation by alias

Usage:
  to <alias>             cd to aliased path
  to add <alias> [path]  register alias (default: current dir)
  to rm <alias>          remove alias
  to ls                  list all aliases
  to help                show this help

Config file: $TO_CONFIG (default: ~/.config/to/aliases)
EOF
            ;;
        add)
            local name="$2" dest="${3:-$PWD}"
            if [ -z "$name" ]; then
                echo "to: usage: to add <alias> [path]" >&2
                return 1
            fi
            case "$name" in
                *[!A-Za-z0-9_-]*|"")
                    echo "to: alias name must match [A-Za-z0-9_-]+" >&2
                    return 1 ;;
            esac
            if [ ! -d "$dest" ]; then
                echo "to: not a directory: $dest" >&2
                return 1
            fi
            dest="$(cd "$dest" && pwd)"
            local tmp
            tmp="$(mktemp)" || return 1
            awk -F= -v n="$name" '$1!=n' "$_cfg" > "$tmp"
            printf '%s=%s\n' "$name" "$dest" >> "$tmp"
            mv "$tmp" "$_cfg"
            echo "to: added '$name' -> $dest"
            ;;
        rm|remove)
            local name="$2"
            if [ -z "$name" ]; then
                echo "to: usage: to rm <alias>" >&2
                return 1
            fi
            if ! awk -F= -v n="$name" '$1==n {f=1; exit} END {exit !f}' "$_cfg"; then
                echo "to: alias not found: $name" >&2
                return 1
            fi
            local tmp
            tmp="$(mktemp)" || return 1
            awk -F= -v n="$name" '$1!=n' "$_cfg" > "$tmp"
            mv "$tmp" "$_cfg"
            echo "to: removed '$name'"
            ;;
        ls|list)
            if [ ! -s "$_cfg" ]; then
                echo "to: no aliases yet. try: to add <name> [path]"
                return 0
            fi
            awk -F= 'NF>=2 {
                name=$1
                sub(/^[^=]*=/, "")
                printf "  %-20s -> %s\n", name, $0
            }' "$_cfg"
            ;;
        *)
            local target
            target="$(awk -F= -v n="$cmd" '$1==n {sub(/^[^=]*=/, ""); print; exit}' "$_cfg")"
            if [ -z "$target" ]; then
                echo "to: alias not found: $cmd" >&2
                return 1
            fi
            cd "$target" || return $?
            ;;
    esac
}
