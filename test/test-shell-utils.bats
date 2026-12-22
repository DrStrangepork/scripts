#!/usr/bin/env bats

load 'test_helper'

setup() {
    export SHELL_UTILS="$BATS_TEST_DIRNAME/../lib/shell-utils.sh"
    export SCRIPTS_ROOT="$BATS_TEST_DIRNAME/.."
}

@test "test runner prints labels before plans and preserves failures" {
    run bash -c '
        bats() { printf "1..1\nok 1 example test\n"; }
        export -f bats
        bash "$SCRIPTS_ROOT/test/test.sh"
    '

    assert_success
    assert_output --partial $'ok 1 example test\n\n# Testing nmap-report.sh\n1..1'

    run bash -c '
        bats() { [[ "${1##*/}" != test-aws-cf-create-stack.bats ]]; }
        export -f bats
        bash "$SCRIPTS_ROOT/test/test.sh"
    '

    assert_failure
    assert_output --partial '# Testing shell-utils'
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

@test "migrated scripts load their utility outside the repository and print plain help" {
    cd "$BATS_TEST_TMPDIR"
    for script in "$SCRIPTS_ROOT"/*.sh "$SCRIPTS_ROOT/npmrun"; do
        [[ "${script##*/}" != git-commit-dates.sh ]] || continue
        run bash -c '"$1" -h >help.out 2>help.err' _ "$script"
        assert_success
        grep -q 'Usage:' help.out
        [ ! -s help.err ]
        ! grep -q $'\033' help.out
    done
}

@test "terminal help bolds only the leading script name and respects NO_COLOR" {
    run python3 -c '
import os
from pathlib import Path
import pty
import subprocess

root = Path(os.environ["SCRIPTS_ROOT"])
scripts = sorted(root.glob("aws-*.sh")) + [
    root / "compare-json.sh", root / "nmap-report.sh",
]
for script in scripts:
    for no_color in ("", "1"):
        master, slave = pty.openpty()
        env = dict(os.environ, TERM="xterm", NO_COLOR=no_color)
        process = subprocess.run(
            ["bash", str(script), "-h"],
            stdout=slave, stderr=subprocess.PIPE, env=env, check=True,
        )
        output = os.read(master, 4096)
        os.close(slave)
        os.close(master)
        lines = output.splitlines()
        name = script.name.encode()
        expected = name if no_color else b"\x1b[1m" + name + b"\x1b[0m"
        assert lines[0] == expected, (script, lines[0])
        assert all(b"\x1b" not in line for line in lines[1:]), (script, output)
        assert any(line.startswith(b"Example:") for line in lines), script
        assert process.stderr == b"", (script, process.stderr)
'

    assert_success
}

@test "CloudFormation command diagnostics move to stderr without changing results or arguments" {
    cd "$BATS_TEST_TMPDIR"
    run bash -c '
        aws() {
            case "$*" in
                --version) return 0 ;;
                *describe-stacks*) [[ "$TARGET" != create ]] ;;
                *)
                    printf "%s\n" "$*" >args.out
                    printf "{\"StackId\":\"example\"}\n"
                    ;;
            esac
        }
        export -f aws
        for TARGET in create update delete; do
            export TARGET
            options=(-s example -p example -r us-east-1)
            if [[ "$TARGET" != delete ]]; then
                options+=(-t example.json -g Environment=dev -P Service=svc)
            fi
            "$SCRIPTS_ROOT/aws-cf-$TARGET-stack.sh" "${options[@]}" </dev/null >result.out 2>diagnostics.out || exit
            [[ "$(cat result.out)" == "{\"StackId\":\"example\"}" ]] || exit 1
            grep -q "^-> aws " diagnostics.out || exit
            grep -q "cloudformation $TARGET-stack --stack-name example" args.out || exit
            if [[ "$TARGET" != delete ]]; then
                grep -q -- "--tags Key=Environment,Value=dev --parameters ParameterKey=Service,ParameterValue=svc" args.out || exit
            fi
        done
    '

    assert_success
}

@test "latest-update results stay on stdout and validation errors use stderr" {
    cd "$BATS_TEST_TMPDIR"
    run bash -c '
        aws() {
            [[ "$*" != --version ]] || return 0
            printf "UPDATE_COMPLETE\t2026-12-22T21:00:00Z\n"
        }
        export -f aws
        "$SCRIPTS_ROOT/aws-cf-latest-update.sh" -s example >result.out 2>diagnostics.out || exit
        [[ "$(cat result.out)" == "Most recent update to stack example was UPDATE_COMPLETE at 2026-12-22T21:00:00Z" ]] || exit 1
        [[ ! -s diagnostics.out ]] || exit 1
        if "$SCRIPTS_ROOT/aws-cf-create-stack.sh" -s example -t example.json -g invalid >result.out 2>diagnostics.out; then
            exit 1
        else
            [[ $? -eq 1 ]] || exit 1
        fi
        [[ ! -s result.out ]] || exit 1
        grep -q "^\[ERROR\] invalid tag - invalid" diagnostics.out
    '

    assert_success
}

@test "volume deletion keeps quiet mode and uses shared progress otherwise" {
    cd "$BATS_TEST_TMPDIR"
    run bash -c '
        aws() {
            case "$*" in
                *describe-volumes*) printf "vol-12345678\n" ;;
                *) return 0 ;;
            esac
        }
        export -f aws
        "$SCRIPTS_ROOT/aws-ec2-volume-delete.sh" -v vol-12345678 -q >result.out 2>diagnostics.out
        [[ ! -s result.out && ! -s diagnostics.out ]] || exit 1
        "$SCRIPTS_ROOT/aws-ec2-volume-delete.sh" -v vol-12345678 >result.out 2>diagnostics.out
        [[ ! -s result.out ]] || exit 1
        grep -q "^\[OK\] vol-12345678 deleted:" diagnostics.out
    '

    assert_success
}

@test "GNU date prerequisite errors use the shared logger outside the repository" {
    cd "$BATS_TEST_TMPDIR"
    run bash -c '
        date() { printf "BSD date\n"; }
        export -f date
        "$SCRIPTS_ROOT/git-commit-dates.sh" >result.out 2>diagnostics.out
        result=$?
        [[ "$result" -eq 1 && ! -s result.out ]] || exit 1
        grep -q "^\[ERROR\] git-commit-dates.sh requires GNU" diagnostics.out
    '

    assert_success
}

@test "Route53 verbose diagnostics go to stderr and persist as plain log messages" {
    cd "$BATS_TEST_TMPDIR"
    run bash -c '
        aws() { return 0; }
        curl() { printf "192.0.2.1\n"; }
        export -f aws curl
        printf "192.0.2.1\n" >state.ip
        "$SCRIPTS_ROOT/aws-r53-dynamic-update.sh" -r host.example.com -z example -v \
            -s state.ip -l update.log >result.out 2>diagnostics.out || exit
        [[ ! -s result.out ]] || exit 1
        [[ "$(cat diagnostics.out)" == "[NOTE] IP is still 192.0.2.1, exiting" ]] || exit 1
        cmp diagnostics.out update.log
    '

    assert_success
}
