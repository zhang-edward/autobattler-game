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


## e.g. "Heals 6%" or "+30% dmg · 6s".
func power_text() -> String:
	var parts: Array[String] = []
	if heal > 0.0:
		parts.append("Heals %d%%" % roundi(heal * 100.0))
	if refresh:
		parts.append("Resets cooldowns")
	if damage != 1.0:
		parts.append("+%d%% dmg" % roundi((damage - 1.0) * 100.0))
	if speed != 1.0:
		parts.append("+%d%% speed" % roundi((speed - 1.0) * 100.0))
	if seconds > 0.0:
		parts.append("%ds" % roundi(seconds))
	return " · ".join(parts)


## Whether it's worth calling now: a heal waits until none of it would be
## wasted, and a refresh until enough of the lead's moves (`cooling`) are on
## cooldown. Used by the AI and the paper fight.
func is_useful(health: TeamHealth, cooling: int) -> bool:
	if refresh and cooling < REFRESH_MIN_MOVES:
		return false
	return heal <= 0.0 or health.fraction() <= 1.0 - heal


## Gives `lead` the boost, if there is one, from the benched hero `by`. The
## heal is up to the caller.
func boost(lead: EntityConfig, by: EntityConfig) -> void:
	if seconds > 0.0:
		lead.add_boost(boost_name, seconds, damage, speed, 0.0 if invulnerable else 1.0, 1.0, false, speed, by)
