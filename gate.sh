#!/bin/sh
# What may land: every script parses and passes shellcheck, the driver shim
# compiles, truefit's stand-ins keep their contract and docfit's documents
# keep their homes. The full build (scripts/build.sh) takes Flux's whole
# build and runs in .github/workflows/daily.yml, not here.
set -eu
cd "$(dirname "$0")"
command -v shellcheck >/dev/null || {
    echo "gate: shellcheck is not on the PATH: brew install shellcheck && brew pin shellcheck" >&2
    exit 1
}
for f in scripts/*.sh; do sh -n "$f"; done
shellcheck scripts/*.sh
cc -O2 -Wall -Werror -fsyntax-only scripts/driver-shim.c
truefit contract >/dev/null
docfit check >/dev/null
echo "gate: green"
