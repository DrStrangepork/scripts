# Bats populates these variables after each run command.
# shellcheck disable=SC2154
assert_success() {
    if [[ "$status" -ne 0 ]]; then
        printf 'Expected success, got status %s:\n%s\n' "$status" "$output" >&2
        return 1
    fi
}

assert_failure() {
    if [[ "$status" -eq 0 ]]; then
        printf 'Expected failure, got success:\n%s\n' "$output" >&2
        return 1
    fi
}

assert_output() {
    local expected
    if [[ "${1:-}" == "--partial" ]]; then
        shift
        expected=$1
        [[ "$output" == *"$expected"* ]] || {
            printf 'Expected output to contain <%s>:\n%s\n' "$expected" "$output" >&2
            return 1
        }
    else
        expected=$1
        [[ "$output" == "$expected" ]] || {
            printf 'Expected output <%s>, got:\n%s\n' "$expected" "$output" >&2
            return 1
        }
    fi
}

refute_output() {
    local unexpected
    if [[ "${1:-}" == "--partial" ]]; then
        shift
        unexpected=$1
        [[ "$output" != *"$unexpected"* ]] || {
            printf 'Expected output not to contain <%s>:\n%s\n' "$unexpected" "$output" >&2
            return 1
        }
    else
        unexpected=$1
        [[ "$output" != "$unexpected" ]] || {
            printf 'Expected output not to equal <%s>\n' "$unexpected" >&2
            return 1
        }
    fi
}

assert_line() {
    local expected line
    if [[ "${1:-}" != "--partial" ]]; then
        printf 'assert_line supports only --partial\n' >&2
        return 2
    fi
    shift
    expected=$1
    for line in "${lines[@]}"; do
        [[ "$line" == *"$expected"* ]] && return 0
    done
    printf 'Expected a line containing <%s> in output:\n%s\n' "$expected" "$output" >&2
    return 1
}
