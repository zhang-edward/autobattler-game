class_name SkirmishEntity
extends CharacterBody2D

# 2.5D beat-em-up entity. Screen Y is a depth axis (squashed by IsometryUtils.DEPTH_SCALE)
# and altitude is faked in `z`, so gravity is integrated by the states, not the physics engine.

signal died
signal took_hit(combo_hits: int, is_punish: bool)
signal combo_ended
signal character_moment_rolled

const GRAVITY := 980.0

# Hits with no launch of their own still pop the target up by this much when it
# has to be knocked down anyway (a killing blow, or a re-hit while ragdolling)
const DEATH_LAUNCH := -260.0
const JUGGLE_LAUNCH := -300.0
const DEATH_KNOCKBACK_MIN := 260.0
const DASH_COOLDOWN := 5.0
const STRENGTH_LAUNCH_SCALE := 30.0
const DEFENSE_METER_MAX := {
	EntityConfig.DefenseStyle.BLOCKER: 100.0,
	EntityConfig.DefenseStyle.DODGER: 3.0,
	EntityConfig.DefenseStyle.ARMOR: 120.0,
}
const BLOCK_REDUCTION := 3.0
const COUNTER_HIT_METER_DAMAGE_SCALE := 1.5
const ARMOR_LAUNCHER_POISE_SCALE := 2.0
const EXHAUSTED_SECONDS := 5.0
const EXHAUSTED_DOWNED_SECONDS := 2.5
const EXHAUSTED_SPEED_SCALE := 0.5
const EXHAUSTED_TINT := Color(0.55, 0.6, 0.8)
const DEFENDED_DAMAGE_NUMBER_COLOR := Color(0.6, 0.6, 0.6)
const EMPTY_DODGE_PIP_ALPHA := 0.25
# Max depth-axis spread on a knockdown
const LAUNCH_Y_SPREAD := 0.25
const DAMAGE_NUMBER_OFFSET := Vector2(0.0, -160.0)

const HERO_LAYER_INDEX = 9
const VILLAIN_LAYER_INDEX = 10
const SIDE_WALL_LAYER_INDEX = 12
const VILLAIN_TINT := Color(1.0, 0.45, 0.45)

@onready var rig_wrapper: Sprite2D = $RigWrapper
@onready var debug_name_label: Label = $DebugNameLabel

@export var hitbox_scene: PackedScene
@export var entity_type: EntityConfig.EntityType
@export var move_speed := 125.0
@export var rig: SkirmishEntityRig
@export var shadow: Sprite2D
@export var healthbar: ProgressBar
@export var guard_bar: ProgressBar
@export var poise_bar: ProgressBar
@export var dodge_bar: HBoxContainer
@export var hurtbox: Hurtbox
@export var state_machine: StateMachine
@export var hurt_state: HurtState
@export var death_state: DeathState
@export var move_state: MoveState
@export var ragdoll_state: RagdollState
@export var tag_out_state: TagOutState
@export var tag_in_state: TagInState
@export var block_state: BlockState
@export var dodge_state: DodgeState
@export var exhausted_state: ExhaustedState
@export var dash_state: DashState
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
var dash_cooldowns: Array[float] = [0.0, 0.0]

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
var defense_meter := 0.0
var exhausted_time_left := 0.0


var _shadow_base_scale: Vector2

func facing() -> float:
	var f := signf(rig_wrapper.scale.x)
	return f if f != 0.0 else 1.0

func _ready() -> void:
	if entity_config != null:
		healthbar.max_value = entity_config.get_max_health()
		healthbar.value = entity_config.curr_health
	else:
		healthbar.value = healthbar.max_value
	_shadow_base_scale = shadow.scale
	state_machine.transitioned.connect(_on_state_transitioned, CONNECT_DEFERRED)

func _on_state_transitioned(_state_name: String) -> void:
	if combo_hits == 0 or state_machine.state == hurt_state or state_machine.state == ragdoll_state \
		or state_machine.state == exhausted_state:
		return
	combo_hits = 0
	combo_ended.emit()

func spawn_hitbox(config: HitboxConfig) -> Hitbox:
	var hitbox = hitbox_scene.instantiate() as Hitbox
	rig_wrapper.add_child(hitbox)
	hitbox.init(config.offset, config.size, config.lifetime, self, config.hit)
	return hitbox

func configure_from_entity_config(ec: EntityConfig) -> void:
	entity_config = ec
	entity_type = ec.entity_type
	healthbar.max_value = ec.get_max_health()
	healthbar.value = ec.curr_health
	defense_meter = DEFENSE_METER_MAX[ec.defense_style]
	guard_bar.visible = ec.defense_style == EntityConfig.DefenseStyle.BLOCKER
	poise_bar.visible = ec.defense_style == EntityConfig.DefenseStyle.ARMOR
	dodge_bar.visible = ec.defense_style == EntityConfig.DefenseStyle.DODGER
	guard_bar.max_value = defense_meter
	poise_bar.max_value = defense_meter
	var layer_index = HERO_LAYER_INDEX if entity_type == EntityConfig.EntityType.HERO else VILLAIN_LAYER_INDEX
	set_collision_layer_value(layer_index, true)
	if entity_type == EntityConfig.EntityType.VILLAIN:
		rig.modulate = VILLAIN_TINT
	debug_name_label.text = entity_config.entity_name
	_build_move_map()

# Tag entrance setup: visible and ticking so TagInState runs, but the hurtbox
# stays dark until TagInState completes into set_active(true).
func begin_tag_in(destination: Vector2, entry_side := 0.0) -> void:
	is_active = true
	process_mode = Node.PROCESS_MODE_INHERIT
	visible = true
	state_machine.transition_to(tag_in_state, {"destination": destination, "entry_side": entry_side})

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

func _physics_process(delta: float) -> void:
	if not is_active or brain == null:
		return
	for ability in ability_cooldowns:
		ability_cooldowns[ability] = maxf(ability_cooldowns[ability] - delta * hitstop_scale, 0.0)
	for i in dash_cooldowns.size():
		dash_cooldowns[i] = maxf(dash_cooldowns[i] - delta * hitstop_scale, 0.0)
	if exhausted_time_left > 0.0:
		exhausted_time_left = maxf(exhausted_time_left - delta * hitstop_scale, 0.0)
		defense_meter = DEFENSE_METER_MAX[entity_config.defense_style] * (1.0 - exhausted_time_left / EXHAUSTED_SECONDS)
		if exhausted_time_left <= 0.0:
			rig.modulate = VILLAIN_TINT if entity_type == EntityConfig.EntityType.VILLAIN else Color.WHITE
			if state_machine.state == ragdoll_state:
				hurtbox.set_deferred("monitorable", false)
	elif defense_meter <= 0.0 and z >= 0.0 and (state_machine.state == move_state or state_machine.state == dash_state \
		or state_machine.state is AbilityState):
		state_machine.transition_to(exhausted_state)
	velocity = IsometryUtils.scale_velocity(absolute_velocity) * hitstop_scale
	move_and_slide()

func _process(_delta: float) -> void:
	# Altitude plus shift that keeps the sprite's center planted when it spins
	rig_wrapper.position.y = z
	shadow.scale = _shadow_base_scale * IsometryUtils.scale_shadow_from(z)
	guard_bar.value = defense_meter
	poise_bar.value = defense_meter
	for i in dodge_bar.get_child_count():
		(dodge_bar.get_child(i) as ColorRect).modulate.a = 1.0 if i < int(defense_meter) else EMPTY_DODGE_PIP_ALPHA

func _build_move_map() -> void:
	ability_to_state.clear()
	if entity_config == null:
		return
	for ability in entity_config.abilities:
		if ability == null or ability.state_scene == null:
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

	var dir := Vector2(signf(position.x - source.position.x), 0.0)
	var in_combo := state_machine.state == hurt_state or state_machine.state == ragdoll_state \
		or state_machine.state == exhausted_state
	var ability_state := state_machine.state as AbilityState
	var is_punish := ability_state != null and ability_state.phase == AbilityState.Phase.RECOVERY
	var is_counter_hit := ability_state != null and ability_state.phase != AbilityState.Phase.RECOVERY
	var hitstun := HurtState.hitstun_for(hit.base_hitstun, source.entity_config.strength)
	var pushback := hit.pushback \
		* (AbilityState.AGILITY_SCALE + AbilityState.AGILITY_BASELINE) / (AbilityState.AGILITY_SCALE + source.entity_config.agility)
	var frozen: Array = [self] if hit.kind == HitConfig.Kind.PROJECTILE else [source, self]

	if exhausted_time_left <= 0.0:
		var meter_damage := float(hit.damage)
		if is_punish or is_counter_hit:
			meter_damage *= COUNTER_HIT_METER_DAMAGE_SCALE
		match entity_config.defense_style:
			EntityConfig.DefenseStyle.DODGER:
				defense_meter = maxf(defense_meter - 1.0, 0.0)
				if ability_state != null:
					ability_cooldowns[ability_state.ability] = 0.0
				state_machine.transition_to(dodge_state, {"dir": dir})
				return false
			EntityConfig.DefenseStyle.BLOCKER:
				meter_damage = maxf(meter_damage - BLOCK_REDUCTION, 1.0)
				defense_meter = maxf(defense_meter - meter_damage, 0.0)
				if ability_state != null:
					ability_cooldowns[ability_state.ability] = 0.0
				state_machine.transition_to(block_state, {"dir": dir, "hitstun": hitstun, "pushback": pushback})
			EntityConfig.DefenseStyle.ARMOR:
				if hit.is_launcher:
					meter_damage *= ARMOR_LAUNCHER_POISE_SCALE
					if ability_state != null:
						ability_cooldowns[ability_state.ability] = 0.0
					state_machine.transition_to(hurt_state, {"dir": dir, "hitstun": hitstun, "pushback": pushback})
					ScreenShake.shake_horizontal(12, 0.1, 12)
				defense_meter = maxf(defense_meter - meter_damage, 0.0)
		EffectManager.spawn_damage_number(global_position + Vector2(0.0, z) + DAMAGE_NUMBER_OFFSET, roundi(meter_damage), DEFENDED_DAMAGE_NUMBER_COLOR)
		Hitstop.freeze(frozen, hit.hitstop)
		took_hit.emit(combo_hits, is_punish)
		return true

	source.entity_config.damage_dealt += hit.damage
	healthbar.value -= hit.damage
	entity_config.curr_health = int(healthbar.value)
	combo_hits = combo_hits + 1 if in_combo else 1
	EffectManager.spawn_damage_number(global_position + Vector2(0.0, z) + DAMAGE_NUMBER_OFFSET, hit.damage)
	if healthbar.value <= 0:
		is_dead = true
		healthbar.hide()
		died.emit()

	if is_dead and not (hit.is_launcher or state_machine.state == ragdoll_state):
		state_machine.transition_to(death_state)
	elif hit.is_launcher or state_machine.state == ragdoll_state:
		var launch_x := hit.launch.x * (STRENGTH_LAUNCH_SCALE + source.entity_config.strength) / STRENGTH_LAUNCH_SCALE
		launch_entity(dir * launch_x, hit.launch.y if hit.launch.y != 0.0 else JUGGLE_LAUNCH, source)
	else:
		state_machine.transition_to(hurt_state, {"dir": dir, "hitstun": hitstun, "pushback": pushback})

	Hitstop.freeze(frozen, hit.hitstop)
	if hit.is_launcher:
		ScreenShake.shake_horizontal(12, 0.1, 12)
	took_hit.emit(combo_hits, is_punish)
	return true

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
