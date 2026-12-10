class_name Battery
extends Passive

const MAX_DAMAGE_BONUS := 0.5

func _init() -> void:
	passive_name = "Battery"

func damage_dealt_bonus(entity: SkirmishEntity) -> float:
	var bar := entity.skirmish.pressure_bar_for(entity.side) if entity.skirmish != null else null
	return bar.fraction() * MAX_DAMAGE_BONUS if bar != null else 0.0

func get_description() -> String:
	return "%s: Deal up to %d%% more damage the fuller your team's pressure bar is." % [passive_name, roundi(MAX_DAMAGE_BONUS * 100.0)]
