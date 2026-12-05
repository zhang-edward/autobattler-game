class_name LeagueTier
extends RefCounted

## Rules that change by league tier. Values marked TUNE are placeholders
## until balancing.

enum Tier { ROOKIE, PRO, ELITE }

const NAMES := {
	Tier.ROOKIE: "Rookie League",
	Tier.PRO: "Pro League",
	Tier.ELITE: "Elite League",
}

## Heroes per side in a fight: the lead plus tag-ins.
const FIGHT_SIZE := {
	Tier.ROOKIE: 2,
	Tier.PRO: 3,
	Tier.ELITE: 4,
}

# TUNE: there's no salary cap (the player pays salaries from match money,
# see Finances). AI teams don't track money; this only keeps the salaries
# of the heroes they're generated with, sign and re-sign reasonable.
const AI_PAYROLL_BUDGET := {
	Tier.ROOKIE: 400,
	Tier.PRO: 600,
	Tier.ELITE: 800,
}

# TUNE: level range for heroes on generated (AI) teams at the start of a season.
const GENERATED_LEVEL_RANGE := {
	Tier.ROOKIE: Vector2i(1, 6),
	Tier.PRO: Vector2i(5, 12),
	Tier.ELITE: Vector2i(10, 20),
}

## The highest level a hero can reach while their team plays in the league.
## Moving up a league raises it.
const LEVEL_CAP := {
	Tier.ROOKIE: 10,
	Tier.PRO: 15,
	Tier.ELITE: 20,
}

# TUNE: how many heroes AI teams carry: at least a full fight's worth, at
# most Team.MAX_ROSTER. Each team rolls its own when the league is made, and
# again each offseason to top up to (they never cut down to it).
const AI_ROSTER_SIZE := {
	Tier.ROOKIE: Vector2i(2, 4),
	Tier.PRO: Vector2i(4, 6),
	Tier.ELITE: Vector2i(5, 6),
}

# TUNE: multiplies hero salaries, so stronger leagues pay more.
const SALARY_MULTIPLIER := {
	Tier.ROOKIE: 1.0,
	Tier.PRO: 1.5,
	Tier.ELITE: 2.0,
}


static func display_name(tier: Tier) -> String:
	return NAMES[tier]


static func fight_size(tier: Tier) -> int:
	return FIGHT_SIZE[tier]


static func tag_in_count(tier: Tier) -> int:
	return FIGHT_SIZE[tier] - 1


static func ai_payroll_budget(tier: Tier) -> int:
	return AI_PAYROLL_BUDGET[tier]


static func generated_level_range(tier: Tier) -> Vector2i:
	return GENERATED_LEVEL_RANGE[tier]


static func level_cap(tier: Tier) -> int:
	return LEVEL_CAP[tier]


static func ai_roster_size_range(tier: Tier) -> Vector2i:
	return AI_ROSTER_SIZE[tier]


static func salary_multiplier(tier: Tier) -> float:
	return SALARY_MULTIPLIER[tier]


static func trades_unlocked(_tier: Tier) -> bool:
	return true


static func free_agency_unlocked(_tier: Tier) -> bool:
	return true


static func negotiation_unlocked(tier: Tier) -> bool:
	return tier >= Tier.PRO


static func is_top_tier(tier: Tier) -> bool:
	return tier == Tier.ELITE


## The tier a champion is promoted to. The top tier promotes to itself.
static func next_tier(tier: Tier) -> Tier:
	return mini(tier + 1, Tier.ELITE) as Tier
