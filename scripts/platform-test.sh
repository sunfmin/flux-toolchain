#!/bin/sh
# Keeps the promise only-apple-silicon-macos-published (truefit.toml): the
# formula scripts/formula.sh prints installs only on arm64 macOS,
# scripts/build.sh refuses to build anywhere but Apple silicon macOS (run
# with a fake uname), and daily.yml publishes no tarball but the macos-arm64
# one, built on its macos-15 (Apple silicon) runner.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/platform-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
fail() { echo "platform-test: $*" >&2; exit 1; }

# The formula.
printf 'tarball' > "$work/flux-toolchain-2026.11.30-macos-arm64.tar.gz"
printf '%s' '{"rust":"nightly-2026-11-20","flux":"c29c29c29c29"}' > "$work/inputs.json"
"$here/formula.sh" 2026.11.30 "$work/flux-toolchain-2026.11.30-macos-arm64.tar.gz" \
    "$work/inputs.json" > "$work/formula.rb"
grep -qx '  depends_on arch: :arm64' "$work/formula.rb" || fail "the formula lacks depends_on arch: :arm64"
grep -qx '  depends_on :macos' "$work/formula.rb" || fail "the formula lacks depends_on :macos"
[ "$(grep -c '^ *depends_on' "$work/formula.rb")" = 2 ] || fail "the formula has a depends_on beyond arm64 macOS"

# build.sh, on every other host.
mkdir "$work/bin"
for host in "Linux x86_64" "Linux aarch64" "Darwin x86_64"; do
    cat > "$work/bin/uname" <<FAKE
#!/bin/sh
case "\$1" in -s) echo ${host% *} ;; -m) echo ${host#* } ;; *) exit 1 ;; esac
FAKE
    chmod +x "$work/bin/uname"
    if PATH="$work/bin:$PATH" "$here/build.sh" "$work/inputs.json" 2026.11.30 "$work/out" 2> "$work/err"; then
        fail "build.sh built on $host"
    fi
    grep -q 'builds only on Apple silicon macOS' "$work/err" || fail "build.sh on $host failed otherwise: $(cat "$work/err")"
done

# What daily.yml publishes.
daily="$here/../.github/workflows/daily.yml"
grep -q '^    runs-on: macos-15$' "$daily" || fail "daily.yml's build job does not run on macos-15"
tarball="flux-toolchain-\\\$VERSION-"
others=$(grep -o "${tarball}[A-Za-z0-9_-]*" "$daily" | grep -vx "${tarball}macos-arm64" || true)
[ -z "$others" ] || fail "daily.yml names a tarball other than macos-arm64: $others"
assets=$(sed -n '/gh release create/{n;p;}' "$daily" | sed 's/^ *//')
[ "$assets" = "\"dist/flux-toolchain-\$VERSION-macos-arm64.tar.gz\" dist/inputs.json dist/flux-toolchain.rb" ] \
    || fail "daily.yml's release carries other than the macos-arm64 tarball, inputs.json and the formula: $assets"
