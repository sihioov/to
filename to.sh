# to - quick directory navigation by alias
# Source this file from your shell rc (~/.bashrc or ~/.zshrc):
#   source ~/.to/to.sh

: "${TO_CONFIG:=${XDG_CONFIG_HOME:-$HOME/.config}/to/aliases}"

# print "<branch><TAB><path>" for each worktree of the current repo that has a branch checked out
_to_worktrees() {
    git worktree list --porcelain 2>/dev/null | awk '
        /^worktree / { path = $0; sub(/^worktree /, "", path); br = "" }
        /^branch /   { br = $0; sub(/^branch refs\/heads\//, "", br) }
        /^$/         { if (br != "") print br "\t" path; br = "" }
        END          { if (br != "") print br "\t" path }
    '
}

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
  to <alias>             cd to aliased path (exact match, then unique prefix)
  to <path>              cd to <path> if no alias matches and it is a directory
  to add <alias> [path]  register alias (default: current dir)
  to rm <alias>          remove alias
  to ls                  list all aliases
  to wk [branch]         cd to the git worktree of <branch> (no arg: list worktrees)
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
        wk)
            if ! git rev-parse --git-dir >/dev/null 2>&1; then
                echo "to: not inside a git repository" >&2
                return 1
            fi
            local wts name="$2"
            wts="$(_to_worktrees)"
            if [ -z "$name" ]; then
                printf '%s\n' "$wts" | awk -F'\t' 'NF>=2 {printf "  %-20s -> %s\n", $1, $2}'
                return 0
            fi

            # 1. exact branch match
            local target
            target="$(printf '%s\n' "$wts" | awk -F'\t' -v q="$name" '$1==q {print $2; exit}')"
            if [ -n "$target" ]; then
                cd "$target" || return $?
                return 0
            fi

            # 2. exact '/'-segment match, else 3. prefix of the name or of any segment
            local matches match_count
            matches="$(printf '%s\n' "$wts" | awk -F'\t' -v q="$name" '
                NF < 2 { next }
                {
                    n = split($1, seg, "/")
                    exact = 0; pre = (index($1, q) == 1)
                    for (i = 1; i <= n; i++) {
                        if (seg[i] == q) exact = 1
                        if (index(seg[i], q) == 1) pre = 1
                    }
                    if (exact) e[++ne] = $0
                    else if (pre) p[++np] = $0
                }
                END {
                    if (ne) { for (i = 1; i <= ne; i++) print e[i] }
                    else    { for (i = 1; i <= np; i++) print p[i] }
                }')"
            if [ -z "$matches" ]; then
                echo "to: no worktree matching '$name'" >&2
                return 1
            fi
            match_count="$(printf '%s\n' "$matches" | wc -l | tr -d ' ')"
            if [ "$match_count" -eq 1 ]; then
                echo "to: matched '$(printf '%s' "$matches" | cut -f1)'" >&2
                cd "$(printf '%s' "$matches" | cut -f2-)" || return $?
                return 0
            fi
            echo "to: ambiguous worktree '$name', candidates:" >&2
            printf '%s\n' "$matches" | awk -F'\t' '{printf "  %-20s -> %s\n", $1, $2}' >&2
            return 1
            ;;
        *)
            # 1. exact alias match
            local target
            target="$(awk -F= -v n="$cmd" '$1==n {sub(/^[^=]*=/, ""); print; exit}' "$_cfg")"
            if [ -n "$target" ]; then
                cd "$target" || return $?
                return 0
            fi

            # 2. prefix match (unique → cd, ambiguous → error)
            local matches match_count
            matches="$(awk -F= -v p="$cmd" 'index($1, p)==1 {print $1}' "$_cfg")"
            if [ -n "$matches" ]; then
                match_count="$(printf '%s\n' "$matches" | wc -l | tr -d ' ')"
                if [ "$match_count" -eq 1 ]; then
                    local match_name="$matches"
                    target="$(awk -F= -v n="$match_name" '$1==n {sub(/^[^=]*=/, ""); print; exit}' "$_cfg")"
                    echo "to: matched '$match_name'" >&2
                    cd "$target" || return $?
                    return 0
                fi
                echo "to: ambiguous prefix '$cmd', candidates:" >&2
                printf '%s\n' "$matches" | sed 's/^/  /' >&2
                return 1
            fi

            # 3. no alias match — fall back to plain cd if it's a directory
            if [ -d "$cmd" ]; then
                cd "$cmd" || return $?
                return 0
            fi

            echo "to: not an alias and not a directory: $cmd" >&2
            return 1
            ;;
    esac
}
