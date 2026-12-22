#!/usr/bin/env bash

# shellcheck source=lib/shell-utils.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/lib/shell-utils.sh" || exit 1

AWSRegs="ap-northeast-1 ap-northeast-2 ap-south-1 ap-southeast-1 ap-southeast-2 ca-central-1 eu-central-1 eu-west-1 eu-west-2 eu-west-3 sa-east-1 us-east-1 us-east-2 us-west-1 us-west-2"
profile=${AWS_DEFAULT_PROFILE:-none}
regions=${AWS_DEFAULT_REGION:-us-east-1}
FORCE=false


usage() {
  e_bold "$(basename "${BASH_SOURCE[0]}")" 2>&1
  sed 's/^ *://' <<-EOF
  :Usage:  Deletes EC2 instance based on lookup of InstanceId or PublicDnsName,
  :        and deletes its rootDeviceName volume
  :Example:  $(basename ${BASH_SOURCE[0]}) -i i-12345678 -r us-east-1
  :Required: -i or -d (one required but not both)
  :Options:
  :  -d PublicDnsName[,PublicDnsName,..]   PublicDnsName(s)
  :  -i InstanceId[,InstanceId,..]         InstanceId(s)
  :  -f            force (disable termination protection)
  :  -p            AWS profile (default: AWS_DEFAULT_PROFILE or "none")
  :  -r            region (default: AWS_DEFAULT_REGION or us-east-1)
  :  -h            help
EOF
}


prereq="Prerequisites are missing and must be installed before continuing:\n"
missing_req=false
if ! aws --version >/dev/null 2>&1; then
  prereq+="\t'aws' python cli from http://aws.amazon.com/cli/\n"
  missing_req=true
fi
if $missing_req; then
  e_error "$(printf '%b' "$prereq")"
  exit 1
fi


[[ "$*" =~ "--help" ]] && { usage | less; exit; }
while getopts ":d:fi:p:r:h" opt; do
  case $opt in
    d)  [ -n "$IIDs" ] && { e_error "Options -d and -i are mutually exclusive"; usage; exit 1; }
        DNS_NAMES=${OPTARG,,}
        [[ -n "$DNS_NAMES" ]] || { e_error "Missing required option: -d"; usage; exit 1; }
        ;;
    f)  FORCE=true
        ;;
    i)  [ -n "$DNS_NAMES" ] && { e_error "Options -d and -i are mutually exclusive"; usage; exit 1; }
        [[ -n "$OPTARG" ]] || { e_error "Missing required option: -i"; usage; exit 1; }
        while IFS=',' read -ra INSTANCE_IDS; do
          for i in "${INSTANCE_IDS[@]}"; do
            if [[ ! "$i" =~ ^i-[a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9][a-z0-9]$ ]]; then
              e_error "Invalid AWS Instance ID: $i"
              exit 1
            fi
            IIDs+="$i "
          done
        done <<< "${OPTARG,,}"    # ${OPTARG,,} converts $OPTARG to all lowercase letters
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
    h)  usage ; exit
        ;;
    *)  e_error "invalid option -$OPTARG"
        usage ; exit 1
        ;;
  esac
done
[[ -n "$IIDs" || -n "$DNS_NAMES" ]] || { e_error "Missing required option: -i or -d"; usage; exit 1; }

if [[ -n "$DNS_NAMES" ]]; then
  e_arrow "Looking up InstanceId's..."
  while IFS=',' read -ra DNS; do
    for i in "${DNS[@]}"; do
      if [[ ! "$i" =~ ^ec2-[0-9]+-[0-9]+-[0-9]+-[0-9]+\.us-east-1\.compute\.amazonaws\.com$ ]]; then
        e_error "Invalid AWS Public DNS name: $i"
        exit 1
      fi
      IID=$(aws ec2 describe-instances --filters "Name=dns-name,Values=$i" --query 'Reservations[].Instances[].[InstanceId]' --output text)
      if [[ "$?" -ne "0" || -z "$IID" ]]; then
        e_error "No EC2 instance found with Public DNS name $i"
        exit 1
      fi
      IIDs+="$IID "
    done
  done <<< "$DNS_NAMES"
  e_success "Done"
fi


## MAIN
for reg in $regions; do
  # Get InstanceIds
  for IID in $IIDs; do
    # Disable termination protection
    if $FORCE; then
      if ! aws --profile $profile --region $reg ec2 modify-instance-attribute --instance-id $IID --no-disable-api-termination; then
        e_error "Failed to disable termination protection - $IID"
        exit 1
      fi
    fi

    # Set "RootDeviceName" to "DeleteOnTermination"=="true"
    rootDN=$(aws --profile $profile --region $reg ec2 describe-instance-attribute --instance-id $IID --attribute rootDeviceName --query "RootDeviceName.Value" --output text)
    if ! aws --profile $profile --region $reg ec2 modify-instance-attribute --instance-id $IID --block-device-mappings "[{\"DeviceName\":\"${rootDN}\",\"Ebs\":{\"DeleteOnTermination\":true}}]"; then
      e_error "Failed to set \"DeviceName\": \"${rootDN}\" to \"DeleteOnTermination\":true  - $IID"
      exit 1
    fi
    RES=$(aws --profile $profile --region $reg ec2 terminate-instances --instance-id $IID --query 'TerminatingInstances[].CurrentState.Name' --output text 2>/dev/null)
    if [[ "$?" -ne "0" || -z $RES ]]; then
      e_error "Termination failed - $IID"
      exit 1
    else
      echo $IID $RES
    fi
  done
done
