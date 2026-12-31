class_name MultiHitAbility
extends Ability

## Played in order. Each step strikes on its animation's active marker.
@export var steps: Array[MultiHitStep] = []

func get_hit() -> HitConfig:
	return steps[0].hitbox.hit

func get_hits() -> Array[HitConfig]:
	var hits: Array[HitConfig] = []
	for step in steps:
		if not hits.has(step.hitbox.hit):
			hits.append(step.hitbox.hit)
	return hits

func get_hit_count() -> int:
	return steps.size()
