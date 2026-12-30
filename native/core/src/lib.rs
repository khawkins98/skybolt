//! Deterministic game rules. No engine handles, files, wall clocks or global matches.
#![forbid(unsafe_code)]

pub mod crowd;
pub mod halls;
pub mod progress;
pub mod roster;
pub mod scenario;
pub mod spatial;
pub mod terrain;

pub use scenario::Mode;
