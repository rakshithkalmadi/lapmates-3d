extends RefCounted
## The numbers that make a race: damage, nitro and coins. Same as the 2D game.

## Health a car loses to a hit, and the coin multiplier, by difficulty.
const CRASH := [3, 6, 10]
const SCRAPE := [1, 1, 2]
const PAYOUT := [1.0, 1.5, 2.0]
## Rivals' engine upgrade by difficulty.
const RIVAL_ENGINE := [0, 0, 2]
## Speed into the wall that is worth damage; gentler touches just slide.
const CRASH_IMPACT := 90.0
const SCRAPE_IMPACT := 80.0
## A full tank burns for BOOST_SECONDS, refills over RECHARGE_SECONDS and fires
## from NITRO_MINIMUM up.
const BOOST_SECONDS := 3.0
const RECHARGE_SECONDS := 18.0
const NITRO_MINIMUM := 0.15
const LAP_CHOICES := [1, 3, 5, 7, 10]


## Coins for completing a lap `place`th across the line; 1 is first.
static func lap_coins(place: int, level: int) -> int:
	return roundi([15, 10, 7, 5, 5][clampi(place, 1, 5) - 1] * PAYOUT[level])
