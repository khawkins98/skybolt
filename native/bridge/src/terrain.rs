//! A Track builds the terrain once, then shares it with its matches. Movement
//! kernels can sample the same ground without a callback through GDScript.
use godot::prelude::*;
use skybolt_core::terrain::{Brook, Terrain};
use std::rc::Rc;

#[derive(GodotClass)]
#[class(no_init, base=RefCounted)]
pub(crate) struct SkyboltTerrain {
    pub(crate) terrain: Rc<Terrain>,
}

impl SkyboltTerrain {
    fn build(terrain: Result<Terrain, &'static str>) -> Option<Gd<Self>> {
        match terrain {
            Ok(data) => Some(Gd::from_object(Self {
                terrain: Rc::new(data),
            })),
            Err(message) => {
                godot_error!("Invalid terrain: {message}");
                None
            }
        }
    }
}

#[godot_api]
impl SkyboltTerrain {
    #[func]
    fn islands(heights: PackedFloat32Array, base_z: f64, side_lane: f64) -> Option<Gd<Self>> {
        Self::build(Terrain::islands(heights.as_slice(), base_z, side_lane))
    }

    #[func]
    fn race(heights: PackedFloat32Array, spacing: f64) -> Option<Gd<Self>> {
        Self::build(Terrain::race(heights.as_slice(), spacing))
    }

    #[func]
    fn valley(
        heights: PackedFloat32Array,
        spacing: f64,
        variant: i64,
        camps: PackedInt32Array,
        wet: PackedByteArray,
        dimensions: VarDictionary,
    ) -> Option<Gd<Self>> {
        let read = |key: &str| {
            dimensions
                .get(key)
                .and_then(|v| v.try_to::<f64>().ok())
                .filter(|value| value.is_finite() && *value > 0.0)
                .ok_or("Missing or invalid valley dimensions")
        };
        let build = || {
            let brook = Brook {
                depth: read("depth")?,
                half_width: read("half_width")?,
                pool_x: read("pool_x")?,
                pool_radius: read("pool_radius")?,
                culvert_x: read("culvert_x")?,
                hump: read("hump")?,
            };
            Terrain::valley(
                heights.as_slice(),
                spacing,
                read("roam_half_width")?,
                variant,
                camps.as_slice(),
                wet.as_slice(),
                brook,
            )
        };
        Self::build(build())
    }

    /// The caller adds the visible platform only after collision accepts it.
    #[func]
    fn add_platform(&mut self, x: f64, y: f64, z: f64, width: f64, depth: f64) -> bool {
        let Some(course) = Rc::get_mut(&mut self.terrain) else {
            return false;
        };
        course.add_platform(x, y, z, width, depth).is_ok()
    }

    #[func]
    fn height_at(&self, x: f64, z: f64) -> f64 {
        self.terrain.height_at(x, z)
    }

    #[func]
    fn base_height_at(&self, x: f64, z: f64) -> f64 {
        self.terrain.base_height_at(x, z)
    }

    #[func]
    fn zone_index(&self, z: f64) -> i64 {
        self.terrain.zone_index(z) as i64
    }

    #[func]
    fn tier(&self, z: f64) -> i32 {
        self.terrain.tier(z)
    }

    #[func]
    fn era(&self, z: f64) -> i32 {
        self.terrain.era(z)
    }

    #[func]
    fn camp_index(&self, z: f64) -> i64 {
        self.terrain.camp_index(z).map_or(-1, |i| i as i64)
    }

    #[func]
    fn is_safe_camp(&self, z: f64) -> bool {
        self.terrain.is_safe_camp(z)
    }

    #[func]
    fn road_x(&self, z: f64) -> f64 {
        self.terrain.road_x(z)
    }

    #[func]
    fn trail_side(&self, zone: i64) -> f64 {
        self.terrain.trail_side(zone as usize)
    }

    #[func]
    fn brook_z(&self, zone: i64, x: f64) -> f64 {
        self.terrain.brook_z(zone as usize, x)
    }

    #[func]
    fn brook_half(&self, x: f64) -> f64 {
        self.terrain.brook_half(x)
    }

    #[func]
    fn brook_offset(&self, x: f64, z: f64) -> f64 {
        self.terrain.brook_offset(x, z)
    }

    #[func]
    fn brook_bridges(&self, zone: i64) -> VarArray {
        let mut spans = VarArray::new();
        for &(centre, half_width) in self.terrain.brook_bridges(zone as usize) {
            spans.push(&varray![centre, half_width].to_variant());
        }
        spans
    }
}
