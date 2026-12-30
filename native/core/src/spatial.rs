//! Collision and visibility against a seeded map. A row is short enough to
//! scan directly. Overlapping rows let a point check use a single lookup.
use std::collections::BTreeMap;
use std::sync::Arc;

use crate::terrain::{Terrain, VOID};

const EPS: f64 = 0.00001;

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Kind {
    Solid,
    Mound,
    Cover,
}

#[derive(Clone, Copy)]
pub struct Block {
    pub id: i64,
    pub kind: Kind,
    pub x: f64,
    pub z: f64,
    pub width: f64,
    pub depth: f64,
    pub top: f64,
    pub height: f64,
}

impl Block {
    fn contains(&self, x: f64, z: f64, radius: f64) -> bool {
        (x - self.x).abs() < self.width * 0.5 + radius
            && (z - self.z).abs() < self.depth * 0.5 + radius
    }

    /// Intersect a sight line with a horizontal footprint. Ignore the first
    /// and last two percent so nearby scenery doesn't hide the endpoints.
    /// Keep Godot Vector2 rounding when testing a grazing corner.
    fn occludes(&self, from: [f32; 2], to: [f32; 2], heights: [f64; 2]) -> bool {
        if self.height < 2.2 && self.kind != Kind::Cover {
            return false;
        }
        let mut start = 0.02_f32;
        let mut end = 0.98_f32;
        for (origin, target, center, size) in [
            (from[0], to[0], self.x as f32, self.width as f32),
            (from[1], to[1], self.z as f32, self.depth as f32),
        ] {
            let low = center - size * 0.5;
            let high = center + size * 0.5;
            let delta = (target - origin) as f64;
            if delta.abs() < EPS {
                if origin < low || origin > high {
                    return false;
                }
                continue;
            }
            let enter = ((low as f64 - origin as f64) / delta) as f32;
            let leave = ((high as f64 - origin as f64) / delta) as f32;
            start = start.max(enter.min(leave));
            end = end.min(enter.max(leave));
            if start > end {
                return false;
            }
        }
        // A flat query ignores elevation. A 3D ray may pass over a mound.
        let y = |t: f32| heights[0] + (heights[1] - heights[0]) * t as f64;
        heights[0].is_nan() || heights[1].is_nan() || y(start).min(y(end)) < self.top
    }
}

#[derive(Clone)]
pub struct Spatial {
    // Replays share the decoded map. Only a late, permanent geometry edit
    // needs a private copy. Mining and temporary cover never clone these rows.
    rows: Arc<BTreeMap<i32, Vec<Block>>>,
    cover: Vec<Block>,
    bin_size: f64,
    margin: f64,
    radius: f64,
}

impl Spatial {
    pub fn new(bin_size: f64, margin: f64, radius: f64) -> Result<Self, &'static str> {
        if !bin_size.is_finite()
            || bin_size <= 0.0
            || !margin.is_finite()
            || !(0.0..=margin).contains(&radius)
        {
            return Err("invalid spatial grid dimensions");
        }
        Ok(Self {
            rows: Arc::default(),
            cover: Vec::new(),
            bin_size,
            margin,
            radius,
        })
    }

    fn bin(&self, z: f64) -> i32 {
        (z / self.bin_size).floor() as i32
    }

    fn row(&self, z: f64) -> &[Block] {
        self.rows.get(&self.bin(z)).map_or(&[], Vec::as_slice)
    }

    pub fn add(&mut self, block: Block) -> Result<(), &'static str> {
        let reach = block.depth * 0.5 + self.margin;
        let first = self.bin(block.z - reach);
        let last = self.bin(block.z + reach);
        // Reject malformed dimensions before allocating an unbounded row range.
        if !block.z.is_finite()
            || !reach.is_finite()
            || !(0..=4096).contains(&last.saturating_sub(first))
        {
            return Err("invalid solid footprint");
        }
        let rows = Arc::make_mut(&mut self.rows);
        for index in first..=last {
            rows.entry(index).or_default().push(block);
        }
        Ok(())
    }

    /// Only a handful of temporary blocks can exist at once. They expire
    /// independently of the seeded geometry and never require a grid rebuild.
    pub fn set_cover(&mut self, blocks: Vec<Block>) {
        self.cover = blocks;
    }
}

#[derive(Clone, Copy)]
pub struct Body {
    pub y: f64,
    pub falling: bool,
    pub zombie: bool,
    /// Maximum absolute x over a gap. Negative forbids crossing, positive
    /// infinity allows free movement and a finite limit bounds the giant.
    pub void_limit: f64,
}

/// Gameplay, the renderer and the map use the same per-round set of removed
/// block IDs. Ask for membership only after a geometric hit.
pub trait Removed {
    fn contains(&self, id: i64) -> bool;
}

pub struct Query<'a> {
    pub terrain: &'a Terrain,
    pub spatial: &'a Spatial,
    pub removed: &'a dyn Removed,
}

impl Query<'_> {
    fn touching(&self, x: f64, z: f64) -> impl Iterator<Item = &Block> {
        self.spatial
            .cover
            .iter()
            .chain(self.spatial.row(z))
            .filter(move |b| b.contains(x, z, self.spatial.radius) && !self.removed.contains(b.id))
    }

    pub fn can_enter(&self, body: Body, x: f64, z: f64) -> bool {
        if body.zombie && self.terrain.is_safe_camp(z) {
            return false;
        }
        let floor = self.terrain.height_at(x, z);
        if floor == VOID {
            return x.abs() <= body.void_limit;
        }
        if body.falling && body.y < floor - 0.2 {
            return false;
        }
        !self.touching(x, z).any(|b| body.y < b.top - 0.02)
    }

    /// Resolve x and then z so a blocked axis still allows sliding. Round
    /// the first accepted step to the runner's stored Vector3 precision.
    pub fn slide(
        &self,
        body: Body,
        mut pos: [f32; 2],
        mut velocity: [f32; 2],
        dt: f64,
    ) -> ([f32; 2], [f32; 2]) {
        for axis in 0..2 {
            let delta = velocity[axis] as f64 * dt;
            if delta.abs() <= EPS {
                continue;
            }
            let mut next = pos.map(f64::from);
            next[axis] += delta;
            if self.can_enter(body, next[0], next[1]) {
                pos[axis] = next[axis] as f32;
            } else {
                velocity[axis] = 0.0;
            }
        }
        (pos, velocity)
    }

    pub fn support(&self, x: f64, y: f64, z: f64, floor: f64) -> f64 {
        self.touching(x, z)
            .filter(|b| y >= b.top - 0.02)
            .map(|b| b.top)
            .fold(floor, f64::max)
    }

    pub fn hurdle(&self, pos: [f32; 3], direction: [f32; 2], ahead: f64) -> bool {
        let y = pos[1] as f64;
        [ahead, (ahead - 2.0).max(0.7), 0.7].into_iter().any(|d| {
            let x = pos[0] + direction[0] * d as f32;
            let z = pos[2] + direction[1] * d as f32;
            self.touching(x as f64, z as f64).any(|b| {
                let climb = if b.kind == Kind::Mound {
                    b.top - y
                } else {
                    b.height
                };
                climb <= 2.0 && y < b.top
            })
        })
    }

    pub fn visible(&self, from: [f32; 2], to: [f32; 2], heights: [f64; 2]) -> bool {
        let a = self.spatial.bin(from[1] as f64);
        let b = self.spatial.bin(to[1] as f64);
        let rows = self.spatial.rows.range(a.min(b)..=a.max(b));
        !self
            .spatial
            .cover
            .iter()
            .chain(rows.flat_map(|(_, row)| row))
            .any(|block| block.occludes(from, to, heights) && !self.removed.contains(block.id))
    }

    /// Zombie Run racers probe two distances and choose the nearer clear
    /// side. Preserve generation order for overlapping obstructions.
    pub fn steer(&self, y: f64, z: f64, desired_x: f64, ignore_low: bool) -> f64 {
        let mut target = desired_x.clamp(-12.0, 12.0);
        for distance in [4.0, 9.5] {
            let probe = z - distance;
            for b in self.spatial.row(probe) {
                let half = b.width * 0.5 + 0.95;
                if (ignore_low && b.height <= 1.9)
                    || y >= b.top - 0.1
                    || (target - b.x).abs() >= half
                    || (z - b.z).abs() >= 11.5
                    || self.removed.contains(b.id)
                {
                    continue;
                }
                let left = (b.x - b.width * 0.5 - 1.35).clamp(-12.0, 12.0);
                let right = (b.x + b.width * 0.5 + 1.35).clamp(-12.0, 12.0);
                let clear =
                    |x: f64| (x - b.x).abs() >= half && self.terrain.height_at(x, probe) > VOID;
                let right_ok = clear(right);
                if clear(left) && (!right_ok || (left - target).abs() <= (right - target).abs()) {
                    target = left;
                } else if right_ok {
                    target = right;
                }
            }
        }
        target
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const WALL: Block = Block {
        id: 9,
        kind: Kind::Solid,
        x: 0.0,
        z: -8.0,
        width: 2.0,
        depth: 2.0,
        top: 3.0,
        height: 3.0,
    };
    const RUNNER: Body = Body {
        y: 0.0,
        falling: false,
        zombie: false,
        void_limit: -1.0,
    };

    impl Removed for Option<i64> {
        fn contains(&self, id: i64) -> bool {
            *self == Some(id)
        }
    }

    fn flat() -> Terrain {
        Terrain::islands(&[0.0; 3], 260.0, 38.0).unwrap()
    }

    #[test]
    fn slide_along_wall_and_step_onto_its_top() {
        let mut spatial = Spatial::new(8.0, 0.5, 0.41).unwrap();
        spatial.add(WALL).unwrap();
        let q = Query {
            terrain: &flat(),
            spatial: &spatial,
            removed: &None,
        };
        // The wall crosses a negative row boundary.
        let (position, velocity) = q.slide(RUNNER, [-1.5, -8.1], [12.0, 12.0], 1.0 / 60.0);
        assert_eq!(velocity, [0.0, 12.0]);
        assert_eq!(position[0], -1.5);
        assert!(position[1] > -8.0);
        assert!(!q.can_enter(RUNNER, 0.0, -7.9));
        let high = Body { y: 2.98, ..RUNNER };
        assert!(q.can_enter(high, 0.0, -7.9));
        assert_eq!(q.support(0.0, high.y, -7.9, 0.0), WALL.top);
        assert_eq!(q.support(0.0, high.y - 0.00001, -7.9, 0.0), 0.0);
    }

    #[test]
    fn sight_lines_include_grazing_corners_and_allow_shots_over_the_top() {
        let flat_ray = [f64::NAN; 2];
        assert!(WALL.occludes([-3.0, -7.0], [3.0, -7.0], flat_ray));
        assert!(WALL.occludes([-3.0, -7.0], [3.0, -7.0], [9.0, f64::NAN]));
        assert!(!WALL.occludes([-3.0, -6.99], [3.0, -6.99], flat_ray));
        assert!(!WALL.occludes([0.0, -5.0], [0.0, -11.0], [3.0, 3.0]));
        assert!(WALL.occludes([0.0, -5.0], [0.0, -11.0], [3.0, 2.9]));
        assert!(!WALL.occludes([-100.0, -8.0], [-0.5, -8.0], flat_ray));
        let hedge = Block {
            top: 1.65,
            height: 1.65,
            ..WALL
        };
        let cover = Block {
            kind: Kind::Cover,
            ..hedge
        };
        assert!(!hedge.occludes([-3.0, -8.0], [3.0, -8.0], flat_ray));
        assert!(cover.occludes([-3.0, -8.0], [3.0, -8.0], flat_ray));
    }

    #[test]
    fn mound_steps_and_bot_steering_respect_broken_solids() {
        let mut spatial = Spatial::new(8.0, 0.5, 0.41).unwrap();
        spatial
            .add(Block {
                kind: Kind::Mound,
                ..WALL
            })
            .unwrap();
        let q = Query {
            terrain: &flat(),
            spatial: &spatial,
            removed: &None,
        };
        assert!(!q.hurdle([0.0, 0.0, -4.0], [0.0, -1.0], 4.0));
        assert!(q.hurdle([0.0, 1.0, -4.0], [0.0, -1.0], 4.0));
        assert_eq!(q.steer(0.0, -4.0, 0.0, false), -2.35);
        let cleared = Query {
            removed: &Some(WALL.id),
            ..q
        };
        assert!(cleared.can_enter(RUNNER, 0.0, -8.0));
        assert_eq!(cleared.steer(0.0, -4.0, 0.0, false), 0.0);
        assert!(cleared.visible([0.0, -5.0], [0.0, -11.0], [0.0; 2]));
    }
}
