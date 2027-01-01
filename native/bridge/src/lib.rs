//! Keep Godot value conversion at the edge of the simulation.
#[cfg(target_os = "emscripten")]
extern crate godot_web as godot;

use godot::prelude::*;

mod crowd;
mod profile_lock;
mod rules;
mod spatial;
mod terrain;

struct Skybolt;

// SAFETY: godot-rust owns registration and teardown. No additional entry points.
#[gdextension]
unsafe impl ExtensionLibrary for Skybolt {}
