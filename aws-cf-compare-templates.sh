#!/usr/bin/env bash

# shellcheck source=lib/shell-utils.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/lib/shell-utils.sh" || exit 1

AWSRegs="ap-northeast-1 ap-northeast-2 ap-south-1 ap-southeast-1 ap-southeast-2 ca-central-1 eu-central-1 eu-west-1 eu-west-2 eu-west-3 sa-east-1 us-east-1 us-east-2 us-west-1 us-west-2"
profile=${AWS_DEFAULT_PROFILE:-none}
region=${AWS_DEFAULT_REGION:-us-east-1}
CLEAN=false
DIFF=false


usage() {
  e_bold "$(basename "${BASH_SOURCE[0]}")" 2>&1
  sed 's/^ *://' <<-EOF
  :Usage:  Downloads the CloudFormation template of STACKNAME and compares it to
  :        the contents of TEMPLATE, and the results are displayed in
  :        vimdiff (or diff if vimdiff not available).
  :Example:  $(basename ${BASH_SOURCE[0]}) -s svc-stack -r us-west2 -t svc.json
  :Required: -s STACKNAME -t TEMPLATE
  :Options:
  :  -s STACKNAME  name of stack
  :  -t TEMPLATE   name of template
  :  -c            cleanup /tmp/ files
  :  -d            run diff, not vimdiff
  :  -u            if updates were made to either file, save the original to
  :                  <filename>.sav and copy the updated version to <filename>
  :  -p            AWS profile (default: AWS_DEFAULT_PROFILE or "none")
  :  -r            region (default: AWS_DEFAULT_REGION or us-east-1)
  :  -h            help
EOF
}


prereq="Prerequisites are missing and must be installed before continuing:\n"
missing_req=false
if ! python --version >/dev/null 2>&1; then
  prereq+="\t'python'\n"
  missing_req=true
fi
if ! python -c "import json.tool" 2>/dev/null; then
  prereq+="\t'python json library'\n"
  missing_req=true
fi
if ! aws --version >/dev/null 2>&1; then
  prereq+="\t'aws' cli from 'brew install awscli'\n"
  missing_req=true
fi
if $missing_req; then
  e_error "$(printf '%b' "$prereq")"
  exit 1
fi


[[ "$*" =~ "--help" ]] && { usage | less; exit; }
while getopts ":cdp:r:s:t:uh" opt; do
  case $opt in
    c)  CLEAN=true
        ;;
    d)  DIFF=true
        ;;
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
    t)  TARGET=$OPTARG
        ;;
    u)  UPDATE=true
        ;;
    h)  usage ; exit
        ;;
    *)  e_error "invalid option -$OPTARG"
        usage ; exit 1
        ;;
  esac
done
[[ -n "$STACKNAME" ]] || { e_error "Missing required option: -s"; usage; exit 1; }
[[ -n "$TARGET" ]] || { e_error "Missing required option: -t"; usage; exit 1; }

STKtmp="/tmp/$STACKNAME--$region.liveCFtemplate.json"
STACK="$STACKNAME.json"
TRGtmp="/tmp/trg--$(basename "$TARGET")"
if [[ ! -s "$TARGET" ]]; then
  e_error "Missing file $TARGET"
  exit 1
elif ! python -m json.tool "$TARGET" > "$TRGtmp"; then
  e_error "$TARGET failed json validation"
  exit 1
fi
if ! aws --profile "$profile" --region "$region" cloudformation get-template --stack-name "$STACKNAME" --query 'TemplateBody' > "$STACK.tmp"; then
  e_error "Failed to retrieve stack $STACKNAME in region $region"
  exit 1
fi
python -m json.tool "$STACK.tmp" > "$STACK"
cp "$STACK" "$STKtmp"
rm "$STACK.tmp"
[[ -s "$STKtmp" && -s "$TRGtmp" ]] || { usage; exit 1; }


## MAIN
if ! diff $STKtmp $TRGtmp >/dev/null; then
  if [[ $DIFF || ! -x /usr/bin/vimdiff ]]; then
    diff $STKtmp $TRGtmp
  else
    vimdiff $STKtmp $TRGtmp
    if [ $UPDATE ]; then
      if ! python -m json.tool $TRGtmp >/dev/null; then
        e_error "$TRGtmp failed json validation"
        exit 1
      elif ! diff $STKtmp $STACK >/dev/null; then
        e_note "Changes made to $STKtmp"
        e_arrow "Backing up $STACK to $STACK.sav"
        mv $STACK $STACK.sav
        e_arrow "Copying $STKtmp to $STACK"
        cp $STKtmp $STACK
      else
        e_note "No updates made to $STKtmp"
      fi
      if ! python -m json.tool $TRGtmp >/dev/null; then
        e_error "$TRGtmp failed json validation"
        exit 1
      elif ! diff $TRGtmp $TARGET >/dev/null; then
        e_note "Changes made to $TRGtmp"
        e_arrow "Backing up $TARGET to $TARGET.sav"
        mv $TARGET $TARGET.sav
        e_arrow "Copying $TRGtmp to $TARGET"
        cp $TRGtmp $TARGET
      else
        e_note "No updates made to $TRGtmp"
      fi
    fi
  fi
else
  echo Templates are identical
fi
$CLEAN && rm -f $TRGtmp $STKtmp
