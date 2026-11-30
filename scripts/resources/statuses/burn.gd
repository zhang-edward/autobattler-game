class_name Burn
extends Status

const DAMAGE_PER_STACK := 1

func _init() -> void:
	status_name = "Burn"
	color = Color(1, 0.55, 0.15)
	icon = preload("res://sprites/statuses/burn.png")

func on_tick(entity: SkirmishEntity) -> void:
	if entity.is_active:
		entity.take_status_damage(self, stacks * DAMAGE_PER_STACK)

func get_description() -> String:
	return "%s: Take %d damage per stack each second." % [status_name, DAMAGE_PER_STACK]
