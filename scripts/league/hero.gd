class_name Hero
extends RefCounted

## A hero in the league: identity, stats, potential, progression, contract
## and season stats. Fights read it through EntityConfig.from_hero().

## What each stat does in a fight is in CombatStats.
enum Stat { VITALITY, DEFENSE, STRENGTH, PRESSURE, SPEED }
enum PowerType { ELEMENTAL, PHYSICAL, PSYCHIC, TRANSFORMATION }

const STAT_NAMES := {
	Stat.VITALITY: "Vitality",
	Stat.DEFENSE: "Defense",
	Stat.STRENGTH: "Strength",
	Stat.PRESSURE: "Pressure",
	Stat.SPEED: "Speed",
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

# TUNE: how much each stat rises on a level-up: a random roll in this
# range (inclusive), indexed by that stat's potential in stars (index 0
# unused). Higher potential rolls higher.
const GAIN_RANGE_BY_POTENTIAL: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 2), Vector2i(1, 2), Vector2i(1, 3), Vector2i(2, 3), Vector2i(2, 4)]

# TUNE: XP needed to reach the next level is this times the current level.
# Matches the roster mockup (500 XP at Lv 5).
const XP_PER_LEVEL := 100

# TUNE: how teams judge a hero's future (outlook): their average stat plus
# this much per potential star, scaled by how many levels they have left.
const OUTLOOK_PER_STAR := 1.0
# TUNE: recent form is judged on this many of the hero's latest fights.
const FORM_FIGHTS := 5
# TUNE: form this far from 0 shows as their trade value rising or falling.
const FORM_TREND_THRESHOLD := 0.3

# Unique ids so other league data can refer to heroes. Save/load will need
# to restore this counter.
static var _next_id := 1

var id: int
var hero_name := ""
var power_type: PowerType = PowerType.PHYSICAL
## Which moves the hero can have (MoveRules).
var archetype: Ability.Archetype = Ability.Archetype.AERIAL
var gender: EntityConfig.Gender = EntityConfig.Gender.MALE
var portrait_config: PortraitConfig
var level := 1
## XP toward the next level.
var xp := 0
## Level-ups earned but not yet confirmed (Level Up dialog).
var pending_level_ups := 0
var stats: Dictionary[Stat, int] = {}
var potential: Dictionary[Stat, int] = {}
## Attacks: always MoveRules.ATTACK_COUNT, openers first. Rolled when the
## hero is created and never change. The super comes
## from the power type (see SUPER_NAMES).
var moves: Array[Ability] = []
## What the hero does on their own for the teammate on the field while
## benched: answers something done to them.
var reaction: ReactionAbility
## What they come in with when called for an assist from the bench. Its own
## move (from res://assists/), not one of `moves`.
var assist_move: Ability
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
## A generational draft prospect: five-star potential in every stat.
var generational := false
## Mastery rank of each move (Mastery.MIN_RANK to MAX_RANK), keyed by
## Mastery.move_key, Mastery.ASSIST, REACTION and SUPER. Missing means rank I.
var ranks: Dictionary[String, int] = {}
## Mastery points earned by each move, under the same keys as `ranks`.
var mastery_points: Dictionary[String, int] = {}


func _init() -> void:
	id = _next_id
	_next_id += 1
	for stat in Stat.values():
		stats[stat] = 0
		potential[stat] = MIN_POTENTIAL


static func stat_name(stat: Stat) -> String:
	return STAT_NAMES[stat]


func type_text() -> String:
	return Ability.archetype_name(archetype)


func super_name() -> String:
	return SUPER_NAMES[power_type]


## The mastery rank kept under `key` (Mastery).
func rank_of(key: String) -> int:
	return ranks.get(key, Mastery.MIN_RANK)


func points_of(key: String) -> int:
	return mastery_points.get(key, 0)


## Adds mastery points to the move under `key` and ranks it up as far as
## they reach, up to the league's `rank_cap`. Returns the new rank.
func add_mastery(key: String, points: int, rank_cap: int) -> int:
	mastery_points[key] = points_of(key) + points
	return _rerank(key, rank_cap)


## Re-ranks every move for a league's `rank_cap` (after a promotion, points
## banked past the old cap count).
func refresh_ranks(rank_cap: int) -> void:
	for key in mastery_points:
		_rerank(key, rank_cap)


func _rerank(key: String, rank_cap: int) -> int:
	var rank := maxi(rank_of(key), Mastery.rank_for_points(points_of(key), mini(Mastery.max_rank_for(key), rank_cap)))
	ranks[key] = rank
	return rank


## The name of the move under `key`: an attack's, the assist's, the
## reaction's or the super's.
func move_name_for(key: String) -> String:
	match key:
		Mastery.ASSIST:
			return assist_move.ability_name if assist_move != null else ""
		Mastery.REACTION:
			return reaction.reaction_name if reaction != null else ""
		Mastery.SUPER:
			return super_name()
	for ability in moves:
		if ability != null and Mastery.move_key(ability) == key:
			return ability.ability_name
	return ""


## Every rank key the hero has, attacks first, then super, assist, reaction.
func mastery_keys() -> Array[String]:
	var keys: Array[String] = []
	for ability in moves:
		if ability != null:
			keys.append(Mastery.move_key(ability))
	keys.append(Mastery.SUPER)
	if assist_move != null:
		keys.append(Mastery.ASSIST)
	if reaction != null:
		keys.append(Mastery.REACTION)
	return keys


func get_stat(stat: Stat) -> int:
	return stats[stat]


func get_potential(stat: Stat) -> int:
	return potential[stat]


## How much `stat` can rise on a level-up (min, max).
func stat_gain_range(stat: Stat) -> Vector2i:
	return GAIN_RANGE_BY_POTENTIAL[potential[stat]]


## Rolls how much `stat` rises on a level-up.
func roll_stat_gain(stat: Stat, rng: RandomNumberGenerator) -> int:
	var range_ := stat_gain_range(stat)
	return rng.randi_range(range_.x, range_.y)


func xp_to_next_level() -> int:
	return XP_PER_LEVEL * level


## Adds XP and levels up as many times as it covers, up to `max_level`
## (the league's cap, League.level_cap; 0 means no cap). XP earned at
## the cap is lost. Each level-up waits to be confirmed (apply_level_up).
## Returns the number of levels gained.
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
		if is_max_level(max_level):
			xp = 0
			break
	pending_level_ups += gained
	return gained


## Whether the hero has reached `max_level` (0 means no cap).
func is_max_level(max_level: int) -> bool:
	return max_level > 0 and level >= max_level


## Spends one pending level-up: every stat rises by a roll from its
## potential. Returns each stat's rise, or nothing if there was no pending
## level-up.
func apply_level_up(rng: RandomNumberGenerator) -> Dictionary:
	if pending_level_ups <= 0:
		return {}
	pending_level_ups -= 1
	return _raise_stats(rng)


## Levels up immediately, without XP. Used when generating heroes who start
## above level 1.
func grant_level(rng: RandomNumberGenerator) -> void:
	level += 1
	_raise_stats(rng)


func _raise_stats(rng: RandomNumberGenerator) -> Dictionary:
	var gains := {}
	for stat in Stat.values():
		gains[stat] = roll_stat_gain(stat, rng)
		stats[stat] += gains[stat]
	return gains


# ----- contracts -----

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


## Picks a random assist (MoveRules.roll_assist).
func roll_assist_move(rng: RandomNumberGenerator) -> void:
	assist_move = MoveRules.roll_assist(rng)


## How good the hero is likely to become: their average stat, plus
## OUTLOOK_PER_STAR per potential star for the levels they have left. AI
## teams re-sign, release, sign and trade by it.
func outlook() -> float:
	var left := 1.0 - float(level - 1) / (LeagueRules.MAX_LEVEL - 1)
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


## Which way recent form is moving the hero's trade value: 1 up, -1 down,
## 0 for not enough to notice.
func form_trend() -> int:
	return int(signf(form())) if absf(form()) >= FORM_TREND_THRESHOLD else 0


## Average of the stats.
func overall_rating() -> float:
	var total := 0
	for stat in Stat.values():
		total += stats[stat]
	return float(total) / Stat.size()


## Average potential, rounded to the nearest half star (the draft board
## shows half stars).
func overall_potential() -> float:
	var total := 0
	for stat in Stat.values():
		total += potential[stat]
	return snappedf(float(total) / Stat.size(), 0.5)


## The stat with the highest potential. Ties go to the higher current value.
func best_stat() -> Stat:
	var best: Stat = Stat.VITALITY
	for stat in Stat.values():
		if potential[stat] > potential[best] \
				or (potential[stat] == potential[best] and stats[stat] > stats[best]):
			best = stat
	return best
