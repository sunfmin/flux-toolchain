#!/bin/sh
# Installed as bin/cargo-flux and bin/flux. It runs the real binary of the
# same name in the shipped sysroot, with FLUX_SYSROOT naming it (Flux finds
# fixpoint and z3 in its bin) and huacnlee/cargo (as `cargo`) on the PATH,
# and first adds the Rust nightly Flux was built with when rustup lacks it. The build fills in the
# toolchain; the formula fills in libexec, where Homebrew put it.
libexec="@@LIBEXEC@@"
toolchain="@@TOOLCHAIN@@"
PATH="$libexec/bin:$HOME/.cargo/bin:$PATH"
: "${FLUX_SYSROOT:=$libexec/sysroot}"
export PATH FLUX_SYSROOT
# The formula decides which huacnlee/cargo runs; it does not update itself.
CARGO_FORK_AUTO_UPDATE=0
export CARGO_FORK_AUTO_UPDATE
# huacnlee/cargo turns on fine-grain locking by default, and concurrent
# builds sharing ~/.cargo/targets/shared-deps then deadlock on its unit locks
# (ADR 0002). This turns it off.
__CARGO_TEMPORARY_FINE_GRAIN_LOCKING_OPT_OUT=1
export __CARGO_TEMPORARY_FINE_GRAIN_LOCKING_OPT_OUT
# `cargo flux --version` reaches cargo-flux as `flux --version`.
case "${1:-} ${2:-}" in
--version* | -V* | "flux --version" | "flux -V") ;;
*)
    if ! command -v rustup >/dev/null 2>&1; then
        echo "flux-toolchain: Flux runs on the Rust $toolchain toolchain, and rustup, which supplies it, is not on the PATH: install it from https://rustup.rs" >&2
        exit 1
    fi
    # rustup 1.29 installs a missing toolchain it is only asked about, which
    # would race the locked install below; RUSTUP_AUTO_INSTALL=0 stops it.
    has_toolchain() {
        RUSTUP_AUTO_INSTALL=0 rustup component list --installed --toolchain "$toolchain" 2>/dev/null | grep -q '^rustc-dev'
    }
    if ! has_toolchain; then
        # rustup cannot install one toolchain twice at once, so two first
        # runs on a new machine take turns: the lock is a directory holding
        # its owner's pid, and the second run finds the toolchain there.
        rustup_home="${RUSTUP_HOME:-$HOME/.rustup}"
        lock="$rustup_home/flux-toolchain-install.lock"
        mkdir -p "$rustup_home"
        waited=0
        until mkdir "$lock" 2>/dev/null; do
            owner=$(cat "$lock/pid" 2>/dev/null || true)
            if [ -n "$owner" ] && ! kill -0 "$owner" 2>/dev/null; then
                rm -rf "$lock"
                continue
            fi
            if [ "$waited" -ge 1800 ]; then
                echo "flux-toolchain: another run has been installing the Rust $toolchain toolchain for 1800 s; if none is, remove $lock" >&2
                exit 1
            fi
            sleep 1
            waited=$((waited + 1))
        done
        echo $$ > "$lock/pid"
        trap 'rm -rf "$lock"' EXIT
        trap 'exit 1' HUP INT TERM
        if ! has_toolchain; then
            echo "flux-toolchain: adding the Rust $toolchain toolchain Flux was built with" >&2
            rustup toolchain install "$toolchain" --profile minimal \
                --component rust-src,rustc-dev,llvm-tools >&2 || exit 1
        fi
        rm -rf "$lock"
        trap - EXIT HUP INT TERM
    fi
    ;;
esac
exec "$libexec/sysroot/bin/$(basename "$0")" "$@"
