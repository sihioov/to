# to - bash completion
# Source this after to.sh:
#   source ~/.to/completions/to.bash

_to_complete() {
    local cur cmd cfg aliases
    COMPREPLY=()
    cur="${COMP_WORDS[COMP_CWORD]}"
    cfg="${TO_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/to/aliases}"

    if [ "$COMP_CWORD" -eq 1 ]; then
        if [ -f "$cfg" ]; then
            aliases=$(awk -F= 'NF>=2 {print $1}' "$cfg")
        fi
        # shellcheck disable=SC2207
        COMPREPLY=( $(compgen -W "add rm ls wk update help ${aliases}" -- "$cur") )
        return 0
    fi

    cmd="${COMP_WORDS[1]}"
    case "$cmd" in
        rm|remove)
            if [ "$COMP_CWORD" -eq 2 ] && [ -f "$cfg" ]; then
                aliases=$(awk -F= 'NF>=2 {print $1}' "$cfg")
                # shellcheck disable=SC2207
                COMPREPLY=( $(compgen -W "${aliases}" -- "$cur") )
            fi
            ;;
        add)
            if [ "$COMP_CWORD" -eq 3 ]; then
                # shellcheck disable=SC2207
                COMPREPLY=( $(compgen -d -- "$cur") )
            fi
            ;;
        wk)
            if [ "$COMP_CWORD" -eq 2 ]; then
                # shellcheck disable=SC2207
                COMPREPLY=( $(compgen -W "$(_to_worktrees | cut -f1)" -- "$cur") )
            fi
            ;;
    esac
}

complete -F _to_complete to
