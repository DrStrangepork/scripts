#!/usr/bin/env bats

load 'test_helper'

run_cloudwatch() {
  run python3 -c '
import runpy
import sys
import types
from unittest.mock import Mock, patch

script = sys.argv[1]
arguments = sys.argv[2:]
boto3 = types.ModuleType("boto3")
boto3.client = Mock()
paginator = boto3.client.return_value.get_paginator.return_value
paginator.paginate.return_value.build_full_result.return_value = {"MetricAlarms": []}
botocore = types.ModuleType("botocore")
exceptions = types.ModuleType("botocore.exceptions")
exceptions.ClientError = Exception
modules = {"boto3": boto3, "botocore": botocore, "botocore.exceptions": exceptions}
with patch.dict(sys.modules, modules), patch.object(sys, "argv", [script, *arguments]):
    try:
        runpy.run_path(script, run_name="__main__")
    finally:
        if boto3.client.called:
            boto3.client.assert_called_once_with("cloudwatch")
            print("AWS client: cloudwatch")
' "$BATS_TEST_DIRNAME/../aws-cw-alarms-with-missing-dimensions.py" "$@"
}

@test "accepts no options because all CloudWatch flags are optional" {
  run_cloudwatch

  assert_success
  assert_output 'AWS client: cloudwatch'
}

@test "accepts optional delete and verbose flags without values" {
  run_cloudwatch --delete --verbose

  assert_success
  assert_output 'AWS client: cloudwatch'
}

@test "prints help before creating AWS clients" {
  run_cloudwatch --help

  assert_success
  assert_output --partial 'usage:'
  refute_output --partial 'AWS client:'
}

@test "prints help without installed AWS dependencies" {
  run_without_python_dependencies "$BATS_TEST_DIRNAME/../aws-cw-alarms-with-missing-dimensions.py" --help

  assert_success
  assert_output --partial 'usage:'
  assert_output --partial '--delete'
  refute_output --partial 'Traceback'
}

@test "rejects invalid arguments before importing AWS dependencies" {
  run_without_python_dependencies "$BATS_TEST_DIRNAME/../aws-cw-alarms-with-missing-dimensions.py" --unknown

  [ "$status" -eq 2 ]
  assert_output --partial 'unrecognized arguments: --unknown'
  refute_output --partial 'Traceback'
}

@test "rejects unknown options and unexpected flag values before AWS access" {
  run_cloudwatch --unknown
  [ "$status" -eq 2 ]
  assert_output --partial 'unrecognized arguments: --unknown'
  refute_output --partial 'AWS client:'

  run_cloudwatch --delete unexpected
  [ "$status" -eq 2 ]
  assert_output --partial 'unrecognized arguments: unexpected'
  refute_output --partial 'AWS client:'
}
