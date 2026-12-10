class_name LastStand
extends Passive

const MAX_DAMAGE_BONUS := 0.5

func _init() -> void:
	passive_name = "Last Stand"

func damage_dealt_bonus(entity: SkirmishEntity) -> float:
	var health := entity.skirmish.health_for(entity.side) if entity.skirmish != null else null
	return (1.0 - health.fraction()) * MAX_DAMAGE_BONUS if health != null else 0.0

func get_description() -> String:
	return "%s: Deal up to %d%% more damage the lower your team's health is." % [passive_name, roundi(MAX_DAMAGE_BONUS * 100.0)]
