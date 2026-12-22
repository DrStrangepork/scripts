#!/usr/bin/env bats

load 'test_helper'

setup() {
    export SHELL_UTILS="$BATS_TEST_DIRNAME/../lib/shell-utils.sh"
}

@test "sourcing is silent and preserves shell options and traps under strict mode" {
    run /bin/bash -c '
        set -euo pipefail
        trap ":" EXIT
        options=$(set +o)
        traps=$(trap -p)
        source "$SHELL_UTILS"
        source "$SHELL_UTILS"
        [[ "$(set +o)" == "$options" && "$(trap -p)" == "$traps" ]]
    '

    assert_success
    assert_output ''
}

@test "logging preserves literal messages and leaves stdout for results" {
    run /bin/bash -c '
        source "$SHELL_UTILS"
        diagnostics=$(
            {
                e_header "Resources"
                e_arrow "Working"
                e_success "100% done" "with \\slashes"
                e_error "%s is literal"
                e_warning "Review"
                e_note "Nothing changed"
                e_bold "Important"
                e_underline "Details"
                printf "result\n"
            } 2>&1 >/dev/null
        )
        [[ "$diagnostics" == *"[OK] 100% done with \\slashes"* ]]
        [[ "$diagnostics" == *"[ERROR] %s is literal"* ]]
        [[ "$diagnostics" != *result* && "$diagnostics" != *$'\''\033'\''* ]]
        [[ "$(e_success "Saved")" == "" ]]
        printf "%s\n" "$diagnostics"
    '

    assert_success
    assert_output --partial '========== Resources =========='
    assert_output --partial '-> Working'
    assert_output --partial '[WARN] Review'
    assert_output --partial '[NOTE] Nothing changed'
    assert_output --partial $'Important\nDetails'
}

@test "styling follows the stderr terminal, TERM, and NO_COLOR" {
    # shellcheck disable=SC2016
    run python3 -c '
import os
import pty
import subprocess

for term, no_color, styled in [
    ("xterm", "", True),
    ("dumb", "", False),
    ("", "", False),
    ("xterm", "1", False),
]:
    master, slave = pty.openpty()
    env = dict(os.environ, TERM=term, NO_COLOR=no_color)
    process = subprocess.run(
        ["/bin/bash", "-c", "source \"$SHELL_UTILS\"; e_success Saved; e_error Failed"],
        stdout=subprocess.PIPE, stderr=slave, env=env, check=True,
    )
    output = os.read(master, 4096)
    os.close(slave)
    os.close(master)
    assert process.stdout == b""
    assert (b"\x1b[" in output) == styled, output
    if styled:
        assert b"\x1b[32m[OK] Saved\x1b[0m" in output, output
        assert b"\x1b[31m[ERROR] Failed\x1b[0m" in output, output
'

    assert_success
}

@test "confirmation accepts only full affirmative answers" {
    run /bin/bash -c '
        set -euo pipefail
        source "$SHELL_UTILS"
        for answer in y Y yes YES YeS; do
            confirm "Continue?" <<< "$answer"
        done
        for answer in "" n no maybe yesterday "yes please" " y" "y "; do
            if confirm "Continue?" <<< "$answer"; then
                exit 1
            else
                [[ $? -eq 1 ]]
            fi
        done
    '

    assert_success
}

@test "two-step confirmation reads a full line and resets stale replies on EOF" {
    run /bin/bash -c '
        set -euo pipefail
        source "$SHELL_UTILS"
        seek_confirmation "First?" <<< "YES"
        is_confirmed
        seek_confirmation "Second?" <<< "no"
        if is_confirmed; then exit 1; fi
        REPLY=yes
        if seek_confirmation "Third?" </dev/null; then
            exit 1
        else
            [[ $? -eq 2 && -z "$REPLY" ]]
        fi
        if is_confirmed; then exit 1; fi
        if confirm "Fourth?" </dev/null; then
            exit 1
        else
            [[ $? -eq 2 ]]
        fi
    '

    assert_success
    assert_output --partial '[ERROR] Confirmation input unavailable'
}

@test "confirmation prompts do not contaminate stdout or consume the next line" {
    run /bin/bash -c '
        source "$SHELL_UTILS"
        {
            confirm "100% sure?"
            IFS= read -r next
            [[ "$next" == next ]]
        } <<< $'\''yes\nnext'\'' 2>/dev/null
    '

    assert_success
    assert_output ''
}
