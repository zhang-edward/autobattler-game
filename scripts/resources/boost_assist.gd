class_name BoostAssist
extends Ability

# TUNE: the AI saves a refresh until this many of the lead's moves are on
# cooldown.
const REFRESH_MIN_MOVES := 2

## An assist that helps the lead instead of attacking: heals the team, resets
## the lead's cooldowns, or gives the lead a timed boost
## (EntityConfig.add_boost). The benched hero
## dashes in beside the lead, does it, and dashes back out (see AssistState).

## Names the boost, and picks its icon (BoostIcon.STYLES).
@export var boost_name := ""
## Share of the team's max health healed.
@export var heal := 0.0
## How long the boost lasts. 0 for no boost.
@export var seconds := 0.0
## Multiplies the lead's damage, to health and poise.
@export var damage := 1.0
## Multiplies how fast the lead moves and attacks, and how far they dash.
@export var speed := 1.0
## Hits do nothing to the lead: no damage, poise damage or knockback.
@export var invulnerable := false
## Takes all the lead's moves off cooldown.
@export var refresh := false


func get_description() -> String:
	return description


## e.g. "Heals 6%" or "+100% dmg · 6s" at mastery `rank`.
func power_text(rank := Mastery.MIN_RANK) -> String:
	var parts: Array[String] = []
	if heal > 0.0:
		parts.append("Heals %d%%" % roundi(heal * Mastery.boost_strength(rank) * 100.0))
	if refresh:
		parts.append("Resets cooldowns")
	if damage != 1.0:
		parts.append("+%d%% dmg" % roundi((damage_at(rank) - 1.0) * 100.0))
	if speed != 1.0:
		parts.append("+%d%% speed" % roundi((speed_at(rank) - 1.0) * 100.0))
	if seconds > 0.0:
		parts.append("%ds" % roundi(seconds_at(rank)))
	return " · ".join(parts)


## The damage multiplier at mastery `rank` (Mastery.boost_bonus).
func damage_at(rank: int) -> float:
	return 1.0 + (damage - 1.0) * Mastery.boost_bonus(rank)


func speed_at(rank: int) -> float:
	return 1.0 + (speed - 1.0) * Mastery.boost_bonus(rank)


## How long it lasts: only Invulnerability gets longer with mastery.
func seconds_at(rank: int) -> float:
	return seconds * (Mastery.boost_strength(rank) if invulnerable else 1.0)


## Whether it's worth calling now: a heal waits until none of it would be
## wasted, and a refresh until enough of the lead's moves (`cooling`) are on
## cooldown. Used by the AI and the paper fight.
func is_useful(health: TeamHealth, cooling: int) -> bool:
	if refresh and cooling < REFRESH_MIN_MOVES:
		return false
	return heal <= 0.0 or health.fraction() <= 1.0 - heal


## Gives `lead` the boost, if there is one, from the benched hero `by`, for
## as strong and long as `by`'s mastery makes it. The heal is up to the caller
## (heal_amount).
func boost(lead: EntityConfig, by: EntityConfig) -> void:
	if seconds > 0.0:
		var rank := by.rank_of(Mastery.ASSIST)
		# An injured hero's boost is weaker (EntityConfig.support_scale).
		var weak := by.support_scale()
		var dmg := 1.0 + (damage_at(rank) - 1.0) * weak
		var spd := 1.0 + (speed_at(rank) - 1.0) * weak
		lead.add_boost(boost_name, seconds_at(rank) * (weak if invulnerable else 1.0), dmg, spd, 0.0 if invulnerable else 1.0, 1.0, false, spd, by)


## The share of the team's max health `by`'s heal restores at their rank.
func heal_share(by: EntityConfig) -> float:
	return heal * by.boost_strength()
