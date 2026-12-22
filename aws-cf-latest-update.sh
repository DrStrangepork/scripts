#!/usr/bin/env bash

# shellcheck source=lib/shell-utils.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/lib/shell-utils.sh" || exit 1

AWSRegs="ap-northeast-1 ap-northeast-2 ap-south-1 ap-southeast-1 ap-southeast-2 ca-central-1 eu-central-1 eu-west-1 eu-west-2 eu-west-3 sa-east-1 us-east-1 us-east-2 us-west-1 us-west-2"
profile=${AWS_DEFAULT_PROFILE:-none}
region=${AWS_DEFAULT_REGION:-us-east-1}


usage() {
  e_bold "$(basename "${BASH_SOURCE[0]}")" 2>&1
  sed 's/^ *://' <<-EOF
  :Usage:  Returns the date of the most recent update to the CloudFormation
  :        template of STACKNAME (date is in UTC)
  :Example:  $(basename ${BASH_SOURCE[0]}) -s svc-stack -r us-west-2
  :Required: -s STACKNAME
  :Options:
  :  -s STACKNAME  name of stack
  :  -p            AWS profile (default: AWS_DEFAULT_PROFILE or "none")
  :  -r            region (default: AWS_DEFAULT_REGION or us-east-1)
  :  -h            help
EOF
}


prereq="Prerequisites are missing and must be installed before continuing:\n"
missing_req=false
if ! aws --version >/dev/null 2>&1; then
  prereq+="\t'aws' cli from 'brew install awscli'\n"
  missing_req=true
fi
if $missing_req; then
  e_error "$(printf '%b' "$prereq")"
  exit 1
fi


[[ "$*" =~ "--help" ]] && { usage | less; exit; }
while getopts ":p:r:s:h" opt; do
  case $opt in
    p)  profile=$OPTARG
        ;;
    r)  region=${OPTARG,,}  # ${OPTARG,,} converts $OPTARG to all lowercase letters
        FOUND=false
        for reg in $AWSRegs; do
          [ "$reg" == "$region" ] && FOUND=true
        done
        if [ ! $FOUND ]; then
          e_error "invalid region - $reg"
          e_note "Valid regions are: $AWSRegs"
          exit 1
        fi
        ;;
    s)  STACKNAME=$OPTARG
        ;;
    h)  usage ; exit
        ;;
    *)  e_error "invalid option -$OPTARG"
        usage ; exit 1
        ;;
  esac
done
[[ -n "$STACKNAME" ]] || { e_error "Missing required option: -s"; usage; exit 1; }


## MAIN
if ! event="$(IFS=$'\n' && \
    aws --profile $profile --region $region cloudformation describe-stack-events --stack-name $STACKNAME \
    --query='StackEvents[?ResourceType==`AWS::CloudFormation::Stack` && (ResourceStatus==`CREATE_COMPLETE` || ResourceStatus==`UPDATE_COMPLETE`)] | [].[ResourceStatus,Timestamp]' \
    --max-items 1 --output text 2>/dev/null)"; then
  e_error "Failed to retreive stack $OPTARG with profile $profile in region $region"
  exit 1
fi
status=$(echo $event | cut -d ' ' -f 1)
timestamp=$(echo $event | cut -d ' ' -f 2)
echo Most recent update to stack $STACKNAME was $status at $timestamp
