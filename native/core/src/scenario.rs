#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Mode {
    Flag,
    Run,
    Adventure,
    Halls,
}

impl Mode {
    pub fn parse(id: &str) -> Option<Self> {
        match id {
            "flag" => Some(Self::Flag),
            "run" => Some(Self::Run),
            "adventure" => Some(Self::Adventure),
            "halls" => Some(Self::Halls),
            _ => None,
        }
    }

    pub const fn id(self) -> &'static str {
        match self {
            Self::Flag => "flag",
            Self::Run => "run",
            Self::Adventure => "adventure",
            Self::Halls => "halls",
        }
    }
}

/// A replay keeps this selection, never the state of the previous match.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Scenario {
    Round(Mode),
    Explore(Mode),
    BossBattle,
}

#[derive(Debug, PartialEq, Eq)]
pub struct Payout {
    pub coins: i64,
    pub tokens: i64,
    pub xp: i64,
    pub record_key: Option<String>,
}

impl Scenario {
    pub fn select(id: &str, roam: bool) -> Option<Self> {
        if id == "boss_battle" {
            return Some(Self::BossBattle);
        }
        let mode = Mode::parse(id)?;
        Some(if roam && mode != Mode::Halls {
            Self::Explore(mode)
        } else {
            Self::Round(mode)
        })
    }

    pub const fn mode(self) -> Mode {
        match self {
            Self::Round(mode) | Self::Explore(mode) => mode,
            Self::BossBattle => Mode::Run,
        }
    }

    pub fn score(self, route: i64, coins: i64, captures: i64, caught: i64) -> Payout {
        // Hits pay their coins as they land.
        let earned = coins + 5 * captures;
        // The numeric key and adv_ prefix are part of the v2 profile format.
        let (tokens, clean_bonus, record_key) = match self {
            Self::Explore(_) => {
                return Payout {
                    coins: earned,
                    tokens: 0,
                    xp: 0,
                    record_key: None,
                };
            }
            Self::BossBattle | Self::Round(Mode::Flag | Mode::Halls) => (2, 0, None),
            Self::Round(Mode::Run) => (2, 10, Some(route.to_string())),
            Self::Round(Mode::Adventure) => (3, 10, Some(format!("adv_{route}"))),
        };
        Payout {
            coins: earned + 10 + if caught == 0 { clean_bonus } else { 0 },
            tokens,
            xp: 35,
            record_key,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn halls_is_always_solo_and_untimed() {
        for roam in [false, true] {
            let game = Scenario::select("halls", roam).unwrap();
            assert_eq!(game, Scenario::Round(Mode::Halls));
            assert_eq!(game.mode().id(), "halls");
            let actors = game.mode().roster(1, 0., 0., 0.);
            assert_eq!(actors.len(), 1);
            assert_eq!(actors[0].role, "player");
            assert_eq!(
                game.score(1248, 3, 0, 0),
                Payout {
                    coins: 13,
                    tokens: 2,
                    xp: 35,
                    record_key: None,
                }
            );
        }
    }

    #[test]
    fn shortcuts_never_beat_a_full_race() {
        let payout = |id, roam| Scenario::select(id, roam).unwrap().score(55, 7, 1, 0);
        assert!(Scenario::select("store", false).is_none());
        assert_eq!(payout("boss_battle", true), payout("flag", false));
        assert_eq!(
            payout("run", false),
            Payout {
                coins: 32,
                tokens: 2,
                xp: 35,
                record_key: Some("55".into())
            }
        );
        assert_eq!(
            payout("adventure", false).record_key.as_deref(),
            Some("adv_55")
        );
        for mode in [Mode::Flag, Mode::Run, Mode::Adventure] {
            assert_eq!(Mode::parse(mode.id()), Some(mode));
            assert_eq!(
                payout(mode.id(), true),
                Payout {
                    coins: 12,
                    tokens: 0,
                    xp: 0,
                    record_key: None,
                }
            );
        }
    }
}
