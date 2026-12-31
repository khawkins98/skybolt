//! Spawn points and team composition are calculated once for each match.
//! Horizontal positions are in world metres. Track supplies ground heights.
use crate::Mode;

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Spawn {
    pub role: &'static str,
    pub lane: f64,
    pub start: [f64; 2],
    pub respawn: Option<[f64; 2]>,
    pub flank: f64,
    pub faces_back: bool,
    pub creeper: bool,
}

impl Spawn {
    pub fn giant(&self) -> bool {
        matches!(self.role, "giant" | "guardian")
    }

    pub fn zombie(&self) -> bool {
        self.giant() || self.role == "zombie"
    }
}

impl Mode {
    pub fn roster(self, seed: i64, base: f64, side_lane: f64, wing_side: f64) -> Vec<Spawn> {
        match self {
            Self::Flag => flag_team(seed, base, side_lane),
            // The first hall places the solo runner at its own entrance.
            Self::Halls => vec![Spawn {
                role: "player",
                lane: 0.,
                start: [0., 0.],
                respawn: None,
                flank: 0.,
                faces_back: false,
                creeper: false,
            }],
            Self::Run => runners(
                false,
                &[
                    [0., 0.],
                    [-5., 0.],
                    [5., 0.],
                    [9., 0.],
                    [-5., 7.5],
                    [5., 9.],
                    [-12.5, -56.],
                    [12.5, -74.],
                    [0., 9.],
                    [-6.5, -22.],
                    [6.5, -34.],
                    [-2.5, -46.],
                    [8.5, -60.],
                ],
            ),
            Self::Adventure => runners(
                true,
                &[
                    [0., -30.],
                    [-4., -30.],
                    [4., -30.],
                    [8., -30.],
                    [-7.5, -242.],
                    [7.5, -256.],
                    [-13., -278.],
                    [13., -318.],
                    [0., -310.],
                    [-8., -248.],
                    [8., -272.],
                    [-4., -296.],
                    [wing_side * 26., -334.],
                ],
            ),
        }
    }
}

fn flag_team(seed: i64, base: f64, lane: f64) -> Vec<Spawn> {
    let mirror = if seed % 2 == 0 { 1. } else { -1. };
    // Two scouts start out in the field. Respawns are always behind the flag.
    let players = [
        ("player", 0., 0., base, base - 2.),
        ("courier", -lane, -3.5, base - 1.5, base - 3.5),
        ("scout", lane, 3.5, base - 1.5, base - 3.5),
        ("guard", 0., 0., base - 3.5, base - 5.5),
        ("scout", 0., 0., -base, 45.),
        ("courier", lane, -3.5, 1.5 - base, 3.5 - base),
        ("patrol", 0., 3.5, 1.5 - base, -45.),
        ("guard", 0., 0., 3.5 - base, 5.5 - base),
    ];
    players
        .into_iter()
        .enumerate()
        .map(|(i, (role, lane, x, home, z))| Spawn {
            role,
            lane: lane * mirror,
            start: [if i == 6 { 0. } else { x * mirror }, z],
            respawn: Some([x * mirror, home]),
            flank: 0.,
            faces_back: i >= 4,
            creeper: false,
        })
        .collect()
}

fn runners(adventure: bool, positions: &[[f64; 2]; 13]) -> Vec<Spawn> {
    positions
        .iter()
        .enumerate()
        .map(|(i, &start)| Spawn {
            role: match i {
                0..=3 => "racer",
                8 if adventure => "guardian",
                8 => "giant",
                _ => "zombie",
            },
            start,
            lane: start[0],
            respawn: None,
            flank: if i == 8 {
                0.
            } else if i % 2 == 0 {
                -1.
            } else {
                1.
            },
            faces_back: adventure && i >= 4,
            creeper: matches!(i, 6 | 10 | 12),
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn mirrored_teams_keep_the_same_respawn_sides() {
        let a = Mode::Flag.roster(0, 266., 38., 1.);
        let b = Mode::Flag.roster(1, 266., 38., 1.);
        assert_eq!(a.len(), 8);
        for (i, (a, b)) in a.iter().zip(b).enumerate() {
            assert_eq!(a.lane, -b.lane);
            assert_eq!(a.start[0], -b.start[0]);
            assert_eq!(a.respawn.unwrap()[1] > 0., i < 4);
        }
        assert_eq!(a[6].start, [0., -45.]);
        assert_eq!(a[6].respawn, Some([3.5, -264.5]));
    }
    #[test]
    fn adventure_places_the_guardian_and_flankers_on_the_course() {
        let actors = Mode::Adventure.roster(0, 266., 38., -1.);
        assert!(actors[8].giant());
        assert!(actors[8].faces_back);
        assert_eq!(actors[12].start, [-26., -334.]);
        assert_eq!(actors.iter().filter(|a| a.creeper).count(), 3);
    }
}
