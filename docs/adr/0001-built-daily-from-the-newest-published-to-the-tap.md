# The Flux toolchain is repackaged daily from the newest releases and published to sunfmin/tap

Status: accepted (2026-11-12); Flux taken from its nightly release since 2026-11-29

## Context

Projects that check Rust with [Flux](https://github.com/flux-rs/flux) need `cargo-flux`, `flux`, the Flux sysroot, liquid-fixpoint's `fixpoint` and `z3`. Building them on each machine took 732 seconds on Studio64 on 2026-11-12. Felix, 2026-11-12 ([sunfmin/control#771](https://github.com/sunfmin/control/issues/771)): 「每次 liquid fix point 都要自己编译是不对的」, 「这个不要盯了，每次都用最新的。出问题的话再改」, 「每天把这个工具链所需要的所有的东西都编译成 homebrew 我的 tap 下发布……每天如果有变化的话，就一个版本」.

Until 2026-11-25 Flux published no binaries, so this repo built it from `main`. That day Flux made its sysroot self-contained (flux-rs/flux cd4f595) and began publishing a nightly release, `nightly-YYYY-MM-DD`: `flux-<target>.tar.gz` holds the sysroot (`bin/` with `cargo-flux`, `flux`, `flux-driver`, `fixpoint`, `z3`; `lib/`; sysroot.toml) and manifest.json names its commit, Rust nightly and sha256. The from-source build broke on the new layout and the daily failed 11-26 to 11-28.

## Decision

- This public repo makes the toolchain daily in GitHub Actions and publishes it as the Homebrew formula `sunfmin/tap/flux-toolchain`. Actions cost nothing on a public repo.
- Every version takes the newest inputs (`scripts/inputs.sh`): Flux's newest nightly release, and huacnlee/cargo's latest release (ADR 0002). Nothing is pinned. When the inputs equal the last version's, nothing is published; otherwise one version, named by the UTC date `YYYY.MM.DD`.
- Nothing is built here but the driver shim (ADR 0002): Flux's archive is repackaged, checked against its manifest's sha256. Before each version is published, `cargo flux` must pass a tiny crate and reject a broken one (`scripts/smoke.sh`).
- `fixpoint` and `z3` have one source: the ones in Flux's archive. Flux looks in its sysroot's `bin` before the `PATH`. On nightly-2026-11-28 its fixpoint is the same nightly commit (7707fa2) the old input read; its z3 is 4.15.3, the version Flux's CI tests with, where z3's latest release is 5.3.3.
- After publishing, CI pushes the formula into the tap's `Formula/` with the deploy key `TAP_DEPLOY_KEY`, which can write only sunfmin/homebrew-tap (Felix: 「CI 跑完直接推到我的 tap 里。不要去拉」).

## Consequences

- Before, from source: `scripts/build.sh` took 228 s in the run that published 2026.11.24 (261 s on 11-22). After, repackaging: 10 s in the run that published 2026.11.29 (run 46236462240; smoke 34 s there), 10 s locally.
- z3 is the one Flux's CI tests with, not the newest. A Flux nightly that is missing or broken holds the toolchain at the last version.
- A project's `flux-rs` rev can drift from the tap's Flux; move it to the commit the formula's caveats name.
- Flux's driver links its Rust nightly; the wrappers add it through rustup on first run. Only Apple silicon macOS is published.
