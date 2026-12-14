#!/bin/sh
# Builds one version of the toolchain on Apple silicon macOS.
#   scripts/build.sh <inputs.json> <version> <out dir>
# Writes <out dir>/flux-toolchain-<version>-macos-arm64.tar.gz, which holds
#   bin/cargo-flux, bin/flux        the wrappers (scripts/wrapper.sh)
#   bin/flux-toolchain              the help (scripts/flux-toolchain.sh)
#   libexec/sysroot/                Flux's nightly release, its sysroot:
#                                   bin/cargo-flux, bin/flux, bin/fixpoint,
#                                   bin/z3, bin/flux-driver-real (Flux's
#                                   driver) and bin/flux-driver in front of
#                                   it (scripts/driver-shim.c), lib/ and
#                                   sysroot.toml
#   libexec/bin/cargo               huacnlee/cargo's release binary, the cargo
#                                   cargo-flux runs
#   inputs.json                     what it was built from
# Every part is upstream's own build, repackaged; only the shim is compiled
# here.
set -eu
inputs=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
version=$2
mkdir -p "$3"
out=$(cd "$3" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
[ "$(uname -s)-$(uname -m)" = Darwin-arm64 ] || {
    echo "build: builds only on Apple silicon macOS, not $(uname -s) $(uname -m)" >&2
    exit 1
}
read_input() { jq -er ".$1" "$inputs"; }
nightly=$(read_input nightly)
flux=$(read_input flux)
rust=$(read_input rust)
cargo=$(read_input cargo)
work=$(mktemp -d "${TMPDIR:-/tmp}/flux-toolchain.XXXXXX")
trap 'rm -rf "$work"' EXIT
stage="$work/flux-toolchain"
mkdir -p "$stage/bin" "$stage/libexec/bin"

echo "build: Flux $nightly ($flux) on Rust $rust" >&2
flux_tar="flux-aarch64-apple-darwin.tar.gz"
gh release download "$nightly" -R flux-rs/flux --dir "$work" \
    --pattern manifest.json --pattern "$flux_tar"
# A release's assets can be replaced: what was downloaded must be what the
# inputs read.
[ "$(jq -r .commit "$work/manifest.json")" = "$flux" ] &&
    [ "$(jq -r .toolchain.channel "$work/manifest.json")" = "$rust" ] || {
    echo "build: Flux's $nightly manifest no longer names $flux on $rust" >&2
    exit 1
}
sha=$(jq -er '.targets["aarch64-apple-darwin"].sha256' "$work/manifest.json")
echo "$sha  $work/$flux_tar" | shasum -a 256 -c - >&2 || {
    echo "build: $flux_tar does not match the sha256 of $nightly's manifest.json" >&2
    exit 1
}
tar -xzf "$work/$flux_tar" -C "$work"
sysroot="$stage/libexec/sysroot"
mv "$work/sysroot" "$sysroot"
for b in cargo-flux flux flux-driver fixpoint z3; do
    [ -x "$sysroot/bin/$b" ] || {
        echo "build: Flux's $nightly sysroot has no bin/$b" >&2
        exit 1
    }
done
mv "$sysroot/bin/flux-driver" "$sysroot/bin/flux-driver-real"
cc -O2 -Wall -Werror -o "$sysroot/bin/flux-driver" "$here/driver-shim.c"

echo "build: huacnlee/cargo $cargo" >&2
cargo_tar="cargo-${cargo#v}-aarch64-apple-darwin.tar.gz"
cargo_url="https://github.com/huacnlee/cargo/releases/download/$cargo"
curl -fsSL -o "$work/$cargo_tar" "$cargo_url/$cargo_tar"
curl -fsSL -o "$work/cargo.sums" "$cargo_url/SHA256SUMS"
(cd "$work" && grep " $cargo_tar\$" cargo.sums | shasum -a 256 -c -) >&2 || {
    echo "build: $cargo_tar does not match the release's SHA256SUMS" >&2
    exit 1
}
mkdir "$work/cargo"
tar -xzf "$work/$cargo_tar" -C "$work/cargo"
cp "$work/cargo/cargo" "$stage/libexec/bin/cargo"

for b in cargo-flux flux; do
    sed "s|@@TOOLCHAIN@@|$rust|" "$here/wrapper.sh" >"$stage/bin/$b"
    chmod +x "$stage/bin/$b"
done
cp "$here/flux-toolchain.sh" "$stage/bin/flux-toolchain"
chmod +x "$stage/bin/flux-toolchain"
cp "$inputs" "$stage/inputs.json"
tarball="$out/flux-toolchain-$version-macos-arm64.tar.gz"
tar -czf "$tarball" -C "$work" flux-toolchain
echo "build: wrote $tarball" >&2
