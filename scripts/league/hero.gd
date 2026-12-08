class_name Hero
extends RefCounted

## A hero in the league: identity, stats, potential, progression, contract
## and season stats. Fights read it through EntityConfig.from_hero().

enum Stat { STRENGTH, SKILL, DEFENSE, VITALITY, GROWTH }
enum PowerType { ELEMENTAL, PHYSICAL, PSYCHIC, TRANSFORMATION }

const STAT_NAMES := {
	Stat.STRENGTH: "Strength",
	Stat.SKILL: "Skill",
	Stat.DEFENSE: "Defense",
	Stat.VITALITY: "Vitality",
	Stat.GROWTH: "Growth",
}

const POWER_TYPE_NAMES := {
	PowerType.ELEMENTAL: "Elemental",
	PowerType.PHYSICAL: "Physical",
	PowerType.PSYCHIC: "Psychic",
	PowerType.TRANSFORMATION: "Transformation",
}

## Each power type has one super move. What they do is in SuperState.
const SUPER_NAMES := {
	PowerType.ELEMENTAL: "Nova Beam",
	PowerType.PHYSICAL: "Rush Combo",
	PowerType.PSYCHIC: "Mind Surge",
	PowerType.TRANSFORMATION: "Power Up",
}

const MIN_POTENTIAL := 1
const MAX_POTENTIAL := 5

## The stats that count in a fight (and toward the overall rating). Growth
## only speeds up EXP (ExpRules).
const FIGHT_STATS: Array[Stat] = [Stat.STRENGTH, Stat.SKILL, Stat.DEFENSE, Stat.VITALITY]

# TUNE: how much a stat rises when picked on a level-up: a random roll in
# this range (inclusive), indexed by that stat's potential in stars (index
# 0 unused). Higher potential rolls higher.
const GAIN_RANGE_BY_POTENTIAL: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 2), Vector2i(1, 2), Vector2i(1, 3), Vector2i(2, 3), Vector2i(2, 4)]

# TUNE: XP needed to reach the next level is this times the current level.
# Matches the roster mockup (500 XP at Lv 5).
const XP_PER_LEVEL := 100

# TUNE: how teams judge a hero's future (outlook): their average stat plus
# this much per potential star, scaled by how many levels they have left.
const OUTLOOK_PER_STAR := 1.0
# TUNE: recent form is judged on this many of the hero's latest fights.
const FORM_FIGHTS := 5

# Unique ids so other league data can refer to heroes. Save/load will need
# to restore this counter.
static var _next_id := 1

var id: int
var hero_name := ""
var power_type: PowerType = PowerType.PHYSICAL
var gender: EntityConfig.Gender = EntityConfig.Gender.MALE
var portrait_config: PortraitConfig
var level := 1
## XP toward the next level.
var xp := 0
## Level-ups earned but not yet spent on a stat.
var pending_level_ups := 0
## Move picks earned (one every MoveRules.LEARN_EVERY_LEVELS levels) but not
## yet made. Each one learns a move or is skipped.
var pending_move_picks := 0
## The options for the current move pick, rolled once (roll_move_options)
## so they stay the same until the pick is made.
var move_options: Array[Ability] = []
var stats: Dictionary[Stat, int] = {}
var potential: Dictionary[Stat, int] = {}
## Attacks: an opener and a combo to start, then more learned through
## level-ups (at most MoveRules.MAX_ATTACKS), openers first. The super comes
## from the power type (see SUPER_NAMES).
var moves: Array[Ability] = []
## The attack the hero leaps in with when they tag in.
var tag_in_move: Ability
var contract: Contract
## An extension signed but not started yet: takes over when `contract` ends
## (League swaps it in at the season rollover). Null if not extended.
var next_contract: Contract
## This season's totals. League resets it when a season starts.
var season_stats := HeroSeasonStats.new()
## How the hero played in their latest fights (newest last, at most
## FORM_FIGHTS): about -1 (poor) to +1.5 (great). See League._form_score.
var recent_form: Array[float] = []
## Injured until this League match day (League.match_day); 0 if healthy.
## Read it through League.is_injured / League.injury_weeks_left.
var injured_until_day := 0
## The match day the injury happened on.
var injured_on_day := 0
## The salary the hero wants after winning a season award, or 0. Set at the
## end of a season, settled in the offseason's contracts step.
var raise_demand := 0
## The award behind the raise demand, e.g. "MVP".
var raise_reason := ""
## Turned down a raise: won't extend, and leaves when the contract ends.
var refused_raise := false
## A generational draft prospect: five-star potential in every stat.
var generational := false


func _init() -> void:
	id = _next_id
	_next_id += 1
	for stat in Stat.values():
		stats[stat] = 0
		potential[stat] = MIN_POTENTIAL


static func stat_name(stat: Stat) -> String:
	return STAT_NAMES[stat]


static func power_type_name(type: PowerType) -> String:
	return POWER_TYPE_NAMES[type]


func super_name() -> String:
	return SUPER_NAMES[power_type]


func get_stat(stat: Stat) -> int:
	return stats[stat]


func get_potential(stat: Stat) -> int:
	return potential[stat]


## How much `stat` can rise if picked on a level-up (min, max).
func stat_gain_range(stat: Stat) -> Vector2i:
	return GAIN_RANGE_BY_POTENTIAL[potential[stat]]


## Rolls how much `stat` rises on a level-up.
func roll_stat_gain(stat: Stat, rng: RandomNumberGenerator) -> int:
	var range_ := stat_gain_range(stat)
	return rng.randi_range(range_.x, range_.y)


func xp_to_next_level() -> int:
	return XP_PER_LEVEL * level


## Adds XP and levels up as many times as it covers, up to `max_level`
## (the league's cap, LeagueRules.LEVEL_CAP; 0 means no cap). XP earned at
## the cap is lost. Each level-up adds a pending stat pick, and learn levels
## (MoveRules) a pending move pick. Returns the number of levels gained.
func add_xp(amount: int, max_level := 0) -> int:
	if is_max_level(max_level):
		xp = 0
		return 0
	xp += amount
	var gained := 0
	while xp >= xp_to_next_level():
		xp -= xp_to_next_level()
		level += 1
		gained += 1
		if MoveRules.learns_move_at(level):
			pending_move_picks += 1
		if is_max_level(max_level):
			xp = 0
			break
	pending_level_ups += gained
	return gained


## Whether the hero has reached `max_level` (0 means no cap).
func is_max_level(max_level: int) -> bool:
	return max_level > 0 and level >= max_level


## Spends one pending level-up on `stat` (the rise is rolled with `rng`).
## Returns how much the stat rose, or 0 if there was no pending level-up.
func apply_level_up(stat: Stat, rng: RandomNumberGenerator) -> int:
	if pending_level_ups <= 0:
		return 0
	pending_level_ups -= 1
	var gain := roll_stat_gain(stat, rng)
	stats[stat] += gain
	return gain


## Levels up immediately and raises `stat`, without XP. Used when
## generating heroes who start above level 1. On learn levels this adds a
## pending move pick for the caller to make (MoveRules.ai_learn).
func grant_level(stat: Stat, rng: RandomNumberGenerator) -> int:
	level += 1
	var gain := roll_stat_gain(stat, rng)
	stats[stat] += gain
	if MoveRules.learns_move_at(level):
		pending_move_picks += 1
	return gain


# ----- moves -----

## The contract covering `season`: the current one, or the extension once
## the current one has ended. Null if neither covers it.
func contract_for_season(season: int) -> Contract:
	if contract != null and contract.signed_season <= season and not contract.is_expired(season):
		return contract
	if next_contract != null and next_contract.signed_season <= season and not next_contract.is_expired(season):
		return next_contract
	return null


## At a new season: an extension takes over once the current contract has
## run out.
func roll_over_contract(season: int) -> void:
	if next_contract != null and (contract == null or contract.is_expired(season)):
		contract = next_contract
		next_contract = null


## Whether the player has a stat or a move to pick (Level Up dialog).
func has_pending_picks() -> bool:
	return pending_level_ups > 0 or pending_move_picks > 0


func knows_move(ability: Ability) -> bool:
	for move in moves:
		if move == ability or move.ability_name == ability.ability_name:
			return true
	return false


func has_room_for_move() -> bool:
	return moves.size() < MoveRules.MAX_ATTACKS


## The options for the current move pick, rolled the first time this is
## called and kept until the pick is made. Empty if there's no pick.
func roll_move_options(rng: RandomNumberGenerator) -> Array[Ability]:
	if pending_move_picks <= 0:
		return []
	if move_options.is_empty():
		move_options = MoveRules.roll_options(self, rng)
	return move_options


## Makes the current move pick: learns `ability`, forgetting `forget` first
## if given (needed when the hero is full). Does nothing if there's no pick
## or no room.
func learn_move(ability: Ability, forget: Ability = null) -> void:
	if pending_move_picks <= 0:
		return
	if forget != null:
		moves.erase(forget)
	if not has_room_for_move():
		return
	moves.append(ability)
	MoveRules.sort_moves(moves)
	_finish_move_pick()


## Passes on the current move pick.
func skip_move_pick() -> void:
	if pending_move_picks > 0:
		_finish_move_pick()


func _finish_move_pick() -> void:
	pending_move_picks -= 1
	move_options.clear()


## The stat an AI manager raises on a level-up: random, weighted toward
## stats with higher potential.
func pick_ai_level_up_stat(rng: RandomNumberGenerator) -> Stat:
	var weights := PackedFloat32Array()
	for stat in Stat.values():
		weights.append(pow(potential[stat], 2))
	return Stat.values()[rng.rand_weighted(weights)] as Stat


## How good the hero is likely to become: their average stat, plus
## OUTLOOK_PER_STAR per potential star for the levels they have left. AI
## teams re-sign, release, sign and trade by it.
func outlook() -> float:
	var left := 1.0 - float(level - 1) / (LeagueRules.LEVEL_CAP - 1)
	return overall_rating() + OUTLOOK_PER_STAR * overall_potential() * clampf(left, 0.0, 1.0)


func record_form(score: float) -> void:
	recent_form.append(score)
	while recent_form.size() > FORM_FIGHTS:
		recent_form.pop_front()


## Recent form, from about -1 to +1.5; 0 with no fights. Counts missing
## fights as average, so a single great night only moves it a little.
func form() -> float:
	var total := 0.0
	for score in recent_form:
		total += score
	return total / FORM_FIGHTS


## Average of the fight stats (FIGHT_STATS: not Growth).
func overall_rating() -> float:
	var total := 0
	for stat in FIGHT_STATS:
		total += stats[stat]
	return float(total) / FIGHT_STATS.size()


## Average potential, rounded to the nearest half star (the draft board
## shows half stars).
func overall_potential() -> float:
	var total := 0
	for stat in Stat.values():
		total += potential[stat]
	return snappedf(float(total) / Stat.size(), 0.5)


## The stat with the highest potential. Ties go to the higher current value.
func best_stat() -> Stat:
	var best: Stat = Stat.STRENGTH
	for stat in Stat.values():
		if potential[stat] > potential[best] \
				or (potential[stat] == potential[best] and stats[stat] > stats[best]):
			best = stat
	return best
