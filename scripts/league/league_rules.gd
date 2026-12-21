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

## The highest level a hero can reach while their team plays in the league.
const LEVEL_CAP := {
	Tier.ROOKIE: 10,
	Tier.INTERMEDIATE: 15,
	Tier.PRO: 20,
}
## The highest level there is, in the top league.
const MAX_LEVEL := 20

## The highest mastery rank a move can use while its hero's team plays in
## the league (Mastery). Rank IV only exists for 5-star attacks.
const RANK_CAP := {
	Tier.ROOKIE: 2,
	Tier.INTERMEDIATE: 3,
	Tier.PRO: 4,
}

# TUNE: each AI team gets a level in this range, and its heroes are within
# LeagueGenerator.TEAM_LEVEL_SPREAD levels of it, so some teams are
# veteran-heavy and others young.
const TEAM_LEVEL_RANGE := {
	Tier.ROOKIE: Vector2i(3, 7),
	Tier.INTERMEDIATE: Vector2i(7, 12),
	Tier.PRO: Vector2i(12, 18),
}
# TUNE: the levels of the free agents a league starts with.
const FREE_AGENT_LEVEL_RANGE := {
	Tier.ROOKIE: Vector2i(1, 7),
	Tier.INTERMEDIATE: Vector2i(5, 12),
	Tier.PRO: Vector2i(9, 17),
}
# TUNE: the level of a hero who joins the player's team when it's short of
# a full fight.
const FILL_IN_LEVEL_RANGE := {
	Tier.ROOKIE: Vector2i(2, 5),
	Tier.INTERMEDIATE: Vector2i(6, 9),
	Tier.PRO: Vector2i(11, 14),
}
# TUNE: levels added to draft prospects, so they can keep up in stronger
# leagues.
const PROSPECT_LEVEL_BONUS := {
	Tier.ROOKIE: 0,
	Tier.INTERMEDIATE: 3,
	Tier.PRO: 7,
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


static func level_cap(tier: Tier) -> int:
	return LEVEL_CAP[tier]


static func rank_cap(tier: Tier) -> int:
	return RANK_CAP[tier]


static func team_level_range(tier: Tier) -> Vector2i:
	return TEAM_LEVEL_RANGE[tier]


static func free_agent_level_range(tier: Tier) -> Vector2i:
	return FREE_AGENT_LEVEL_RANGE[tier]


static func fill_in_level_range(tier: Tier) -> Vector2i:
	return FILL_IN_LEVEL_RANGE[tier]


static func prospect_level_bonus(tier: Tier) -> int:
	return PROSPECT_LEVEL_BONUS[tier]


static func ai_roster_size(tier: Tier) -> Vector2i:
	return AI_ROSTER_SIZE[tier]


static func ai_payroll_budget(tier: Tier) -> int:
	return AI_PAYROLL_BUDGET[tier]


static func pay_multiplier(tier: Tier) -> float:
	return PAY_MULTIPLIER[tier]


static func trading_unlocked(tier: Tier) -> bool:
	return tier >= TRADING_UNLOCKS_IN


static func free_agents_unlocked(tier: Tier) -> bool:
	return tier >= FREE_AGENTS_UNLOCK_IN


static func is_top_tier(tier: Tier) -> bool:
	return tier == Tier.PRO


## The league a champion moves up to. The top one leads to itself.
static func next_tier(tier: Tier) -> Tier:
	return mini(tier + 1, Tier.PRO) as Tier
