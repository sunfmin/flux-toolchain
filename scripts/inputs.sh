#!/bin/sh
# Prints, as JSON, the inputs a build would take today: the newest of each.
#   nightly   the tag of Flux's newest nightly release, nightly-YYYY-MM-DD
#   flux      the Flux commit that release was built from (its manifest.json)
#   rust      the Rust nightly it was built with (its manifest.json)
#   cargo     huacnlee/cargo's latest release tag
# fixpoint and z3 come inside Flux's release, so they are not inputs of
# their own (docs/adr/0001).
# Needs gh, logged in or given GH_TOKEN, and jq.
set -eu
nightly=$(gh api 'repos/flux-rs/flux/releases?per_page=30' \
    --jq '[.[] | select(.tag_name | test("^nightly-[0-9]{4}-[0-9]{2}-[0-9]{2}$")) | .tag_name] | sort | last // empty')
[ -n "$nightly" ] || {
    echo "inputs: flux-rs/flux has no nightly-YYYY-MM-DD release among its newest 30" >&2
    exit 1
}
manifest=$(gh release download "$nightly" -R flux-rs/flux --pattern manifest.json --output -)
flux=$(printf '%s' "$manifest" | jq -r '.commit // empty')
rust=$(printf '%s' "$manifest" | jq -r '.toolchain.channel // empty')
cargo=$(gh api repos/huacnlee/cargo/releases/latest --jq .tag_name)
for v in "$flux" "$rust" "$cargo"; do
    [ -n "$v" ] || {
        echo "inputs: one of the inputs read empty: nightly=$nightly flux=$flux rust=$rust cargo=$cargo" >&2
        exit 1
    }
done
jq -n --arg nightly "$nightly" --arg flux "$flux" --arg rust "$rust" --arg cargo "$cargo" \
    '{nightly: $nightly, flux: $flux, rust: $rust, cargo: $cargo}'
