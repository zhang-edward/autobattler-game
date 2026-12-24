class_name BlastBonus
extends ComboBonus

## Hits everyone else near the target and knocks them down.

const LAUNCH := Vector2(400.0, -350.0)

@export var damage := 15
@export var radius := 300.0

func get_effect_text() -> String:
	return "AOE blast"

func get_icon() -> String:
	return "blast"

func on_landed(user: SkirmishEntity, target: SkirmishEntity) -> void:
	EffectManager.spawn_blast(target.global_position, radius)
	for other in user.brain.opponents():
		var offset := other.global_position - target.global_position
		offset.y /= IsometryUtils.DEPTH_SCALE
		if other != target and offset.length() <= radius:
			other.take_hit(HitConfig.create(damage, LAUNCH, true), user)
