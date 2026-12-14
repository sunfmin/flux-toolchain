#!/bin/sh
# Keeps the formula's desc to the tap's standard: scripts/formula.sh prints
# the desc "Flux refinement type checker for Rust, with liquid-fixpoint and
# z3", never a line "# audience: agent" (this repo holds no agent skill), and
# refuses, naming the rule, a desc that is empty, over 80 characters, starts
# with the tool's name, says "binary" or "parses a command", or ends with a
# period. The refusals are run on a copy of formula.sh with its desc replaced.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/desc-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
fail() { echo "desc-test: $*" >&2; exit 1; }

printf 'tarball' > "$work/t.tar.gz"
printf '%s' '{"rust":"nightly-2026-11-20","flux":"c29c29c29c29"}' > "$work/inputs.json"
"$here/formula.sh" 2026.11.30 "$work/t.tar.gz" "$work/inputs.json" > "$work/formula.rb"
grep -qx '  desc "Flux refinement type checker for Rust, with liquid-fixpoint and z3"' "$work/formula.rb" \
    || fail "the formula's desc is not the standard one: $(grep '^  desc' "$work/formula.rb")"
[ "$(grep -c '# audience: agent' "$work/formula.rb")" = 0 ] || fail "the formula says # audience: agent"

long=$(printf '%081d' 0 | tr 0 a)
for bad in "" "$long" "flux-toolchain checks Rust" "Flux-Toolchain checks Rust" \
    "The x binary: parses a command" "Checks binary crates" "It parses a command" \
    "Flux refinement type checker for Rust."; do
    sed "s|^desc=.*|desc='$bad'|" "$here/formula.sh" > "$work/formula.sh"
    grep -qx "desc='$bad'" "$work/formula.sh" || fail "formula.sh has no line desc=… to replace"
    if sh "$work/formula.sh" 2026.11.30 "$work/t.tar.gz" "$work/inputs.json" > /dev/null 2> "$work/err"; then
        fail "formula.sh took the desc '$bad'"
    fi
    grep -q '^formula.sh: desc ' "$work/err" || fail "formula.sh refused '$bad' without naming the rule: $(cat "$work/err")"
done
