//! Decode track solids once. The removed set remains the same dictionary the
//! workshop, pathfinder and renderer read, even when two matches share a map.
use crate::terrain::SkyboltTerrain;
use godot::prelude::*;
use skybolt_core::crowd::Motion;
use skybolt_core::spatial::{Block, Kind, Query, Removed, Spatial};
use skybolt_core::terrain::Terrain;
use std::rc::Rc;

#[derive(GodotClass)]
#[class(no_init, base=RefCounted)]
pub(crate) struct SkyboltSpatial {
    terrain: Rc<Terrain>,
    spatial: Spatial,
    smashed: VarDictionary,
}

impl Removed for SkyboltSpatial {
    fn contains(&self, id: i64) -> bool {
        self.smashed.contains_key(id)
    }
}

fn block(data: &VarDictionary) -> Result<Block, &'static str> {
    let val = |key| data.get(key).ok_or("missing block field");
    let number = |key| {
        val(key)?
            .try_to_relaxed::<f64>()
            .map_err(|_| "invalid block dimension")
    };
    let kind = val("kind")?
        .try_to::<GString>()
        .map_err(|_| "invalid block kind")?;
    let height = number("h")?;
    Ok(Block {
        id: val("id")?.try_to::<i64>().map_err(|_| "invalid block id")?,
        kind: match kind.to_string().as_str() {
            "mound" => Kind::Mound,
            "cover" => Kind::Cover,
            _ => Kind::Solid,
        },
        x: number("x")?,
        z: number("z")?,
        width: number("w")?,
        depth: number("d")?,
        top: number("y")? + height,
        height,
    })
}

impl SkyboltSpatial {
    pub(crate) fn query(&self) -> Query<'_> {
        Query {
            terrain: &self.terrain,
            spatial: &self.spatial,
            removed: self,
        }
    }
}

/// The track holds this immutable snapshot until a permanent block is added.
#[derive(GodotClass)]
#[class(no_init, base=RefCounted)]
struct SkyboltLayout {
    terrain: Rc<Terrain>,
    spatial: Spatial,
}

#[godot_api]
impl SkyboltLayout {
    #[func]
    fn build(
        ground: Gd<SkyboltTerrain>,
        blocks: Array<VarDictionary>,
        bin_size: f64,
        margin: f64,
        radius: f64,
    ) -> Option<Gd<Self>> {
        let terrain = ground.bind().terrain.clone();
        let Ok(mut spatial) = Spatial::new(bin_size, margin, radius) else {
            godot_error!("Invalid collision grid");
            return None;
        };
        for data in blocks.iter_shared() {
            if let Err(message) = block(&data).and_then(|b| spatial.add(b)) {
                godot_error!("Invalid track block: {message}");
                return None;
            }
        }
        Some(Gd::from_object(Self { terrain, spatial }))
    }

    #[func]
    fn for_match(&self, smashed: VarDictionary) -> Gd<SkyboltSpatial> {
        Gd::from_object(SkyboltSpatial {
            terrain: self.terrain.clone(),
            spatial: self.spatial.clone(),
            smashed,
        })
    }
}

#[godot_api]
impl SkyboltSpatial {
    #[func]
    fn add_block(&mut self, data: VarDictionary) {
        if let Err(message) = block(&data).and_then(|b| self.spatial.add(b)) {
            godot_error!("Invalid track block: {message}");
        }
    }

    #[func]
    fn set_cover(&mut self, blocks: Array<VarDictionary>) {
        match blocks.iter_shared().map(|b| block(&b)).collect() {
            Ok(data) => self.spatial.set_cover(data),
            Err(message) => godot_error!("Invalid field cover: {message}"),
        }
    }

    #[func]
    fn can_enter(&self, y: f64, x: f64, z: f64, motion: u8, player: Vector3, easy: bool) -> bool {
        let body = Motion(motion).body(y, &self.terrain, player.to_array(), easy);
        self.query().can_enter(body, x, z)
    }

    #[func]
    fn slide(
        &self,
        pos: Vector3,
        velocity: Vector2,
        dt: f64,
        motion: u8,
        player: Vector3,
        easy: bool,
    ) -> Vector4 {
        let body = Motion(motion).body(pos.y.into(), &self.terrain, player.to_array(), easy);
        let ([x, z], [vx, vz]) = self
            .query()
            .slide(body, [pos.x, pos.z], velocity.to_array(), dt);
        Vector4::new(x, z, vx, vz)
    }

    #[func]
    fn support(&self, pos: Vector3, floor: f64) -> f64 {
        self.query()
            .support(pos.x.into(), pos.y.into(), pos.z.into(), floor)
    }

    #[func]
    fn hurdle(&self, pos: Vector3, direction: Vector2, ahead: f64) -> bool {
        self.query()
            .hurdle(pos.to_array(), direction.to_array(), ahead)
    }

    #[func]
    fn visible(&self, from: Vector2, to: Vector2, from_y: f64, to_y: f64) -> bool {
        self.query()
            .visible(from.to_array(), to.to_array(), [from_y, to_y])
    }

    #[func]
    fn steer(&self, pos: Vector3, target_x: f64, ignore_low: bool) -> f64 {
        self.query()
            .steer(pos.y.into(), pos.z.into(), target_x, ignore_low)
    }
}
