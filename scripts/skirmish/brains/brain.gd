class_name Brain
extends Node

# How close to a wall counts as being against it
const WALL_DISTANCE := 10.0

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

# Virtual. The ability's combo bonus, if the moves landed before it charged it.
func charged_bonus(_ability: Ability) -> ComboBonus:
	return null

# Virtual. Added to every hit of the ability in use.
func extra_damage() -> int:
	return 0

# Virtual. Multiplies every hit of the ability in use.
func damage_scale() -> float:
	return 1.0

# Virtual. Whether the entity gets up at once this time it's exhausted.
func recovers_from_exhaustion() -> bool:
	return false

# Virtual. Whether the ability in use hits everyone twice.
func hits_twice() -> bool:
	return false

# Virtual. Called once per use, on the ability's first hit.
func ability_landed(_ability: Ability) -> void:
	pass

# Virtual. Called when an ability is over and never hit.
func ability_missed(_ability: Ability) -> void:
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

## Who they're fighting, or null.
func opponent() -> SkirmishEntity:
	var others := opponents()
	return null if others.is_empty() else others[0]

## Whether there's a wall right next to them on that side (-1 or 1).
func is_against_wall(side: float) -> bool:
	return entity.test_move(entity.global_transform, Vector2(side * WALL_DISTANCE, 0.0))
