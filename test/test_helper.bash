# Bats populates these variables after each run command.
# shellcheck disable=SC2154
run_without_python_dependencies() {
    run python3 -c '
import runpy
import sys
from unittest.mock import patch

script = sys.argv[1]
with patch.dict(sys.modules, {"boto3": None, "botocore": None, "botocore.exceptions": None}):
    with patch.object(sys, "argv", [script, *sys.argv[2:]]):
        runpy.run_path(script, run_name="__main__")
' "$@"
}

assert_options_rejected() {
    local script="$BATS_TEST_DIRNAME/../${scr#./}"
    export OPTIONS_COMMAND_LOG="$BATS_TEST_TMPDIR/options.commands"
    : > "$OPTIONS_COMMAND_LOG"
    run bash -c '
        unexpected_command() {
            printf "%s\n" "$*" >> "$OPTIONS_COMMAND_LOG"
            return 1
        }
        aws() { [[ "$*" == --version ]] || unexpected_command aws "$@"; }
        nmap() { [[ "$*" == --version ]] || unexpected_command nmap "$@"; }
        xsltproc() { [[ "$*" == --version ]] || unexpected_command xsltproc "$@"; }
        jq() { [[ "$*" == --version ]] || unexpected_command jq "$@"; }
        python() {
            [[ "$*" == --version || "$*" == "-c import json.tool" ]] \
                || unexpected_command python "$@"
        }
        curl() { unexpected_command curl "$@"; }
        openssl() { unexpected_command openssl "$@"; }
        export -f unexpected_command aws nmap xsltproc jq python curl openssl
        exec "$@" </dev/null
    ' _ "$script" "$@"
    [[ "$status" -eq 1 ]] || {
        printf 'Expected status 1, got %s:\n%s\n' "$status" "$output" >&2
        return 1
    }
    assert_output --partial 'Usage:'
    [[ ! -s "$OPTIONS_COMMAND_LOG" ]] || {
        printf 'Unexpected commands before option validation:\n' >&2
        cat "$OPTIONS_COMMAND_LOG" >&2
        return 1
    }
}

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
