#!/bin/sh
# Keeps the promise only-cargo-flux-runs-huacnlee-cargo (truefit.toml): the
# formula scripts/formula.sh prints puts only the wrappers cargo-flux and
# flux and the help command flux-toolchain on the PATH, and huacnlee/cargo
# stays in libexec, which Homebrew does not link; a wrapper, run with a fake
# libexec, hands its child the shipped `cargo` and leaves nothing behind in HOME that would change `cargo` for
# anything else.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/only-cargo-flux-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
fail() { echo "only-cargo-flux-test: $*" >&2; exit 1; }

# The formula links into bin only the wrappers and the help.
printf 'tarball' > "$work/flux-toolchain-2026.11.30-macos-arm64.tar.gz"
printf '%s' '{"rust":"nightly-2026-11-20","flux":"c29c29c29c29"}' > "$work/inputs.json"
"$here/formula.sh" 2026.11.30 "$work/flux-toolchain-2026.11.30-macos-arm64.tar.gz" \
    "$work/inputs.json" > "$work/formula.rb"
writes=$(grep -E '^ *(bin|sbin|prefix)\.|install_symlink|write_exec_script|write_env_script' "$work/formula.rb" | sed 's/^ *//')
[ "$writes" = 'bin.install "bin/cargo-flux", "bin/flux", "bin/flux-toolchain"' ] \
    || fail "the formula puts on the PATH other than the wrappers and the help: $writes"
grep -q '^ *libexec\.install Dir\["libexec/\*"\]$' "$work/formula.rb" \
    || fail "the formula does not keep huacnlee/cargo in libexec"

# A wrapper's child runs the shipped cargo; nothing outlives the wrapper.
libexec="$work/libexec"
mkdir -p "$libexec/bin" "$libexec/sysroot/bin" "$work/bin" "$work/home"
printf '#!/bin/sh\necho huacnlee-cargo\n' > "$libexec/bin/cargo"
printf '#!/bin/sh\nexec cargo\n' > "$libexec/sysroot/bin/cargo-flux"
sed -e "s|@@LIBEXEC@@|$libexec|" -e 's|@@TOOLCHAIN@@|nightly-2026-11-20|' \
    "$here/wrapper.sh" > "$work/bin/cargo-flux"
chmod +x "$libexec/bin/cargo" "$libexec/sysroot/bin/cargo-flux" "$work/bin/cargo-flux"
got=$(HOME="$work/home" "$work/bin/cargo-flux" flux --version)
[ "$got" = huacnlee-cargo ] || fail "cargo flux ran a cargo other than the shipped one: $got"
left=$(find "$work/home" -mindepth 1)
[ -z "$left" ] || fail "the wrapper left files in HOME: $left"
