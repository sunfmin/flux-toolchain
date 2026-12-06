#!/bin/sh
# Keeps the promise concurrent-cargo-flux-finishes (truefit.toml) on first
# use: two wrappers run at once against a rustup that lacks the nightly both
# finish, and the nightly is installed once. The stub rustup fails, as the
# real one does, when two installs of one toolchain overlap, and like rustup
# 1.29 installs a missing toolchain that `component list` is asked about.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/install-once-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
fail() { echo "install-once-test: $*" >&2; exit 1; }

libexec="$work/libexec"
state="$work/rustup-state"
mkdir -p "$libexec/bin" "$libexec/sysroot/bin" "$work/bin" "$work/home" "$state"
printf '#!/bin/sh\nexit 0\n' > "$libexec/sysroot/bin/cargo-flux"
cat > "$work/bin/rustup" <<STUB
#!/bin/sh
install() {
    mkdir "$state/installing" 2>/dev/null || { echo "rustup: detected conflict" >&2; exit 1; }
    sleep 2
    echo x >> "$state/installs"
    touch "$state/installed"
    rmdir "$state/installing"
}
case "\$1 \$2" in
"component list")
    # rustup 1.29 installs a missing toolchain it is asked about, unless
    # RUSTUP_AUTO_INSTALL=0.
    [ -e "$state/installed" ] || [ "\${RUSTUP_AUTO_INSTALL:-1}" = 0 ] || install
    [ -e "$state/installed" ] && echo rustc-dev-aarch64-apple-darwin
    exit 0 ;;
"toolchain install") install ;;
esac
STUB
sed -e "s|@@LIBEXEC@@|$libexec|" -e 's|@@TOOLCHAIN@@|nightly-2026-11-20|' \
    "$here/wrapper.sh" > "$work/bin/cargo-flux"
chmod +x "$libexec/sysroot/bin/cargo-flux" "$work/bin/cargo-flux" "$work/bin/rustup"

PATH="$work/bin:$PATH" HOME="$work/home" "$work/bin/cargo-flux" flux 2>"$work/one.err" & one=$!
PATH="$work/bin:$PATH" HOME="$work/home" "$work/bin/cargo-flux" flux 2>"$work/two.err" & two=$!
wait "$one" || fail "the first of two wrappers at once failed: $(cat "$work/one.err")"
wait "$two" || fail "the second of two wrappers at once failed: $(cat "$work/two.err")"
installs=$(wc -l < "$state/installs" | tr -d ' ')
[ "$installs" = 1 ] || fail "the nightly was installed $installs times, not once"
