class_name HealingFactor
extends Passive

const HEAL_PER_TICK := 10

func _init() -> void:
	passive_name = "Healing Factor"
	works_on_bench = true

func on_tick(entity: SkirmishEntity) -> void:
	if entity.is_active or entity.skirmish == null:
		return
	var health := entity.skirmish.health_for(entity.side)
	if health != null:
		health.heal(HEAL_PER_TICK)

func get_description() -> String:
	return "%s: While benched, heal the team %d per second." % [passive_name, HEAL_PER_TICK]
