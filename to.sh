# to - quick directory navigation by alias
# Source this file from your shell rc (~/.bashrc or ~/.zshrc):
#   source ~/.to/to.sh

: "${TO_CONFIG:=${XDG_CONFIG_HOME:-$HOME/.config}/to/aliases}"

# the directory this file was sourced from: the git clone that `to update` pulls
_TO_DIR="$(CDPATH='' cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd)"

# print "<branch><TAB><path>" for each worktree of the current repo that has a branch checked out
_to_worktrees() {
    git worktree list --porcelain 2>/dev/null | awk '
        /^worktree / { path = $0; sub(/^worktree /, "", path); br = "" }
        /^branch /   { br = $0; sub(/^branch refs\/heads\//, "", br) }
        /^$/         { if (br != "") print br "\t" path; br = "" }
        END          { if (br != "") print br "\t" path }
    '
}

# set the caller's color vars (_r _b _dim _red _grn _yel _acc _gld) for output on fd $1.
# All empty when NO_COLOR is set, or when fd $1 is not a terminal and CLICOLOR_FORCE is unset/0.
_to_palette() {
    _r='' _b='' _dim='' _red='' _grn='' _yel='' _acc='' _gld=''
    [ -z "${NO_COLOR-}" ] || return 0
    [ "${CLICOLOR_FORCE:-0}" != 0 ] || [ -t "$1" ] || return 0
    _r=$'\033[0m' _b=$'\033[1m' _dim=$'\033[90m'
    _red=$'\033[31m' _grn=$'\033[32m' _yel=$'\033[33m' _acc=$'\033[38;5;203m' _gld=$'\033[38;5;220m'
}

# "to: <msg>" on stderr, with a red "to:"
_to_err() {
    _to_palette 2
    printf '%s%sto:%s %s\n' "$_b" "$_red" "$_r" "$1" >&2
}

# "to: matched '<name>'" on stderr, gray with the name in the accent color (coral red)
_to_matched() {
    _to_palette 2
    printf "%sto: matched '%s%s%s'%s\n" "$_dim" "$_acc" "$1" "$_dim" "$_r" >&2
}

# print "<name><TAB><path>" lines from stdin as aligned "name -> path" rows using the
# current palette; the row whose path equals $1 is marked with '*'
_to_rows() {
    awk -F'\t' -v cur="$1" -v r="$_r" -v b="$_b" -v dim="$_dim" -v gld="$_gld" -v acc="$_acc" '
        NF >= 2 {
            path = substr($0, length($1) + 2)
            mark = (path == cur) ? gld "*" r : " "
            printf "%s %s%s%-20s%s %s->%s %s\n", mark, b, acc, $1, r, dim, r, path
        }'
}

to() {
    local _cfg="$TO_CONFIG"
    mkdir -p "$(dirname "$_cfg")" 2>/dev/null
    [ -f "$_cfg" ] || touch "$_cfg"
    local _r _b _dim _red _grn _yel _acc _gld

    local cmd="$1"
    case "$cmd" in
        ""|help|-h|--help)
            _to_palette 1
            cat <<EOF
${_b}to${_r} - quick directory navigation by alias

${_b}Usage:${_r}
  ${_acc}to <alias>${_r}             cd to aliased path (exact match, then unique prefix)
  ${_acc}to <path>${_r}              cd to <path> if no alias matches and it is a directory
  ${_acc}to add <alias> [path]${_r}  register alias (default: current dir)
  ${_acc}to rm <alias>${_r}          remove alias
  ${_acc}to ls${_r}                  list all aliases
  ${_acc}to wk [branch]${_r}         cd to the git worktree of <branch> (no arg: list worktrees)
  ${_acc}to update${_r}              pull the latest version of to and reload it
  ${_acc}to help${_r}                show this help

${_dim}Config file: \$TO_CONFIG (default: ~/.config/to/aliases)${_r}
EOF
            ;;
        add)
            local name="$2" dest="${3:-$PWD}"
            if [ -z "$name" ]; then
                _to_err "usage: to add <alias> [path]"
                return 1
            fi
            case "$name" in
                *[!A-Za-z0-9_-]*|"")
                    _to_err "alias name must match [A-Za-z0-9_-]+"
                    return 1 ;;
            esac
            if [ ! -d "$dest" ]; then
                _to_err "not a directory: $dest"
                return 1
            fi
            dest="$(cd "$dest" && pwd)"
            local tmp
            tmp="$(mktemp)" || return 1
            awk -F= -v n="$name" '$1!=n' "$_cfg" > "$tmp"
            printf '%s=%s\n' "$name" "$dest" >> "$tmp"
            mv "$tmp" "$_cfg"
            _to_palette 1
            printf "%s%sto:%s added '%s%s%s' -> %s\n" "$_b" "$_grn" "$_r" "$_acc" "$name" "$_r" "$dest"
            ;;
        rm|remove)
            local name="$2"
            if [ -z "$name" ]; then
                _to_err "usage: to rm <alias>"
                return 1
            fi
            if ! awk -F= -v n="$name" '$1==n {f=1; exit} END {exit !f}' "$_cfg"; then
                _to_err "alias not found: $name"
                return 1
            fi
            local tmp
            tmp="$(mktemp)" || return 1
            awk -F= -v n="$name" '$1!=n' "$_cfg" > "$tmp"
            mv "$tmp" "$_cfg"
            _to_palette 1
            printf "%s%sto:%s removed '%s%s%s'\n" "$_b" "$_grn" "$_r" "$_acc" "$name" "$_r"
            ;;
        ls|list)
            _to_palette 1
            if [ ! -s "$_cfg" ]; then
                printf '%sto: no aliases yet. try:%s %sto add <name> [path]%s\n' "$_dim" "$_r" "$_acc" "$_r"
                return 0
            fi
            awk -F= 'NF>=2 {
                name=$1
                sub(/^[^=]*=/, "")
                print name "\t" $0
            }' "$_cfg" | _to_rows "$PWD"
            ;;
        wk)
            if ! git rev-parse --git-dir >/dev/null 2>&1; then
                _to_err "not inside a git repository"
                return 1
            fi
            local wts name="$2"
            wts="$(_to_worktrees)"
            if [ -z "$name" ]; then
                _to_palette 1
                printf '%s\n' "$wts" | _to_rows "$(git rev-parse --show-toplevel 2>/dev/null)"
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
                _to_err "no worktree matching '$name'"
                return 1
            fi
            match_count="$(printf '%s\n' "$matches" | wc -l | tr -d ' ')"
            if [ "$match_count" -eq 1 ]; then
                _to_matched "$(printf '%s' "$matches" | cut -f1)"
                cd "$(printf '%s' "$matches" | cut -f2-)" || return $?
                return 0
            fi
            _to_palette 2
            printf "%sto: ambiguous worktree '%s', candidates:%s\n" "$_yel" "$name" "$_r" >&2
            printf '%s\n' "$matches" | _to_rows "$(git rev-parse --show-toplevel 2>/dev/null)" >&2
            return 1
            ;;
        update)
            local dir="${_TO_DIR-}" old new
            if [ -z "$dir" ] || [ ! -f "$dir/to.sh" ]; then
                _to_err "can't find the install dir; source to.sh again or reinstall"
                return 1
            fi
            if [ ! -e "$dir/.git" ]; then
                _to_err "$dir is not a git clone, so it can't update itself; reinstall (see README)"
                return 1
            fi
            if ! command -v git >/dev/null 2>&1; then
                _to_err "git is required for 'to update'"
                return 1
            fi
            old="$(git -C "$dir" rev-parse --short HEAD)" || return 1
            if ! git -C "$dir" pull --ff-only --quiet; then
                _to_err "update failed: 'git pull --ff-only' in $dir"
                return 1
            fi
            new="$(git -C "$dir" rev-parse --short HEAD)" || return 1
            _to_palette 1
            if [ "$old" = "$new" ]; then
                printf '%sto: already up to date (%s)%s\n' "$_dim" "$new" "$_r"
                return 0
            fi
            printf '%s%sto:%s updated %s -> %s\n' "$_b" "$_grn" "$_r" "$old" "$new"
            git --no-pager -C "$dir" log --format='  %h %s' "$old..$new"
            # load the new version into this shell
            . "$dir/to.sh"
            if [ -n "${ZSH_VERSION-}" ]; then
                [ ! -f "$dir/completions/_to" ] || . "$dir/completions/_to"
            elif [ -n "${BASH_VERSION-}" ]; then
                [ ! -f "$dir/completions/to.bash" ] || . "$dir/completions/to.bash"
            fi
            return 0
            ;;
        *)
            # 1. exact alias match
            local target
            target="$(awk -F= -v n="$cmd" '$1==n {sub(/^[^=]*=/, ""); print; exit}' "$_cfg")"
            if [ -n "$target" ]; then
                cd "$target" || return $?
                return 0
            fi

            # 2. prefix match, ignoring case (unique → cd, ambiguous → error); an alias
            #    equal to <arg> but for case beats longer ones. Prints "<name><TAB><path>".
            local matches match_count
            matches="$(awk -F= -v p="$cmd" '
                BEGIN { q = tolower(p) }
                NF < 2 { next }
                {
                    n = tolower($1)
                    if (index(n, q) != 1) next
                    line = $1 "\t" substr($0, length($1) + 2)
                    if (n == q) e[++ne] = line
                    else        a[++na] = line
                }
                END {
                    if (ne) { for (i = 1; i <= ne; i++) print e[i] }
                    else    { for (i = 1; i <= na; i++) print a[i] }
                }' "$_cfg")"
            if [ -n "$matches" ]; then
                match_count="$(printf '%s\n' "$matches" | wc -l | tr -d ' ')"
                if [ "$match_count" -eq 1 ]; then
                    _to_matched "$(printf '%s' "$matches" | cut -f1)"
                    cd "$(printf '%s' "$matches" | cut -f2-)" || return $?
                    return 0
                fi
                _to_palette 2
                printf "%sto: ambiguous prefix '%s', candidates:%s\n" "$_yel" "$cmd" "$_r" >&2
                printf '%s\n' "$matches" | _to_rows "$PWD" >&2
                return 1
            fi

            # 3. no alias match — fall back to plain cd if it's a directory
            if [ -d "$cmd" ]; then
                cd "$cmd" || return $?
                return 0
            fi

            _to_err "not an alias and not a directory: $cmd"
            return 1
            ;;
    esac
}
