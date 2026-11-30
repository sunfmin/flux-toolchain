#!/bin/sh
# Decides whether today's run publishes, and under which version, for the
# promise one-version-a-day (truefit.toml). Prints, for $GITHUB_OUTPUT:
#   build=true|false
#   version=YYYY.MM.DD    the UTC date (a forced run's, YYYY.MM.DD.N)
# A version is built only when the inputs ($1, from scripts/inputs.sh) differ
# from those of the latest release, and none is published today yet. A forced
# run ($2 = true, by hand) builds anyway, as the day's next YYYY.MM.DD.N.
# Needs gh, logged in or given GH_TOKEN, and jq.
set -eu
inputs=$1
force=${2:-false}
version=$(date -u +%Y.%m.%d)
if gh release view "$version" >/dev/null 2>&1; then
    if [ "$force" != true ]; then
        echo "decide: $version is already published: one version a day" >&2
        echo "build=false"
        exit 0
    fi
    n=1
    while gh release view "$version.$n" >/dev/null 2>&1; do n=$((n + 1)); done
    version="$version.$n"
fi
echo "version=$version"
last=$(gh release view --json tagName --jq .tagName 2>/dev/null || true)
if [ -n "$last" ] && [ "$force" != true ]; then
    want=$(jq -cS . "$inputs")
    had=$(gh release download "$last" --pattern inputs.json --output - | jq -cS .)
    if [ "$want" = "$had" ]; then
        echo "decide: inputs equal those of $last: nothing to publish" >&2
        echo "build=false"
        exit 0
    fi
fi
echo "build=true"
