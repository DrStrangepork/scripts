#!/usr/bin/env bash

# shellcheck source=lib/shell-utils.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/lib/shell-utils.sh" || exit 1

AWSRegs="ap-northeast-1 ap-northeast-2 ap-south-1 ap-southeast-1 ap-southeast-2 ca-central-1 eu-central-1 eu-west-1 eu-west-2 eu-west-3 sa-east-1 us-east-1 us-east-2 us-west-1 us-west-2"
profile=${AWS_DEFAULT_PROFILE:-none}
regions=${AWS_DEFAULT_REGION:-us-east-1}
tag_args=()
param_args=()


usage() {
  e_bold "$(basename "${BASH_SOURCE[0]}")" 2>&1
  sed 's/^ *://' <<-EOF
  :Usage:  Updates CloudFormation stack STACKNAME in region(s) REGION[,REGION,...]
  :        with template TEMPLATE
  :Example:  $(basename ${BASH_SOURCE[0]}) -s svc-stack -r us-east-1,us-west2 -t svc.json -g Environment=dev -P Service=svc
  :Required: -s STACKNAME -t TEMPLATE
  :Options:
  :  -s STACKNAME  name of stack
  :  -t TEMPLATE   name of template (MUST end in ".json")
  :  -g TAG        stack tag in KEY=VALUE format; repeat for multiple tags
  :  -P PARAM      stack parameter in KEY=VALUE format; repeat for multiple params
  :  -p            AWS profile (default: AWS_DEFAULT_PROFILE or "none")
  :  -r            comma-delimited list of regions
  :                  (default: AWS_DEFAULT_REGION or us-east-1; "all" = all)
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
while getopts ":g:P:p:r:s:t:h" opt; do
  case $opt in
    g)  if [[ "$OPTARG" != *=* || -z "${OPTARG%%=*}" ]]; then
          e_error "invalid tag - $OPTARG (expected KEY=VALUE)"
          exit 1
        fi
        tag_args+=("Key=${OPTARG%%=*},Value=${OPTARG#*=}")
        ;;
    P)  if [[ "$OPTARG" != *=* || -z "${OPTARG%%=*}" ]]; then
          e_error "invalid parameter - $OPTARG (expected KEY=VALUE)"
          exit 1
        fi
        param_args+=("ParameterKey=${OPTARG%%=*},ParameterValue=${OPTARG#*=}")
        ;;
    p)  profile=$OPTARG
        ;;
    r)  [ "${OPTARG,,}" == "all" ] && { regions=$AWSRegs; continue; }
        unset regions
        while IFS=',' read -ra REGION; do
          for i in "${REGION[@]}"; do
            FOUND=false
            for reg in $AWSRegs; do
              [ "$reg" == "$i" ] && FOUND=true
            done
            if [ $FOUND ]; then
                regions+="$i "
            else
              e_error "invalid region - $i"
              e_note "Valid regions are: $AWSRegs"
              exit 1
            fi
          done
        done <<< "${OPTARG,,}"    # ${OPTARG,,} converts $OPTARG to all lowercase letters
        ;;
    s)  STACKNAME=$OPTARG
        ;;
    t)  TEMPLATE=$OPTARG
        ;;
    h)  usage ; exit
        ;;
    *)  e_error "invalid option -$OPTARG"
        usage ; exit 1
        ;;
  esac
done
[[ -n "$STACKNAME" ]] || { e_error "Missing required option: -s"; usage; exit 1; }
[[ -n "$TEMPLATE" ]] || { e_error "Missing required option: -t"; usage; exit 1; }


## MAIN
for reg in $regions; do
  if ! aws --profile $profile --region $reg cloudformation describe-stacks --stack-name $STACKNAME >/dev/null 2>&1; then
    e_error "Failed to retrieve stack $STACKNAME in region $reg"
    exit 1
  fi
  cmd=(aws --profile "$profile" --region "$reg" cloudformation update-stack --stack-name "$STACKNAME" --template-body "file://$TEMPLATE" --capabilities CAPABILITY_NAMED_IAM)
  [ ${#tag_args[@]} -gt 0 ] && cmd+=(--tags "${tag_args[@]}")
  [ ${#param_args[@]} -gt 0 ] && cmd+=(--parameters "${param_args[@]}")
  e_arrow "${cmd[@]}"
  "${cmd[@]}"
done
