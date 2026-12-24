class_name Training
extends RefCounted

## Training: the only way heroes get stronger. The player pays for each
## session on the Training tab, up to WEEKLY_SESSIONS a week for the whole
## team (League.train_stat, train_move, start_learning). A session does one of:
## - raises a stat by a random amount, up to a ceiling set by the hero's
##   stars (STAT_GAIN_MAX). Each one costs more than the last.
## - gives one move EXP toward its next mastery (Mastery.RANK_POINTS), also
##   random up to a ceiling set by stars, up to the league's mastery cap.
## - teaches a new attack, one of CHOICES offered, while they have room
##   (Hero.attack_limit).
## AI teams don't pay: some of their heroes train each week (auto_train).
## Generated heroes have already done some (LeagueGenerator.season_hero).

const WEEKLY_SESSIONS := 4
const CHOICES := 3

# TUNE: the least and most a session adds to each stat, the most by stars
# (index = stars).
const STAT_GAIN_MIN := {
	HeroStats.Stat.VITALITY: 2,
	HeroStats.Stat.DEFENSE: 1,
	HeroStats.Stat.DAMAGE: 1,
	HeroStats.Stat.P_DAMAGE: 1,
	HeroStats.Stat.SPEED: 1,
}
const STAT_GAIN_MAX := {
	HeroStats.Stat.VITALITY: [4, 4, 6, 8, 10, 12],
	HeroStats.Stat.DEFENSE: [2, 2, 2, 3, 4, 5],
	HeroStats.Stat.DAMAGE: [2, 2, 3, 4, 5, 6],
	HeroStats.Stat.P_DAMAGE: [2, 2, 3, 4, 5, 6],
	HeroStats.Stat.SPEED: [2, 2, 3, 4, 5, 6],
}
# TUNE: the least and most EXP a session gives a move.
const MOVE_EXP_MIN := 20
const MOVE_EXP_MAX: Array[int] = [30, 30, 38, 46, 55, 65]

# TUNE: prices. A stat session costs STAT_COST plus STAT_COST_STEP for each
# time the hero has trained that stat before; a move session goes by the
# move's mastery (index); a new attack by how many they know.
const STAT_COST := 10
const STAT_COST_STEP := 3
const MOVE_COST: Array[int] = [10, 10, 20, 35]
const LEARN_COST_PER_ATTACK := 12

# TUNE: AI teams' sessions a week. A hero who's trained a lot trains less
# often: at AI_FADE sessions, half the time.
const AI_SESSIONS := {
	LeagueRules.Tier.ROOKIE: 1,
	LeagueRules.Tier.INTERMEDIATE: 3,
	LeagueRules.Tier.PRO: 4,
}
const AI_FADE := 40.0
# TUNE: what auto_train goes for: a new attack this often (with room for
# one), otherwise a stat this often, otherwise a move, usually the one
# closest to its next mastery.
const AUTO_LEARN_CHANCE := 0.12
const AUTO_STAT_CHANCE := 0.5
const AUTO_FOCUS_CHANCE := 0.8


## What a session on a move did.
class MoveResult:
	extends RefCounted

	var hero: Hero
	## The move's rank key (Mastery).
	var key := ""
	var points_before := 0
	var gained := 0
	var rank_before := Mastery.MIN_RANK
	var rank_after := Mastery.MIN_RANK

	func ranked_up() -> bool:
		return rank_after > rank_before


# ----- prices -----

static func stat_cost(hero: Hero, stat: HeroStats.Stat) -> int:
	return STAT_COST + STAT_COST_STEP * hero.stat_sessions.get(stat, 0)


static func move_cost(hero: Hero, key: String) -> int:
	return MOVE_COST[mini(hero.rank_of(key), MOVE_COST.size() - 1)]


static func learn_cost(hero: Hero) -> int:
	return LEARN_COST_PER_ATTACK * hero.moves.size()


# ----- sessions -----

## Whether the move under `key` is as far as `rank_cap` or the hero lets it go.
static func move_maxed(hero: Hero, key: String, rank_cap: int) -> bool:
	return hero.rank_of(key) >= mini(hero.max_rank_for(key), rank_cap)


## Whether there's an attack `hero` could still learn.
static func can_learn(hero: Hero) -> bool:
	return hero.moves.size() < hero.attack_limit() and LeagueGenerator.all_abilities().any(func(a: Ability) -> bool:
		return MoveRules.learnable(a, hero.archetype, hero.moves))


## Raises `stat`. Returns by how much.
static func train_stat(hero: Hero, stat: HeroStats.Stat, rng: RandomNumberGenerator) -> int:
	var gain := rng.randi_range(STAT_GAIN_MIN[stat], STAT_GAIN_MAX[stat][clampi(hero.stars, 1, 5)])
	hero.stats[stat] = hero.stat(stat) + gain
	hero.stat_sessions[stat] = hero.stat_sessions.get(stat, 0) + 1
	hero.sessions += 1
	return gain


static func train_move(hero: Hero, key: String, rank_cap: int, rng: RandomNumberGenerator) -> MoveResult:
	var result := MoveResult.new()
	result.hero = hero
	result.key = key
	result.points_before = hero.points_of(key)
	result.rank_before = hero.rank_of(key)
	result.gained = rng.randi_range(MOVE_EXP_MIN, MOVE_EXP_MAX[clampi(hero.stars, 1, 5)])
	result.rank_after = hero.add_mastery(key, result.gained, rank_cap)
	hero.sessions += 1
	return result


static func learn_attack(hero: Hero, ability: Ability) -> void:
	hero.learn(ability)
	hero.sessions += 1


## One session picked for the hero: AI teams, and the past of generated
## heroes.
static func auto_train(hero: Hero, rank_cap: int, rng: RandomNumberGenerator) -> void:
	if hero.moves.size() < hero.attack_limit() and rng.randf() < AUTO_LEARN_CHANCE:
		var ability := MoveRules.roll_new_attack(hero.archetype, hero.moves, rng)
		if ability != null:
			learn_attack(hero, ability)
			return
	var keys := hero.mastery_keys().filter(func(key: String) -> bool: return not move_maxed(hero, key, rank_cap))
	if keys.is_empty() or rng.randf() < AUTO_STAT_CHANCE:
		train_stat(hero, rng.randi_range(0, HeroStats.Stat.size() - 1) as HeroStats.Stat, rng)
		return
	var key: String = keys[rng.randi_range(0, keys.size() - 1)]
	if rng.randf() < AUTO_FOCUS_CHANCE:
		for other: String in keys:
			if Mastery.points_to_next(hero.points_of(other), hero.rank_of(other)) < Mastery.points_to_next(hero.points_of(key), hero.rank_of(key)):
				key = other
	train_move(hero, key, rank_cap, rng)


## An AI team's week of training.
static func train_ai_team(team: Team, tier: LeagueRules.Tier, rng: RandomNumberGenerator) -> void:
	if team.roster.is_empty():
		return
	for i in AI_SESSIONS[tier]:
		var hero: Hero = team.roster[rng.randi_range(0, team.roster.size() - 1)]
		if rng.randf() < AI_FADE / (AI_FADE + hero.sessions):
			auto_train(hero, LeagueRules.rank_cap(tier), rng)
