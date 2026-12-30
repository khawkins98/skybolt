//! One route through the Turning Halls. Visits seed the next room even when
//! two turns happen to leave the player the same distance from the exit.

const DIRECT_ROUTE: u8 = 5;

#[derive(Debug)]
pub struct Halls {
    visit: i64,
    remaining: u8,
    next_detour_at: u8,
}

impl Default for Halls {
    fn default() -> Self {
        Self {
            visit: 0,
            remaining: DIRECT_ROUTE,
            next_detour_at: DIRECT_ROUTE,
        }
    }
}

impl Halls {
    pub fn answer(&mut self, correct: bool) {
        if self.finale() {
            return;
        }
        self.visit += 1;
        if correct {
            self.remaining -= 1;
        } else if self.remaining <= self.next_detour_at {
            // Every miss leads to another room. Add a step only once per
            // two steps of net progress so alternating answers always escape.
            self.next_detour_at = self.remaining.saturating_sub(2);
            self.remaining += 1;
        }
    }

    pub fn visit(&self) -> i64 {
        self.visit
    }

    pub fn remaining(&self) -> u8 {
        self.remaining
    }

    pub fn finale(&self) -> bool {
        self.remaining == 0
    }

    /// The lighting hints at the route without a progress bar or error signal.
    pub fn theme(&self) -> u8 {
        match self.remaining {
            0 | 1 => 3,
            2 => 2,
            3 | 4 => 1,
            _ => 0,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn straight_through_and_out() {
        let mut halls = Halls::default();
        for (i, theme) in [0, 1, 1, 2, 3].into_iter().enumerate() {
            assert_eq!(halls.theme(), theme);
            assert!(!halls.finale());
            assert_eq!(halls.visit(), i as i64);
            halls.answer(true);
        }
        assert!(halls.finale());
        halls.answer(false);
        halls.answer(true);
        assert!(halls.finale());
        assert_eq!(halls.visit(), 5);
    }

    #[test]
    fn wrong_turns_change_the_route_without_an_endless_setback() {
        let mut halls = Halls::default();
        for remaining in [6, 5, 4, 4, 3, 2, 2, 1] {
            for _ in 0..10 {
                let visit = halls.visit();
                halls.answer(false);
                assert_eq!(halls.remaining(), remaining);
                assert_eq!(halls.visit(), visit + 1);
            }
            halls.answer(true);
            assert_eq!(halls.remaining(), remaining - 1);
        }
        assert!(halls.finale());
    }
}
