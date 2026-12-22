#!/usr/bin/env bash

# shellcheck source=lib/shell-utils.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/lib/shell-utils.sh" || exit 1

CLEAN=false
DIFF=false


usage() {
  e_bold "$(basename "${BASH_SOURCE[0]}")" 2>&1
  sed 's/^ *://' <<-EOF
  :Usage:  Compares the contents of two JSON files, and the results are displayed in
  :        vimdiff (or diff if vimdiff not available).
  :Example:  $(basename ${BASH_SOURCE[0]}) -s SOURCE -t TARGET [-c] [-d] [-u]
  :Required: -s SOURCE -t TARGET
  :Options:
  :  -s SOURCE     first JSON file
  :  -t TARGET     second JSON file
  :  -c            cleanup /tmp/ files
  :  -d            run diff, not vimdiff
  :  -u            if updates were made to either file, save the original to
  :                  <filename>.sav and copy the updated version to <filename>
  :  -h            help
EOF
}


prereq="Prerequisites are missing and must be installed before continuing:\n"
missing_req=false
if ! jq --version >/dev/null; then
  prereq+="\t'jq' from 'http://stedolan.github.com/jq'\n"
  missing_req=true
fi
if $missing_req; then
  e_error "$(printf '%b' "$prereq")"
  exit 1
fi


[[ "$*" =~ "--help" ]] && { usage | less; exit; }
while getopts ":cds:t:uh" opt; do
  case $opt in
    c)  CLEAN=true
        ;;
    d)  DIFF=true
        ;;
    s)  SOURCE=$OPTARG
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
[[ -n "$SOURCE" ]] || { e_error "Missing required option: -s"; usage; exit 1; }
[[ -n "$TARGET" ]] || { e_error "Missing required option: -t"; usage; exit 1; }

SRCtmp="/tmp/src--$(basename "$SOURCE")"
TRGtmp="/tmp/trg--$(basename "$TARGET")"
if [[ ! -s "$SOURCE" ]]; then
  e_error "Missing file $SOURCE"
  exit 1
elif ! jq -S '.' "$SOURCE" > "$SRCtmp"; then
  e_error "$SOURCE failed json validation"
  exit 1
fi
if [[ ! -s "$TARGET" ]]; then
  e_error "Missing file $TARGET"
  exit 1
elif ! jq -S '.' "$TARGET" > "$TRGtmp"; then
  e_error "$TARGET failed json validation"
  exit 1
fi
[[ -s "$SRCtmp" && -s "$TRGtmp" ]] || { usage; exit 1; }


## MAIN
if ! diff $SRCtmp $TRGtmp >/dev/null; then
  if $DIFF -o [[ ! -x /usr/bin/vimdiff ]]; then
    diff $SRCtmp $TRGtmp
  else
    vimdiff $SRCtmp $TRGtmp
    if [ $UPDATE ]; then
      if ! jq -S '.' "$SRCtmp" >/dev/null; then
        e_error "$SRCtmp failed json validation"
        exit 1
      elif ! diff $SRCtmp $SOURCE >/dev/null; then
        e_note "Changes made to $SRCtmp"
        e_arrow "Backing up $SOURCE to $SOURCE.sav"
        mv $SOURCE $SOURCE.sav
        e_arrow "Copying $SRCtmp to $SOURCE"
        cp $SRCtmp $SOURCE
      else
        e_note "No updates made to $SRCtmp"
      fi
      if ! jq -S '.' "$TRGtmp" >/dev/null; then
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
$CLEAN && rm -f $SRCtmp $TRGtmp
