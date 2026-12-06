#!/bin/bash
# Checks that nothing under the GPL is compiled into the Hamlib library
# AllMySat ships: for each object file of the build, its source file and
# every Hamlib header it included (from the compiler's dependency files) must
# carry the LGPL, or no notice at all (Hamlib's LICENSE then puts the
# library's files under the LGPL). A file under the GPL alone fails the check.
#
# Usage: check-licenses.sh <hamlib build folder>
set -euo pipefail

BUILD="$(cd "$1" && pwd)"
cd "$BUILD"

# A file is GPL-only when it names the GPL and never the Lesser (or older
# "Library") GPL.
gpl_only() {
    grep -q "GNU General Public" "$1" && ! grep -qE "Lesser General Public|Library General Public" "$1"
}

failures=0
checked=0
while IFS= read -r object; do
    dir="$(dirname "$object")"
    [ "$(basename "$dir")" = ".libs" ] && dir="$(dirname "$dir")"
    name="$(basename "$object" .o)"
    name="${name#lib*_la-}"
    deps="$(ls "$dir"/.deps/*"$name".Plo 2>/dev/null | head -1 || true)"
    files=()
    [ -f "$dir/$name.c" ] && files+=("$dir/$name.c")
    if [ -n "$deps" ]; then
        while IFS= read -r header; do
            case "$header" in "$BUILD"/*) files+=("$header") ;; esac
        done < <(tr ' \\' '\n\n' <"$deps" | grep -E '\.(c|h)$' | sort -u)
    fi
    for file in "${files[@]}"; do
        checked=$((checked + 1))
        if gpl_only "$file"; then
            echo "GPL only: ${file#$BUILD/} (in $name.o)"
            failures=$((failures + 1))
        fi
    done
done < <(find lib src rigs rotators amplifiers -name '*.o' -not -path '*/tests/*' | sort)

if [ "$failures" -gt 0 ]; then
    echo "License check failed: $failures file(s) under the GPL in the library."
    exit 1
fi
echo "License check passed: $checked source and header files, all LGPL."
