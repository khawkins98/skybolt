use crate::spatial::SkyboltSpatial;
use godot::prelude::*;
use skybolt_core::crowd::{Motion, Runner, separate};

/// Reuse scratch space across ticks. Nothing here survives a replay.
#[derive(GodotClass)]
#[class(init, base=RefCounted)]
struct SkyboltCrowd {
    runners: Vec<Runner>,
}

#[godot_api]
impl SkyboltCrowd {
    #[constant]
    const PLAYER: i64 = Motion::PLAYER as i64;
    #[constant]
    const GIANT: i64 = Motion::GIANT as i64;
    #[constant]
    const ZOMBIE: i64 = Motion::ZOMBIE as i64;
    #[constant]
    const FALLING: i64 = Motion::FALLING as i64;
    #[constant]
    const AIR: i64 = Motion::AIR as i64;
    #[constant]
    const INACTIVE: i64 = Motion::INACTIVE as i64;

    #[func]
    fn resolve(
        &mut self,
        spatial: Gd<SkyboltSpatial>,
        mut positions: PackedVector3Array,
        motion: PackedByteArray,
        easy: bool,
    ) -> PackedVector3Array {
        let binding = spatial.bind();
        let query = binding.query();
        if positions.len() != motion.len() {
            godot_error!("Missing runner motions");
            return positions;
        }
        self.runners.clear();
        self.runners
            .extend(
                positions
                    .as_slice()
                    .iter()
                    .zip(motion.as_slice())
                    .map(|(p, &bits)| Runner {
                        pos: [p.x, p.y, p.z],
                        motion: Motion(bits),
                    }),
            );
        separate(&mut self.runners, &query, easy);
        for (pos, runner) in positions.as_mut_slice().iter_mut().zip(&self.runners) {
            pos.x = runner.pos[0];
            pos.z = runner.pos[2];
        }
        positions
    }
}
