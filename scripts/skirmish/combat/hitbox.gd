class_name Hitbox
extends Area2D

signal hit_connected

const EFFECT_ANGLE_RANGE := PI / 4

var _life_timer := 0.5
# Dictionary used as hash set, with dummy values (true) for each key
var _collision_exceptions := {}
var _source: SkirmishEntity
var _hit: HitConfig
var _hit_smear_ramp: GradientTexture1D
## The move's Ability.AttackType, or -1 for none (supers).
var _attack_type := -1

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D

func init(pos: Vector2, size: Vector2, lifetime: float, source: SkirmishEntity, hit: HitConfig, hit_smear_ramp: GradientTexture1D, attack_type := -1):
	position = pos
	_collision_shape.shape = RectangleShape2D.new()
	_collision_shape.shape.size = size
	_life_timer = lifetime
	_source = source
	_hit = hit
	_hit_smear_ramp = hit_smear_ramp
	_attack_type = attack_type
	area_entered.connect(_handle_area_entered)

func _process(delta):
	# A frozen source holds its hitboxes too, so hitstop doesn't eat their lifetime
	if is_instance_valid(_source):
		delta *= _source.hitstop_scale
	_life_timer -= delta
	if _life_timer <= 0:
		queue_free()

func _handle_area_entered(body: Area2D):
	if _collision_exceptions.has(body):
		return
	_collision_exceptions[body] = true

	if body is not Hurtbox:
		return
	var target := (body as Hurtbox).parent as SkirmishEntity
	# Only hit the other side
	if target == null or target.entity_type == _source.entity_type:
		return
	# Attack out of range (not on the same horizontal axis)
	if abs(_source.position.y - target.position.y) > IsometryUtils.Y_AXIS_HIT_RANGE:
		return

	# The target owns the outcome, including whether it warrants hitstop or shake
	if target.take_hit(_hit, _source, _attack_type):
		var hurt_shape := (body as Hurtbox).collision_shape
		var hit_rect := _collision_shape.global_transform * _collision_shape.shape.get_rect()
		var hurt_rect := hurt_shape.global_transform * hurt_shape.shape.get_rect()
		var contact := hit_rect.intersection(hurt_rect).get_center() if hit_rect.intersects(hurt_rect) else hit_rect.get_center()
		if _hit.kind != HitConfig.Kind.GRAB:
			spawn_effect(contact, target.global_position - _source.global_position, target)
		hit_connected.emit()

func spawn_effect(pos: Vector2, dir: Vector2, target: SkirmishEntity):
	if target.state_machine.state != target.block_state:
		EffectManager.spawn_hit_marks(pos, dir, _hit_smear_ramp)
		EffectManager.spawn_hit_spark(pos, dir, _hit_smear_ramp)
		return
	var config = EffectConfig.new()
	config.pos = pos
	config.anim = HitEffectRegistry.HIT_BLOCKED
	config.dir = dir
	config.angle_range_rad = EFFECT_ANGLE_RANGE
	EffectManager.spawn_effect(config)
