#!/bin/bash

# shellcheck source=lib/shell-utils.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/lib/shell-utils.sh" || exit 1


usage() {
  e_bold "$(basename "${BASH_SOURCE[0]}")" 2>&1
  sed 's/^ *://' <<-EOF
  :Usage:  Performs a port scan on a given target and saves an HTML report
  :        to ./nmap-report.html
  :Example:  $(basename ${BASH_SOURCE[0]}) -t 192.168.1.0/24
  :Required: -t TARGET
  :Options:
  :  -t TARGET   name of TARGET
  :  -h            help
EOF
}


prereq="Prerequisites are missing and must be installed before continuing:\n"
missing_req=false
if ! nmap --version >/dev/null 2>&1; then
  prereq+="\tnmap\n"
  missing_req=true
fi
if ! xsltproc --version >/dev/null 2>&1; then
  prereq+="\tlibxslt\n"
  missing_req=true
fi
if $missing_req; then
  e_error "$(printf '%b' "$prereq")"
  exit 1
fi


[[ "$*" =~ "--help" ]] && { usage | less; exit; }
while getopts ":p:r:s:t:h" opt; do
  case $opt in
    t)  TARGET=$OPTARG
        ;;
    h)  usage ; exit
        ;;
    *)  e_error "invalid option -$OPTARG"
        usage ; exit 1
        ;;
  esac
done
[[ -n "$TARGET" ]] || { e_error "Missing required option: -t"; usage; exit 1; }


## MAIN
nmap -sT --open -oX nmap-report.xml $TARGET
echo;echo
xsltproc nmap-report.xml -o nmap-report.html
sed -ne '/.*href="#host.* class="up">/ s/^.*>//p' nmap-report.html | sed '/^$/d'
