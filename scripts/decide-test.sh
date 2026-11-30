#!/bin/sh
# Keeps the promise one-version-a-day (truefit.toml): scripts/decide.sh builds
# only when the inputs changed since the latest release, names the version by
# the UTC date YYYY.MM.DD, and builds none on a day that has one. It runs
# decide.sh with a fake date and a fake gh on the PATH, the fake gh answering
# from a directory of releases, each holding its inputs.json.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/decide-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin" "$work/releases"
cat > "$work/bin/date" <<'FAKE'
#!/bin/sh
# Answers only the UTC date, as YYYY.MM.DD.
[ "$*" = "-u +%Y.%m.%d" ] || { echo "fake date: no answer for: $*" >&2; exit 1; }
echo 2026.11.30
FAKE
cat > "$work/bin/gh" <<'FAKE'
#!/bin/sh
# Answers the three calls scripts/decide.sh makes from $RELEASES/<tag>, the
# latest release being the one named in $RELEASES/.latest.
set -eu
case "$*" in
"release view --json tagName --jq .tagName")
    cat "$RELEASES/.latest" 2>/dev/null || { echo "release not found" >&2; exit 1; } ;;
"release view "*)
    [ -f "$RELEASES/$3" ] || { echo "release not found" >&2; exit 1; } ;;
"release download "*" --pattern inputs.json --output -")
    cat "$RELEASES/$3" ;;
*)
    echo "fake gh: no answer for: $*" >&2
    exit 1 ;;
esac
FAKE
chmod +x "$work/bin/date" "$work/bin/gh"
old='{"nightly":"nightly-2026-11-28","flux":"c28","rust":"nightly-2026-11-20","cargo":"v1.2.3"}'
new='{"nightly":"nightly-2026-11-29","flux":"c29","rust":"nightly-2026-11-20","cargo":"v1.2.3"}'
printf '%s' "$new" > "$work/inputs.json"
# release <tag> <inputs>: publishes <tag>, holding <inputs>, as the latest.
release() { printf '%s' "$2" > "$work/releases/$1"; echo "$1" > "$work/releases/.latest"; }
fail=0
# case <name> <force> <want>: decide.sh's output, one line, must be <want>.
case_() {
    got=$(RELEASES="$work/releases" PATH="$work/bin:$PATH" \
        "$here/decide.sh" "$work/inputs.json" "$2" 2>/dev/null | tr '\n' ' ')
    [ "$got" = "$3" ] || { echo "decide-test: $1: decide.sh printed '$got', not '$3'" >&2; fail=1; }
}
case_ "no release yet" false "version=2026.11.30 build=true "
release 2026.11.29 "$old"
case_ "inputs changed since yesterday's" false "version=2026.11.30 build=true "
release 2026.11.29 "$new"
case_ "inputs equal yesterday's" false "version=2026.11.30 build=false "
# The same inputs in another key order are equal.
release 2026.11.29 '{"cargo":"v1.2.3","rust":"nightly-2026-11-20","flux":"c29","nightly":"nightly-2026-11-29"}'
case_ "inputs equal yesterday's, keys reordered" false "version=2026.11.30 build=false "
release 2026.11.30 "$old"
case_ "inputs changed, but today's is published" false "build=false "
case_ "forced, today's published" true "version=2026.11.30.1 build=true "
release 2026.11.30.1 "$new"
case_ "forced, today's and .1 published" true "version=2026.11.30.2 build=true "
[ "$fail" = 0 ] || exit 1
echo "decide-test: decide.sh publishes on change, named by the UTC date, at most one a day"
