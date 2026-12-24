class_name Hitbox
extends Area2D

signal hit_connected(target: SkirmishEntity, damage: int)

const EFFECT_ANGLE_RANGE := PI / 4

var _life_timer := 0.5
# Dictionary used as hash set, with dummy values (true) for each key
var _collision_exceptions := {}
var _source: SkirmishEntity
var _hit: HitConfig
var _hit_smear_ramp: GradientTexture1D
## The move's Ability.AttackType, or -1 for none (supers).
var _attack_type := -1
## Multiplies the hit's damage: the mastery rank of the move it came from.
var _power := 1.0

# [hitbox, area] contacts from this tick. The physics engine reports them in an order
# that changes from run to run, so a skirmish resolves them sorted by fighter name.
static var _pending: Array = []

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D

func init(pos: Vector2, size: Vector2, lifetime: float, source: SkirmishEntity, hit: HitConfig, hit_smear_ramp: GradientTexture1D, attack_type := -1, power := 1.0):
	position = pos
	_collision_shape.shape = RectangleShape2D.new()
	_collision_shape.shape.size = size
	_life_timer = lifetime
	_source = source
	_hit = hit
	_hit_smear_ramp = hit_smear_ramp
	_attack_type = attack_type
	_power = power
	area_entered.connect(_handle_area_entered)

func _physics_process(delta):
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
	if is_instance_valid(_source) and _source.skirmish != null:
		_pending.append([self, body])
	else:
		_resolve(body)

## Called by the skirmish at the start of each physics tick, before any fighter moves
static func resolve_pending() -> void:
	var pending := _pending
	_pending = []
	var keyed: Array = []
	for i in pending.size():
		if not is_instance_valid(pending[i][0]) or not is_instance_valid(pending[i][1]):
			continue
		var hitbox: Hitbox = pending[i][0]
		var area: Area2D = pending[i][1]
		var target := (area as Hurtbox).parent if area is Hurtbox else null
		var source_name := str(hitbox._source.name) if is_instance_valid(hitbox._source) else ""
		keyed.append([source_name, str(target.name) if target != null else "", i, hitbox, area])
	keyed.sort_custom(func(a, b):
		if a[0] != b[0]:
			return a[0] < b[0]
		if a[1] != b[1]:
			return a[1] < b[1]
		return a[2] < b[2])
	for entry in keyed:
		if is_instance_valid(entry[3]) and is_instance_valid(entry[4]):
			entry[3]._resolve(entry[4])

func _resolve(body: Area2D) -> void:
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
	var dealt_before := _source.entity_config.damage_dealt
	if target.take_hit(_hit, _source, _attack_type, _power):
		var damage := _source.entity_config.damage_dealt - dealt_before
		var hurt_shape := (body as Hurtbox).collision_shape
		var hit_rect := _collision_shape.global_transform * _collision_shape.shape.get_rect()
		var hurt_rect := hurt_shape.global_transform * hurt_shape.shape.get_rect()
		var contact := hit_rect.intersection(hurt_rect).get_center() if hit_rect.intersects(hurt_rect) else hit_rect.get_center()
		if _hit.kind != HitConfig.Kind.GRAB:
			spawn_effect(contact, target.global_position - _source.global_position, target)
		hit_connected.emit(target, damage)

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
