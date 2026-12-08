class_name ExpRules
extends RefCounted

## How heroes earn EXP from matches. Every hero in a match's box score gets
## EXP: more for a win, a bonus for the MVP, less if they never got into
## the fight. AI heroes left out of the lineup still get PRACTICE_XP, so AI
## benches develop over a career; the player's bench gets nothing. AI teams spend their level-ups (and move picks) straight away;
## the player's wait for them to pick (Hero.pending_level_ups,
## Hero.pending_move_picks).

# TUNE: EXP per match. A level takes Hero.XP_PER_LEVEL x level, so early
# levels come every couple of matches and later ones slow down.
const WIN_XP := 120
const LOSS_XP := 60
const MVP_BONUS := 40
## Share of the EXP for a hero who was in the lineup but never fought
## (never tagged in).
const BENCH_SHARE := 0.5
# TUNE: EXP for an AI hero who wasn't in the lineup.
const PRACTICE_XP := 40
# TUNE: Growth multiplies all the EXP a hero earns by
# (scale + Growth) / (scale + baseline): 3 -> 0.87x, 8 -> 1x, 20 -> 1.32x.
const GROWTH_SCALE := 30.0
const GROWTH_BASELINE := 8.0


## The EXP multiplier from `growth`.
static func growth_multiplier(growth: float) -> float:
	return (GROWTH_SCALE + growth) / (GROWTH_SCALE + GROWTH_BASELINE)


## One hero's EXP from a match, with their level and EXP before and after.
class Award:
	extends RefCounted

	var hero: Hero
	var xp := 0
	var level_before := 1
	var xp_before := 0
	var level_after := 1
	var xp_after := 0

	func levels_gained() -> int:
		return level_after - level_before


## Every award is scaled by the hero's Growth (growth_multiplier).
## Gives EXP to every hero in the match's box score and stores the awards
## on the match. AI heroes level up on their own (weighted by potential).
## Heroes at `max_level` (the league's level cap) get none.
static func award_match(match_: LeagueMatch, rng: RandomNumberGenerator, max_level := 0) -> void:
	match_.xp_awards.clear()
	var box := match_.box_score
	if box == null:
		return
	var winner := match_.winner()
	var in_lineup := {}
	for line in box.lines:
		in_lineup[line.hero] = true
		var xp := xp_for(line, line.team == winner, line.hero == box.mvp)
		match_.xp_awards.append(_give(line.hero, line.team, xp, max_level, rng))
	for team: Team in [match_.team_a, match_.team_b]:
		if team.is_player:
			continue
		for hero: Hero in team.roster:
			if not in_lineup.has(hero):
				match_.xp_awards.append(_give(hero, team, PRACTICE_XP, max_level, rng))


static func _give(hero: Hero, team: Team, xp: int, max_level: int, rng: RandomNumberGenerator) -> Award:
	var award := Award.new()
	award.hero = hero
	award.xp = 0 if hero.is_max_level(max_level) else roundi(xp * growth_multiplier(hero.get_stat(Hero.Stat.GROWTH)))
	award.level_before = hero.level
	award.xp_before = hero.xp
	hero.add_xp(award.xp, max_level)
	award.level_after = hero.level
	award.xp_after = hero.xp
	if not team.is_player:
		while hero.pending_level_ups > 0:
			hero.apply_level_up(hero.pick_ai_level_up_stat(rng), rng)
		while hero.pending_move_picks > 0:
			MoveRules.ai_learn(hero, rng)
	return award


static func xp_for(line: BoxScore.Line, won: bool, was_mvp: bool) -> int:
	var xp := float(WIN_XP if won else LOSS_XP)
	if was_mvp:
		xp += MVP_BONUS
	if line.damage_dealt == 0 and line.damage_taken == 0 and line.healing == 0:
		xp *= BENCH_SHARE
	return roundi(xp)
