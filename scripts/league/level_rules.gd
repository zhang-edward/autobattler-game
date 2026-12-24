class_name LevelRules
extends RefCounted

## Hero levels and EXP. Heroes earn EXP from every match (award_match), times
## their star rate (Mastery.star_rate), and level up from 1 to MAX_LEVEL.
## Each level adds HEALTH_PER_LEVEL health and POISE_PER_LEVEL poise
## (CombatStats). A league caps the level (LeagueRules.level_cap); EXP keeps
## building past the cap and the level catches up on promotion.
##
## Reaching a level in TEACHING_LEVELS teaches an attack, while the hero has
## room for one (Hero.attack_limit). The player picks it from
## CHOICES offered attacks (the Level Up dialog, Hero.pending_attack_picks);
## AI teams' heroes get one straight away.

const MAX_LEVEL := 20
# TUNE: EXP needed from level n to n + 1 is this times n.
const XP_PER_LEVEL := 15
# TUNE: EXP per match, before the star rate: for being in the lineup, for
# the win and for the match MVP. Heroes out of the lineup get none.
const MATCH_XP := 20
const WIN_XP := 10
const MVP_XP := 10
# TUNE: health and poise each level adds.
const HEALTH_PER_LEVEL := 8
const POISE_PER_LEVEL := 3.0
## The levels that teach an attack.
const TEACHING_LEVELS: Array[int] = [3, 6, 10, 15]
## How many attacks the player chooses between.
const CHOICES := 3


## One hero's EXP from a match, with their level before and after.
class Award:
	extends RefCounted

	var hero: Hero
	var xp := 0
	var xp_before := 0
	var level_before := 1
	var level_after := 1

	func leveled_up() -> bool:
		return level_after > level_before


## Total EXP to reach `level`.
static func xp_to_reach(level: int) -> int:
	return XP_PER_LEVEL * level * (level - 1) / 2


## The level `xp` reaches, up to `cap`.
static func level_for_xp(xp: int, cap := MAX_LEVEL) -> int:
	var level := 1
	while level < mini(cap, MAX_LEVEL) and xp >= xp_to_reach(level + 1):
		level += 1
	return level


## How far `xp` is from `level` to the next, 0 to 1.
static func progress(xp: int, level: int) -> float:
	if level >= MAX_LEVEL:
		return 1.0
	var from := xp_to_reach(level)
	return clampf(float(xp - from) / (xp_to_reach(level + 1) - from), 0.0, 1.0)


## How many attacks going from `before` to `after` teaches.
static func attacks_taught(before: int, after: int) -> int:
	return TEACHING_LEVELS.filter(func(l: int) -> bool: return l > before and l <= after).size()


## Gives every hero who played in the match their EXP and stores the awards on the
## match. AI teams' heroes learn their attacks straight away; the player's
## wait for the Level Up dialog.
static func award_match(match_: LeagueMatch, level_cap: int, rng: RandomNumberGenerator) -> void:
	match_.level_awards.clear()
	var box := match_.box_score
	if box == null:
		return
	var winner := match_.winner()
	for line in box.lines:
		var xp := MATCH_XP + (WIN_XP if line.team == winner else 0) + (MVP_XP if line.hero == box.mvp else 0)
		match_.level_awards.append(_give(line.hero, line.team, xp, level_cap, rng))


static func _give(hero: Hero, team: Team, xp: int, level_cap: int, rng: RandomNumberGenerator) -> Award:
	var award := Award.new()
	award.hero = hero
	award.xp = maxi(roundi(xp * Mastery.star_rate(hero.stars)), 1)
	award.xp_before = hero.xp
	award.level_before = hero.level
	hero.add_xp(award.xp, level_cap)
	award.level_after = hero.level
	if not team.is_player:
		hero.learn_pending_attacks(rng)
	return award


## `hero`'s award from the match, or null.
static func award_for(match_: LeagueMatch, hero: Hero) -> Award:
	for award: Award in match_.level_awards:
		if award.hero == hero:
			return award
	return null
