#!/bin/sh
# What may land: every script parses and the driver shim compiles.
# The full build (scripts/build.sh) takes Flux's whole build and runs in
# .github/workflows/daily.yml, not here.
set -eu
cd "$(dirname "$0")"
for f in scripts/*.sh; do sh -n "$f"; done
cc -O2 -Wall -Werror -fsyntax-only scripts/driver-shim.c
echo "gate: green"
