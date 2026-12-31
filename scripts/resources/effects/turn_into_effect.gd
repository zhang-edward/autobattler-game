class_name TurnIntoEffect
extends AbilityEffect

## The move becomes another one after a use.

@export var next: Ability

func get_uses_text() -> String:
	return "Turns into " + ", then ".join(_next_names())

func _next_names() -> Array[String]:
	var names: Array[String] = [next.ability_name]
	for effect in next.effects:
		if effect is TurnIntoEffect:
			names.append_array(effect._next_names())
	return names

func on_used(brain: ChainBrain, ability: Ability) -> void:
	brain.replace(ability, next)

func on_upgraded() -> void:
	next = next.upgraded()
