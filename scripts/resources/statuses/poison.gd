class_name Poison
extends Status

const DAMAGE_PER_STACK := 5

func _init() -> void:
	status_name = "Poison"
	color = Color(0.45, 0.85, 0.25)
	icon = preload("res://sprites/statuses/poison.png")

func on_tick(entity: SkirmishEntity) -> void:
	if entity.is_active:
		entity.take_status_damage(self, stacks * DAMAGE_PER_STACK)
	stacks -= 1

func get_description() -> String:
	return "%s: Take %d damage per stack each second. Loses 1 stack each second." % [status_name, DAMAGE_PER_STACK]
