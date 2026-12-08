#!/bin/sh
# The installed `flux-toolchain` command's help answers what an agent would
# otherwise read this repo for: it names where the installed version's
# inputs.json is, prints that file, and describes every input inputs.sh
# takes; and the formula installs the command with that path filled in.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/help-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
fail() { echo "help-test: $*" >&2; exit 1; }

# The inputs, as inputs.sh names them in the JSON it prints.
keys=$(sed -n "s/^ *'{\(.*\)}'\$/\1/p" "$here/inputs.sh" | tr ',' '\n' | sed 's/^ *//; s/:.*//')
[ -n "$keys" ] || fail "found no inputs in inputs.sh"
printf '%s\n' '{"rust":"nightly-2026-11-20","flux":"c29c29c29c29"}' > "$work/inputs.json"
sed "s|@@INPUTS@@|$work/inputs.json|" "$here/flux-toolchain.sh" > "$work/flux-toolchain"
chmod +x "$work/flux-toolchain"

"$work/flux-toolchain" --help > "$work/help" || fail "--help failed"
grep -qF "$work/inputs.json" "$work/help" || fail "the help does not say where inputs.json is"
grep -qF "$(cat "$work/inputs.json")" "$work/help" || fail "the help does not print inputs.json"
for key in $keys; do
    grep -q "^  $key  " "$work/help" || fail "the help does not describe the input $key"
done
for args in "" "-h" "help" "help inputs"; do
    # shellcheck disable=SC2086 # each is a list of arguments
    "$work/flux-toolchain" $args | cmp -s - "$work/help" || fail "'flux-toolchain $args' does not print the help"
done
if "$work/flux-toolchain" frob > "$work/out" 2> "$work/err"; then fail "an unknown command passed"; fi
grep -q 'flux-toolchain --help' "$work/err" || fail "an unknown command does not point at --help"

printf 'tarball' > "$work/t.tar.gz"
"$here/formula.sh" 2026.11.30 "$work/t.tar.gz" "$work/inputs.json" > "$work/formula.rb"
grep -qF 'inreplace "bin/flux-toolchain", "@@INPUTS@@", (opt_pkgshare/"inputs.json").to_s' "$work/formula.rb" \
    || fail "the formula does not fill in where inputs.json is"
