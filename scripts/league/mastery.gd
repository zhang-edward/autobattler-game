class_name Mastery
extends RefCounted

## Mastery (1 to 4, shown as "Mastery 2" or "M2") on a hero's attacks,
## assist, reaction and super. The code calls a mastery level its rank.
## A rank sets how hard the move hits (or how strong it is, for moves that
## don't deal damage) and how short its cooldown is. Every move starts at
## rank I. Heroes keep their ranks in Hero.ranks, keyed by move_key(),
## ASSIST, REACTION or SUPER.
##
## Moves earn mastery points by being used in fights (points_for below,
## counted in EntityConfig.add_mastery), and rank up at RANK_POINTS. A
## league caps the rank (LeagueRules.rank_cap); points keep building past
## the cap and the rank catches up on promotion.
##
## Only 5-star heroes' attacks reach rank IV. Assists, reactions and supers
## top out at rank III. Rank IV also gives an attack one effect, set by its
## attack type (rank_iv_hit, projectile_speed, rank_iv_text).

const MIN_RANK := 1
const MAX_RANK := 4
## Assists, reactions and supers.
const MAX_SUPPORT_RANK := 3

const ASSIST := "assist"
const REACTION := "reaction"
const SUPER := "super"


# TUNE: mastery points per use. An attack earns ATTACK_POINTS each time it
# lands (hit or blocked; once per use, however many hits it has); the
# assist when it's called, the reaction when it fires and the super when
# it's used.
const ATTACK_POINTS := 1
const ASSIST_POINTS := 3
const REACTION_POINTS := 3
const SUPER_POINTS := 5
# TUNE: mastery rate by stars (index = stars): a hero's mastery points are
# multiplied by this, so higher-star heroes rank up faster.
const STAR_RATE: Array[float] = [1.0, 0.6, 0.8, 1.0, 1.25, 1.5]
## Stars a hero needs for rank IV attacks.
const RANK_IV_STARS := 5
# TUNE: total points needed for each rank (index = rank). A lead's most
# used attack earns about 30 a match and an average one about 18, so it
# reaches II in its first season and III in about three; assists,
# reactions and supers earn about 20.
const RANK_POINTS: Array[int] = [0, 0, 150, 700, 1800]

# TUNE: rank IV effects, one per attack type. Strikes knock down more often,
# Aerials launch harder, Wall Slams always slam (a knockdown, so they go
# through a block into the wall), Grabs can't be broken by Grab Break, and
# projectiles fly faster.
const IV_STRIKE_KNOCKDOWN := 0.35
const IV_AERIAL_LAUNCH := 1.35
const IV_PROJECTILE_SPEED := 1.5

# TUNE: by rank (index 0 unused). Damage multiplies every hit the move
# deals, to health and poise. Cooldown multiplies its cooldown.
const DAMAGE: Array[float] = [1.0, 1.0, 1.5, 2.0, 2.5]
const COOLDOWN: Array[float] = [1.0, 1.0, 0.85, 0.7, 0.6]
# TUNE: what doesn't deal damage in a super (Mind Surge's heal, Power Up's
# length) grows by this instead of DAMAGE.
const SUPER_EFFECT: Array[float] = [1.0, 1.0, 1.25, 1.5, 1.5]
# TUNE: boost assists don't deal damage. Heal heals more (6% -> 8% -> 10%)
# and Invulnerability lasts longer (3s -> 4s -> 5s) by BOOST_STRENGTH;
# Damage Boost and Speed Boost keep their length (so they never cover the
# whole cooldown) and their bonus grows by BOOST_BONUS instead (+100% ->
# +125% -> +150% damage, +80% -> +100% -> +120% speed). Only mastery 3
# shortens their cooldown.
const BOOST_STRENGTH: Array[float] = [1.0, 1.0, 4.0 / 3.0, 5.0 / 3.0, 5.0 / 3.0]
const BOOST_BONUS: Array[float] = [1.0, 1.0, 1.25, 1.5, 1.5]
const BOOST_COOLDOWN: Array[float] = [1.0, 1.0, 1.0, 0.85, 0.85]
# TUNE: Refresh only gets a shorter cooldown: 12s -> 10s -> 8s.
const REFRESH_COOLDOWN: Array[float] = [1.0, 1.0, 10.0 / 12.0, 8.0 / 12.0, 8.0 / 12.0]


## The key an attack's rank is kept under.
static func move_key(ability: Ability) -> String:
	return "move:" + ability.ability_name


## The rank `points` reach, up to `max_rank`.
static func rank_for_points(points: int, max_rank: int) -> int:
	var rank := MIN_RANK
	while rank < max_rank and points >= RANK_POINTS[rank + 1]:
		rank += 1
	return rank


## Points needed for the rank after `rank`, or -1 at MAX_RANK.
static func points_for_next(rank: int) -> int:
	return RANK_POINTS[rank + 1] if rank < MAX_RANK else -1


## How far `points` are from `rank` to the next rank, 0 to 1 (1 when the
## next rank is out of reach).
static func progress(points: int, rank: int, max_rank: int) -> float:
	if rank >= max_rank:
		return 1.0
	var from := RANK_POINTS[rank]
	return clampf(float(points - from) / (RANK_POINTS[rank + 1] - from), 0.0, 1.0)


## The highest rank the move under `key` can ever reach for a hero of
## `stars`: rank IV is for 5-star heroes' attacks.
static func max_rank_for(key: String, stars: int) -> int:
	return MAX_RANK if stars >= RANK_IV_STARS and key.begins_with("move:") else MAX_SUPPORT_RANK


## How much of the mastery a use earns a hero of `stars` gets (STAR_RATE).
static func star_rate(stars: int) -> float:
	return STAR_RATE[clampi(stars, 1, 5)]


## "M2".
static func short_text(rank: int) -> String:
	return "M%d" % clampi(rank, MIN_RANK, MAX_RANK)


## "Mastery 2".
static func long_text(rank: int) -> String:
	return "Mastery %d" % clampi(rank, MIN_RANK, MAX_RANK)


## e.g. "Big Punch M2". Mastery 1 shows the bare name.
static func label(move_name: String, rank: int) -> String:
	return move_name if rank <= MIN_RANK else "%s %s" % [move_name, short_text(rank)]


static func super_effect_scale(rank: int) -> float:
	return SUPER_EFFECT[clampi(rank, MIN_RANK, MAX_RANK)]


static func damage_scale(rank: int) -> float:
	return DAMAGE[clampi(rank, MIN_RANK, MAX_RANK)]


static func cooldown_scale(rank: int) -> float:
	return COOLDOWN[clampi(rank, MIN_RANK, MAX_RANK)]


## A boost assist's heal and Invulnerability's length multiplier.
static func boost_strength(rank: int) -> float:
	return BOOST_STRENGTH[clampi(rank, MIN_RANK, MAX_RANK)]


## How much bigger Damage Boost's and Speed Boost's bonus is.
static func boost_bonus(rank: int) -> float:
	return BOOST_BONUS[clampi(rank, MIN_RANK, MAX_RANK)]


## The cooldown multiplier for `ability` at `rank`.
static func cooldown_scale_for(ability: Ability, rank: int) -> float:
	var boost := ability as BoostAssist
	if boost == null:
		return cooldown_scale(rank)
	return REFRESH_COOLDOWN[clampi(rank, MIN_RANK, MAX_RANK)] if boost.refresh \
		else BOOST_COOLDOWN[clampi(rank, MIN_RANK, MAX_RANK)]

# ----- rank IV -----

## `hit` as an attack of `attack_type` at `rank` lands it: unchanged below
## rank IV, otherwise a copy with the attack type's rank IV effect.
static func rank_iv_hit(hit: HitConfig, attack_type: int, rank: int) -> HitConfig:
	if hit == null or rank < MAX_RANK:
		return hit
	var iv := hit.duplicate() as HitConfig
	match attack_type:
		Ability.AttackType.STRIKE:
			iv.knockdown_chance = minf(hit.knockdown_chance + IV_STRIKE_KNOCKDOWN, 1.0)
		Ability.AttackType.AERIAL:
			iv.launch = hit.launch * IV_AERIAL_LAUNCH
		Ability.AttackType.WALL_SLAM:
			iv.knockdown_chance = 1.0
		Ability.AttackType.GRAB:
			iv.unbreakable = true
	return iv


## How much faster a projectile thrown by an attack at `rank` flies.
static func projectile_speed(rank: int) -> float:
	return IV_PROJECTILE_SPEED if rank >= MAX_RANK else 1.0


## What rank IV adds to an attack of `attack_type`, e.g. "Always slams into
## the wall".
static func rank_iv_text(attack_type: int) -> String:
	match attack_type:
		Ability.AttackType.STRIKE:
			return "+%d%% knockdown chance" % roundi(IV_STRIKE_KNOCKDOWN * 100)
		Ability.AttackType.AERIAL:
			return "Launches %d%% harder" % roundi((IV_AERIAL_LAUNCH - 1.0) * 100)
		Ability.AttackType.WALL_SLAM:
			return "Always slams into the wall"
		Ability.AttackType.GRAB:
			return "Can't be broken by Grab Break"
		Ability.AttackType.PROJECTILE:
			return "Flies %d%% faster" % roundi((IV_PROJECTILE_SPEED - 1.0) * 100)
	return ""
