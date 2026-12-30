//! Resolve a complete squad in roster order. The player is first, so later
//! contacts (including the giant at a gap) see any movement already applied.
use crate::Mode;
use crate::spatial::{Body, Query};
use crate::terrain::Terrain;

#[derive(Clone, Copy, Debug, Default)]
pub struct Motion(pub u8);

impl Motion {
    pub const PLAYER: u8 = 1;
    pub const GIANT: u8 = 2;
    pub const ZOMBIE: u8 = 4;
    pub const FALLING: u8 = 8;
    pub const AIR: u8 = 16;
    pub const INACTIVE: u8 = 32;

    fn has(self, bit: u8) -> bool {
        self.0 & bit != 0
    }

    pub fn body(self, y: f64, terrain: &Terrain, player: [f32; 3], easy: bool) -> Body {
        let mode = terrain.mode();
        let gap = if self.has(Self::PLAYER) {
            if !easy || (mode != Mode::Flag && self.has(Self::AIR)) {
                f64::INFINITY
            } else {
                -1.0
            }
        } else if self.has(Self::GIANT)
            && mode != Mode::Flag
            && player[0].abs() > 13.5
            && (self.has(Self::AIR) || mode.era(terrain.zone_index(player[2].into())) == 2)
        {
            28.0
        } else {
            -1.0
        };
        Body {
            y,
            falling: self.has(Self::FALLING),
            zombie: self.has(Self::ZOMBIE),
            void_limit: gap,
        }
    }
}

#[derive(Clone, Copy, Default)]
pub struct Runner {
    pub pos: [f32; 3],
    pub motion: Motion,
}

impl Runner {
    fn offset(self, dx: f64, dz: f64, amount: f64) -> [f64; 2] {
        [
            self.pos[0] as f64 + dx * amount,
            self.pos[2] as f64 + dz * amount,
        ]
    }

    fn move_to(&mut self, to: [f64; 2]) {
        self.pos[0] = to[0] as f32;
        self.pos[2] = to[1] as f32;
    }
}

pub fn separate(runners: &mut [Runner], query: &Query<'_>, easy: bool) {
    resolve(runners, |runner, player, [x, z]| {
        let body = runner
            .motion
            .body(runner.pos[1].into(), query.terrain, player, easy);
        query.can_enter(body, x, z)
    });
}

fn resolve(runners: &mut [Runner], can_enter: impl Fn(Runner, [f32; 3], [f64; 2]) -> bool) {
    for i in 0..runners.len() {
        let mut a = runners[i];
        if a.motion.has(Motion::INACTIVE) {
            continue;
        }
        for j in i + 1..runners.len() {
            let b = runners[j];
            if b.motion.has(Motion::INACTIVE) || (a.pos[1] as f64 - b.pos[1] as f64).abs() >= 2.15 {
                continue;
            }
            // Godot Vector2 maths uses single precision, but GDScript scalars
            // use double. Preserve those boundaries for deterministic replays.
            let (dx, dz) = (b.pos[0] - a.pos[0], b.pos[2] - a.pos[2]);
            let min = if (a.motion.0 | b.motion.0) & Motion::GIANT != 0 {
                2.05
            } else {
                1.32
            };
            if dx.abs() > 2.05 || dz.abs() > 2.05 {
                continue;
            }
            let distance = (dx * dx + dz * dz).sqrt();
            if f64::from(distance) >= min {
                continue;
            }
            let (x, z) = if distance > 0.001 {
                (f64::from(dx / distance), f64::from(dz / distance))
            } else {
                (if (i + j) % 2 == 0 { 1.0 } else { -1.0 }, 0.0)
            };
            let total = min - f64::from(distance);
            let player = runners[0].pos;
            let left = a.offset(x, z, -0.5 * total);
            let right = b.offset(x, z, 0.5 * total);
            let a_ok = can_enter(a, player, left);
            let b_ok = can_enter(b, player, right);
            if a_ok && b_ok {
                a.move_to(left);
                runners[j].move_to(right);
            } else if a_ok {
                let to = a.offset(x, z, -total);
                if can_enter(a, player, to) {
                    a.move_to(to);
                }
            } else if b_ok {
                let to = b.offset(x, z, total);
                if can_enter(b, player, to) {
                    runners[j].move_to(to);
                }
            }
            runners[i] = a;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn exact_overlap_and_wall_use_deterministic_direction() {
        let mut pair = [Runner::default(); 2];
        resolve(&mut pair, |_, _, [x, _]| x <= 0.0);
        assert_eq!(pair[0].pos[0], 0.0);
        assert_eq!(pair[1].pos[0], -1.32);
    }

    #[test]
    fn giants_have_space_without_pushing_flying_or_downed_friends() {
        let mut group = [Runner::default(); 4];
        group[0].motion = Motion(Motion::GIANT);
        group[2].pos[1] = 3.0;
        group[3].motion = Motion(Motion::INACTIVE);
        resolve(&mut group, |_, _, _| true);
        assert_eq!(group[0].pos[0] - group[1].pos[0], 2.05);
        assert_eq!(group[2].pos[0], 0.0);
        assert_eq!(group[3].pos[0], 0.0);
    }
}
