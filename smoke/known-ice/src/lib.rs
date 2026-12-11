// Flux crashes on this ordinary function, and scripts/known-ice-test.sh holds
// it to crashing: an `impl Iterator` returned from `filter` with a closure
// makes flux-driver normalize a projection whose trait ref still has the
// closure's higher-ranked `FnMut` lifetime, and it stops with
// "projections.rs: impossible case reached" (upstream flux-rs/flux#1715).
// Once an installed toolchain checks it, the test fails asking for this crate
// to join the ones that must pass.
pub fn positive(v: std::ops::Range<i32>) -> impl Iterator<Item = i32> {
    v.filter(|x| *x > 0)
}
