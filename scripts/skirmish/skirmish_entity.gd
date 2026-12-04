class_name SkirmishEntity
extends CharacterBody2D

# 2.5D beat-em-up entity. Screen Y is a depth axis (squashed by IsometryUtils.DEPTH_SCALE)
# and altitude is faked in `z`, so gravity is integrated by the states, not the physics engine.

signal died
signal took_hit(combo_hits: int, is_punish: bool)
signal combo_ended
signal character_moment_rolled
signal hit_defended(damage: int, chip: int)
signal damage_taken(damage: int, status: Status)

const GRAVITY := 1000.0

# Hits with no launch of their own still pop the target up by this much when it
# has to be knocked down anyway (a killing blow, or a re-hit while ragdolling)
const DEATH_LAUNCH := -260.0
const JUGGLE_LAUNCH := -100.0
const DEATH_KNOCKBACK_MIN := 260.0
const LAUNCH_STAT_SCALE := 30.0
const BLOCK_METER_BASE := 1.0
const BLOCK_METER_PER_DEFENSE := 5.0
const RECOVERY_SCALE := 10.0
const BLOCK_REFILL_DELAY := 2.0
const BLOCK_REFILL_RATE := 5.0
const AERIAL_CHIP_SCALE := 0.5
const EXHAUSTED_SECONDS := 8.0
const EXHAUSTED_DOWNED_SECONDS := 4.0
const EXHAUSTED_SPEED_SCALE := 0.7
const EXHAUSTED_TINT := Color(0.55, 0.6, 0.8)
# Max depth-axis spread on a knockdown
const LAUNCH_Y_SPREAD := 0.25

const HERO_LAYER_INDEX = 9
const VILLAIN_LAYER_INDEX = 10
const SIDE_WALL_LAYER_INDEX = 12
const VILLAIN_TINT := Color(1.0, 0.45, 0.45)
const HIT_SHAKE_PIXELS := 8.0

enum HitShake {NONE, HORIZONTAL, VERTICAL, ALL}

@onready var rig_wrapper: Sprite2D = $RigWrapper

@export var hitbox_scene: PackedScene
@export var entity_type: EntityConfig.EntityType
@export var move_speed := 125.0
@export var rig: SkirmishEntityRig
@export var shadow: Sprite2D
@export var hurtbox: Hurtbox
@export var state_machine: StateMachine
@export var hurt_state: HurtState
@export var death_state: DeathState
@export var move_state: MoveState
@export var fall_state: FallState
@export var ragdoll_state: RagdollState
@export var tag_out_state: TagOutState
@export var tag_in_state: TagInState
@export var block_state: BlockState
@export var exhausted_state: ExhaustedState
@export var magnet_state: MagnetState
@export var character_moment_state: CharacterMomentState
@export var brain: Brain:
	set(value):
		brain = value
		brain.entity = self

var entity_config: EntityConfig
var is_active := true
var skirmish: Skirmish
var ability_to_state: Dictionary = {}
var ability_cooldowns: Dictionary = {}

var hitstop_scale := 1.0:
	set(value):
		hitstop_scale = value
		if state_machine != null:
			state_machine.time_scale = value

var absolute_velocity := Vector2.ZERO

# Altitude: negative is up, 0 is the floor. Rendered by offsetting the sprite.
var z := 0.0
var z_velocity := 0.0
var is_dead := false
var combo_hits := 0
var block_meter := 0.0
var max_block_meter := BLOCK_METER_BASE
var base_max_block_meter := BLOCK_METER_BASE
var block_refill_delay_left := 0.0
var exhausted_time_left := 0.0
var statuses: Array[Status] = []
var exhausted_seconds := EXHAUSTED_SECONDS
var exhausted_slowed_seconds := EXHAUSTED_SECONDS - EXHAUSTED_DOWNED_SECONDS


var hit_shake := HitShake.NONE
var _shadow_base_scale: Vector2
var _rig_base_position: Vector2
var _hit_shake_side := 1.0

func facing() -> float:
	var f := signf(rig_wrapper.scale.x)
	return f if f != 0.0 else 1.0

func is_airborne() -> bool:
	return z < 0.0

func _ready() -> void:
	_shadow_base_scale = shadow.scale
	_rig_base_position = rig.position
	damage_taken.connect(func(_damage: int, _status: Status): hit_shake = HitShake.ALL if is_airborne() else HitShake.HORIZONTAL)
	state_machine.transitioned.connect(_on_state_transitioned, CONNECT_DEFERRED)

func _on_state_transitioned(_state_name: String) -> void:
	if combo_hits == 0 or state_machine.state == hurt_state or state_machine.state == ragdoll_state \
		or state_machine.state == exhausted_state:
		return
	combo_hits = 0
	combo_ended.emit()

func spawn_hitbox(config: HitboxConfig, hit_smear_ramp: GradientTexture1D) -> Hitbox:
	var hitbox = hitbox_scene.instantiate() as Hitbox
	rig_wrapper.add_child(hitbox)
	hitbox.init(config.offset, config.size, config.lifetime, self, config.hit, hit_smear_ramp)
	return hitbox

func configure_from_entity_config(ec: EntityConfig) -> void:
	entity_config = ec
	entity_type = ec.entity_type
	base_max_block_meter = BLOCK_METER_BASE + BLOCK_METER_PER_DEFENSE * ec.defense
	max_block_meter = base_max_block_meter
	block_meter = max_block_meter
	var recovery_scale := RECOVERY_SCALE / (RECOVERY_SCALE + ec.recovery)
	exhausted_seconds = EXHAUSTED_SECONDS * recovery_scale
	exhausted_slowed_seconds = (EXHAUSTED_SECONDS - EXHAUSTED_DOWNED_SECONDS) * recovery_scale
	var layer_index = HERO_LAYER_INDEX if entity_type == EntityConfig.EntityType.HERO else VILLAIN_LAYER_INDEX
	set_collision_layer_value(layer_index, true)
	if entity_type == EntityConfig.EntityType.VILLAIN:
		rig.modulate = VILLAIN_TINT
	_build_move_map()

func begin_tag_in(destination: Vector2, entry_side := 0.0, target: SkirmishEntity = null) -> void:
	set_active(true)
	state_machine.transition_to(tag_in_state, {"destination": destination, "entry_side": entry_side, "target": target})

func begin_tag_out() -> void:
	state_machine.transition_to(tag_out_state)

func set_active(value: bool) -> void:
	is_active = value
	visible = value
	# DISABLED freezes the whole subtree (entity, state machine, brain, rig anims)
	process_mode = Node.PROCESS_MODE_INHERIT if value else Node.PROCESS_MODE_DISABLED
	if hurtbox != null:
		hurtbox.set_deferred("monitorable", value)
		hurtbox.set_deferred("monitoring", value)
	if not value:
		absolute_velocity = Vector2.ZERO
		statuses.assign(statuses.filter(func(status: Status): return status.bench_rule != Status.BenchRule.CLEARED))
		_refresh_max_block()

func _physics_process(delta: float) -> void:
	if not is_active or brain == null:
		return
	for ability in ability_cooldowns:
		ability_cooldowns[ability] = maxf(ability_cooldowns[ability] - delta * hitstop_scale, 0.0)
	if exhausted_time_left > 0.0:
		exhausted_time_left = maxf(exhausted_time_left - delta * hitstop_scale, 0.0)
		block_meter = max_block_meter * (1.0 - exhausted_time_left / exhausted_seconds)
		if exhausted_time_left <= 0.0:
			rig.modulate = VILLAIN_TINT if entity_type == EntityConfig.EntityType.VILLAIN else Color.WHITE
			if state_machine.state == ragdoll_state:
				hurtbox.set_deferred("monitorable", false)
	elif block_meter <= 0.0:
		if z >= 0.0 and (state_machine.state == move_state \
			or state_machine.state is AbilityState):
			state_machine.transition_to(exhausted_state)
	elif block_refill_delay_left > 0.0:
		block_refill_delay_left = maxf(block_refill_delay_left - delta * hitstop_scale, 0.0)
	else:
		block_meter = minf(block_meter + BLOCK_REFILL_RATE * delta * hitstop_scale, max_block_meter)
	if state_machine.state != ragdoll_state and (z < 0.0 or z_velocity != 0.0):
		z += z_velocity * delta * hitstop_scale
		z_velocity += GRAVITY * delta * hitstop_scale
		if z >= 0.0 and z_velocity > 0.0:
			z = 0.0
			z_velocity = 0.0
	velocity = IsometryUtils.scale_velocity(absolute_velocity) * hitstop_scale
	move_and_slide()

func _process(_delta: float) -> void:
	# Altitude plus shift that keeps the sprite's center planted when it spins
	rig_wrapper.position.y = z
	shadow.scale = _shadow_base_scale * IsometryUtils.scale_shadow_from(z)

	# Hitstop shake logic
	var shake_offset := Vector2.ZERO
	if hit_shake != HitShake.NONE and hitstop_scale == 0.0:
		_hit_shake_side = - _hit_shake_side
		match hit_shake:
			HitShake.HORIZONTAL:
				shake_offset.x = _hit_shake_side * randf_range(0, HIT_SHAKE_PIXELS)
			HitShake.VERTICAL:
				shake_offset.y = _hit_shake_side * randf_range(0, HIT_SHAKE_PIXELS)
			HitShake.ALL:
				shake_offset = Vector2.from_angle(randf() * TAU) * randf_range(0, HIT_SHAKE_PIXELS)
	else:
		hit_shake = HitShake.NONE
	rig.position = _rig_base_position + shake_offset

func _build_move_map() -> void:
	ability_to_state.clear()
	if entity_config == null:
		return
	for ability in entity_config.abilities + [entity_config.tag_in_ability, entity_config.tag_out_ability]:
		if ability == null or ability.state_scene == null or ability_to_state.has(ability):
			continue
		var instance := ability.state_scene.instantiate() as AbilityState
		if instance == null:
			continue
		state_machine.add_child(instance)
		# StateMachine._ready already ran, so wire manually.
		instance.state_machine = state_machine
		instance.init(ability)
		ability_to_state[ability] = instance

# Returns whether or not the hit connected
func take_hit(hit: HitConfig, source: SkirmishEntity) -> bool:
	if is_dead or not is_active:
		return false
	# If hitbox owner somehow transitioned into a state which invalidates its hitbox, we don't need to process this hit anymore
	if source == null or not is_instance_valid(source) or source.is_dead or not source.is_active:
		return false
	if source.state_machine != null and hit.kind != HitConfig.Kind.PROJECTILE:
		var source_state: State = source.state_machine.state
		if source_state == source.ragdoll_state or source_state == source.death_state:
			return false

	block_refill_delay_left = BLOCK_REFILL_DELAY
	var damage := roundi(hit.damage * _damage_taken_scale() * source.damage_dealt_scale())
	for status in source.statuses:
		status.on_hit_landed(source)
	for status in statuses:
		status.on_hit_taken(self)
	if hit.status != null:
		apply_status(hit.status, hit.status_stacks, source)
	source.refresh_statuses()
	refresh_statuses()
	var dir := Vector2(signf(position.x - source.position.x), 0.0)
	var in_combo := state_machine.state == hurt_state or state_machine.state == ragdoll_state \
		or state_machine.state == exhausted_state
	var ability_state := state_machine.state as AbilityState
	var is_punish := ability_state != null and ability_state.phase == AbilityState.Phase.RECOVERY
	var is_armored := ability_state != null and ability_state.ability.super_armor \
		and ability_state.phase != AbilityState.Phase.RECOVERY and not hit.is_launcher
	var hitstun := HurtState.hitstun_for(hit.base_hitstun, source.entity_config.hitstun)
	var pushback := hit.pushback
	var frozen: Array = [self] if hit.kind == HitConfig.Kind.PROJECTILE else [source, self]
	var is_knocked_down := state_machine.state == ragdoll_state or (is_airborne() and not is_armored)
	var source_ability := source.state_machine.state as AbilityState
	var is_aerial_hit := source_ability != null and source_ability.ability.user_state == Ability.UserState.AERIAL

	if exhausted_time_left <= 0.0 and state_machine.state != ragdoll_state and not is_airborne():
		block_meter = maxf(block_meter - damage, 0.0)
		var chip := 0
		if is_aerial_hit:
			chip = roundi(damage * AERIAL_CHIP_SCALE)
			source.entity_config.damage_dealt += chip
			entity_config.curr_health = maxi(entity_config.curr_health - chip, 0)
			if entity_config.curr_health <= 0:
				is_dead = true
				died.emit()
		hit_defended.emit(damage, chip)
		if is_dead:
			state_machine.transition_to(death_state)
		elif not is_armored:
			if ability_state != null:
				ability_cooldowns[ability_state.ability] = 0.0
			state_machine.transition_to(block_state, {"dir": dir, "hitstun": hitstun, "pushback": pushback})
		Hitstop.freeze(frozen, hit.hitstop)
		took_hit.emit(combo_hits, is_punish)
		return true

	source.entity_config.damage_dealt += damage
	entity_config.curr_health = maxi(entity_config.curr_health - damage, 0)
	combo_hits = combo_hits + 1 if in_combo else 1
	damage_taken.emit(damage, null)
	if entity_config.curr_health <= 0:
		is_dead = true
		died.emit()

	if is_dead and not (hit.is_launcher or is_knocked_down):
		state_machine.transition_to(death_state)
	elif hit.is_launcher or is_knocked_down:
		var launch_x := hit.launch.x * (LAUNCH_STAT_SCALE + source.entity_config.launch) / LAUNCH_STAT_SCALE
		launch_entity(dir * launch_x, hit.launch.y if hit.launch.y != 0.0 else JUGGLE_LAUNCH, source)
	elif not is_armored:
		state_machine.transition_to(hurt_state, {"dir": dir, "hitstun": hitstun, "pushback": pushback})

	Hitstop.freeze(frozen, hit.hitstop)
	if hit.is_launcher:
		ScreenShake.shake_horizontal(12, 0.1, 12)
	took_hit.emit(combo_hits, is_punish)
	return true

func apply_status(template: Status, stacks: int, source: SkirmishEntity) -> void:
	var status: Status = null
	for existing in statuses:
		if existing.get_script() == template.get_script():
			status = existing
	if status == null:
		status = template.get_script().new()
		statuses.append(status)
	status.stacks += stacks
	status.source = source
	refresh_statuses()

func refresh_statuses() -> void:
	statuses.assign(statuses.filter(func(status: Status): return status.stacks > 0))
	_refresh_max_block()

func tick_statuses(delta: float) -> void:
	if is_dead:
		return
	for status in statuses.duplicate():
		status.tick_left -= delta * hitstop_scale
		if status.tick_left > 0.0:
			continue
		status.tick_left += Status.TICK_SECONDS
		status.on_tick(self)
		if is_dead:
			return
		refresh_statuses()

func take_status_damage(status: Status, damage: int) -> void:
	if is_instance_valid(status.source):
		status.source.entity_config.damage_dealt += damage
	entity_config.curr_health = maxi(entity_config.curr_health - damage, 0)
	damage_taken.emit(damage, status)
	if entity_config.curr_health > 0:
		return
	is_dead = true
	died.emit()
	if not (state_machine.state == ragdoll_state and is_airborne()):
		state_machine.transition_to(death_state)

func _damage_taken_scale() -> float:
	var damage_scale := 1.0
	for status in statuses:
		damage_scale *= status.damage_taken_scale()
	return damage_scale

func damage_dealt_scale() -> float:
	var damage_scale := 1.0
	for status in statuses:
		damage_scale += status.damage_dealt_bonus()
	return damage_scale

func _refresh_max_block() -> void:
	max_block_meter = base_max_block_meter
	for status in statuses:
		max_block_meter += status.max_block_bonus()
	max_block_meter = maxf(max_block_meter, 0.0)
	block_meter = minf(block_meter, max_block_meter)

func launch_entity(impulse: Vector2, launch: float, launched_by: SkirmishEntity) -> void:
	impulse.y += impulse.length() * randf_range(-LAUNCH_Y_SPREAD, LAUNCH_Y_SPREAD)

	if state_machine.state == ragdoll_state:
		# Already ragdolling: relaunch in place rather than re-entering the state,
		# which would reset the altitude we're trying to add to
		ragdoll_state.relaunch(impulse, launch)
		ragdoll_state.launched_by = launched_by
	else:
		state_machine.transition_to(ragdoll_state, {"impulse": impulse, "launch": launch, "launched_by": launched_by})

func despawn() -> void:
	var tween := create_tween()
	tween.tween_property(rig, "modulate:a", 0.0, 0.4)
	tween.parallel().tween_property(shadow, "modulate:a", 0.0, 0.4)
	tween.tween_callback(set_active.bind(false))
