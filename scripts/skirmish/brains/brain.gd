class_name Brain
extends Node

# Decides what a SkirmishEntity wants to do. The entity assigns itself to `entity` when the
# brain is attached. States that need an intent call get_intent() from their own
# physics_update, so the brain only runs when the entity can act on the result.
var entity: SkirmishEntity

# Virtual. Return the intent for this frame, or null for idle.
func get_intent(_delta: float) -> Intent:
	return null

# Virtual. Called when the entity starts an ability from one of this brain's intents.
func ability_started(_ability: Ability) -> void:
	pass

func opponents() -> Array[SkirmishEntity]:
	var found: Array[SkirmishEntity] = []
	for node in entity.get_parent().get_children():
		var other := node as SkirmishEntity
		if other == null or other == entity or other.is_dead or not other.is_active or other.entity_type == entity.entity_type \
				or other.is_helping:
			continue
		found.append(other)
	return found
