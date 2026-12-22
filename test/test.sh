#!/bin/bash

test_directory="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)" || exit 1
cd "$test_directory/.." || exit 1
result=0

for test in "$test_directory"/*.bats; do
    script=${test##*/}
    script=${script#test-}
    script=${script%.bats}
    [[ ! -f "$script.sh" ]] || script="$script.sh"
    printf '\n# Testing %s\n' "$script"
    if ! bats "$test"; then
        result=1
    fi
done

exit "$result"
