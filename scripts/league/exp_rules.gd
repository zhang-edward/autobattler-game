class_name ExpRules
extends RefCounted

## How heroes earn EXP from matches. Every hero in a match's box score gets
## EXP: more for a win, a bonus for the MVP, less if they never got into
## the fight. AI teams spend their level-ups (and move picks) straight away;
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


## Gives EXP to every hero in the match's box score and stores the awards
## on the match. AI heroes level up on their own (weighted by potential).
## Heroes at `max_level` (the league's level cap) get none.
static func award_match(match_: LeagueMatch, rng: RandomNumberGenerator, max_level := 0) -> void:
	match_.xp_awards.clear()
	var box := match_.box_score
	if box == null:
		return
	var winner := match_.winner()
	for line in box.lines:
		var award := Award.new()
		award.hero = line.hero
		award.xp = 0 if line.hero.is_max_level(max_level) else xp_for(line, line.team == winner, line.hero == box.mvp)
		award.level_before = line.hero.level
		award.xp_before = line.hero.xp
		line.hero.add_xp(award.xp, max_level)
		award.level_after = line.hero.level
		award.xp_after = line.hero.xp
		match_.xp_awards.append(award)
		if not line.team.is_player:
			while line.hero.pending_level_ups > 0:
				line.hero.apply_level_up(line.hero.pick_ai_level_up_stat(rng))
			while line.hero.pending_move_picks > 0:
				MoveRules.ai_learn(line.hero, rng)


static func xp_for(line: BoxScore.Line, won: bool, was_mvp: bool) -> int:
	var xp := float(WIN_XP if won else LOSS_XP)
	if was_mvp:
		xp += MVP_BONUS
	if line.damage_dealt == 0 and line.damage_taken == 0 and line.healing == 0:
		xp *= BENCH_SHARE
	return roundi(xp)
