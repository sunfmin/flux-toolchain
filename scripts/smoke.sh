#!/bin/sh
# Checks a built tarball the way a user would use it: unpacks it, fills in
# the wrappers' libexec as the formula does, and runs `cargo flux` on a tiny
# crate: first in two copies of it at once, sharing
# ~/.cargo/targets/shared-deps, which must both finish (ADR 0002: they
# serialise on the build-dir lock, never deadlock); then correct, which must
# pass, and wrong, which Flux must refuse. Every run must go through the
# shipped huacnlee/cargo, which builds into ~/.cargo/targets/<package>-<hash>.
#   scripts/smoke.sh <tarball> <inputs.json>
set -eu
tarball=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
flux=$(jq -er .flux "$2")
here=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/flux-smoke.XXXXXX")
trap 'rm -rf "$work"' EXIT
tar -xzf "$tarball" -C "$work"
root="$work/flux-toolchain"
for b in cargo-flux flux; do
    sed -i '' "s|@@LIBEXEC@@|$root/libexec|" "$root/bin/$b"
done
cp -R "$here/smoke" "$work/crate"
sed -i '' "s|@@FLUX@@|$flux|" "$work/crate/Cargo.toml"
PATH="$root/bin:$PATH"
export PATH
unset FLUX_SYSROOT
cd "$work/crate"
cargo flux --version
"$root/libexec/bin/cargo" --version | grep -q huacnlee/cargo || {
    echo "smoke: libexec/bin/cargo is not huacnlee/cargo" >&2
    exit 1
}
rm -rf "$HOME"/.cargo/targets/smoke-*
cp -R "$work/crate" "$work/crate2"
cargo flux & one=$!
(cd "$work/crate2" && cargo flux) & two=$!
limit=1800 waited=0
while kill -0 "$one" 2>/dev/null || kill -0 "$two" 2>/dev/null; do
    if [ "$waited" -ge "$limit" ]; then
        kill "$one" "$two" 2>/dev/null || true
        echo "smoke: two cargo flux runs at once did not finish in $limit s: deadlocked on their locks (ADR 0002)" >&2
        exit 1
    fi
    sleep 5
    waited=$((waited + 5))
done
if ! wait "$one" || ! wait "$two"; then
    echo "smoke: one of two cargo flux runs at once failed" >&2
    exit 1
fi
cargo flux
ls -d "$HOME"/.cargo/targets/smoke-* >/dev/null 2>&1 || {
    echo "smoke: cargo flux did not run through huacnlee/cargo: no ~/.cargo/targets/smoke-*" >&2
    exit 1
}
sed -i '' 's/^    x$/    x - 1/' src/lib.rs
if cargo flux; then
    echo "smoke: Flux passed a function that breaks its signature" >&2
    exit 1
fi
echo "smoke: Flux passed the correct function and refused the wrong one" >&2
