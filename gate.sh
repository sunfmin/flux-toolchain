#!/bin/sh
# What may land: every script parses and passes shellcheck, the driver shim
# compiles, inputs.sh takes the newest inputs, decide.sh publishes at most
# one version a day and only on change, only Apple silicon macOS is
# published and only cargo flux runs huacnlee/cargo, flux-toolchain --help
# describes every input, the formula's desc keeps the tap's standard and
# says no "# audience: agent", the installed Flux still crashes on smoke/known-ice
# the known way and no other, truefit's stand-ins keep their contract and
# docfit's documents keep their homes. The full build (scripts/build.sh)
# downloads Flux's release and runs in .github/workflows/daily.yml, not here.
set -eu
cd "$(dirname "$0")"
command -v shellcheck >/dev/null || {
    echo "gate: shellcheck is not on the PATH: brew install shellcheck && brew pin shellcheck" >&2
    exit 1
}
for f in scripts/*.sh; do sh -n "$f"; done
shellcheck scripts/*.sh
cc -O2 -Wall -Werror -fsyntax-only scripts/driver-shim.c
scripts/inputs-test.sh >/dev/null
scripts/decide-test.sh >/dev/null
scripts/platform-test.sh >/dev/null
scripts/only-cargo-flux-test.sh >/dev/null
scripts/install-once-test.sh >/dev/null
scripts/help-test.sh >/dev/null
scripts/desc-test.sh >/dev/null
scripts/known-ice-test.sh >/dev/null
truefit contract >/dev/null
docfit check >/dev/null
echo "gate: green"
