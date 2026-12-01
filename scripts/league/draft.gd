class_name Draft
extends RefCounted

## The one-round draft at the end of a season. Teams pick in DraftOrder,
## one prospect each, from a pool of level-1-ish prospects. Drafted heroes
## sign rookie contracts that start next season. Prospects nobody takes
## become free agents ("Undrafted").
##
## Scouting: the player only sees some of an unscouted prospect's stats and
## none of their potential. Each scout point fully reveals one prospect.
## AI teams know everything.

# TUNE: prospects beyond one per team, so the last picks still have a choice.
const EXTRA_PROSPECTS := 8
const SCOUT_POINTS := 3
## Stats shown for a prospect that hasn't been scouted.
const VISIBLE_STATS := 2
const ROOKIE_CONTRACT_SEASONS := 3
# TUNE: prospects' level by tier, so they can play in stronger leagues.
const PROSPECT_LEVEL := {
	LeagueTier.Tier.ROOKIE: 1,
	LeagueTier.Tier.PRO: 3,
	LeagueTier.Tier.ELITE: 6,
}
# TUNE: how much a prospect's potential counts against their current stats
# when teams rank them.
const POTENTIAL_WEIGHT := 1.5
# TUNE: the public board's ranks are the true values blurred by this much.
const BOARD_NOISE := 0.15

## The season this draft follows; rookie deals start the season after.
var season := 1
var tier: LeagueTier.Tier = LeagueTier.Tier.ROOKIE
## Pick order: index 0 has the first pick.
var order: Array[Team] = []
## Every prospect, in board order (rank 1 first).
var prospects: Array[Hero] = []
## The hero taken with each pick so far, in order; null for a pass.
var picks: Array = []
var scout_points := SCOUT_POINTS
var _scouted := {}
## Prospect -> the stats shown before scouting.
var _visible_stats := {}


static func create(order_: Array[Team], tier_: LeagueTier.Tier, season_: int, rng: RandomNumberGenerator,
		used_names: Dictionary = {}) -> Draft:
	var draft := Draft.new()
	draft.order = order_.duplicate()
	draft.tier = tier_
	draft.season = season_
	var level: int = PROSPECT_LEVEL[tier_]
	var board := {}
	for i in order_.size() + EXTRA_PROSPECTS:
		var hero := LeagueGenerator.generate_hero_at_level(rng, level, used_names)
		draft.prospects.append(hero)
		board[hero] = value_of(hero) * rng.randf_range(1.0 - BOARD_NOISE, 1.0 + BOARD_NOISE)
		var stats := Hero.Stat.values()
		stats.shuffle()
		draft._visible_stats[hero] = stats.slice(0, VISIBLE_STATS)
	draft.prospects.sort_custom(func(a: Hero, b: Hero) -> bool: return board[a] > board[b])
	return draft


## How good a prospect really is, now and later. AI teams pick by this.
static func value_of(hero: Hero) -> float:
	return hero.overall_rating() + hero.overall_potential() * POTENTIAL_WEIGHT


# ----- reading the state -----

## 1-based rank on the board.
func rank_of(hero: Hero) -> int:
	return prospects.find(hero) + 1


func is_complete() -> bool:
	return picks.size() >= order.size()


## The team picking now, or null when the draft is over.
func team_on_clock() -> Team:
	return null if is_complete() else order[picks.size()]


## 1-based number of the pick being made now.
func current_pick_number() -> int:
	return picks.size() + 1


## 1-based pick number of `team`, or 0 if they don't pick.
func pick_number_of(team: Team) -> int:
	return order.find(team) + 1


## The hero `team` took, or null (not picked yet, or passed).
func pick_of(team: Team) -> Hero:
	var i := order.find(team)
	return picks[i] if i >= 0 and i < picks.size() else null


## 1-based pick number a prospect went at, or 0 if still available.
func pick_number_for(hero: Hero) -> int:
	return picks.find(hero) + 1


func is_available(hero: Hero) -> bool:
	return prospects.has(hero) and not picks.has(hero)


func available() -> Array[Hero]:
	return prospects.filter(func(h: Hero) -> bool: return not picks.has(h))


## Prospects nobody took. They become free agents.
func undrafted() -> Array[Hero]:
	return available()


# ----- scouting -----

func is_scouted(hero: Hero) -> bool:
	return _scouted.has(hero)


## Whether the player can see this stat (scouted, or one of the few shown).
func is_stat_visible(hero: Hero, stat: Hero.Stat) -> bool:
	return is_scouted(hero) or (_visible_stats.get(hero, []) as Array).has(stat)


## Spends a scout point to reveal everything about a prospect.
func scout(hero: Hero) -> bool:
	if scout_points <= 0 or is_scouted(hero) or not prospects.has(hero):
		return false
	scout_points -= 1
	_scouted[hero] = true
	return true


# ----- picking -----

func rookie_salary(hero: Hero) -> int:
	return LeagueGenerator.salary_for(hero, tier)


## Why `team` can't draft `hero` now, or "" if they can.
func pick_blocked_reason(team: Team, hero: Hero) -> String:
	if team != team_on_clock():
		return "Not on the clock"
	if not is_available(hero):
		return "Already drafted"
	if not team.has_roster_space():
		return "Your roster is full"
	var payroll := ContractRules.payroll_in_season(team, season + 1)
	if payroll + rookie_salary(hero) > LeagueTier.payroll_cap(tier):
		return "Over the cap next season"
	return ""


## The team on the clock takes `hero` (null passes). Signs a rookie deal
## that starts next season. Returns false if the pick isn't allowed.
func make_pick(hero: Hero) -> bool:
	var team := team_on_clock()
	if team == null:
		return false
	if hero != null:
		if pick_blocked_reason(team, hero) != "":
			return false
		hero.contract = Contract.create(Contract.Kind.ROOKIE, rookie_salary(hero), ROOKIE_CONTRACT_SEASONS, season + 1)
		hero.contract.drafted_season = season
		hero.contract.drafted_pick = current_pick_number()
		team.add_hero(hero)
	picks.append(hero)
	return true


## An AI team's pick: the best prospect it can sign, or a pass.
func ai_pick() -> void:
	var team := team_on_clock()
	if team == null:
		return
	var options := available()
	options.sort_custom(func(a: Hero, b: Hero) -> bool: return value_of(a) > value_of(b))
	for hero in options:
		if pick_blocked_reason(team, hero) == "":
			make_pick(hero)
			return
	make_pick(null)


## Makes AI picks until it's `player`'s turn or the draft is over.
func sim_until(player: Team) -> void:
	while not is_complete() and team_on_clock() != player:
		ai_pick()
