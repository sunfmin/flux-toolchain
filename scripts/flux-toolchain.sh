#!/bin/sh
# Installed as bin/flux-toolchain: the help of this toolchain, for whoever
# uses it or follows its versions from another repo. The formula fills in
# where Homebrew put inputs.json.
set -eu
inputs="@@INPUTS@@"
case "${1:-help}" in
help | --help | -h) ;;
*)
    echo "flux-toolchain: no command '$1': it only prints its help, flux-toolchain --help; to check a crate, run cargo flux" >&2
    exit 2
    ;;
esac
cat <<HELP
flux-toolchain: the Flux refinement type checker for Rust, with the fixpoint,
z3 and huacnlee/cargo it runs on, as the Homebrew formula
sunfmin/tap/flux-toolchain. This command only prints this help.

CHECK A CRATE
  cargo flux              check the crate in this directory
  cargo flux --version    the Flux commit that runs

  The first run adds the Rust nightly Flux was built with through rustup,
  which must be on the PATH. Build output goes to ~/.cargo/targets, whatever
  --target-dir or CARGO_TARGET_DIR says.

WHAT THE INSTALLED VERSION WAS BUILT FROM
  $inputs
  The path stays the same across upgrades. Its fields, all strings:

  nightly  the tag of the flux-rs/flux release it repackages
  flux     the full flux-rs/flux commit of that release
  rust     the Rust nightly toolchain Flux was built with and runs on
  cargo    the huacnlee/cargo release tag

  It now holds:
$(cat "$inputs")

PIN A CRATE TO IT
  Depend on flux-rs at the commit in the field flux, and move the pin when an
  upgrade changes that field:
    flux-rs = { git = "https://github.com/flux-rs/flux.git", rev = "<flux>" }
  Read it with:
    jq -r .flux $inputs

FOLLOW NEW VERSIONS
  A version is named by its UTC date, YYYY.MM.DD. A daily run publishes one
  only when Flux's newest nightly release or huacnlee/cargo's latest release
  changed. Install the newest:
    brew update && brew upgrade sunfmin/tap/flux-toolchain
  What the newest was built from, without installing it:
    gh release download -R sunfmin/flux-toolchain --pattern inputs.json --output -
HELP
