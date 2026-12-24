class_name RetirementRules
extends RefCounted

## Age and retirement. Every hero has an age; everyone gets a year older at
## the start of each season (League.start_next_season). A hero who is
## RETIRE_AGE or older retires when the season ends, before payday. The
## player can pay to delay it a season, up to MAX_DELAYS times. Their
## contract ends with no waiver fee and no salary owed. Ranks never decline.
##
## A retiring player hero can go into the team's Hall of Fame for a fee
## (League.hall_of_fame). A Hall of Famer can be paid to unretire once: one
## more season, with the ranks they retired with, then they go back to the
## Hall of Fame.
##
## No contract or extension runs past a hero's retirement
## (Hero.max_contract_seasons), and teams value heroes less as they near it
## (value_factor).

# TUNE: the age heroes retire at (the end of the season they're this old).
const RETIRE_AGE := 35
# TUNE: how many times the player can pay to delay a hero's retirement.
const MAX_DELAYS := 2
# TUNE: fees, as multiples of the hero's market salary
# (LeagueGenerator.salary_for), at least the league minimum.
const DELAY_FEE := 1.5
const HALL_OF_FAME_FEE := 1.0
const UNRETIRE_FEE := 2.0
# TUNE: ages. Draft prospects and the New Game's prospects come in young,
# its veterans in their prime. Generated heroes are a young age plus a
# year for every SEASONING_PER_YEAR mastery points their moves have.
const PROSPECT_AGE := Vector2i(18, 21)
const VETERAN_AGE := Vector2i(24, 29)
const YOUNG_AGE := Vector2i(19, 22)
const SEASONING_PER_YEAR := 150.0
const MAX_GENERATED_AGE := 33
# TUNE: a hero with only this many seasons left (counting the current one)
# is worth this much of their usual value to teams; three or more: full.
const VALUE_BY_SEASONS_LEFT: Array[float] = [0.4, 0.6, 0.8]


## The age of a generated hero with `seasoning` mastery points per move.
static func generated_age(seasoning: int, rng: RandomNumberGenerator) -> int:
	var age := rng.randi_range(YOUNG_AGE.x, YOUNG_AGE.y) + roundi(seasoning / SEASONING_PER_YEAR)
	return mini(age, MAX_GENERATED_AGE)


static func delay_fee(hero: Hero) -> int:
	return _fee(hero, DELAY_FEE)


static func hall_of_fame_fee(hero: Hero) -> int:
	return _fee(hero, HALL_OF_FAME_FEE)


static func unretire_fee(hero: Hero) -> int:
	return _fee(hero, UNRETIRE_FEE)


## Whether the player can still pay to delay `hero`'s retirement.
static func can_delay(hero: Hero) -> bool:
	return not hero.unretired and hero.retirement_delays < MAX_DELAYS


## How much of their value teams see in a hero, by seasons left before they
## retire.
static func value_factor(hero: Hero) -> float:
	var left := hero.seasons_left()
	return VALUE_BY_SEASONS_LEFT[left] if left < VALUE_BY_SEASONS_LEFT.size() else 1.0


static func _fee(hero: Hero, multiple: float) -> int:
	return maxi(roundi(LeagueGenerator.salary_for(hero) * multiple), LeagueGenerator.SALARY_MIN)
