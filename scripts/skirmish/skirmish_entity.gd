class_name SkirmishEntity
extends CharacterBody2D

# Fighters stand on one line and only move along X. Height is faked with `z`.

signal died
signal took_hit(combo_hits: int, is_punish: bool)
signal combo_ended
signal hit_defended(damage: int)
signal damage_taken(damage: int, is_resisted: bool)
# This fighter's hit damaged someone. `use` is which move it's from (move_use). `hit` is null for a wall slam.
signal hit_landed(hit: HitConfig, damage: int, use: int, is_second_hit: bool)
signal hit_blocked(hit: HitConfig, damage: int, use: int, is_second_hit: bool)
signal got_exhausted
# By a move, not after exhaustion
signal fatigue_recovered(amount: int)

enum HitShake {NONE, HORIZONTAL, VERTICAL, ALL}

const GRAVITY := 1000.0
# TUNE: scales bodies, reach, forward speed, hitboxes and effects. Not walking, dashes or knockback.
const BODY_SCALE := 1.35
# TUNE: how far any hit pushes fighters sideways. 0: not at all, so there are no wall slams either.
const KNOCKBACK_SCALE := 0.0
# For hits without a launch of their own
const JUGGLE_LAUNCH := -100.0
const EXHAUSTED_HITSTOP := 0.3
# TUNE: how much more damage aerials do to someone in the air
const AIRBORNE_AERIAL_DAMAGE_SCALE := 1.5
# TUNE: how fast a knockdown sends someone in the air to the floor
const SLAM_SPEED := 600.0

# TUNE: how much more damage hits do once the shell is broken
const BROKEN_SHELL_DAMAGE_SCALE := 1.5
const BROKEN_SHELL_TINT := Color(0.85, 0.88, 0.95)

const HERO_LAYER_INDEX := 9
const VILLAIN_LAYER_INDEX := 10
const VILLAIN_TINT := Color(1.0, 0.45, 0.45)
const BOOST_GLOW := Color(1.35, 1.2, 0.7)
const HIT_SHAKE_PIXELS := 8.0
# The shadow shrinks to this as they reach this height
const SHADOW_MIN_SCALE := 0.45
const SHADOW_HEIGHT_RANGE := 400.0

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
@export var exhausted_state: ExhaustedState
@export var knockdown_state: KnockdownState
@export var magnet_state: MagnetState
@export var brain: ChainBrain:
	set(value):
		brain = value
		brain.entity = self

var entity_config: EntityConfig
var ability_to_state: Dictionary[Ability, AbilityState] = {}
var is_active := true
var is_dead := false
# In the middle of a BossAttack, which nothing interrupts
var is_committed := false

var absolute_velocity := Vector2.ZERO
# Negative is up, 0 is the floor
var z := 0.0
var z_velocity := 0.0
var hitstop_scale := 1.0:
	set(value):
		hitstop_scale = value
		if state_machine != null:
			state_machine.time_scale = value
		if rig != null:
			rig.set_time_scale(value)

# Counts moves, so all the hits of one move can be told apart from the next
var move_use := 0
var combo_hits := 0
# The move that last damaged them, for wall slams
var last_hit_use := -1
var was_second_hit := false
# They stay in hitstun until this runs out
var stagger_left := 0.0
var stagger_seconds := 0.0

# Goes up by the damage of every hit they block. Once it's full, the next one
# exhausts them. If `max_fatigue` is 0, they can't block.
var fatigue := 0
var max_fatigue := 0
var exhausted_seconds := 0.0
var exhausted_time_left := 0.0
# They go down once they're on the floor and free
var _is_about_to_go_down := false

# Hits until their shell breaks. Until then, hits do nothing else.
var shell_left := 0

# The Ability.types they resist (EntityConfig.type_resistance), or 0
var resisted_types := 0
var _resisted_use := -1
var _resists_use := false
var _resisted_popup_use := -1

var hit_shake := HitShake.NONE
var _hit_shake_side := 1.0
# Shakes run every drawn frame, so they keep off the random numbers the fight uses
var _shake_rng := RandomNumberGenerator.new()
var _shadow_base_scale: Vector2
var _rig_base_position: Vector2
var _outline: HeroOutline

@onready var rig_wrapper: Sprite2D = $RigWrapper

func _ready() -> void:
	_resize(BODY_SCALE)
	damage_taken.connect(func(_damage: int, _is_resisted: bool) -> void:
		hit_shake = HitShake.ALL if is_airborne() else HitShake.HORIZONTAL)
	add_child(BoostIcons.create(self))
	_outline = HeroOutline.create(self)
	add_child(_outline)
	state_machine.transitioned.connect(_on_state_transitioned, CONNECT_DEFERRED)

func _resize(factor: float) -> void:
	for part: Node2D in [rig, hurtbox, $RigWrapper/SpeedLines]:
		part.position *= factor
		part.scale *= factor
	shadow.scale *= factor
	_shadow_base_scale = shadow.scale
	_rig_base_position = rig.position

func _on_state_transitioned(_state_name: String) -> void:
	if combo_hits == 0 or _is_in_combo():
		return
	combo_hits = 0
	combo_ended.emit()

func configure_from_entity_config(config: EntityConfig) -> void:
	entity_config = config
	entity_type = config.entity_type
	var is_hero := entity_type == EntityConfig.EntityType.HERO
	set_collision_layer_value(HERO_LAYER_INDEX if is_hero else VILLAIN_LAYER_INDEX, true)
	rig.modulate = base_tint()
	_resize(config.size)
	_outline.color = UIStyle.PLAYER if is_hero else UIStyle.OPPONENT
	for ability in config.abilities:
		add_ability(ability)

## Sets up the state that does the ability. Needed for any they get during a fight.
func add_ability(ability: Ability) -> void:
	if ability_to_state.has(ability):
		return
	var state := ability.state_scene.instantiate() as AbilityState
	add_state(state)
	state.init(ability)
	ability_to_state[ability] = state

func add_state(state: SkirmishState) -> void:
	state_machine.add_child(state)
	# StateMachine._ready already ran
	state.state_machine = state_machine

func facing() -> float:
	return -1.0 if rig_wrapper.scale.x < 0.0 else 1.0

func is_airborne() -> bool:
	return z < 0.0

## In the air because of a hit, not a move of their own. Bouncing off the floor counts.
func is_knocked_airborne() -> bool:
	return state_machine.state == ragdoll_state and ragdoll_state.phase == RagdollState.Phase.AIRBORNE

## On the floor from a hit, or being slammed down to it
func is_knocked_down() -> bool:
	return state_machine.state == knockdown_state or (state_machine.state == ragdoll_state and ragdoll_state.downed_seconds > 0.0)

func base_tint() -> Color:
	if entity_config.tint.a > 0.0:
		return entity_config.tint
	return VILLAIN_TINT if entity_type == EntityConfig.EntityType.VILLAIN else Color.WHITE

func _physics_process(delta: float) -> void:
	# The hurtbox rides on the rig wrapper
	rig_wrapper.position.y = z
	if not is_active or entity_config == null:
		return
	delta *= hitstop_scale
	entity_config.tick_boosts(delta)
	stagger_left = maxf(stagger_left - delta, 0.0)
	_update_exhaustion(delta)
	if state_machine.state != ragdoll_state and (z < 0.0 or z_velocity != 0.0):
		_fall(delta)
	velocity = Vector2(absolute_velocity.x, 0.0) * hitstop_scale
	move_and_slide()

func _fall(delta: float) -> void:
	z += z_velocity * delta
	z_velocity += GRAVITY * delta
	if z >= 0.0 and z_velocity > 0.0:
		z = 0.0
		z_velocity = 0.0

func _process(_delta: float) -> void:
	rig_wrapper.position.y = z
	shadow.scale = _shadow_base_scale * lerpf(1.0, SHADOW_MIN_SCALE, clampf(absf(z) / SHADOW_HEIGHT_RANGE, 0.0, 1.0))
	rig_wrapper.modulate = BOOST_GLOW if entity_config != null and entity_config.is_boosted() else Color.WHITE
	rig.position = _rig_base_position + _shake_offset()

func _shake_offset() -> Vector2:
	if hitstop_scale > 0.0:
		hit_shake = HitShake.NONE
	_hit_shake_side = -_hit_shake_side
	match hit_shake:
		HitShake.HORIZONTAL:
			return Vector2(_hit_shake_side * _shake_rng.randf_range(0, HIT_SHAKE_PIXELS), 0.0)
		HitShake.VERTICAL:
			return Vector2(0.0, _hit_shake_side * _shake_rng.randf_range(0, HIT_SHAKE_PIXELS))
		HitShake.ALL:
			return Vector2.from_angle(_shake_rng.randf() * TAU) * _shake_rng.randf_range(0, HIT_SHAKE_PIXELS)
	return Vector2.ZERO

func set_active(value: bool) -> void:
	is_active = value
	visible = value
	process_mode = Node.PROCESS_MODE_INHERIT if value else Node.PROCESS_MODE_DISABLED
	hurtbox.set_deferred("monitorable", value)
	hurtbox.set_deferred("monitoring", value)
	if not value:
		absolute_velocity = Vector2.ZERO

func despawn() -> void:
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(rig, "modulate:a", 0.0, 0.4)
	tween.parallel().tween_property(shadow, "modulate:a", 0.0, 0.4)
	tween.tween_callback(set_active.bind(false))

func pop_up(text: String, color: Color, height_scale := 1.0) -> void:
	EffectManager.spawn_popup(global_position + Vector2(0.0, z) + SkirmishEntityUI.DAMAGE_NUMBER_OFFSET * height_scale, text, color)

# ----- hits -----

func spawn_hitbox(config: HitboxConfig, hit_smear_ramp: GradientTexture1D, types: int, power: float) -> Hitbox:
	var hitbox := hitbox_scene.instantiate() as Hitbox
	rig_wrapper.add_child(hitbox)
	hitbox.init(config.offset * BODY_SCALE, config.size * BODY_SCALE, config.lifetime, self, config.hit, hit_smear_ramp, types, power)
	return hitbox

## Returns whether the hit connected. A blocked hit does.
## `types` is the move's Ability.types, or 0 for none.
func take_hit(hit: HitConfig, source: SkirmishEntity, types := 0, power := 1.0, use := -1, is_second_hit := false) -> bool:
	if not _can_be_hit_by(source, hit):
		return false
	# A move that's only aerial misses anyone on the ground
	if types == Ability.Type.AERIAL and not is_airborne() and not is_knocked_airborne():
		return false
	var damage := roundi(hit.damage * power * source.entity_config.damage_scale * entity_config.damage_taken_scale)
	if (types & Ability.Type.AERIAL) != 0 and is_knocked_airborne():
		damage = roundi(damage * AIRBORNE_AERIAL_DAMAGE_SCALE)
	var is_light := damage < entity_config.flinch_damage and hit.kind != HitConfig.Kind.GRAB
	var resists_light := is_light and entity_config.light_resistance > 0.0
	var resists_type := _resists_type(types, use)
	if resists_type:
		damage = maxi(roundi(damage * (1.0 - entity_config.type_resistance)), 1)
	if resists_light:
		damage = maxi(roundi(damage * (1.0 - entity_config.light_resistance)), 1)
	var frozen: Array[SkirmishEntity] = [self]
	if hit.kind != HitConfig.Kind.PROJECTILE:
		frozen.append(source)

	if shell_left > 0:
		Hitstop.freeze(frozen, hit.hitstop)
		_hit_shell(hit, source, use, is_second_hit)
		return true

	if _blocks(hit):
		Hitstop.freeze(frozen, hit.hitstop)
		_block(hit, source, damage, use, is_second_hit)
		_hurt_with_thorns(source)
		return true

	var ability_state := state_machine.state as AbilityState
	var is_punish := ability_state != null and ability_state.phase == AbilityState.Phase.RECOVERY
	last_hit_use = use
	was_second_hit = is_second_hit
	source.entity_config.damage_dealt += damage
	combo_hits = combo_hits + 1 if _is_in_combo() else 1
	damage_taken.emit(damage, resists_type or resists_light)
	if resists_type or resists_light:
		_pop_up_resisted(use)
	lose_health(damage)
	_react_to_hit(hit, source, is_light, is_committed or entity_config.is_unstoppable() or resists_type)
	Hitstop.freeze(frozen, hit.hitstop)
	_hurt_with_thorns(source)
	took_hit.emit(combo_hits, is_punish)
	source.hit_landed.emit(hit, damage, use, is_second_hit)
	return true

func _hurt_with_thorns(source: SkirmishEntity) -> void:
	if entity_config.thorns_damage > 0:
		source.take_damage(entity_config.thorns_damage)

func _can_be_hit_by(source: SkirmishEntity, hit: HitConfig) -> bool:
	if is_dead or not is_active or not is_instance_valid(source) or source.is_dead or not source.is_active:
		return false
	# Hitboxes stop working when their owner is knocked out of the move
	return hit.kind == HitConfig.Kind.PROJECTILE or source.state_machine.state not in [source.ragdoll_state, source.knockdown_state]

func _is_in_combo() -> bool:
	return state_machine.state in [hurt_state, ragdoll_state, exhausted_state, knockdown_state]

func _react_to_hit(hit: HitConfig, source: SkirmishEntity, is_light: bool, is_unstoppable: bool) -> void:
	var dir := signf(position.x - source.position.x)
	var state: HitConfig.Status = HitConfig.Status.NONE if is_dead or is_unstoppable or is_light else hit.state
	var is_ragdoll := state_machine.state == ragdoll_state and not is_unstoppable
	var goes_down := is_ragdoll or state == HitConfig.Status.AIRBORNE or (is_airborne() and state != HitConfig.Status.NONE)
	if is_dead and not goes_down:
		state_machine.transition_to(death_state)
	elif hit.kind == HitConfig.Kind.GRAB and not is_unstoppable:
		# GrabState holds them from here
		launch_entity(Vector2.ZERO, 0.0, source)
	elif goes_down and state != HitConfig.Status.AIRBORNE and not is_exhausted() and (state == HitConfig.Status.KNOCKDOWN or is_knocked_down()):
		launch_entity(Vector2.ZERO, SLAM_SPEED, source, hit.knockdown_seconds if state == HitConfig.Status.KNOCKDOWN else ragdoll_state.downed_seconds)
	elif goes_down:
		launch_entity(Vector2(dir * hit.launch.x * KNOCKBACK_SCALE, 0.0), hit.launch.y if hit.launch.y != 0.0 else JUGGLE_LAUNCH, source)
	elif state_machine.state == exhausted_state:
		exhausted_state.take_hit()
	elif is_knocked_down():
		knockdown_state.take_hit()
	elif state == HitConfig.Status.KNOCKDOWN:
		state_machine.transition_to(knockdown_state, {"seconds": hit.knockdown_seconds})
	elif state == HitConfig.Status.STAGGER:
		state_machine.transition_to(hurt_state, {"dir": Vector2(dir, 0.0), "hitstun": hit.hitstun, "pushback": hit.pushback})

## `downed_seconds`: how long they're knocked down once they land
func launch_entity(impulse: Vector2, launch: float, launched_by: SkirmishEntity, downed_seconds := 0.0) -> void:
	if state_machine.state == ragdoll_state:
		# Entering the state again would put them back on the floor
		ragdoll_state.relaunch(impulse, launch, downed_seconds)
		ragdoll_state.launched_by = launched_by
	else:
		state_machine.transition_to(ragdoll_state, {"impulse": impulse, "launch": launch, "launched_by": launched_by, "downed_seconds": downed_seconds})

func stagger(seconds: float) -> void:
	if is_committed or entity_config.is_unstoppable():
		return
	stagger_left = seconds
	stagger_seconds = seconds
	if not is_dead and not is_airborne() and state_machine.state not in [hurt_state, ragdoll_state, knockdown_state]:
		state_machine.transition_to(hurt_state)

# The same for every hit of one move
func _resists_type(types: int, use: int) -> bool:
	if entity_config.type_resistance <= 0.0 or types == 0:
		return false
	if use < 0 or use != _resisted_use:
		_resists_use = (types & resisted_types) != 0
		resisted_types = types
		_resisted_use = use
	return _resists_use

# Once for all the hits of one move
func _pop_up_resisted(use: int) -> void:
	if use >= 0 and use == _resisted_popup_use:
		return
	_resisted_popup_use = use
	pop_up("Resisted", SkirmishEntityUI.DEFENDED_DAMAGE_NUMBER_COLOR, 1.25)

# ----- health -----

## Damage that doesn't make them flinch or break their combo
func take_damage(damage: int) -> void:
	if is_dead:
		return
	lose_health(damage)
	damage_taken.emit(damage, false)
	if is_dead:
		state_machine.transition_to(death_state)

func lose_health(amount: int) -> void:
	if amount <= 0:
		return
	entity_config.curr_health = maxi(entity_config.curr_health - amount, 0)
	if entity_config.curr_health == 0:
		is_dead = true
		died.emit()

func heal(amount: int) -> void:
	amount = mini(amount, entity_config.max_health - entity_config.curr_health)
	if amount <= 0 or is_dead:
		return
	entity_config.curr_health += amount
	pop_up("+%d" % amount, UIStyle.WIN)

# ----- shell -----

func _hit_shell(hit: HitConfig, source: SkirmishEntity, use: int, is_second_hit: bool) -> void:
	shell_left -= 1
	hit_shake = HitShake.HORIZONTAL
	_spawn_shield_effect(signf(position.x - source.position.x))
	source.hit_blocked.emit(hit, 0, use, is_second_hit)
	if shell_left == 0:
		entity_config.damage_taken_scale = BROKEN_SHELL_DAMAGE_SCALE
		entity_config.tint = BROKEN_SHELL_TINT
		rig.modulate = base_tint()
		ScreenShake.shake_horizontal(12, 0.1, 12)
		pop_up("Shell broken", UIStyle.GOLD, 1.25)

# ----- blocking and fatigue -----

func set_fatigue(max_fatigue_: int, exhausted_seconds_: float) -> void:
	max_fatigue = max_fatigue_
	exhausted_seconds = exhausted_seconds_

func is_exhausted() -> bool:
	return exhausted_time_left > 0.0 or _is_about_to_go_down

func is_fatigue_full() -> bool:
	return max_fatigue > 0 and fatigue >= max_fatigue

## How full the fatigue bar is. While they're exhausted it empties until they're back up.
func fatigue_share() -> float:
	if _is_about_to_go_down:
		return 1.0
	if exhausted_time_left > 0.0:
		return exhausted_time_left / exhausted_seconds
	return float(fatigue) / max_fatigue if max_fatigue > 0 else 0.0

func add_fatigue(amount: int) -> void:
	if max_fatigue <= 0 or is_exhausted():
		return
	var fatigue_before := fatigue
	fatigue = clampi(fatigue + amount, 0, max_fatigue)
	if fatigue < fatigue_before:
		_pop_up_recovered(fatigue_before - fatigue)
		fatigue_recovered.emit(fatigue_before - fatigue)

func _pop_up_recovered(amount: int) -> void:
	pop_up("-%d" % amount, UIStyle.PLAYER)

func _blocks(hit: HitConfig) -> bool:
	if max_fatigue <= 0 or is_exhausted() or hit.kind == HitConfig.Kind.GRAB or hit.ignores_block:
		return false
	return state_machine.state not in [ragdoll_state, hurt_state, knockdown_state]

func _block(hit: HitConfig, source: SkirmishEntity, damage: int, use: int, is_second_hit: bool) -> void:
	var dir := signf(position.x - source.position.x)
	_spawn_shield_effect(dir)
	hit_defended.emit(damage)
	source.hit_blocked.emit(hit, damage, use, is_second_hit)
	if not is_committed:
		if state_machine.state == move_state and dir != 0.0:
			rig_wrapper.scale.x = -dir
		rig.play_block()
	if is_fatigue_full():
		_exhaust()
	else:
		add_fatigue(damage)

func _spawn_shield_effect(dir: float) -> void:
	var effect := EffectConfig.new()
	effect.pos = hurtbox.collision_shape.global_position
	effect.anim = HitEffectRegistry.HIT_BLOCKED
	effect.dir = Vector2(dir, 0.0)
	effect.angle_range_rad = Hitbox.EFFECT_ANGLE_RANGE
	EffectManager.spawn_effect(effect)

func _exhaust() -> void:
	fatigue = 0
	Hitstop.freeze([self], EXHAUSTED_HITSTOP)
	ScreenShake.shake_horizontal(12, 0.1, 12)
	if brain.recovers_from_exhaustion():
		_pop_up_recovered(max_fatigue)
		return
	_is_about_to_go_down = true
	got_exhausted.emit()

func _update_exhaustion(delta: float) -> void:
	if exhausted_time_left > 0.0:
		exhausted_time_left = maxf(exhausted_time_left - delta, 0.0)
		if exhausted_time_left <= 0.0:
			rig.modulate = base_tint()
			if state_machine.state == ragdoll_state and not is_airborne():
				hurtbox.set_deferred("monitorable", false)
	elif _is_about_to_go_down and not is_airborne() and _is_free():
		_is_about_to_go_down = false
		exhausted_time_left = exhausted_seconds
		state_machine.transition_to(exhausted_state)

func _is_free() -> bool:
	var state: State = state_machine.state
	return state == move_state or state == magnet_state or state is AbilityState or state is BossAttackState
