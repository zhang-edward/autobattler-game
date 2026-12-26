class_name ExplodeBehavior
extends ProjectileBehavior

## Hits every opponent near where the projectile ends, except ones it already hit

@export var radius := 100.0
@export var hit: HitConfig

func on_end(projectile: Projectile) -> void:
	var source := projectile.source
	if hit == null or not is_instance_valid(source):
		return
	var center := projectile.global_position + Vector2(0.0, projectile.height())
	EffectManager.spawn_hit_spark(center, Vector2.RIGHT * projectile.direction, projectile.hit_smear_ramp)
	for target in source.brain.opponents():
		if projectile.has_hit(target):
			continue
		if absf(target.position.x - projectile.position.x) <= radius * SkirmishEntity.BODY_SCALE \
				and absf(target.position.y - projectile.position.y) <= IsometryUtils.Y_AXIS_HIT_RANGE:
			target.take_hit(hit, source, projectile.attack_type, projectile.power, projectile.use, projectile.is_second_hit)
