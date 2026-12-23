#!/usr/bin/env bats

load 'test_helper'

scr='aws-r53-dynamic-update.sh'

@test "rejects missing or empty records before querying the IP provider" {
  assert_options_rejected -z example
  assert_options_rejected -r '' -z example
  assert_options_rejected -r
}

@test "rejects missing or empty zones before querying the IP provider" {
  assert_options_rejected -r host.example.com
  assert_options_rejected -r host.example.com -z ''
  assert_options_rejected -r host.example.com -z
}


@test "Should print help successfully if requested" {
  run $scr -h

  assert_success
  assert_line --partial "Usage:"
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

@test "Should execute 'aws route53 change-resource-record-sets' command" {
  export ROUTE53_TEST_DIR="$BATS_TEST_TMPDIR"
  cd "$BATS_TEST_TMPDIR" || return 1
  printf '192.0.2.10\n' > state.ip
  run bash -c '
    aws() {
      [[ "$*" == --version ]] && return 0
      printf "%s\n" "$@" > "$ROUTE53_TEST_DIR/aws.args"
      while [[ $# -gt 0 ]]; do
        if [[ "$1" == --change-batch ]]; then
          cp "${2#file://}" "$ROUTE53_TEST_DIR/change.json" || return 1
        fi
        shift
      done
      printf "%s\n" "{\"ChangeInfo\":{\"Id\":\"/change/test\",\"Status\":\"PENDING\"}}"
    }
    curl() { printf "192.0.2.20\n"; }
    export -f aws curl
    "$1" -r host.example.com -z ZEXAMPLE -p test-profile \
        -c "Test DNS update" -t 600 -s state.ip -l update.log
  ' _ "$BATS_TEST_DIRNAME/../$scr"

  assert_success
  assert_output ''
  [ "$(< state.ip)" = '192.0.2.20' ]
  [ ! -e update.log.tmp ]
  local batch
  batch=$(tail -n 1 aws.args)
  [ ! -e "${batch#file://}" ]

  run jq -Rn -e '
    [inputs] |
    length == 8 and
    .[0:7] == ["--profile", "test-profile", "route53",
      "change-resource-record-sets", "--hosted-zone-id", "ZEXAMPLE", "--change-batch"] and
    (.[7] | startswith("file://"))
  ' aws.args
  assert_success

  run jq -e '. == {
    "Comment": "Test DNS update",
    "Changes": [{
      "Action": "UPSERT",
      "ResourceRecordSet": {
        "Name": "host.example.com.",
        "Type": "A",
        "TTL": 600,
        "ResourceRecords": [{"Value": "192.0.2.20"}]
      }
    }]
  }' change.json
  assert_success

  run jq -e '.ChangeInfo == {"Id": "/change/test", "Status": "PENDING"}' update.log
  assert_success
}


# #!/usr/bin/env bash
#
# # (optional) You might need to set your PATH variable at the top here
# # depending on how you run this script
# #PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
#
#
#
# # Functions
# function valid_ip()
# {
#     local ip=$1
#     local stat=1
#
#     if [[ $ip =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
#         OIFS=$IFS
#         IFS='.'
#         ip=($ip)
#         IFS=$OIFS
#         [[ ${ip[0]} -le 255 && ${ip[1]} -le 255 \
#             && ${ip[2]} -le 255 && ${ip[3]} -le 255 ]]
#         stat=$?
#     fi
#     return $stat
# }
#
# function clean_up()
# {
#     rm $TMPFILE ${LOGFILE}.tmp 2>/dev/null
# }
#
# function handle_err()
# {
#     echo Something broke
#     clean_up
#     exit 1
# }
# # End functions
#
#
#
# # MAIN
# if [ "$#" -ne 1 ]; then
#     echo Usage: $0 host.domain.com
#     exit 1
# fi
#
# trap handle_err ERR
#
# DIR=~
# LOGFILE="$DIR/update-route53.log"
# IPFILE="$DIR/update-route53.ip"
#
# # Hosted Zone ID e.g. BJBK35SKMM9OE
# ZONEID="YOUR_HOSTED_ZONE_ID_HERE"
#
# # The CNAME you want to update e.g. hello.example.com
# RECORDSET=$1
#
# # More advanced options below
# # The Time-To-Live of this recordset
# TTL=300
# # Change this if you want
# COMMENT="Auto updating @ `date`"
# # Change to AAAA if using an IPv6 address
# TYPE="A"
#
# # Choose from several options to get your IP:
# #IPPROVIDER=http://ifconfig.me/ip
# #IPPROVIDER=https://icanhasip.com/
# IPPROVIDER=https://wtfismyip.com/text
#
# # Get the external IP address
# IP=`curl -sS $IPPROVIDER`
#
# if ! valid_ip $IP; then
#     echo "Invalid IP address: $IP" >> ${LOGFILE}
#     exit 1
# fi
#
# # Check if the IP has changed
# [ ! -f "$IPFILE" ] && touch "$IPFILE"
# if grep -Fxq "$IP" "$IPFILE"; then
#     # code if found
#     # echo "IP is still $IP, exiting" >> ${LOGFILE}
#     exit 0
# else
#     echo "IP has changed to $IP" >> ${LOGFILE}.tmp
#     # Fill a temp file with valid JSON
#     TMPFILE=$(mktemp /tmp/temporary-file.XXXXXXXX)
#     cat > ${TMPFILE} << EOF
# {
#   "Comment":"$COMMENT",
#   "Changes":[
#     {
#       "Action":"UPSERT",
#       "ResourceRecordSet":{
#         "Name":"${RECORDSET}.",
#         "Type":"$TYPE",
#         "TTL":$TTL,
#         "ResourceRecords":[{"Value":"$IP"}]
#       }
#     }
#   ]
# }
# EOF
#     cat ${TMPFILE}
#
#     # Update the Hosted Zone record
#     aws route53 change-resource-record-sets \
#         --hosted-zone-id $ZONEID \
#         --change-batch file://"$TMPFILE" >> ${LOGFILE}.tmp
#     # If no errors, save logfile
#     cat ${LOGFILE}.tmp >> ${LOGFILE}
#
#     clean_up
# fi
#
# # All Done - cache the IP address for next time
# echo "$IP" > "$IPFILE"
