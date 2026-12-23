class_name ContractRules
extends RefCounted

## Prices and rules for contract moves: extending a hero's contract and
## waiving a hero. Extensions use the fixed-price menu (mockup 06b).
##
## An extension is a new contract that starts when the current one ends
## (Hero.next_contract). Longer extensions cost less per season.

## Extension lengths offered, in seasons.
const EXTENSION_LENGTHS: Array[int] = [1, 2, 3, 4]
# TUNE: an extension's salary is the hero's market value (from their
# current stats) times this, by length. Matches mockup 06b's spread.
const LENGTH_PRICE := {1: 1.10, 2: 1.05, 3: 1.0, 4: 0.97}
const SALARY_ROUNDING := 1


## Salary per season for extending `hero` by `length` seasons.
static func extension_salary(hero: Hero, length: int) -> int:
	var raw := LeagueGenerator.salary_for(hero) * float(LENGTH_PRICE[length])
	return roundi(raw / SALARY_ROUNDING) * SALARY_ROUNDING


## The first season an extension signed now would cover: the season after
## the current contract ends (or this one, if there's no contract left).
static func extension_start(hero: Hero, current_season: int) -> int:
	if hero.contract == null or hero.contract.is_expired(current_season):
		return current_season
	return hero.contract.final_season() + 1


## The longest extension `hero` can sign in `season`: none runs past their
## retirement.
static func max_extension(hero: Hero, season: int) -> int:
	return hero.max_contract_seasons(extension_start(hero, season), season)


static func can_extend(hero: Hero) -> bool:
	return extend_blocked_reason(hero) == ""


## Why `hero`'s contract can't be extended, or "" if it can.
static func extend_blocked_reason(hero: Hero) -> String:
	if hero.contract == null:
		return "No contract"
	if hero.next_contract != null:
		return "Already extended"
	if max_extension(hero, League.season) == 0:
		return "Retiring"
	if League.money < 0:
		return "You're in debt"
	return ""


## What waiving `hero` costs: everything left on their contract, and on an
## extension they've signed, from `season` on.
static func waive_cost(hero: Hero, season: int) -> int:
	var cost := 0
	for contract: Contract in [hero.contract, hero.next_contract]:
		if contract != null:
			cost += contract.value_from(season)
	return cost


## Why the player can't waive `hero`, or "" if they can. A team keeps at
## least enough heroes for a full fight.
static func waive_blocked_reason(team: Team, hero: Hero) -> String:
	if not team.roster.has(hero):
		return "Not on the roster"
	if team.roster_count() <= League.fight_size():
		return "You need at least %d heroes to field a team" % League.fight_size()
	return ""


## A team's heroes whose contracts end in `season` and haven't been
## extended. They leave when the offseason's contracts step ends.
static func expiring_heroes(team: Team, season: int) -> Array[Hero]:
	var result: Array[Hero] = []
	for hero in team.roster:
		if hero.contract != null and hero.contract.final_season() <= season and hero.next_contract == null:
			result.append(hero)
	return result


# TUNE: an AI team re-signs an expiring hero whose outlook
# (Hero.outlook) is at least this share of the team's average, with this chance (some good heroes still test the
# market).
const AI_KEEP_RATING_SHARE := 0.9
const AI_KEEP_CHANCE := 0.8
const AI_EXTENSION_LENGTHS := Vector2i(1, 3)


## An AI team's contract decisions at the end of `season`: re-signs its
## better expiring heroes, best first, while they fit under the cap next
## season. The rest are left to expire. Returns the heroes re-signed.
static func ai_resign(team: Team, season: int, rng: RandomNumberGenerator) -> Array[Hero]:
	var signed: Array[Hero] = []
	var expiring := expiring_heroes(team, season)
	expiring.sort_custom(func(a: Hero, b: Hero) -> bool: return a.outlook() > b.outlook())
	var average := 0.0
	for hero in team.roster:
		average += hero.outlook() / team.roster_count()
	var cap := LeagueRules.ai_payroll_budget(League.tier)
	for hero in expiring:
		if hero.outlook() < average * AI_KEEP_RATING_SHARE or rng.randf() > AI_KEEP_CHANCE:
			continue
		var length := mini(rng.randi_range(AI_EXTENSION_LENGTHS.x, AI_EXTENSION_LENGTHS.y), hero.max_contract_seasons(season + 1, season))
		if length <= 0:
			continue
		var extension := Contract.create(Contract.Kind.STANDARD, extension_salary(hero, length), length, season + 1)
		if payroll_in_season(team, season + 1, {hero: extension}) <= cap:
			hero.next_contract = extension
			signed.append(hero)
	return signed


## A team's total salary in `season`: each hero's contract for that season
## (their current one, or an extension that starts by then).
static func payroll_in_season(team: Team, season: int, extra: Dictionary = {}) -> int:
	var total := 0
	for hero in team.roster:
		var contract: Contract = extra.get(hero, hero.contract_for_season(season))
		if contract != null and contract.signed_season <= season and not contract.is_expired(season):
			total += contract.salary
	return total
