use godot::prelude::*;
use skybolt_core::halls::Halls;
use skybolt_core::progress::{Course, Encounter, Event, Progress};
use skybolt_core::scenario::Scenario;

/// Immutable choice, shared by the launch controller and its match.
#[derive(GodotClass)]
#[class(no_init, base=RefCounted)]
struct SkyboltRules {
    scenario: Scenario,
}

#[godot_api]
impl SkyboltRules {
    #[func]
    fn choose(id: GString, roam: bool) -> Option<Gd<Self>> {
        let scenario = Scenario::select(&id.to_string(), roam)?;
        Some(Gd::from_object(Self { scenario }))
    }

    #[func]
    fn mode(&self) -> GString {
        self.scenario.mode().id().into()
    }

    #[func]
    fn free_roam(&self) -> bool {
        matches!(self.scenario, Scenario::Explore(_))
    }

    #[func]
    fn boss_rush(&self) -> bool {
        self.scenario == Scenario::BossBattle
    }

    #[func]
    fn score(
        &self,
        route: i64,
        coins: i64,
        tags: i64,
        captures: i64,
        caught: i64,
    ) -> VarDictionary {
        let payout = self.scenario.score(route, coins, tags, captures, caught);
        vdict! {
            "coins" => payout.coins,
            "tokens" => payout.tokens,
            "xp" => payout.xp,
            "record_key" => payout.record_key.unwrap_or_default(),
        }
    }

    #[func]
    fn roster(&self, seed: i64, base: f64, lane: f64, wing_side: f64) -> Array<VarDictionary> {
        let point = |[x, z]: [f64; 2]| Vector2::new(x as f32, z as f32);
        self.scenario
            .mode()
            .roster(seed, base, lane, wing_side)
            .into_iter()
            .map(|actor| {
                let mut item = vdict! {
                    "role" => actor.role,
                    "lane" => actor.lane,
                    "start" => point(actor.start),
                    "flank" => actor.flank,
                    "faces_back" => actor.faces_back,
                    "zombie" => actor.zombie(),
                    "giant" => actor.giant(),
                    "creeper" => actor.creeper,
                };
                if let Some(home) = actor.respawn {
                    item.set("respawn", point(home));
                }
                item
            })
            .collect()
    }

    #[func]
    fn course(
        &self,
        spacing: f64,
        warden: i32,
        finish: i32,
        barriers: PackedInt32Array,
        trigger: Vector4,
        has_bosses: bool,
    ) -> Gd<SkyboltCourse> {
        Gd::from_object(SkyboltCourse {
            course: Course {
                mode: self.scenario.mode(),
                has_bosses,
                spacing,
                warden,
                finish,
                barriers: barriers.to_vec(),
                warden_front: trigger.x.into(),
                warden_back: trigger.y.into(),
                dragon_front: trigger.z.into(),
                half_width: trigger.w.into(),
            },
        })
    }
}

/// Course geometry is immutable. The match retains all mutable gate state.
#[derive(GodotClass)]
#[class(no_init, base=RefCounted)]
struct SkyboltCourse {
    course: Course,
}

#[godot_api]
impl SkyboltCourse {
    #[func]
    fn advance(
        &self,
        pos: Vector3,
        grounded: bool,
        checkpoint: i32,
        unlocked: VarDictionary,
        defeated: VarDictionary,
    ) -> Variant {
        let progress = Progress {
            x: pos.x.into(),
            z: pos.z.into(),
            grounded,
            checkpoint,
            warden_down: defeated.contains_key("warden"),
            dragon_down: defeated.contains_key("dragon"),
        };
        match self
            .course
            .advance(progress, |gate| unlocked.contains_key(gate))
        {
            None => Variant::nil(),
            Some(Event::Finish) => vdict! {"kind" => "finish"}.to_variant(),
            Some(Event::Checkpoint(gate)) => {
                vdict! {"kind" => "checkpoint", "gate" => gate}.to_variant()
            }
            Some(Event::Stop { encounter, gate, z }) => {
                let kind = match encounter {
                    Encounter::Barrier => "barrier",
                    Encounter::Warden => "warden",
                    Encounter::Dragon => "dragon",
                };
                vdict! {"kind" => kind, "gate" => gate, "z" => z}.to_variant()
            }
        }
    }
}

/// Fresh for each run, including replays of the same world.
#[derive(GodotClass)]
#[class(init, base=RefCounted)]
struct SkyboltHalls {
    route: Halls,
}

#[godot_api]
impl SkyboltHalls {
    #[func]
    fn answer(&mut self, correct: bool) {
        self.route.answer(correct);
    }

    #[func]
    fn visit(&self) -> i64 {
        self.route.visit()
    }

    #[func]
    fn theme(&self) -> u8 {
        self.route.theme()
    }

    #[func]
    fn remaining(&self) -> u8 {
        self.route.remaining()
    }

    #[func]
    fn finale(&self) -> bool {
        self.route.finale()
    }
}
