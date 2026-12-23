class_name LeagueRules
extends RefCounted

## Rules that change by league. The player starts in the Rookie League, and
## winning a league's title moves them up to the next one (League.tier).
## Values marked TUNE are placeholders until balancing.

enum Tier { ROOKIE, INTERMEDIATE, PRO }

const NAMES := {
	Tier.ROOKIE: "Rookie League",
	Tier.INTERMEDIATE: "Intermediate League",
	Tier.PRO: "Pro League",
}

## The first league with trades (AI teams don't trade before it either), and
## the first where the player can sign free agents.
const TRADING_UNLOCKS_IN := Tier.INTERMEDIATE
## The first league where heroes get injured.
const INJURIES_FROM := Tier.INTERMEDIATE
const FREE_AGENTS_UNLOCK_IN := Tier.PRO

const TEAM_COUNT := {
	Tier.ROOKIE: 8,
	Tier.INTERMEDIATE: 12,
	Tier.PRO: 16,
}

## Teams that make the post-season (Bracket.FIRST_ROUND_SEEDS has the sizes
## a bracket can be).
const PLAYOFF_TEAMS := {
	Tier.ROOKIE: 4,
	Tier.INTERMEDIATE: 8,
	Tier.PRO: 8,
}

## Heroes per side in a fight: the lead plus the supports.
const FIGHT_SIZE := {
	Tier.ROOKIE: 2,
	Tier.INTERMEDIATE: 3,
	Tier.PRO: 4,
}

## The highest mastery rank a move can use while its hero's team plays in
## the league (Mastery). Rank IV only exists for 5-star attacks.
const RANK_CAP := {
	Tier.ROOKIE: 2,
	Tier.INTERMEDIATE: 3,
	Tier.PRO: 4,
}
## The highest level a hero can reach while their team plays in the league
## (LevelRules).
const LEVEL_CAP := {
	Tier.ROOKIE: 8,
	Tier.INTERMEDIATE: 14,
	Tier.PRO: 20,
}

# Seasoning: how much mastery a generated hero's moves already have, in
# points per move before their star rate (LeagueGenerator.season_hero).
# About 30 points is a match's worth for a lead's most-used attack.

# TUNE: each AI team gets a seasoning in this range, and its heroes are
# within LeagueGenerator.TEAM_SEASONING_SPREAD of it, so some teams are
# veteran-heavy and others young.
const TEAM_SEASONING_RANGE := {
	Tier.ROOKIE: Vector2i(0, 90),
	Tier.INTERMEDIATE: Vector2i(250, 700),
	Tier.PRO: Vector2i(700, 1400),
}
# TUNE: the seasoning of the free agents a league starts with.
const FREE_AGENT_SEASONING_RANGE := {
	Tier.ROOKIE: Vector2i(0, 140),
	Tier.INTERMEDIATE: Vector2i(150, 600),
	Tier.PRO: Vector2i(500, 1200),
}
# TUNE: the seasoning of a hero who joins the player's team when it's short
# of a full fight.
const FILL_IN_SEASONING_RANGE := {
	Tier.ROOKIE: Vector2i(40, 120),
	Tier.INTERMEDIATE: Vector2i(300, 450),
	Tier.PRO: Vector2i(750, 950),
}
# TUNE: seasoning added to draft prospects, so they can keep up in stronger
# leagues.
const PROSPECT_SEASONING_BONUS := {
	Tier.ROOKIE: 0,
	Tier.INTERMEDIATE: 150,
	Tier.PRO: 400,
}

# TUNE: how many heroes AI teams carry: at least a full fight's worth, at
# most Team.MAX_ROSTER. Each team rolls its own when the league is made, and
# again each offseason to top up to (they never cut down to it).
const AI_ROSTER_SIZE := {
	Tier.ROOKIE: Vector2i(2, 4),
	Tier.INTERMEDIATE: Vector2i(3, 5),
	Tier.PRO: Vector2i(4, 6),
}
# TUNE: there's no salary cap (the player pays salaries from match money,
# see Finances). AI teams don't track money; this only keeps the salaries
# of the heroes they're generated with, sign and re-sign reasonable.
const AI_PAYROLL_BUDGET := {
	Tier.ROOKIE: 250,
	Tier.INTERMEDIATE: 450,
	Tier.PRO: 850,
}
# TUNE: multiplies match pay and post-season bonuses: stronger leagues have
# more and pricier heroes to pay.
const PAY_MULTIPLIER := {
	Tier.ROOKIE: 1.0,
	Tier.INTERMEDIATE: 1.5,
	Tier.PRO: 2.0,
}


static func display_name(tier: Tier) -> String:
	return NAMES[tier]


static func team_count(tier: Tier) -> int:
	return TEAM_COUNT[tier]


static func playoff_teams(tier: Tier) -> int:
	return PLAYOFF_TEAMS[tier]


static func fight_size(tier: Tier) -> int:
	return FIGHT_SIZE[tier]


static func rank_cap(tier: Tier) -> int:
	return RANK_CAP[tier]


static func level_cap(tier: Tier) -> int:
	return LEVEL_CAP[tier]


static func team_seasoning_range(tier: Tier) -> Vector2i:
	return TEAM_SEASONING_RANGE[tier]


static func free_agent_seasoning_range(tier: Tier) -> Vector2i:
	return FREE_AGENT_SEASONING_RANGE[tier]


static func fill_in_seasoning_range(tier: Tier) -> Vector2i:
	return FILL_IN_SEASONING_RANGE[tier]


static func prospect_seasoning_bonus(tier: Tier) -> int:
	return PROSPECT_SEASONING_BONUS[tier]


static func ai_roster_size(tier: Tier) -> Vector2i:
	return AI_ROSTER_SIZE[tier]


static func ai_payroll_budget(tier: Tier) -> int:
	return AI_PAYROLL_BUDGET[tier]


static func pay_multiplier(tier: Tier) -> float:
	return PAY_MULTIPLIER[tier]


static func has_injuries(tier: Tier) -> bool:
	return tier >= INJURIES_FROM


static func trading_unlocked(tier: Tier) -> bool:
	return tier >= TRADING_UNLOCKS_IN


static func free_agents_unlocked(tier: Tier) -> bool:
	return tier >= FREE_AGENTS_UNLOCK_IN


static func is_top_tier(tier: Tier) -> bool:
	return tier == Tier.PRO


## The league a champion moves up to. The top one leads to itself.
static func next_tier(tier: Tier) -> Tier:
	return mini(tier + 1, Tier.PRO) as Tier
