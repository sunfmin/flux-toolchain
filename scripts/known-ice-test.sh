#!/bin/sh
# The installed flux-toolchain still crashes on smoke/known-ice the known way
# (an ICE at flux-infer's projections.rs, "impossible case reached"). It
# fails when the crash changes, and when Flux checks the crate: then the bug
# is fixed, and the crate moves into what must pass.
# Runs the cargo-flux on the PATH; its inputs.json is ../share/flux-toolchain.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
fail() { echo "known-ice-test: $*" >&2; exit 1; }
bin=$(command -v cargo-flux) ||
    fail "cargo-flux is not on the PATH: brew install sunfmin/tap/flux-toolchain"
bin=$(realpath "$bin")
inputs=$(dirname "$bin")/../share/flux-toolchain/inputs.json
flux=$(jq -er .flux "$inputs") || fail "no flux commit in $inputs"
# A fixed path, so huacnlee/cargo reuses one build directory per checkout.
crate="$here/work/known-ice"
rm -rf "$crate"
mkdir -p "$here/work"
cp -R "$here/smoke/known-ice" "$crate"
sed -i '' "s|@@FLUX@@|$flux|" "$crate/Cargo.toml"
if (cd "$crate" && FLUXFLAGS="-Ffixpoint-timeout=20 -Fcatch-bugs" cargo flux) > "$crate/out" 2>&1; then
    fail "Flux $flux checks smoke/known-ice: the ICE is fixed; move the function into smoke/src/lib.rs, which must pass, and delete smoke/known-ice and this test"
fi
grep -q 'projections.rs:[0-9]*:[0-9]*: impossible case reached' "$crate/out" || {
    cat "$crate/out" >&2
    fail "Flux $flux fails on smoke/known-ice, but not with the known ICE at projections.rs"
}
echo "known-ice-test: Flux $flux still crashes on smoke/known-ice at projections.rs, as expected"
