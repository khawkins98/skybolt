//! Shared ground for the renderer, runners and bot probes. The world generator
//! chooses a seeded elevation profile once. Queries allocate nothing and keep
//! the original double-precision boundaries, including the edges of platforms.
use crate::Mode;

pub const VOID: f64 = -100.0;
const SECTIONS: usize = 5; // Elevation intervals between consecutive gates.

pub struct Terrain(Shape);

enum Shape {
    Islands {
        heights: [f32; 3],
        base_z: f64,
        side_lane: f64,
    },
    Race {
        course: ElevationProfile,
        platforms: Vec<Vec<Platform>>,
    },
    Valley {
        course: ElevationProfile,
        width: f64,
        brook: Brook,
        districts: Vec<District>,
    },
}

struct ElevationProfile {
    heights: Vec<f32>,
    length: f64,
    spacing: f64,
    section: f64,
    districts: usize,
}

impl ElevationProfile {
    fn new(heights: &[f32], spacing: f64) -> Result<Self, &'static str> {
        if heights.len() <= SECTIONS
            || !(heights.len() - 1).is_multiple_of(SECTIONS)
            || !spacing.is_finite()
            || spacing <= 0.0
        {
            return Err("Expected five elevation intervals per district");
        }
        let districts = (heights.len() - 1) / SECTIONS;
        Ok(Self {
            heights: heights.to_vec(),
            length: spacing * districts as f64,
            spacing,
            section: spacing / SECTIONS as f64,
            districts,
        })
    }

    fn zone(&self, z: f64) -> usize {
        ((-z / self.spacing) as usize).min(self.districts - 1)
    }

    fn height(&self, z: f64) -> f64 {
        if z >= 0.0 || z <= -self.length {
            return 0.0;
        }
        let index = -z / self.section;
        let i = (index as usize).min(self.heights.len() - 2);
        lerp(self.heights[i], self.heights[i + 1], index - i as f64)
    }
}

fn lerp(low: f32, high: f32, t: f64) -> f64 {
    low as f64 + (high as f64 - low as f64) * t
}

fn smooth(t: f64) -> f64 {
    let t = t.clamp(0.0, 1.0);
    t * t * (3.0 - 2.0 * t)
}

#[derive(Clone, Copy)]
struct Platform {
    x: f64,
    y: f64,
    z: f64,
    half_w: f64,
    half_d: f64,
}

pub struct Brook {
    pub depth: f64,
    pub half_width: f64,
    pub pool_x: f64,
    pub pool_radius: f64,
    pub culvert_x: f64,
    pub hump: f64,
}

impl Brook {
    fn half_at(&self, x: f64) -> f64 {
        let past = x.abs() - self.pool_x;
        let pool = (self.pool_radius * self.pool_radius - past * past)
            .max(0.0)
            .sqrt();
        pool.max(if past < 0.0 { self.half_width } else { 0.0 })
    }

    fn offset(&self, district: &District, x: f64, z: f64) -> f64 {
        // Each dungeon brook runs into a culvert beneath the Treasure Wing.
        if !district.wet
            || x.abs() >= self.pool_x + self.pool_radius
            || (district.camp.is_none() && x * district.side > self.culvert_x)
        {
            return 0.0;
        }
        let away = (z - district.brook_z(x)).abs();
        if away >= self.pool_radius.max(self.half_width) + 0.9 {
            return 0.0;
        }
        let half = self.half_at(x);
        if away >= half + 0.9 {
            return 0.0;
        }
        for &(centre, width) in &district.bridges {
            if (x - centre).abs() <= width {
                let t = away / (half + 0.9);
                return self.hump * (1.0 - t * t);
            }
        }
        -self.depth * half.min(1.0) * (1.0 - smooth(away - (half - 0.5)))
    }
}

struct District {
    start_z: f64,
    camp: Option<usize>,
    stage: usize,
    wet: bool,
    side: f64,
    phase: f64,
    bridges: Vec<(f64, f64)>,
}

impl District {
    fn brook_z(&self, x: f64) -> f64 {
        let local = if self.camp.is_some() {
            79.5 + 0.25 * x + 0.7 * (x * 0.3 + 1.0).sin()
        } else {
            90.8 + 0.6 * (x * 0.32 + self.phase).sin()
        };
        self.start_z - local
    }

    fn road_x(&self, z: f64, spacing: f64) -> f64 {
        if self.camp.is_some() {
            return 0.0;
        }
        let local = (-z).rem_euclid(spacing);
        let bend = smooth(local.min(spacing - local) / 22.0);
        (z * 0.042).sin() * 2.8 * bend
    }
}

impl Terrain {
    pub fn islands(heights: &[f32], base_z: f64, side_lane: f64) -> Result<Self, &'static str> {
        Ok(Self(Shape::Islands {
            heights: heights.try_into().map_err(|_| "Expected three islands")?,
            base_z,
            side_lane,
        }))
    }

    pub fn race(heights: &[f32], spacing: f64) -> Result<Self, &'static str> {
        let course = ElevationProfile::new(heights, spacing)?;
        let platforms = vec![vec![]; course.districts];
        Ok(Self(Shape::Race { course, platforms }))
    }

    pub fn valley(
        heights: &[f32],
        spacing: f64,
        width: f64,
        variant: i64,
        camps: &[i32],
        wet: &[u8],
        brook: Brook,
    ) -> Result<Self, &'static str> {
        let course = ElevationProfile::new(heights, spacing)?;
        if wet.len() != course.districts || camps.iter().any(|&i| i as usize >= course.districts) {
            return Err("Camps and brooks must match the elevation profile");
        }
        let mut districts = Vec::with_capacity(course.districts);
        let mut stage = 0;
        for (i, &water) in wet.iter().enumerate() {
            let camp = camps.iter().position(|&id| id as usize == i);
            if let Some(index) = camp {
                stage = index;
            }
            let mut district = District {
                start_z: -(i as f64) * spacing,
                camp,
                stage,
                wet: water != 0,
                side: if (variant & 1) == (i as i64 & 1) {
                    1.0
                } else {
                    -1.0
                },
                phase: (variant % 7) as f64,
                bridges: vec![],
            };
            // Both the mesh builder and the walkable water surface use these spans.
            let road = district.road_x(district.brook_z(0.0), spacing);
            district.bridges = if district.camp.is_some() {
                vec![(road, 3.8), (13.0, 1.9)]
            } else {
                vec![(road, 5.7)]
            };
            districts.push(district);
        }
        Ok(Self(Shape::Valley {
            course,
            width,
            brook,
            districts,
        }))
    }

    pub fn mode(&self) -> Mode {
        match self.0 {
            Shape::Islands { .. } => Mode::Flag,
            Shape::Race { .. } => Mode::Run,
            Shape::Valley { .. } => Mode::Adventure,
        }
    }

    /// Blocks are added during generation, before placing loot on top of them.
    pub fn add_platform(
        &mut self,
        x: f64,
        y: f64,
        z: f64,
        width: f64,
        depth: f64,
    ) -> Result<(), &'static str> {
        let Shape::Race { course, platforms } = &mut self.0 else {
            return Err("Sky platforms require a race course");
        };
        if !width.is_finite() || !depth.is_finite() || width <= 0.0 || depth <= 0.0 {
            return Err("Sky platforms need positive dimensions");
        }
        let block = Platform {
            x,
            y,
            z,
            half_w: width * 0.5,
            half_d: depth * 0.5,
        };
        let first = course.zone(z + block.half_d);
        let last = course.zone(z - block.half_d);
        for bucket in platforms.iter_mut().take(last + 1).skip(first) {
            bucket.push(block);
        }
        Ok(())
    }

    pub fn zone_index(&self, z: f64) -> usize {
        match &self.0 {
            Shape::Islands { .. } => {
                if z > 85.0 {
                    0
                } else if z < -85.0 {
                    2
                } else {
                    1
                }
            }
            Shape::Valley { course, .. } | Shape::Race { course, .. } => course.zone(z),
        }
    }

    /// Adventure changes enemies at camps, even if districts move between stages.
    /// The race introduces stronger zombies before the giant changes appearance.
    pub fn tier(&self, z: f64) -> i32 {
        let zone = self.zone_index(z);
        match &self.0 {
            Shape::Valley { districts, .. } => match districts[zone].stage {
                0 => 0,
                1 => 2,
                _ => 3,
            },
            Shape::Race { .. } => match zone {
                0..=3 => 0,
                4..=8 => 1,
                9..=13 => 2,
                _ => 3,
            },
            Shape::Islands { .. } => 0,
        }
    }

    pub fn era(&self, z: f64) -> i32 {
        (self.tier(z) - 1).max(0)
    }

    pub fn height_at(&self, x: f64, z: f64) -> f64 {
        let floor = self.base_height_at(x, z);
        if z < 0.0 && floor > VOID {
            return floor + self.brook_offset(x, z);
        }
        floor
    }

    pub fn brook_offset(&self, x: f64, z: f64) -> f64 {
        match &self.0 {
            Shape::Valley {
                course,
                districts,
                brook,
                ..
            } => brook.offset(&districts[course.zone(z)], x, z),
            _ => 0.0,
        }
    }

    pub fn base_height_at(&self, x: f64, z: f64) -> f64 {
        let ax = x.abs();
        match &self.0 {
            Shape::Islands {
                heights,
                base_z,
                side_lane,
            } => {
                let az = z.abs();
                let home = heights[if z > 0.0 { 0 } else { 2 }];
                if ax > 54.0 || az > base_z + 16.0 {
                    VOID
                } else if az >= 110.0 {
                    home.into()
                } else if az <= 60.0 {
                    heights[1].into()
                } else if ax > 6.0 && (ax - side_lane).abs() > 4.5 {
                    VOID
                } else {
                    lerp(heights[1], home, (az - 60.0) / 50.0)
                }
            }
            Shape::Race { course, platforms } => {
                if z > 10.0 || z < -course.length - 15.0 || ax > 42.0 {
                    return VOID;
                }
                let local = (-z).rem_euclid(course.spacing);
                if ax > 14.0 && !(course.section..=course.spacing - course.section).contains(&local)
                {
                    return platforms[course.zone(z)]
                        .iter()
                        .find(|p| (x - p.x).abs() <= p.half_w && (z - p.z).abs() <= p.half_d)
                        .map_or(VOID, |p| p.y);
                }
                course.height(z)
            }
            Shape::Valley { course, width, .. } => {
                if ax > *width || z > 10.0 || z < -course.length - 15.0 {
                    VOID
                } else {
                    course.height(z)
                }
            }
        }
    }

    pub fn camp_index(&self, z: f64) -> Option<usize> {
        match &self.0 {
            Shape::Valley {
                course, districts, ..
            } => districts[course.zone(z)].camp,
            _ => None,
        }
    }

    pub fn is_safe_camp(&self, z: f64) -> bool {
        let Shape::Valley {
            course, districts, ..
        } = &self.0
        else {
            return false;
        };
        let district = &districts[course.zone(z)];
        district.camp.is_some() && z <= 10.0 && z >= district.start_z - course.spacing + 10.0
    }

    pub fn road_x(&self, z: f64) -> f64 {
        match &self.0 {
            Shape::Valley {
                course, districts, ..
            } if z < 0.0 && z > -course.length => {
                districts[course.zone(z)].road_x(z, course.spacing)
            }
            _ => 0.0,
        }
    }

    fn district(&self, zone: usize) -> Option<&District> {
        match &self.0 {
            Shape::Valley { districts, .. } => districts.get(zone),
            _ => None,
        }
    }

    pub fn trail_side(&self, zone: usize) -> f64 {
        self.district(zone).map_or(0.0, |d| d.side)
    }

    pub fn brook_z(&self, zone: usize, x: f64) -> f64 {
        self.district(zone).map_or(0.0, |d| d.brook_z(x))
    }

    pub fn brook_half(&self, x: f64) -> f64 {
        match &self.0 {
            Shape::Valley { brook, .. } => brook.half_at(x),
            _ => 0.0,
        }
    }

    pub fn brook_bridges(&self, zone: usize) -> &[(f64, f64)] {
        self.district(zone).map_or(&[], |d| d.bridges.as_slice())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn water() -> Brook {
        Brook {
            depth: 0.5,
            half_width: 2.1,
            pool_x: 31.0,
            pool_radius: 4.4,
            culvert_x: 17.4,
            hump: 0.36,
        }
    }

    #[test]
    fn course_setup_rejects_misaligned_profiles() {
        assert!(Terrain::islands(&[0.0; 2], 260.0, 38.0).is_err());
        assert!(Terrain::race(&[], 200.0).is_err());
        assert!(Terrain::race(&[0.0; 5], 200.0).is_err());
        assert!(Terrain::race(&[0.0; 6], 0.0).is_err());
        assert!(Terrain::valley(&[0.0; 6], 200.0, 128.0, 1, &[1], &[1], water()).is_err());
        assert!(Terrain::valley(&[0.0; 6], 200.0, 128.0, 1, &[0], &[], water()).is_err());
    }

    #[test]
    fn flag_bridges_slope_towards_each_home_and_have_hard_edges() {
        let map = Terrain::islands(&[0.0, 6.0, -2.0], 260.0, 38.0).unwrap();
        assert_eq!(map.mode(), Mode::Flag);
        for x in [-42.5, -33.5, -6.0, 6.0, 33.5, 42.5] {
            assert_eq!(map.height_at(x, 85.0), 3.0);
            assert_eq!(map.height_at(x, -85.0), 2.0);
        }
        for x in [-42.51, -33.49, -6.01, 6.01, 33.49, 42.51] {
            assert_eq!(map.height_at(x, 85.0), VOID);
            assert_eq!(map.height_at(x, -60.0), 6.0);
        }
        assert_eq!(map.height_at(54.0, 276.0), 0.0);
        assert_eq!(map.height_at(54.0, 276.01), VOID);
    }

    #[test]
    fn race_platform_straddles_gate_without_filling_neighbouring_gaps() {
        let mut map = Terrain::race(&[0., 4., 0., 0., 0., 0., 0., 0., 0., 0., 0.], 200.).unwrap();
        assert_eq!(map.mode(), Mode::Run);
        assert_eq!(map.height_at(14.0, -20.0), 2.0);
        assert_eq!(map.height_at(14.1, -20.0), VOID);
        assert_eq!(map.height_at(42.0, -40.0), 4.0);
        assert!(map.add_platform(20.0, 3.5, -200.0, 6.0, -4.0).is_err());
        map.add_platform(20.0, 3.5, -200.0, 6.0, 4.0).unwrap();
        for z in [-202.0, -200.0, -198.0] {
            assert_eq!(map.height_at(23.0, z), 3.5);
            assert_eq!(map.height_at(23.01, z), VOID);
        }
        assert_eq!(map.height_at(20.0, -197.99), VOID);
        assert_eq!(map.height_at(0.0, -415.0), 0.0);
        assert_eq!(map.height_at(0.0, -415.1), VOID);
    }

    #[test]
    fn adventure_dimensions_follow_the_authored_camps() {
        for (camps, start, end) in [([0, 3, 6], -600., -1200.), ([0, 4, 7], -800., -1400.)] {
            let map = Terrain::valley(&[0.; 51], 200., 128., 1, &camps, &[0; 10], water()).unwrap();
            let positions = [start + 0.1, start, end + 0.1, end, -1900.];
            assert_eq!(positions.map(|z| map.era(z)), [0, 1, 1, 2, 2]);
            assert_eq!(positions.map(|z| map.tier(z)), [0, 2, 2, 3, 3]);
        }
    }

    #[test]
    fn race_dimensions_change_on_the_right_district() {
        let map = Terrain::race(&[0.; 91], 200.).unwrap();
        assert_eq!(
            [3, 4, 8, 9, 13, 14].map(|d| map.tier(-200. * f64::from(d))),
            [0, 1, 1, 2, 2, 3]
        );
    }

    #[test]
    fn camp_safety_stops_ten_metres_before_the_exit() {
        let map =
            Terrain::valley(&[0.0; 16], 200.0, 128.0, 1, &[0, 2], &[1, 1, 0], water()).unwrap();
        assert_eq!(map.mode(), Mode::Adventure);
        assert_eq!(map.camp_index(-400.0), Some(1));
        assert!(map.is_safe_camp(10.0));
        assert!(!map.is_safe_camp(10.01));
        assert!(map.is_safe_camp(-190.0));
        assert!(!map.is_safe_camp(-190.01));
        assert!(!map.is_safe_camp(-399.99));
        assert!(map.is_safe_camp(-400.0));
        assert!(map.is_safe_camp(-590.0));
        assert!(!map.is_safe_camp(-590.01));
        assert_eq!(map.height_at(128.0, -45.0), 0.0);
        assert_eq!(map.height_at(128.01, -45.0), VOID);
    }

    #[test]
    fn water_matches_the_visible_bridges_and_respects_the_mirrored_culvert() {
        for seed in [1, 2] {
            let map =
                Terrain::valley(&[0.0; 16], 200.0, 128.0, seed, &[0], &[1, 1, 0], water()).unwrap();
            assert_eq!(map.brook_bridges(0), &[(0.0, 3.8), (13.0, 1.9)]);
            for i in [0, 1] {
                for &(x, _) in map.brook_bridges(i) {
                    let z = map.brook_z(i, x);
                    assert_eq!(map.base_height_at(x, z), 0.0);
                    assert_eq!(map.height_at(x, z), 0.36);
                }
            }
            let side = if seed == 1 { 1.0 } else { -1.0 };
            assert_eq!(map.trail_side(1), side);
            let across = |i, x| map.height_at(x, map.brook_z(i, x));
            assert_eq!(across(1, side * 17.4), -0.5);
            assert_eq!(across(1, side * 17.41), 0.0);
            assert_eq!(across(1, -side * 31.0), -0.5);
            assert_eq!(across(2, 0.0), 0.0);
        }
    }
}
