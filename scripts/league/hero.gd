class_name Hero
extends RefCounted

## A hero in the league: identity, stars, kit and its mastery ranks,
## contract and season stats. Fights read it through
## EntityConfig.from_hero(); their health and poise come from the archetype
## (CombatStats).

enum PowerType { ELEMENTAL, PHYSICAL, PSYCHIC, TRANSFORMATION }

## Each power type has one super move. What they do is in SuperState.
const SUPER_NAMES := {
	PowerType.ELEMENTAL: "Nova Beam",
	PowerType.PHYSICAL: "Rush Combo",
	PowerType.PSYCHIC: "Mind Surge",
	PowerType.TRANSFORMATION: "Power Up",
}

const MIN_STARS := 1
const MAX_STARS := 5

# TUNE: how good a hero is now (overall_rating): RATING_BASE, plus
# RATING_PER_RANK for each rank their kit averages above I, plus
# RATING_PER_STAR for each star above one.
const RATING_BASE := 5.0
const RATING_PER_RANK := 25.0
const RATING_PER_STAR := 2.0
const RATING_PER_LEVEL := 1.0
# TUNE: how teams judge a hero's future (outlook): their rating plus this
# much per star, scaled by how much of their kit still has ranks to gain.
const OUTLOOK_PER_STAR := 6.0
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
## Attacks, openers first. A hero starts with MoveRules.STARTING_ATTACKS
## and learns more at teaching levels (LevelRules), up to attack_limit(). Never replaced. The super comes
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
## A generational draft prospect: always five stars.
var generational := false
## Years old. Everyone ages a year when a season starts, and retires at the
## end of the season they reach retire_age() (RetirementRules).
var age := 20
## Seasons the player has paid to put off their retirement.
var retirement_delays := 0
## Whether they've come out of the Hall of Fame (they can once).
var unretired := false
## Seasons they've started on the player's team.
var player_seasons := 0
## Their totals over every finished season.
var career := HeroCareer.new()
## The season they retired in, e.g. "Season 3", or "" if they haven't.
var retired_text := ""
## Talent, 1 to 5 stars, set when the hero is created and fixed for life:
## how fast their moves gain mastery (Mastery.STAR_RATE) and, at 5 stars,
## rank IV attacks.
var stars := MIN_STARS
## Mastery rank of each move (Mastery.MIN_RANK to MAX_RANK), keyed by
## Mastery.move_key, Mastery.ASSIST, REACTION and SUPER. Missing means rank I.
var ranks: Dictionary[String, int] = {}
## Mastery points earned by each move, under the same keys as `ranks`.
var mastery_points: Dictionary[String, int] = {}
## 1 to LevelRules.MAX_LEVEL. Sets health and poise (CombatStats).
var level := 1
## Total EXP earned (LevelRules.xp_to_reach).
var xp := 0
## Attacks a level-up has taught that the player hasn't picked yet
## (LevelRules, the Level Up dialog).
var pending_attack_picks := 0


func _init() -> void:
	id = _next_id
	_next_id += 1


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
## banked past the old cap count). Returns how many rank-ups that made.
func refresh_ranks(rank_cap: int) -> int:
	var ups := 0
	for key in mastery_points:
		var before := rank_of(key)
		ups += _rerank(key, rank_cap) - before
	return ups


## How many attacks the hero can know (MoveRules.ATTACKS_BY_STARS).
func attack_limit() -> int:
	return MoveRules.attack_limit(stars)


## Learns a random attack they don't know (MoveRules.roll_new_attack), if
## they have room. Returns it, or null.
func learn_attack(rng: RandomNumberGenerator) -> Ability:
	if moves.size() >= attack_limit():
		return null
	var ability := MoveRules.roll_new_attack(archetype, moves, rng)
	if ability == null:
		return null
	learn(ability)
	return ability


## Adds `ability` to their attacks.
func learn(ability: Ability) -> void:
	if moves.has(ability) or moves.size() >= attack_limit():
		return
	moves.append(ability)
	MoveRules.sort_attacks(moves)


# ----- levels -----

## Adds EXP and levels up as far as it reaches, up to `level_cap`. Each
## teaching level reached queues an attack pick. Returns levels gained.
func add_xp(amount: int, level_cap: int) -> int:
	xp += amount
	return refresh_level(level_cap)


## Levels up as far as their EXP reaches under `level_cap` (after a
## promotion, EXP banked past the old cap counts). Returns levels gained.
func refresh_level(level_cap: int) -> int:
	var before := level
	level = maxi(level, LevelRules.level_for_xp(xp, level_cap))
	var room := attack_limit() - moves.size() - pending_attack_picks
	pending_attack_picks += mini(LevelRules.attacks_taught(before, level), maxi(room, 0))
	return level - before


## Picks every pending attack at random (AI teams, generated heroes).
func learn_pending_attacks(rng: RandomNumberGenerator) -> void:
	while pending_attack_picks > 0:
		pending_attack_picks -= 1
		learn_attack(rng)


## Learns `ability` for one pending pick (the Level Up dialog).
func pick_attack(ability: Ability) -> void:
	if pending_attack_picks <= 0:
		return
	pending_attack_picks -= 1
	learn(ability)


func max_health() -> int:
	return CombatStats.max_health(archetype, level)


func max_poise() -> float:
	return CombatStats.max_poise(archetype, level)


func _rerank(key: String, rank_cap: int) -> int:
	var rank := maxi(rank_of(key), Mastery.rank_for_points(points_of(key), mini(max_rank_for(key), rank_cap)))
	ranks[key] = rank
	return rank


## The highest rank the move under `key` can ever reach for this hero.
func max_rank_for(key: String) -> int:
	return Mastery.max_rank_for(key, stars)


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


## How good the hero is likely to become: their rating, plus
## OUTLOOK_PER_STAR per star for the share of their kit still to rank up,
## less as they near retirement (RetirementRules.value_factor). AI teams
## re-sign, release, sign and trade by it.
func outlook() -> float:
	return (overall_rating() + OUTLOOK_PER_STAR * stars * room_to_grow()) * RetirementRules.value_factor(self)


# ----- age and retirement -----

## The age they retire at, later for each paid delay.
func retire_age() -> int:
	return RetirementRules.RETIRE_AGE + retirement_delays


## Whether they retire when this season ends.
func retires_this_season() -> bool:
	return age >= retire_age()


## Seasons they have left before retiring, counting this one.
func seasons_left() -> int:
	return maxi(retire_age() - age + 1, 0)


## The longest contract they can sign that starts in `start_season`, when
## it's `current_season` now: none runs past their retirement.
func max_contract_seasons(start_season: int, current_season: int) -> int:
	return maxi(seasons_left() - (start_season - current_season), 0)


## How much they still have to gain: 1 at level 1 with every move at
## mastery 1, 0 at the top level with every move maxed. Mastery counts
## twice as much as levels.
func room_to_grow() -> float:
	var keys := mastery_keys()
	if keys.is_empty():
		return 0.0
	var left := 0.0
	for key in keys:
		var top := max_rank_for(key)
		left += float(top - rank_of(key)) / (top - Mastery.MIN_RANK)
	var levels_left := float(LevelRules.MAX_LEVEL - level) / (LevelRules.MAX_LEVEL - 1)
	return (2.0 * left / keys.size() + levels_left) / 3.0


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


## The average mastery rank of their kit (attacks, super, assist and
## reaction), 1 to 4.
func average_rank() -> float:
	var keys := mastery_keys()
	if keys.is_empty():
		return float(Mastery.MIN_RANK)
	var total := 0
	for key in keys:
		total += rank_of(key)
	return float(total) / keys.size()


## How good the hero is now, from their mastery and level (RATING_*):
## about 5 for a fresh 1-star hero, 70 for a Pro League star.
func overall_rating() -> float:
	return RATING_BASE + RATING_PER_RANK * (average_rank() - Mastery.MIN_RANK) + RATING_PER_LEVEL * (level - 1) \
		+ RATING_PER_STAR * (stars - MIN_STARS)


## The average mastery points of their kit, before their star rate: how
## seasoned they are. Used to make heroes like them.
func seasoning() -> float:
	var keys := mastery_keys()
	if keys.is_empty():
		return 0.0
	var total := 0
	for key in keys:
		total += points_of(key)
	return total / Mastery.star_rate(stars) / keys.size()
