#!/bin/bash

# Shared output conventions; source this file rather than executing it.
_shell_print() {
    local style=$1 label=$2 message=$3
    local start='' reset=''

    if [[ -t 2 && -n "${TERM:-}" && "${TERM:-}" != dumb && -z "${NO_COLOR:-}" ]]; then
        case "$style" in
            header) start=$'\033[1;35m' ;;
            success) start=$'\033[32m' ;;
            error) start=$'\033[31m' ;;
            warning) start=$'\033[33m' ;;
            note) start=$'\033[34m' ;;
            bold) start=$'\033[1m' ;;
            underline) start=$'\033[1;4m' ;;
        esac
        [[ -z "$start" ]] || reset=$'\033[0m'
    fi

    printf '%s%s%s%s\n' "$start" "$label" "$message" "$reset" >&2
}

e_header() {
    printf '\n' >&2
    _shell_print header '' "========== $* =========="
}

e_arrow() { _shell_print plain '-> ' "$*"; }
e_success() { _shell_print success '[OK] ' "$*"; }
e_error() { _shell_print error '[ERROR] ' "$*"; }
e_warning() { _shell_print warning '[WARN] ' "$*"; }
e_note() { _shell_print note '[NOTE] ' "$*"; }
e_bold() { _shell_print bold '' "$*"; }
e_underline() { _shell_print underline '' "$*"; }

seek_confirmation() {
    REPLY=''
    printf '%s [y/N] ' "$*" >&2
    if ! IFS= read -r REPLY; then
        REPLY=''
        printf '\n' >&2
        e_error 'Confirmation input unavailable'
        return 2
    fi
    printf '\n' >&2
}

is_confirmed() {
    case "${REPLY:-}" in
        [Yy]|[Yy][Ee][Ss]) return 0 ;;
        *) return 1 ;;
    esac
}

confirm() {
    seek_confirmation "$@" || return $?
    is_confirmed
}
