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
            && (self.has(Self::AIR) || terrain.era(player[2].into()) == 2)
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

type Cell = (i32, i32);
type Grid = std::collections::HashMap<Cell, Vec<usize>>;
// Sparse replay benchmarks put the crossover between 256 and 512 runners.
const GRID_THRESHOLD: usize = 320;

fn resolve(runners: &mut [Runner], can_enter: impl Fn(Runner, [f32; 3], [f64; 2]) -> bool) {
    // A normal squad has 8 or 13 members. Keep that path allocation-free.
    if runners.len() <= GRID_THRESHOLD {
        scan(runners, can_enter);
    } else {
        indexed(runners, can_enter);
    }
}

fn scan(runners: &mut [Runner], can_enter: impl Fn(Runner, [f32; 3], [f64; 2]) -> bool) {
    for i in 0..runners.len() {
        let mut a = runners[i];
        if a.motion.has(Motion::INACTIVE) {
            continue;
        }
        for j in i + 1..runners.len() {
            contact(runners, &mut a, i, j, &can_enter);
        }
    }
}

// Four metres exceeds even the giant's contact radius. A runner can only
// touch members of its own cell and the eight immediately adjacent cells.
fn cell(runner: Runner) -> Cell {
    let index = |v: f32| (v * 0.25).floor() as i32;
    (index(runner.pos[0]), index(runner.pos[2]))
}

fn indexed(runners: &mut [Runner], can_enter: impl Fn(Runner, [f32; 3], [f64; 2]) -> bool) {
    let mut grid = Grid::with_capacity(runners.len());
    let mut active = 0;
    for (i, &runner) in runners.iter().enumerate() {
        if !runner.motion.has(Motion::INACTIVE) {
            grid.entry(cell(runner)).or_default().push(i);
            active += 1;
        }
    }

    // At spawn a whole squad can occupy a few squares. Updating a crowded
    // bucket after each push then costs more than visiting pairs directly.
    if active > 8 * grid.len() {
        return scan(runners, can_enter);
    }

    let mut nearby = Vec::new();
    for i in 0..runners.len() {
        let mut a = runners[i];
        if a.motion.has(Motion::INACTIVE) {
            continue;
        }
        let mut next = i + 1;
        while next < runners.len() {
            let (x, z) = cell(a);
            nearby.clear();
            for col in x.saturating_sub(1)..=x.saturating_add(1) {
                for row in z.saturating_sub(1)..=z.saturating_add(1) {
                    if let Some(bucket) = grid.get(&(col, row)) {
                        nearby.extend(bucket.iter().copied().filter(|&j| j >= next));
                    }
                }
            }

            // In a dense pile, a single forward scan is cheaper than sorting
            // and rebuilding candidate lists for repeated sideways pushes.
            let dense = nearby.len() > (runners.len() - next) / 2;
            if dense {
                nearby.clear();
                nearby.extend(next..runners.len());
            } else {
                nearby.sort_unstable();
            }
            next = runners.len();
            for &j in &nearby {
                let before = runners[j];
                if !contact(runners, &mut a, i, j, &can_enter) {
                    continue;
                }
                let old = cell(before);
                let new = cell(runners[j]);
                // A pushed neighbour may affect every later pass. Runner i
                // itself will never be a candidate again, so needs no update.
                if old != new {
                    grid.entry(old).or_default().retain(|&id| id != j);
                    grid.entry(new).or_default().push(j);
                }
                if !dense && cell(a) != (x, z) {
                    // Resume at the next roster index from the new location.
                    next = j + 1;
                    break;
                }
            }
        }
    }
}

#[inline(always)]
fn contact(
    runners: &mut [Runner],
    a: &mut Runner,
    i: usize,
    j: usize,
    can_enter: &impl Fn(Runner, [f32; 3], [f64; 2]) -> bool,
) -> bool {
    let b = runners[j];
    if b.motion.has(Motion::INACTIVE) || (a.pos[1] as f64 - b.pos[1] as f64).abs() >= 2.15 {
        return false;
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
        return false;
    }
    let distance = (dx * dx + dz * dz).sqrt();
    if f64::from(distance) >= min {
        return false;
    }
    let (x, z) = if f64::from(distance) > 0.001 {
        (f64::from(dx / distance), f64::from(dz / distance))
    } else {
        (if (i + j) % 2 == 0 { 1.0 } else { -1.0 }, 0.0)
    };
    let total = min - f64::from(distance);
    let player = runners[0].pos;
    let left = a.offset(x, z, -0.5 * total);
    let right = b.offset(x, z, 0.5 * total);
    let a_ok = can_enter(*a, player, left);
    let b_ok = can_enter(b, player, right);
    if a_ok && b_ok {
        a.move_to(left);
        runners[j].move_to(right);
    } else if a_ok {
        let to = a.offset(x, z, -total);
        if can_enter(*a, player, to) {
            a.move_to(to);
        }
    } else if b_ok {
        let to = b.offset(x, z, total);
        if can_enter(b, player, to) {
            runners[j].move_to(to);
        }
    }
    runners[i] = *a;
    true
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

    #[test]
    fn one_millimetre_along_z_keeps_its_direction() {
        let mut pair = [Runner::default(); 2];
        // 0.001_f32 is just greater than the double-precision threshold.
        pair[1].pos[2] = 0.001;
        resolve(&mut pair, |_, _, _| true);
        assert_eq!(pair[0].pos[0], 0.0);
        assert!(pair[0].pos[2] < -0.65 && pair[1].pos[2] > 0.65);
    }

    fn assert_same(mut group: Vec<Runner>, clear: impl Fn(Runner, [f32; 3], [f64; 2]) -> bool) {
        let mut reference = group.clone();
        scan(&mut reference, &clear);
        indexed(&mut group, &clear);
        for (i, (actual, expected)) in group.iter().zip(reference).enumerate() {
            assert_eq!(actual.pos, expected.pos, "runner {i}");
        }
    }

    #[test]
    fn earlier_contacts_move_both_runners_into_later_cells() {
        // A wall forces the giant right, twice, into range of the last
        // neighbour. A second cluster checks updates to pushed neighbours.
        let mut group = vec![Runner::default(); GRID_THRESHOLD + 1];
        for (i, runner) in group.iter_mut().enumerate() {
            runner.motion = Motion(Motion::GIANT);
            runner.pos[0] = i as f32 * 15.0;
        }
        for (r, x) in group
            .iter_mut()
            .zip([3.99, 3.98, 5.99, 8.01, -4.03, 0.01, -4.01])
        {
            r.pos[0] = x;
        }
        assert_same(group, |_, _, [x, _]| {
            x >= -4.03 && !(1.0..3.98).contains(&x)
        });
    }

    #[test]
    fn indexed_and_linear_passes_agree_across_layouts() {
        let mut seed = 1248_u32;
        let mut random = || {
            seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
            (seed >> 8) as f32 / 16777216.0 - 0.5
        };
        for extent in [0.0, 0.5, 8.0, 28.0, 128.0, 4096.0] {
            for _ in 0..8 {
                let mut group = vec![Runner::default(); GRID_THRESHOLD + 48];
                for runner in &mut group {
                    runner.pos = [random() * extent, random() * 4.5, random() * extent];
                    runner.motion = Motion(if random() < -0.4 {
                        Motion::INACTIVE
                    } else if random() > 0.3 {
                        Motion::GIANT
                    } else {
                        0
                    });
                }
                assert_same(group, |_, player, [x, z]| {
                    x <= f64::from(player[0]) + 3.0 && z > -12.0
                });
            }
        }
    }
}
