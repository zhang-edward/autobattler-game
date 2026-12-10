class_name SkirmishEntity
extends CharacterBody2D

# 2.5D beat-em-up entity. Screen Y is a depth axis (squashed by IsometryUtils.DEPTH_SCALE)
# and altitude is faked in `z`, so gravity is integrated by the states, not the physics engine.

signal died
signal took_hit(combo_hits: int, is_punish: bool)
signal combo_ended
signal character_moment_rolled
signal damage_taken(damage: int, status: Status)
## Every hit that reached this fighter and how it ended. For fight stats.
signal hit_resolved(source: SkirmishEntity, hit: HitConfig, outcome: HitOutcome, damage: int, consumed_stacks: int)
signal wall_slammed(damage: int, launched_by: SkirmishEntity)

enum HitOutcome {HIT, BLOCKED, COUNTERED}

const GRAVITY := 1000.0

# Hits with no launch of their own still pop the target up by this much when it
# has to be knocked down anyway (a killing blow, or a re-hit while ragdolling)
const DEATH_LAUNCH := -260.0
const JUGGLE_LAUNCH := -100.0
const DEATH_KNOCKBACK_MIN := 260.0
const LAUNCH_STAT_SCALE := 30.0
const PRESSURE_BASE_SEGMENTS := 4
const PRESSURE_DEFENSE_PER_SEGMENT := 10
const BLOCK_NEGATION_PER_DEFENSE := 1.0
# Share of a blocked hit's damage that still goes through as chip
const BLOCK_CHIP_SCALE := 0.2
# Extra hitstop on a hit that gets countered, so the counter reads
const COUNTER_HITSTOP := 0.05
const RECOVERY_SCALE := 10.0
const PRESSURE_DRAIN_DELAY := 2.0
const PRESSURE_DRAIN_RATE := 25.0
const EXHAUSTED_SECONDS := 8.0
const EXHAUSTED_DOWNED_SECONDS := 4.0
const EXHAUSTED_SPEED_SCALE := 0.7
const EXHAUSTED_TINT := Color(0.55, 0.6, 0.8)
# Max depth-axis spread on a knockdown
const LAUNCH_Y_SPREAD := 0.10

const HERO_LAYER_INDEX = 9
const VILLAIN_LAYER_INDEX = 10
const SIDE_WALL_LAYER_INDEX = 12
const VILLAIN_TINT := Color(1.0, 0.45, 0.45)
const HIT_SHAKE_PIXELS := 8.0
# Glow while a boost (Power Up) is active
const BOOST_GLOW := Color(1.35, 1.2, 0.7)
# Stronger gold glow while a super move is playing
const SUPER_GLOW := Color(1.8, 1.5, 0.5)
# Boost icons sit above the head, spaced this far apart
const BOOST_ICON_HEIGHT := -290.0
const BOOST_ICON_SPACING := 42.0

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
## Which team this fighter is on: side A is the HERO entity type, side B
## the VILLAIN.
var side: Skirmish.Side:
	get:
		return Skirmish.side_of(entity_type)
var ability_to_state: Dictionary = {}
var ability_cooldowns: Dictionary = {}

var hitstop_scale := 1.0:
	set(value):
		hitstop_scale = value
		if state_machine != null:
			state_machine.time_scale = value
		if rig != null:
			rig.anim_player.speed_scale = value

var absolute_velocity := Vector2.ZERO

# Altitude: negative is up, 0 is the floor. Rendered by offsetting the sprite.
var z := 0.0
var z_velocity := 0.0
var is_dead := false
var combo_hits := 0
## This fighter's own copies of their config's passives
var passives: Array[Passive] = []
var _passive_tick_left := Passive.TICK_SECONDS
## Segments this fighter adds to their team's shared pressure bar (see PressureBar).
var pressure_segments := PRESSURE_BASE_SEGMENTS
## Set when the team's block bar broke on this fighter: they go exhausted
## as soon as they're on their feet and free.
var guard_broken := false
## The hero's super (see SuperState), added in code since every hero has one.
var super_state: SuperState
var _boost_icons := {}
var _boost_icon_root: Node2D
var exhausted_time_left := 0.0
var statuses: Array[Status] = []
var exhausted_seconds := EXHAUSTED_SECONDS
var exhausted_slowed_seconds := EXHAUSTED_SECONDS - EXHAUSTED_DOWNED_SECONDS


var hit_shake := HitShake.NONE
var _shadow_base_scale: Vector2
var _rig_base_position: Vector2
var _hit_shake_side := 1.0
# Shakes run every drawn frame, so they keep off the shared random numbers the fight logic uses
var _shake_rng := RandomNumberGenerator.new()

func facing() -> float:
	var f := signf(rig_wrapper.scale.x)
	return f if f != 0.0 else 1.0

func is_airborne() -> bool:
	return z < 0.0

func _ready() -> void:
	_shadow_base_scale = shadow.scale
	_rig_base_position = rig.position
	damage_taken.connect(func(_damage: int, _status: Status): hit_shake = HitShake.ALL if is_airborne() else HitShake.HORIZONTAL)
	super_state = SuperState.new()
	super_state.name = "SuperState"
	state_machine.add_child(super_state)
	# StateMachine._ready already ran, so wire manually.
	super_state.state_machine = state_machine
	_boost_icon_root = Node2D.new()
	_boost_icon_root.z_index = 40
	add_child(_boost_icon_root)
	state_machine.transitioned.connect(_on_state_transitioned, CONNECT_DEFERRED)

func _on_state_transitioned(_state_name: String) -> void:
	if combo_hits == 0 or state_machine.state == hurt_state or state_machine.state == ragdoll_state \
		or state_machine.state == exhausted_state or state_machine.state == block_state:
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
	pressure_segments = PRESSURE_BASE_SEGMENTS + floori(float(ec.defense) / PRESSURE_DEFENSE_PER_SEGMENT)
	var recovery_scale := RECOVERY_SCALE / (RECOVERY_SCALE + ec.recovery)
	exhausted_seconds = EXHAUSTED_SECONDS * recovery_scale
	exhausted_slowed_seconds = (EXHAUSTED_SECONDS - EXHAUSTED_DOWNED_SECONDS) * recovery_scale
	var layer_index = HERO_LAYER_INDEX if entity_type == EntityConfig.EntityType.HERO else VILLAIN_LAYER_INDEX
	set_collision_layer_value(layer_index, true)
	if entity_type == EntityConfig.EntityType.VILLAIN:
		rig.modulate = VILLAIN_TINT
	_build_move_map()
	passives.clear()
	for passive in ec.passives:
		passives.append(passive.duplicate())
	for passive in passives:
		passive.on_fight_start(self)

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
	for passive in passives:
		if value:
			passive.on_tag_in(self)
		else:
			passive.on_tag_out(self)

func _physics_process(delta: float) -> void:
	# The hurtbox rides the rig wrapper, so altitude is applied every tick, not just every drawn frame
	rig_wrapper.position.y = z
	if not is_active or brain == null:
		return
	for ability in ability_cooldowns:
		ability_cooldowns[ability] = maxf(ability_cooldowns[ability] - delta * hitstop_scale, 0.0)
	if entity_config != null:
		entity_config.tick_boosts(delta * hitstop_scale)
	if exhausted_time_left > 0.0:
		exhausted_time_left = maxf(exhausted_time_left - delta * hitstop_scale, 0.0)
		if exhausted_time_left <= 0.0:
			rig.modulate = VILLAIN_TINT if entity_type == EntityConfig.EntityType.VILLAIN else Color.WHITE
			if state_machine.state == ragdoll_state:
				hurtbox.set_deferred("monitorable", false)
	elif guard_broken:
		if z >= 0.0 and (state_machine.state == move_state \
			or state_machine.state is AbilityState):
			guard_broken = false
			state_machine.transition_to(exhausted_state)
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
	if super_state != null and state_machine.state == super_state:
		rig_wrapper.modulate = SUPER_GLOW
	elif entity_config != null and entity_config.is_boosted():
		rig_wrapper.modulate = BOOST_GLOW
	else:
		rig_wrapper.modulate = Color.WHITE
	_update_boost_icons()

	# Hitstop shake logic
	var shake_offset := Vector2.ZERO
	if hit_shake != HitShake.NONE and hitstop_scale == 0.0:
		_hit_shake_side = - _hit_shake_side
		match hit_shake:
			HitShake.HORIZONTAL:
				shake_offset.x = _hit_shake_side * _shake_rng.randf_range(0, HIT_SHAKE_PIXELS)
			HitShake.VERTICAL:
				shake_offset.y = _hit_shake_side * _shake_rng.randf_range(0, HIT_SHAKE_PIXELS)
			HitShake.ALL:
				shake_offset = Vector2.from_angle(_shake_rng.randf() * TAU) * _shake_rng.randf_range(0, HIT_SHAKE_PIXELS)
	else:
		hit_shake = HitShake.NONE
	rig.position = _rig_base_position + shake_offset

# One icon per active boost, centred over the head, following the hero into the air.
func _update_boost_icons() -> void:
	if entity_config == null or _boost_icon_root == null:
		return
	var active := entity_config.boost_names()
	for boost_name in _boost_icons.keys():
		if not active.has(boost_name):
			_boost_icons[boost_name].queue_free()
			_boost_icons.erase(boost_name)
	for boost_name in active:
		if not _boost_icons.has(boost_name):
			var icon := BoostIcon.new()
			icon.boost_name = boost_name
			_boost_icon_root.add_child(icon)
			_boost_icons[boost_name] = icon
		(_boost_icons[boost_name] as BoostIcon).fraction = entity_config.boost_fraction(boost_name)
	var names := _boost_icons.keys()
	for i in names.size():
		_boost_icons[names[i]].position.x = (i - (names.size() - 1) * 0.5) * BOOST_ICON_SPACING
	_boost_icon_root.position.y = BOOST_ICON_HEIGHT + z

## Whether this hero can start their super right now: on the field, on
## their feet and free (not attacking, hit, blocking or exhausted).
func can_start_super() -> bool:
	return is_active and not is_dead and state_machine.state == move_state \
		and exhausted_time_left <= 0.0 and not guard_broken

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

	var frozen: Array = [self] if hit.kind == HitConfig.Kind.PROJECTILE else [source, self]
	var source_ability := source.state_machine.state as AbilityState if source.state_machine != null else null
	# Supers and grabs can't be blocked, and neither can a counter's punish or a hero mid-super
	var can_block_hit := can_block() and hit.kind != HitConfig.Kind.SUPER and hit.kind != HitConfig.Kind.GRAB \
		and not (source_ability != null and source_ability.is_counter) \
		and state_machine.state != super_state and state_machine.state != ragdoll_state and not is_airborne()
	# A counter negates the hit completely and answers with its own
	if can_block_hit and block_state.try_counter(source):
		for passive in passives:
			passive.on_counter(self, source)
		Hitstop.freeze(frozen, hit.hitstop + COUNTER_HITSTOP)
		hit_resolved.emit(source, hit, HitOutcome.COUNTERED, 0, 0)
		return false

	var in_combo := state_machine.state == hurt_state or state_machine.state == ragdoll_state \
		or state_machine.state == exhausted_state or state_machine.state == block_state
	var combo_bonus := hit.damage_per_combo_hit * combo_hits if in_combo else 0
	var team_bar := skirmish.pressure_bar_for(side) if skirmish != null else null
	var broken_bonus := hit.damage_vs_broken if team_bar != null and team_bar.is_broken else 0
	var damage := roundi((hit.damage + combo_bonus + broken_bonus) * _damage_taken_scale() * source.damage_dealt_scale())
	for status in source.statuses:
		status.on_hit_landed(source)
	for status in statuses:
		status.on_hit_taken(self)
	for passive in source.passives:
		passive.on_hit_landed(source, self)
	for passive in passives:
		passive.on_hit_taken(self, source)
	if hit.status != null:
		apply_status(hit.status, hit.status_stacks, source)
	source.refresh_statuses()
	refresh_statuses()
	var dir := Vector2(signf(position.x - source.position.x), 0.0)
	var ability_state := state_machine.state as AbilityState
	var is_punish := ability_state != null and ability_state.phase == AbilityState.Phase.RECOVERY
	# Super armor: hits still hurt but don't interrupt (a super, or a move
	# with super armor before its recovery)
	var is_armored := state_machine.state == super_state or (ability_state != null \
		and ability_state.ability.super_armor and ability_state.phase != AbilityState.Phase.RECOVERY \
		and not hit.is_launcher)
	var hitstun := HurtState.hitstun_for(hit.base_hitstun, source.entity_config.hitstun)
	var pushback := hit.pushback
	var is_knocked_down := state_machine.state == ragdoll_state or (is_airborne() and not is_armored)

	if can_block_hit:
		for passive in passives:
			passive.on_block(self, source)
		if skirmish != null:
			skirmish.absorb_block(self, damage * entity_config.block_drain_multiplier() * hit.pressure_scale)
		var chip := maxi(roundi(damage * BLOCK_CHIP_SCALE - entity_config.defense * BLOCK_NEGATION_PER_DEFENSE), 0)
		source.entity_config.damage_dealt += chip
		combo_hits = combo_hits + 1 if in_combo else 1
		source.entity_config.best_combo = maxi(source.entity_config.best_combo, combo_hits)
		if chip > 0:
			damage_taken.emit(chip, null)
		lose_health(chip, source)
		if is_dead:
			state_machine.transition_to(death_state)
		elif not is_armored:
			if ability_state != null:
				ability_cooldowns[ability_state.ability] = 0.0
			state_machine.transition_to(block_state, {"dir": dir, "hitstun": hitstun, "pushback": pushback})
		Hitstop.freeze(frozen, hit.hitstop)
		took_hit.emit(combo_hits, is_punish)
		hit_resolved.emit(source, hit, HitOutcome.BLOCKED, chip, 0)
		return true

	source.entity_config.damage_dealt += damage
	var launch := hit.launch
	var consumed := 0
	if hit.consumes != null:
		consumed = _consume_status(hit.consumes)
		launch += hit.launch_per_consumed_stack * consumed
	combo_hits = combo_hits + 1 if in_combo else 1
	source.entity_config.best_combo = maxi(source.entity_config.best_combo, combo_hits)
	if damage > 0:
		damage_taken.emit(damage, null)
	lose_health(damage, source)

	if is_dead and not (hit.is_launcher or is_knocked_down):
		state_machine.transition_to(death_state)
	elif hit.kind == HitConfig.Kind.GRAB:
		# The grabber's GrabState holds and throws from here
		launch_entity(Vector2.ZERO, 0.0, source)
	elif hit.is_launcher or is_knocked_down:
		var launch_x := launch.x * (LAUNCH_STAT_SCALE + source.entity_config.launch) / LAUNCH_STAT_SCALE
		launch_entity(dir * launch_x, launch.y if launch.y != 0.0 else JUGGLE_LAUNCH, source)
	elif not is_armored:
		state_machine.transition_to(hurt_state, {"dir": dir, "hitstun": hitstun, "pushback": pushback})

	Hitstop.freeze(frozen, hit.hitstop)
	if hit.is_launcher:
		ScreenShake.shake_horizontal(12, 0.1, 12)
	took_hit.emit(combo_hits, is_punish)
	hit_resolved.emit(source, hit, HitOutcome.HIT, damage, consumed)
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

## Removes every stack of the template's status and returns how many there were
func _consume_status(template: Status) -> int:
	var consumed := 0
	for status in statuses:
		if status.get_script() == template.get_script():
			consumed += status.stacks
			status.stacks = 0
	refresh_statuses()
	return consumed

func refresh_statuses() -> void:
	statuses.assign(statuses.filter(func(status: Status): return status.stacks > 0))

## Whether a passive (Radar Sense) lets this fighter's counters answer attackers in the air
func counters_aerial() -> bool:
	return passives.any(func(passive: Passive): return passive.counters_aerial())

## Passives tick once a second, on the bench only if they say so
func tick_passives(delta: float) -> void:
	if is_dead:
		return
	_passive_tick_left -= delta * hitstop_scale
	if _passive_tick_left > 0.0:
		return
	_passive_tick_left += Passive.TICK_SECONDS
	for passive in passives:
		if is_active or passive.works_on_bench:
			passive.on_tick(self)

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
	damage_taken.emit(damage, status)
	if not lose_health(damage, status.source if is_instance_valid(status.source) else null):
		return
	if not (state_machine.state == ragdoll_state and is_airborne()):
		state_machine.transition_to(death_state)

## Takes `amount` off this fighter's team health (their own health outside
## a skirmish), and fills both teams' super meters. Returns true if that
## knocked them out, which ends the round.
func lose_health(amount: int, source: SkirmishEntity = null) -> bool:
	if amount <= 0:
		return false
	entity_config.damage_taken += amount
	if skirmish != null:
		skirmish.add_meter(side, amount * SuperMeter.PER_DAMAGE_TAKEN)
		if source != null and is_instance_valid(source):
			skirmish.add_meter(source.side, amount * SuperMeter.PER_DAMAGE_DEALT)
	var knocked_out := false
	if skirmish != null and skirmish.health_for(side) != null:
		knocked_out = skirmish.deal_team_damage(side, amount)
	else:
		entity_config.curr_health = maxi(entity_config.curr_health - amount, 0)
		knocked_out = entity_config.curr_health <= 0
	if knocked_out:
		is_dead = true
		died.emit()
	return knocked_out

## Whether this fighter is down: knocked down (ragdolling), or downed by a
## guard break. No tags until they're up.
func is_down() -> bool:
	return state_machine.state == ragdoll_state or state_machine.state == exhausted_state

func _damage_taken_scale() -> float:
	var damage_scale := entity_config.damage_taken_multiplier()
	for status in statuses:
		damage_scale *= status.damage_taken_scale()
	for passive in passives:
		damage_scale *= passive.damage_taken_scale(self)
	return damage_scale

func damage_dealt_scale() -> float:
	var damage_scale := 1.0
	for status in statuses:
		damage_scale += status.damage_dealt_bonus()
	for passive in passives:
		damage_scale += passive.damage_dealt_bonus(self)
	# Boosts (Power Up) multiply on top
	return damage_scale * entity_config.damage_multiplier()

## Whether a grounded hit on this fighter would be blocked: not exhausted,
## and their team isn't in a Pressure Break.
func can_block() -> bool:
	if exhausted_time_left > 0.0 or guard_broken:
		return false
	var bar := skirmish.pressure_bar_for(side) if skirmish != null else null
	return bar == null or bar.can_block()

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
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(rig, "modulate:a", 0.0, 0.4)
	tween.parallel().tween_property(shadow, "modulate:a", 0.0, 0.4)
	tween.tween_callback(set_active.bind(false))
