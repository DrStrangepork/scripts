#!/usr/bin/env bats

load 'test_helper'

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/../decode.py"
}

@test "rejects missing or empty URLs with usage instead of a traceback" {
  run python3 "$SCRIPT"
  [ "$status" -eq 2 ]
  assert_output --partial 'usage:'
  assert_output --partial 'required: URL'
  refute_output --partial 'Traceback'

  for url in '' '   '; do
    run python3 "$SCRIPT" "$url"
    [ "$status" -eq 2 ]
    assert_output --partial 'URL must not be empty'
    refute_output --partial 'Traceback'
  done
}

@test "rejects extra positional arguments" {
  run python3 "$SCRIPT" 'https://example.com/' extra

  [ "$status" -eq 2 ]
  assert_output --partial 'unrecognized arguments: extra'
}

@test "prints help without requiring a URL" {
  run python3 "$SCRIPT" --help

  assert_success
  assert_output --partial 'usage:'
  assert_output --partial 'URL'
}

@test "preserves nested URL decoding and auth-code removal" {
  run python3 "$SCRIPT" \
      'https://signin.aws.amazon.com/signin?redirect_uri=https%3A%2F%2Fconsole.aws.amazon.com%2Fec2%3FhashArgs%3D%2523Instances%253A&isauthcode=example'

  assert_success
  assert_output 'https://console.aws.amazon.com/ec2?hashArgs=#Instances:'
}
