#!/usr/bin/env bats

load 'test_helper'

setup() {
  unset -f npm
  SCRIPT="$BATS_TEST_DIRNAME/../npmrun"
  TEST_DIRECTORY=$(mktemp -d "${TMPDIR:-/tmp}/npmrun-test.XXXXXX")
  export NPMRUN_LOG="$TEST_DIRECTORY/npm.log"
  export PATH="$TEST_DIRECTORY:$PATH"
  printf '%s\n' '#!/usr/bin/env bash' \
    'printf "%s\n" "$2" >> "$NPMRUN_LOG"' \
    '[[ "${NPMRUN_FAIL:-}" != "$2" ]]' > "$TEST_DIRECTORY/npm"
  chmod +x "$TEST_DIRECTORY/npm"
  cd "$TEST_DIRECTORY"
  printf '%s\n' '{"scripts":{"lint":"","build":"","test":"","synth":"","synth:cluster":"","synth:pb":""}}' > package.json
}

teardown() {
  rm -rf "$TEST_DIRECTORY"
}

@test "shows numbered choices and runs the selected script" {
  run "$SCRIPT" <<< '2'

  assert_success
  assert_output --partial '1) synth'
  assert_output --partial '2) synth:cluster'
  assert_output --partial '3) synth:pb'
  [ "$(cat "$NPMRUN_LOG")" = $'lint\nbuild\ntest\nsynth:cluster' ]
}

@test "accepts the exact match when the selection is empty" {
  run "$SCRIPT" <<< ''

  assert_success
  assert_output --partial 'Option(s) [synth]:'
  [ "$(cat "$NPMRUN_LOG")" = $'lint\nbuild\ntest\nsynth' ]
}

@test "runs multiple selected scripts for an ambiguous stage" {
  run "$SCRIPT" synth <<< '2 3'

  assert_success
  assert_output --partial 'Option(s) [synth]:'
  [ "$(cat "$NPMRUN_LOG")" = $'synth:cluster\nsynth:pb' ]
}

@test "runs all matching scripts when choosing a" {
  run "$SCRIPT" synth <<< 'a'

  assert_success
  assert_output --partial 'a) all'
  [ "$(cat "$NPMRUN_LOG")" = $'synth\nsynth:cluster\nsynth:pb' ]
}

@test "runs all matches without an exact match and continues after failure" {
  printf '%s\n' '{"scripts":{"synth:cluster":"","synth:pb":""}}' > package.json
  export NPMRUN_FAIL=synth:cluster
  run "$SCRIPT" synth <<< 'all'

  assert_failure
  assert_output --partial 'script failed: synth:cluster'
  [ "$(cat "$NPMRUN_LOG")" = $'synth:cluster\nsynth:pb' ]
}

@test "uses exact matches without prompting with -d" {
  run "$SCRIPT" -d </dev/null

  assert_success
  refute_output --partial 'choose a script'
  [ "$(cat "$NPMRUN_LOG")" = $'lint\nbuild\ntest\nsynth' ]
}

@test "runs only the selected stage" {
  run "$SCRIPT" build

  assert_success
  [ "$(cat "$NPMRUN_LOG")" = 'build' ]
}

@test "writes command diagnostics to stderr without changing npm invocation" {
  run bash -c '"$1" build >result.out 2>diagnostics.out' _ "$SCRIPT"

  assert_success
  [ ! -s result.out ]
  [ "$(cat diagnostics.out)" = '-> npm run build' ]
  [ "$(cat "$NPMRUN_LOG")" = 'build' ]
}

@test "runs multiple selected stages in order and prompts for matching scripts" {
  run "$SCRIPT" synth build <<< '2'

  assert_success
  assert_output --partial '1) synth'
  assert_output --partial '2) synth:cluster'
  assert_output --partial '3) synth:pb'
  [ "$(cat "$NPMRUN_LOG")" = $'build\nsynth:cluster' ]
}

@test "rejects an invalid stage" {
  run "$SCRIPT" deploy

  assert_failure
  assert_output --partial 'Usage: npmrun'
  [ ! -e "$NPMRUN_LOG" ]
}

@test "skips ambiguous stages without an exact match with -d" {
  printf '%s\n' '{"scripts":{"lint":"","build":"","test":"","synth:cluster":"","synth:pb":""}}' > package.json
  run "$SCRIPT" -d </dev/null

  assert_success
  assert_output --partial 'no exact match for synth; skipping'
  [ "$(cat "$NPMRUN_LOG")" = $'lint\nbuild\ntest' ]
}

@test "runs a single similar match automatically" {
  printf '%s\n' '{"scripts":{"lint":"","build":"","test":"","synth:cluster":""}}' > package.json
  run "$SCRIPT" </dev/null

  assert_success
  [ "$(cat "$NPMRUN_LOG")" = $'lint\nbuild\ntest\nsynth:cluster' ]
}

@test "rejects an invalid selection" {
  run "$SCRIPT" <<< '9'

  assert_failure
  assert_output --partial 'invalid selection'
  [ "$(cat "$NPMRUN_LOG")" = $'lint\nbuild\ntest' ]
}

@test "rejects an empty selection when there is no exact match" {
  printf '%s\n' '{"scripts":{"lint":"","build":"","test":"","synth:cluster":"","synth:pb":""}}' > package.json
  run "$SCRIPT" <<< ''

  assert_failure
  assert_output --partial 'invalid selection'
  [ "$(cat "$NPMRUN_LOG")" = $'lint\nbuild\ntest' ]
}

@test "stops when interactive input is unavailable" {
  run "$SCRIPT" </dev/null

  assert_failure
  assert_output --partial 'no script selected for synth'
  [ "$(cat "$NPMRUN_LOG")" = $'lint\nbuild\ntest' ]
}

@test "reports missing scripts and continues to later stages" {
  printf '%s\n' '{"scripts":{"build":"","test":"","synth":""}}' > package.json
  run "$SCRIPT"

  assert_failure
  assert_output --partial 'no script found for lint'
  [ "$(cat "$NPMRUN_LOG")" = $'build\ntest\nsynth' ]
}

@test "continues after a script fails and returns failure" {
  export NPMRUN_FAIL=build
  run "$SCRIPT" -d

  assert_failure
  assert_output --partial 'script failed: build'
  [ "$(cat "$NPMRUN_LOG")" = $'lint\nbuild\ntest\nsynth' ]
}

@test "reports a missing package manifest" {
  rm package.json
  run "$SCRIPT"

  assert_failure
  assert_output --partial 'package.json not found'
}

@test "rejects an invalid package manifest" {
  printf '%s\n' '{invalid' > package.json
  run "$SCRIPT"

  assert_failure
  [ ! -e "$NPMRUN_LOG" ]
}

@test "prints help without a package manifest" {
  rm package.json
  run "$SCRIPT" --help

  assert_success
  assert_output --partial 'Usage: npmrun'
  assert_output --partial 'lint|build|test|synth'
  assert_output --partial '-d  Use exact matches without prompting'
}
