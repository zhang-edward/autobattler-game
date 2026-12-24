class_name StaggerBonus
extends ComboBonus

@export var seconds := 1.5

func get_effect_text() -> String:
	return "stagger"

func get_icon() -> String:
	return "stagger"

func on_hit(_user: SkirmishEntity, target: SkirmishEntity, _damage: int, _damage_before: int) -> void:
	target.stagger(seconds)
