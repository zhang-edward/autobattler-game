class_name Projectile
extends Area2D

## Moves by its config's motion and hits each fighter once. Behaviors run on
## hits, side walls and when it ends. Without a behavior that keeps it going,
## a hit or a side wall ends it.

# The visual diamond is this many px across
const VISUAL_SIZE := 30.0

var config: ProjectileConfig
var motion: ProjectileMotion
var behaviors: Array[ProjectileBehavior] = []
var source: SkirmishEntity
var direction := 1.0
## Height on top of the config's height; negative is up
var z := 0.0
var hit_smear_ramp: GradientTexture1D
## The move's Ability.AttackType, or -1 for none.
var attack_type := -1
## Multiplies its hits' damage
var power := 1.0
## Which move it's from (SkirmishEntity.move_use)
var use := -1
var is_second_hit := false
var _life_left := 0.0
var _delay_left := 0.0
var _hit_targets: Array[SkirmishEntity] = []
var _ended := false

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D
@onready var _visual: Polygon2D = $Polygon2D

func init(config_: ProjectileConfig, source_: SkirmishEntity, pos: Vector2, direction_: float, hit_smear_ramp_: GradientTexture1D, attack_type_ := -1, power_ := 1.0) -> void:
	config = config_
	source = source_
	use = source.move_use
	position = pos
	direction = direction_
	hit_smear_ramp = hit_smear_ramp_
	attack_type = attack_type_
	power = power_
	motion = config.motion.duplicate() if config.motion != null else StraightMotion.new()
	for behavior in config.behaviors:
		behaviors.append(behavior.duplicate())
	_life_left = config.lifespan
	_delay_left = config.delay
	_collision_shape.shape = RectangleShape2D.new()
	_collision_shape.shape.size = config.size * SkirmishEntity.BODY_SCALE
	_visual.scale = config.size * SkirmishEntity.BODY_SCALE / VISUAL_SIZE
	_visual.color = config.color
	motion.start(self)
	_place_at_height()

func _physics_process(delta: float) -> void:
	if _ended:
		return
	motion.step(self, delta)
	if _ended:
		return
	_place_at_height()
	if _reached_side_wall() and not _keeps_going_at_wall():
		end()
		return
	_life_left -= delta
	if _life_left <= 0.0:
		end()
		return
	_delay_left -= delta
	_visual.modulate.a = 0.4 if _delay_left > 0.0 else 1.0
	if _delay_left > 0.0:
		return
	for area in _nearest_first(get_overlapping_areas()):
		_try_hit(area)
		if _ended:
			return

# The physics engine's overlap order changes from run to run, so the same fight
# could pick a different target at a different game speed
func _nearest_first(areas: Array[Area2D]) -> Array[Area2D]:
	areas.sort_custom(func(a: Area2D, b: Area2D):
		var gap_a := absf(a.global_position.x - global_position.x)
		var gap_b := absf(b.global_position.x - global_position.x)
		return gap_a < gap_b if gap_a != gap_b else str(a.get_path()) < str(b.get_path()))
	return areas

## Clears who it has hit, so it can hit them again on the way back
func turn_around() -> void:
	_hit_targets.clear()
	motion.turn_around(self)

func has_hit(target: SkirmishEntity) -> bool:
	return _hit_targets.has(target)

func end() -> void:
	if _ended:
		return
	_ended = true
	for behavior in behaviors:
		behavior.on_end(self)
	queue_free()

## Its height above the floor (negative is up).
func height() -> float:
	return config.height * SkirmishEntity.BODY_SCALE + z

func _place_at_height() -> void:
	_collision_shape.position.y = height()
	_visual.position.y = height()

func _reached_side_wall() -> bool:
	var width := get_viewport_rect().size.x
	var wall_x := 0.0 if position.x < width * 0.5 else width
	var inward := signf(width * 0.5 - wall_x)
	var edge := wall_x + inward * Fight.SIDE_WALL_THICKNESS * 0.5
	return direction == -inward and (position.x - edge) * inward <= 0.0

func _keeps_going_at_wall() -> bool:
	if motion.turns_at_walls():
		turn_around()
		return true
	for behavior in behaviors:
		if behavior.on_wall(self):
			return true
	return false

func _try_hit(area: Area2D) -> void:
	if area is not Hurtbox:
		return
	var target := (area as Hurtbox).parent as SkirmishEntity
	if target == null or not is_instance_valid(source) or target.entity_type == source.entity_type or _hit_targets.has(target):
		return
	_hit_targets.append(target)
	var dealt_before := source.entity_config.damage_dealt
	if not target.take_hit(config.hit, source, attack_type, power, use, is_second_hit):
		end()
		return
	if source.entity_config.damage_dealt > dealt_before:
		_spawn_hit_effect(area as Hurtbox, target)
	var keeps_going := false
	for behavior in behaviors:
		keeps_going = behavior.on_hit(self, target) or keeps_going
	if not keeps_going:
		end()

func _spawn_hit_effect(hurtbox: Hurtbox, target: SkirmishEntity) -> void:
	var hurt_shape := hurtbox.collision_shape
	var hit_rect := _collision_shape.global_transform * _collision_shape.shape.get_rect()
	var hurt_rect := hurt_shape.global_transform * hurt_shape.shape.get_rect()
	var contact := hit_rect.intersection(hurt_rect).get_center() if hit_rect.intersects(hurt_rect) else hit_rect.get_center()
	var dir := target.global_position - source.global_position
	EffectManager.spawn_hit_marks(contact, dir, hit_smear_ramp)
	EffectManager.spawn_hit_spark(contact, dir, hit_smear_ramp)
