#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Mode {
    Flag,
    Run,
    Adventure,
}

impl Mode {
    pub fn parse(id: &str) -> Option<Self> {
        match id {
            "flag" => Some(Self::Flag),
            "run" => Some(Self::Run),
            "adventure" => Some(Self::Adventure),
            _ => None,
        }
    }

    pub const fn id(self) -> &'static str {
        match self {
            Self::Flag => "flag",
            Self::Run => "run",
            Self::Adventure => "adventure",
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
        Some(if roam {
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

    pub fn score(self, route: i64, coins: i64, tags: i64, captures: i64, caught: i64) -> Payout {
        let earned = coins + 2 * tags + 5 * captures;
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
            Self::BossBattle | Self::Round(Mode::Flag) => (2, 0, None),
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

impl Mode {
    /// Monster strength and the giant's appearance change at different gates.
    pub fn tier(self, district: usize) -> i32 {
        match self {
            Self::Adventure => match district {
                0..=2 => 0,
                3..=5 => 2,
                _ => 3,
            },
            Self::Run | Self::Flag => match district {
                0..=3 => 0,
                4..=8 => 1,
                9..=13 => 2,
                _ => 3,
            },
        }
    }

    pub fn era(self, district: usize) -> i32 {
        (self.tier(district) - 1).max(0)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn shortcuts_never_beat_a_full_race() {
        let payout = |id, roam| Scenario::select(id, roam).unwrap().score(55, 7, 1, 1, 0);
        assert!(Scenario::select("store", false).is_none());
        assert_eq!(payout("boss_battle", true), payout("flag", false));
        assert_eq!(
            payout("run", false),
            Payout {
                coins: 34,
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
                    coins: 14,
                    tokens: 0,
                    xp: 0,
                    record_key: None,
                }
            );
        }
    }

    #[test]
    fn dimensions_change_on_the_right_district() {
        assert_eq!([2, 3, 5, 6].map(|d| Mode::Adventure.era(d)), [0, 1, 1, 2]);
        assert_eq!(
            [3, 4, 8, 9, 13, 14].map(|d| Mode::Run.tier(d)),
            [0, 1, 1, 2, 2, 3]
        );
    }
}
