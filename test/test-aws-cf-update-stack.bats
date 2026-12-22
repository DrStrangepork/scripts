#!/usr/bin/env bats

load 'test_helper'

scr='aws-cf-update-stack.sh'

@test "rejects missing or empty stack names before AWS operations" {
  assert_options_rejected -t example.json
  assert_options_rejected -s '' -t example.json
  assert_options_rejected -s
}

@test "rejects missing or empty templates before AWS operations" {
  assert_options_rejected -s example
  assert_options_rejected -s example -t ''
  assert_options_rejected -s example -t
}


@test "Should print help successfully if requested" {
  run $scr -h

  assert_success
  assert_line --partial "Usage:"
  assert_line --partial "-g TAG"
  assert_line --partial "-P PARAM"
}

@test "Should print help if no arguments are provided, and exit unsuccessfully" {
  run $scr

  assert_failure
  assert_line --partial "Usage:"
}

@test "Should print help if an unrecognized option is used, and exit unsuccessfully" {
  run $scr -w

  assert_failure
  assert_line --partial "Usage:"
}

@test "Should print help if an unrecognized command is used, and exit unsuccessfully" {
  run $scr imaginary-command

  assert_failure
  assert_line --partial "Usage:"
}

@test "Should reject an invalid parameter format" {
  run $scr -s svc-stack -t svc.json -P invalidparam

  assert_failure
  assert_line --partial "[ERROR] invalid parameter - invalidparam"
}

@test "Should reject an invalid tag format" {
  run $scr -s svc-stack -t svc.json -g invalidtag

  assert_failure
  assert_line --partial "[ERROR] invalid tag - invalidtag"
}


# #!/bin/bash
# AWSRegs="ap-northeast-1 ap-southeast-1 ap-southeast-2 eu-central-1 eu-west-1 sa-east-1 us-east-1 us-west-1 us-east-1"
# profile=${AWS_DEFAULT_PROFILE:-none}
# regions=${AWS_DEFAULT_REGION:-us-east-1}
#
#
# usage() {
#   echo \
# "$(tput bold)$(basename ${BASH_SOURCE[0]})$(tput sgr0)
# Usage:  Updates CloudFormation stack STACKNAME in region(s) REGION[,REGION,...]
#         with template TEMPLATE
# Example:  $(basename ${BASH_SOURCE[0]}) -s svc-stack -r us-east-1,us-west2 -t svc.json
# Required: -s STACKNAME -t TEMPLATE
# Options:
#   -s STACKNAME  name of stack
#   -t TEMPLATE   name of template (MUST end in \".json\")
#   -p            AWS profile (default: AWS_DEFAULT_PROFILE or \"none\")
#   -r            comma-delimited list of regions
#                   (default: AWS_DEFAULT_REGION or us-east-1; \"all\" = all)
#   -h            help"
# }
#
#
# prereq="Prerequisites are missing and must be installed before continuing:\n"
# missing_req=false
# if ! aws --version >/dev/null 2>&1; then
#   prereq+="\t'aws' python cli from http://aws.amazon.com/cli/\n"
#   missing_req=true
# fi
# if $missing_req; then
#   echo -e "Error: $prereq" >&2
#   exit 1
# fi
#
#
# [[ "$*" =~ "--help" ]] && { usage | less; exit; }
# while getopts ":p:r:s:t:h" opt; do
#   case $opt in
#     p)  profile=$OPTARG
#         ;;
#     r)  [ "${OPTARG,,}" == "all" ] && { regions=$AWSRegs; continue; }
#         unset regions
#         while IFS=',' read -ra REGION; do
#           for i in "${REGION[@]}"; do
#             FOUND=false
#             for reg in $AWSRegs; do
#               [ "$reg" == "$i" ] && FOUND=true
#             done
#             if [ $FOUND ]; then
#                 regions+="$i "
#             else
#               echo "Error: invalid region - $i" >&2
#               echo "Valid regions are: $AWSRegs" | fold -s >&2
#               exit 1
#             fi
#           done
#         done <<< "${OPTARG,,}"    # ${OPTARG,,} converts $OPTARG to all lowercase letters
#         ;;
#     s)  STACKNAME=$OPTARG
#         ;;
#     t)  TEMPLATE=$OPTARG
#         ;;
#     h)  usage ; exit
#         ;;
#     *)  echo "Error: invalid option -$OPTARG" >&2
#         usage ; exit 1
#         ;;
#   esac
# done
# [[ -n "$STACKNAME" || -n "$TEMPLATE" ]] || { usage; exit 1; }
#
#
# ## MAIN
# for reg in $regions; do
#   if ! aws --profile $profile --region $reg cloudformation describe-stacks --stack-name $STACKNAME >/dev/null 2>&1; then
#     echo "Error: Failed to retrieve stack $STACKNAME in region $reg" >&2
#     exit 1
#   fi
#   echo aws --profile $profile --region $reg cloudformation update-stack --stack-name $STACKNAME --template-body file://$TEMPLATE --capabilities CAPABILITY_NAMED_IAM
#   aws --profile $profile --region $reg cloudformation update-stack --stack-name $STACKNAME --template-body file://$TEMPLATE --capabilities CAPABILITY_NAMED_IAM
# done
