#!/usr/bin/env bash

# shellcheck source=lib/shell-utils.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/lib/shell-utils.sh" || exit 1

profile=${AWS_DEFAULT_PROFILE:-none}


usage() {
  e_bold "$(basename "${BASH_SOURCE[0]}")" 2>&1
  sed 's/^ *://' <<-EOF
  :Usage:  Performs a syntax check on TEMPLATE(s) based on extension (.json/.yml/.yaml),
  :        and if it passes uploads it
  :        to s3://\${bucket}/tmp/ and performs a CloudFormation validation on it.
  :Example:  $(basename ${BASH_SOURCE[0]}) -b S3BUCKET -t TEMPLATE[,TEMPLATE,...]
  :Required: -b S3BUCKET -t TEMPLATE
  :Options:
  :  -b S3BUCKET   name of S3 bucket (must start with 's3://')
  :  -t TEMPLATE   comma-delimited list of templates
  :  -p            AWS profile (default: AWS_DEFAULT_PROFILE or "none")
  :  -h            help
EOF
}


validate_template_syntax() {
  local template="$1"
  local lower_template="${template,,}"

  case "$lower_template" in
    *.json)
      if ! jq --version >/dev/null 2>&1; then
        e_error "Missing required tool for JSON validation: 'jq' from 'brew install jq'"
        exit 1
      fi
      jq '.' "$template" >/dev/null || {
        e_error "$template failed json validation"
        exit 1
      }
      ;;
    *.yaml|*.yml)
      if ! yq --version >/dev/null 2>&1; then
        e_error "Missing required tool for YAML validation: 'yq' from 'brew install yq'"
        exit 1
      fi
      yq eval '.' "$template" >/dev/null || {
        e_error "$template failed yaml validation"
        exit 1
      }
      ;;
    *)
      e_error "$template has unsupported format; use .json, .yaml, or .yml"
      exit 1
      ;;
  esac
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
while getopts ":b:p:t:h" opt; do
  case $opt in
    b)  [[ -n "$OPTARG" ]] || { e_error "Missing required option: -b"; usage; exit 1; }
        S3=$(echo "$OPTARG" | tr '[:upper:]' '[:lower:]')
        # S3 must be 's3://' followed by a [a-z0-9]
        if ! expr "$S3" : '\(s3://[a-z0-9]\)' >/dev/null; then
          e_error "S3 bucket must begin with \"s3://\""
          exit 1
        fi
        # Append a '/' if missing
        [[ "$S3" == */ ]] || S3="${S3}/"
        # If $S3 contains a '.', use long URL format
        expr "$S3" : '\(.*\..*\)' >/dev/null && URL="https://s3-us-east-1.amazonaws.com/${S3#s3://}" || URL="https://s3.amazonaws.com/${S3#s3://}"
        ;;
    p)  profile=$OPTARG
        ;;
    t)  while IFS=',' read -ra TEMPLATE; do
          for i in "${TEMPLATE[@]}"; do
            TEMPLATES+="$i "
          done
        done <<< "$OPTARG"
        ;;
    h)  usage ; exit
        ;;
    *)  e_error "invalid option -$OPTARG"
        usage ; exit 1
        ;;
  esac
done
[[ -n "$URL" ]] || { e_error "Missing required option: -b"; usage; exit 1; }
[[ -n "$TEMPLATES" ]] || { e_error "Missing required option: -t"; usage; exit 1; }


## MAIN
for CFTemp in $TEMPLATES; do
  [ ! -f $CFTemp ] && { e_error "$CFTemp does not exit"; exit 1; }
  validate_template_syntax "$CFTemp"
done
for CFTemp in $TEMPLATES; do
  aws --profile $profile s3 cp $CFTemp $S3 >/dev/null || exit
  e_success "Uploaded $CFTemp to ${URL}$(basename "$CFTemp")"
  aws --profile $profile cloudformation validate-template --template-url ${URL}$(basename $CFTemp) --output text
  echo ; echo
done
