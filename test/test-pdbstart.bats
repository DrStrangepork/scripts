#!/usr/bin/env bats

load 'test_helper'

@test "prints help without importing AWS dependencies or entering the debugger" {
  run_without_python_dependencies "$BATS_TEST_DIRNAME/../pdbstart.py" --help

  assert_success
  assert_output --partial 'usage:'
  assert_output --partial 'interactive AWS debugging session'
  refute_output --partial 'Traceback'
}

@test "rejects invalid arguments before importing AWS dependencies" {
  run_without_python_dependencies "$BATS_TEST_DIRNAME/../pdbstart.py" --unknown

  [ "$status" -eq 2 ]
  assert_output --partial 'unrecognized arguments: --unknown'
  refute_output --partial 'Traceback'
}

@test "still starts an interactive AWS session with no arguments" {
  run python3 -c '
import runpy
import sys
import types
from unittest.mock import Mock, patch

boto3 = types.ModuleType("boto3")
boto3.client = Mock()
botocore = types.ModuleType("botocore")
exceptions = types.ModuleType("botocore.exceptions")
exceptions.NoRegionError = RuntimeError
botocore.exceptions = exceptions
modules = {"boto3": boto3, "botocore": botocore, "botocore.exceptions": exceptions}
script = sys.argv[1]
with patch.dict(sys.modules, modules), patch.object(sys, "argv", [script]):
    with patch("pdb.set_trace") as debugger:
        runpy.run_path(script, run_name="__main__")
        debugger.assert_called_once_with()
        boto3.client.assert_called_once_with("ec2")
' "$BATS_TEST_DIRNAME/../pdbstart.py"

  assert_success
  assert_output --partial 'awsacct(): print AWS account number'
}
