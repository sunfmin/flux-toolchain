#!/bin/sh
# Keeps the promise newest-inputs (truefit.toml): scripts/inputs.sh takes
# Flux's newest nightly release and huacnlee/cargo's latest release. It runs
# inputs.sh with a fake gh on the PATH whose releases list nightlies out of
# date order among other tags, and fails unless the newest nightly, its
# manifest's commit and Rust, and cargo's latest tag come out.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/inputs-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
cat > "$work/gh" <<'EOF'
#!/bin/sh
# Answers the three calls scripts/inputs.sh makes, applying --jq as gh does.
set -eu
case "$*" in
"api repos/flux-rs/flux/releases?per_page=30 --jq "*)
    printf '%s' '[{"tag_name":"nightly-2026-11-27"},{"tag_name":"v0.9.0"},
        {"tag_name":"nightly-2026-11-29"},{"tag_name":"nightly-2026-11-28"},
        {"tag_name":"nightly-2026-12-01-rc"}]' | jq -r "$4" ;;
"release download nightly-2026-11-29 -R flux-rs/flux --pattern manifest.json --output -")
    echo '{"commit":"c29","toolchain":{"channel":"nightly-2026-11-20"}}' ;;
"api repos/huacnlee/cargo/releases/latest --jq .tag_name")
    echo v1.2.3 ;;
*)
    echo "fake gh: no answer for: $*" >&2
    exit 1 ;;
esac
EOF
chmod +x "$work/gh"
got=$(PATH="$work:$PATH" "$here/inputs.sh" | jq -cS .)
want='{"cargo":"v1.2.3","flux":"c29","nightly":"nightly-2026-11-29","rust":"nightly-2026-11-20"}'
[ "$got" = "$want" ] || {
    echo "inputs-test: inputs.sh printed $got, not the newest inputs $want" >&2
    exit 1
}
echo "inputs-test: inputs.sh takes the newest nightly and cargo's latest release"
