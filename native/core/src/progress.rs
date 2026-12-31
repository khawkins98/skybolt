//! Course progression. A step produces at most one event. The caller applies
//! it before moving the next runner, and owns encounter UI and persistence.
use crate::Mode;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Encounter {
    Barrier,
    Warden,
    Dragon,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Event {
    Stop {
        encounter: Encounter,
        gate: i32,
        z: f64,
    },
    Checkpoint(i32),
    Finish,
}

pub struct Course {
    pub mode: Mode,
    pub has_bosses: bool,
    pub spacing: f64,
    pub warden: i32,
    pub finish: i32,
    pub barriers: Vec<i32>,
    pub warden_front: f64,
    pub warden_back: f64,
    pub dragon_front: f64,
    pub half_width: f64,
}

pub struct Progress {
    pub x: f64,
    pub z: f64,
    pub grounded: bool,
    pub checkpoint: i32,
    pub warden_down: bool,
    pub dragon_down: bool,
}

impl Course {
    pub fn advance(&self, p: Progress, unlocked: impl Fn(i32) -> bool) -> Option<Event> {
        let gate_z = |gate: i32| -f64::from(gate) * self.spacing;
        let adventure = match self.mode {
            Mode::Flag | Mode::Halls => return None,
            Mode::Adventure => true,
            Mode::Run => {
                for &gate in &self.barriers {
                    let z = gate_z(gate);
                    if (z - 12.0..=z + 5.0).contains(&p.z) && !unlocked(gate) {
                        return Some(Event::Stop {
                            encounter: Encounter::Barrier,
                            gate,
                            z: z + 5.0,
                        });
                    }
                }
                false
            }
        };
        // Adventure allows walking past the gate and approaching from behind.
        let in_lane = !adventure || p.x.abs() <= self.half_width;
        if self.has_bosses && in_lane {
            let centre = gate_z(self.warden);
            let back = centre - self.warden_back;
            let front = centre + self.warden_front;
            if !p.warden_down && (back..=front).contains(&p.z) {
                let z = if adventure && p.z < centre {
                    back
                } else {
                    front
                };
                return Some(Event::Stop {
                    encounter: Encounter::Warden,
                    gate: self.warden,
                    z,
                });
            }
            let z = gate_z(self.finish) + self.dragon_front;
            if p.z <= z && !p.dragon_down && (!adventure || p.warden_down) {
                return Some(Event::Stop {
                    encounter: Encounter::Dragon,
                    gate: self.finish,
                    z,
                });
            }
        }
        if !p.grounded {
            return None;
        }
        if p.z <= gate_z(self.finish) {
            return (!adventure || (in_lane && (!self.has_bosses || p.dragon_down)))
                .then_some(Event::Finish);
        }
        let mut gate = (-p.z / self.spacing).floor() as i32;
        if adventure && self.has_bosses {
            gate = gate.min(self.warden - i32::from(!p.warden_down));
        }
        (gate > p.checkpoint).then_some(Event::Checkpoint(gate))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn course(mode: Mode) -> Course {
        Course {
            mode,
            has_bosses: true,
            spacing: 200.,
            warden: 8,
            finish: 9,
            barriers: vec![4],
            warden_front: 10.,
            warden_back: 15.,
            dragon_front: 12.,
            half_width: 12.,
        }
    }
    fn player(z: f64) -> Progress {
        Progress {
            x: 0.,
            z,
            grounded: true,
            checkpoint: 7,
            warden_down: false,
            dragon_down: false,
        }
    }

    #[test]
    fn no_bosses_still_allows_barriers_checkpoints_and_finish() {
        for mode in [Mode::Run, Mode::Adventure] {
            let mut race = course(mode);
            race.has_bosses = false;
            if mode == Mode::Run {
                assert!(matches!(
                    race.advance(player(-800.), |_| false),
                    Some(Event::Stop {
                        encounter: Encounter::Barrier,
                        ..
                    })
                ));
            }
            assert_eq!(
                race.advance(player(-1601.), |_| true),
                Some(Event::Checkpoint(8))
            );
            assert_eq!(race.advance(player(-1801.), |_| true), Some(Event::Finish));
        }
    }

    #[test]
    fn barrier_and_warden_include_both_edges() {
        let race = course(Mode::Run);
        for z in [-795., -812.] {
            assert_eq!(
                race.advance(player(z), |_| false),
                Some(Event::Stop {
                    encounter: Encounter::Barrier,
                    gate: 4,
                    z: -795.
                })
            );
            assert_eq!(race.advance(player(z), |_| true), None);
        }
        for z in [-1590., -1615.] {
            assert_eq!(
                race.advance(player(z), |_| true),
                Some(Event::Stop {
                    encounter: Encounter::Warden,
                    gate: 8,
                    z: -1590.
                })
            );
        }
    }

    #[test]
    fn no_shortcuts_or_unwanted_bosses_when_exploring_the_woods() {
        let valley = course(Mode::Adventure);
        let mut p = player(-1615.);
        p.x = 12.01;
        assert_eq!(valley.advance(p, |_| true), None);
        assert_eq!(
            valley.advance(player(-1615.), |_| true),
            Some(Event::Stop {
                encounter: Encounter::Warden,
                gate: 8,
                z: -1615.
            })
        );
        assert_eq!(valley.advance(player(-1800.), |_| true), None);
        let win = Progress {
            dragon_down: true,
            warden_down: true,
            ..player(-1800.)
        };
        assert_eq!(valley.advance(win, |_| true), Some(Event::Finish));
    }
}
