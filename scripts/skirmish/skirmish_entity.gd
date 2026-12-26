class_name SkirmishEntity
extends CharacterBody2D

# 2.5D beat-em-up entity. Screen Y is a depth axis (squashed by IsometryUtils.DEPTH_SCALE)
# and altitude is faked in `z`, so gravity is integrated by the states, not the physics engine.

signal died
signal took_hit(combo_hits: int, is_punish: bool)
signal combo_ended
signal character_moment_rolled
signal hit_defended(damage: int, chip: int)
signal damage_taken(damage: int)
# This fighter's hit damaged someone. `use` is which move it's from (move_use). `hit` is null for a wall slam.
signal hit_landed(hit: HitConfig, damage: int, use: int, is_second_hit: bool)
signal hit_blocked(hit: HitConfig, damage: int, use: int, is_second_hit: bool)
signal guard_broke
signal healed(amount: int)
# By a move, not after a break
signal fatigue_recovered(amount: int)

const GRAVITY := 1000.0

# TUNE: how big fighters are. Moves and body sizes are authored at 1.0; this
# scales the body, melee reach and forward speed, hitboxes, projectiles and
# hit effects to match. Walking, lunges, knockback and launches stay the same.
const BODY_SCALE := 1.35

# Hits with no launch of their own still pop the target up by this much when it
# has to be knocked down anyway (a killing blow, or a re-hit while ragdolling)
const DEATH_LAUNCH := -260.0
const JUGGLE_LAUNCH := -100.0
const DEATH_KNOCKBACK_MIN := 260.0
# TUNE: how far hits knock fighters (times each hit's own launch).
const LAUNCH_SCALE := 1.25
# TUNE: each fighter's poise bar (see PoiseBar).
const POISE_RECOVERY_DELAY := 2.0
const POISE_RECOVERY_RATE := 5.0
const AERIAL_CHIP_SCALE := 0.5
# TUNE: a broken guard: knocked down for EXHAUSTED_DOWNED_SECONDS, then
# slowed until EXHAUSTED_SECONDS. (About what a typical Recovery stat gave
# before it was removed.)
const EXHAUSTED_SECONDS := 5.0
const EXHAUSTED_DOWNED_SECONDS := 2.5
const EXHAUSTED_SPEED_SCALE := 0.7
const EXHAUSTED_TINT := Color(0.55, 0.6, 0.8)
# Max depth-axis spread on a knockdown
const LAUNCH_Y_SPREAD := 0.25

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
const BOOST_ICON_HEIGHT := -210.0 * BODY_SCALE
const BOOST_ICON_SPACING := 42.0
const POISE_BREAK_ICON := "poise_break"
const STAGGER_ICON := "stagger"
# TUNE: the share of damage a boss takes while its guards are alive
const GUARDED_DAMAGE := 0.25
const BLOCK_ANIM := "male-rig/block"
const BREAK_HITSTOP := 0.3
# TUNE: how much more fatigue a blocked knockdown adds
const KNOCKDOWN_FATIGUE_SCALE := 1.5
# TUNE: how fast it pushes them back, and the speed kept per tick
const KNOCKDOWN_BLOCK_PUSHBACK := 900.0
const BLOCK_PUSHBACK_FRICTION := 0.9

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
			var is_blocking := rig.anim_player.assigned_animation == BLOCK_ANIM
			rig.anim_player.speed_scale = 1.0 if is_blocking else value
			if is_blocking and value > 0.0:
				_resume_blocked_anim()

var absolute_velocity := Vector2.ZERO

# Altitude: negative is up, 0 is the floor. Rendered by offsetting the sprite.
var z := 0.0
var z_velocity := 0.0
var is_dead := false
var combo_hits := 0
## The opposing benched hero whose hit started (or extended) the combo this
## fighter is in, if any: they get credit for what their lead adds to it.
var set_up_by: EntityConfig
## Drained by blocked hits (see PoiseBar).
var poise: PoiseBar
## Set when this fighter's poise bar broke: they go exhausted
## as soon as they're on their feet and free.
var guard_broken := false
## The hero's super (see SuperState), added in code since every hero has one.
var super_state: SuperState
## Plays this hero's reactions from the bench (see ReactionState).
var reaction_state: ReactionState
## Plays this hero's assist from the bench (see AssistState).
var assist_state: AssistState
## A benched hero on the field for a reaction or an assist: can't be hit or
## targeted, and comes straight back out.
var is_helping := false
var _boost_icons := {}
var _boost_icon_root: Node2D
var _outline: HeroOutline
var exhausted_time_left := 0.0
var exhausted_seconds := EXHAUSTED_SECONDS
var exhausted_slowed_seconds := EXHAUSTED_SECONDS - EXHAUSTED_DOWNED_SECONDS
## The move that last damaged them, for wall slams
var last_hit_use := -1
var was_second_hit := false
## Goes up by the damage of every hit they block. At `max_fatigue` their guard
## breaks. 0: they can't block.
var fatigue := 0
var max_fatigue := 0
# On top of their own movement, so blocking doesn't stop what they're doing
var _block_pushback := Vector2.ZERO
## Counts moves, so all the hits of one move can be told apart from the next.
var move_use := 0
## The Ability.AttackType they resist (EntityConfig.type_resistance), or -1.
var resisted_type := -1
var _resisted_use := -1
var _resists_use := false
## Whether the hit landing now does less damage for being the wrong kind of move.
var is_resisting := false
var _resisted_popup_use := -1
## Their health shows at the top of the screen instead of over their head.
var has_top_bar := false
## In the middle of a BossAttack, which nothing interrupts, or only heavy hits.
var is_committed := false
var is_interruptible := false
# The animation a block cut into: name, position, section and speed
var _blocked_anim := {}
## A staggered fighter stays in hitstun until this runs out.
var stagger_left := 0.0
var _stagger_seconds := 0.0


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
	for part: Node2D in [rig, hurtbox, $RigWrapper/SpeedLines]:
		part.position *= BODY_SCALE
		part.scale *= BODY_SCALE
	shadow.scale *= BODY_SCALE
	_shadow_base_scale = shadow.scale
	_rig_base_position = rig.position
	damage_taken.connect(func(_damage: int): hit_shake = HitShake.ALL if is_airborne() else HitShake.HORIZONTAL)
	super_state = SuperState.new()
	super_state.name = "SuperState"
	state_machine.add_child(super_state)
	# StateMachine._ready already ran, so wire manually.
	super_state.state_machine = state_machine
	reaction_state = ReactionState.new()
	reaction_state.name = "ReactionState"
	state_machine.add_child(reaction_state)
	reaction_state.state_machine = state_machine
	assist_state = AssistState.new()
	assist_state.name = "AssistState"
	state_machine.add_child(assist_state)
	assist_state.state_machine = state_machine
	_boost_icon_root = Node2D.new()
	_boost_icon_root.z_index = 40
	add_child(_boost_icon_root)
	_outline = HeroOutline.create(self)
	add_child(_outline)
	state_machine.transitioned.connect(_on_state_transitioned, CONNECT_DEFERRED)

func _on_state_transitioned(_state_name: String) -> void:
	if combo_hits == 0 or state_machine.state == hurt_state or state_machine.state == ragdoll_state \
		or state_machine.state == exhausted_state:
		return
	combo_hits = 0
	combo_ended.emit()

## `power` multiplies the hit's damage (the move's mastery rank, Mastery);
## at `rank` IV the hit gets its attack type's effect (Mastery.rank_iv_hit).
func spawn_hitbox(config: HitboxConfig, hit_smear_ramp: GradientTexture1D, attack_type := -1, power := 1.0, rank := Mastery.MIN_RANK) -> Hitbox:
	var hitbox = hitbox_scene.instantiate() as Hitbox
	rig_wrapper.add_child(hitbox)
	hitbox.init(config.offset * BODY_SCALE, config.size * BODY_SCALE, config.lifetime, self, Mastery.rank_iv_hit(config.hit, attack_type, rank), hit_smear_ramp, attack_type, power)
	return hitbox

func configure_from_entity_config(ec: EntityConfig) -> void:
	entity_config = ec
	entity_type = ec.entity_type
	poise = PoiseBar.create(ec.max_poise(), POISE_RECOVERY_RATE)
	exhausted_seconds = EXHAUSTED_SECONDS
	exhausted_slowed_seconds = EXHAUSTED_SECONDS - EXHAUSTED_DOWNED_SECONDS
	var layer_index = HERO_LAYER_INDEX if entity_type == EntityConfig.EntityType.HERO else VILLAIN_LAYER_INDEX
	set_collision_layer_value(layer_index, true)
	if entity_type == EntityConfig.EntityType.VILLAIN:
		rig.modulate = base_tint()
	_resize(ec.size)
	# Same colour as their side's health bar
	_outline.color = UIStyle.PLAYER if side == Skirmish.Side.A else UIStyle.OPPONENT
	_build_move_map()

## Lets them block, and be down for `break_seconds` when their guard breaks.
func set_fatigue(max_fatigue_: int, break_seconds: float) -> void:
	max_fatigue = max_fatigue_
	exhausted_seconds = break_seconds
	exhausted_slowed_seconds = 0.0

func add_fatigue(amount: int) -> void:
	if max_fatigue <= 0 or is_poise_broken():
		return
	var fatigue_before := fatigue
	fatigue = maxi(fatigue + amount, 0)
	if fatigue < fatigue_before:
		_show_recovered_fatigue(fatigue_before - fatigue)
		fatigue_recovered.emit(fatigue_before - fatigue)
	if fatigue < max_fatigue:
		return
	fatigue = 0
	Hitstop.freeze([self], BREAK_HITSTOP)
	ScreenShake.shake_horizontal(12, 0.1, 12)
	if brain.prevents_break():
		_show_recovered_fatigue(max_fatigue)
		return
	guard_broken = true
	guard_broke.emit()

# Same colour as the fatigue bar
func _show_recovered_fatigue(amount: int) -> void:
	EffectManager.spawn_popup(global_position + Vector2(0.0, z) + SkirmishEntityUI.DAMAGE_NUMBER_OFFSET, "-%d" % amount, UIStyle.PLAYER)

## How full it is. After a break it empties until they're back up.
func fatigue_share() -> float:
	if guard_broken:
		return 1.0
	if exhausted_time_left > 0.0:
		return exhausted_time_left / exhausted_seconds
	return float(fatigue) / max_fatigue if max_fatigue > 0 else 0.0

func _blocks(hit: HitConfig) -> bool:
	if max_fatigue <= 0 or is_poise_broken() or hit.kind == HitConfig.Kind.GRAB or hit.kind == HitConfig.Kind.SUPER:
		return false
	return state_machine.state != ragdoll_state and state_machine.state != hurt_state

func _resize(factor: float) -> void:
	for part: Node2D in [rig, hurtbox, $RigWrapper/SpeedLines]:
		part.position *= factor
		part.scale *= factor
	shadow.scale *= factor
	_shadow_base_scale = shadow.scale
	_rig_base_position = rig.position

## How ready `ability` is: 0 just after it was used, 1 once its cooldown has
## passed.
func ability_charge(ability: Ability) -> float:
	var cooldown := entity_config.cooldown_of(ability)
	if cooldown <= 0.0:
		return 1.0
	return 1.0 - clampf(ability_cooldowns.get(ability, 0.0) / cooldown, 0.0, 1.0)

## How many of this hero's moves are on cooldown.
func moves_on_cooldown() -> int:
	return entity_config.abilities.filter(func(a: Ability) -> bool: return ability_cooldowns.get(a, 0.0) > 0.0).size()

## Takes all their moves off cooldown, for the benched hero `by`'s assist.
func refresh_moves(by: EntityConfig) -> void:
	for ability in ability_cooldowns:
		by.assist_utility += ability_cooldowns[ability] * EntityConfig.REFRESH_UTILITY
		ability_cooldowns[ability] = 0.0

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
	# The hurtbox rides the rig wrapper, so altitude is applied every tick, not just every drawn frame
	rig_wrapper.position.y = z
	if not is_active or brain == null:
		return
	# Speed boosts (Speed Boost, Power Up) recharge moves faster too.
	var recharge := delta * hitstop_scale * (entity_config.speed_multiplier() if entity_config != null else 1.0)
	for ability in ability_cooldowns:
		ability_cooldowns[ability] = maxf(ability_cooldowns[ability] - recharge, 0.0)
	if entity_config != null:
		entity_config.tick_boosts(delta * hitstop_scale)
	stagger_left = maxf(stagger_left - delta * hitstop_scale, 0.0)
	if exhausted_time_left > 0.0:
		exhausted_time_left = maxf(exhausted_time_left - delta * hitstop_scale, 0.0)
		if exhausted_time_left <= 0.0:
			rig.modulate = base_tint()
			if state_machine.state == ragdoll_state:
				hurtbox.set_deferred("monitorable", false)
	elif guard_broken:
		if z >= 0.0 and (state_machine.state == move_state or state_machine.state == magnet_state \
			or state_machine.state is AbilityState or state_machine.state is BossAttackState):
			guard_broken = false
			state_machine.transition_to(exhausted_state)
	if state_machine.state != ragdoll_state and (z < 0.0 or z_velocity != 0.0):
		z += z_velocity * delta * hitstop_scale
		z_velocity += GRAVITY * delta * hitstop_scale
		if z >= 0.0 and z_velocity > 0.0:
			z = 0.0
			z_velocity = 0.0
	velocity = IsometryUtils.scale_velocity(absolute_velocity + _block_pushback) * hitstop_scale
	if hitstop_scale > 0.0:
		_block_pushback *= BLOCK_PUSHBACK_FRICTION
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
	# Their poise is broken: a cracked shield, with a ring that empties as
	# the bar refills.
	if is_poise_broken():
		active = [POISE_BREAK_ICON] + active
	if stagger_left > 0.0 and state_machine.state == hurt_state:
		active = [STAGGER_ICON] + active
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
		var icon_fraction := entity_config.boost_fraction(boost_name)
		if boost_name == POISE_BREAK_ICON:
			icon_fraction = exhausted_time_left / exhausted_seconds
		elif boost_name == STAGGER_ICON:
			icon_fraction = stagger_left / _stagger_seconds
		(_boost_icons[boost_name] as BoostIcon).fraction = icon_fraction
	var names := _boost_icons.keys()
	for i in names.size():
		_boost_icons[names[i]].position.x = (i - (names.size() - 1) * 0.5) * BOOST_ICON_SPACING
	_boost_icon_root.position.y = BOOST_ICON_HEIGHT + z

## Drops whatever they're doing (an attack, hitstun, a knockdown) and puts
## them on their feet, to start their super.
func stand_ready() -> void:
	state_machine.transition_to(move_state)
	absolute_velocity = Vector2.ZERO
	z = 0.0
	z_velocity = 0.0
	# The super's cutscene pauses the fight, so show it now.
	rig_wrapper.position.y = 0.0
	rig.play_animation("male-rig/idle")
	rig.anim_player.advance(0.0)

func _build_move_map() -> void:
	ability_to_state.clear()
	if entity_config == null:
		return
	var abilities: Array = entity_config.abilities + [entity_config.assist_move]
	abilities += entity_config.abilities.filter(func(a: Ability) -> bool: return a != null).map(func(a: Ability) -> Ability: return a.turns_into)
	for ability in abilities:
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

# Returns whether or not the hit connected. A blocked hit does.
## `attack_type` is the move's Ability.AttackType (-1 for none). `power`
## multiplies its damage, for the mastery rank of the move it came from.
func take_hit(hit: HitConfig, source: SkirmishEntity, attack_type := -1, power := 1.0, use := -1, is_second_hit := false) -> bool:
	if is_dead or not is_active:
		return false
	# If hitbox owner somehow transitioned into a state which invalidates its hitbox, we don't need to process this hit anymore
	if source == null or not is_instance_valid(source) or source.is_dead or not source.is_active:
		return false
	if source.state_machine != null and hit.kind != HitConfig.Kind.PROJECTILE:
		var source_state: State = source.state_machine.state
		if source_state == source.ragdoll_state or source_state == source.death_state:
			return false

	if entity_config.negates_hits():
		entity_config.credit_guards(hit_value(hit, source, attack_type, hit.knocks_down, power))
		hit_defended.emit(0, 0)
		return false

	var base_damage := hit.damage * power * entity_config.damage_taken_multiplier()
	var damage := roundi(base_damage * source.entity_config.damage_multiplier())
	var is_light := damage < entity_config.flinch_damage and hit.kind != HitConfig.Kind.GRAB
	var resists_type := _adapt(attack_type, use, source)
	var resists_light := is_light and entity_config.light_resistance > 0.0
	if resists_type:
		damage = maxi(roundi(damage * (1.0 - entity_config.type_resistance)), 1)
	if resists_light:
		damage = maxi(roundi(damage * (1.0 - entity_config.light_resistance)), 1)
	if entity_config.summon_protection > 0.0:
		damage = maxi(roundi(damage * (1.0 - entity_config.summon_protection)), 1)
	if entity_config.is_guarded:
		damage = maxi(roundi(damage * GUARDED_DAMAGE), 1)
	var is_unstoppable := (is_committed and (is_light or not is_interruptible)) or entity_config.is_unstoppable() or resists_type
	var dir := Vector2(signf(position.x - source.position.x), 0.0)
	var in_combo := state_machine.state == hurt_state or state_machine.state == ragdoll_state \
		or state_machine.state == exhausted_state
	var ability_state := state_machine.state as AbilityState
	var is_attacking := ability_state != null and ability_state.phase != AbilityState.Phase.RECOVERY
	var knocks_down := hit.knocks_down and not is_unstoppable and not (is_light and is_attacking and entity_config.has_attack_armor)
	var is_punish := ability_state != null and ability_state.phase == AbilityState.Phase.RECOVERY
	# Super armor: hits still hurt but don't interrupt (a super, a move with
	# super armor before its recovery, or a boost like Power Up). A knockdown
	# still knocks down through move and boost armor.
	var is_armored := state_machine.state == super_state or (not knocks_down and (is_unstoppable or entity_config.has_armor() or is_light \
		or (is_attacking and ability_state.ability.super_armor)))
	var hitstun := hit.hitstun
	var pushback := hit.pushback
	var frozen: Array = [self] if hit.kind == HitConfig.Kind.PROJECTILE else [source, self]
	var is_knocked_down := not is_unstoppable and (state_machine.state == ragdoll_state or (is_airborne() and hit.staggers and not is_armored))

	if hit.kind == HitConfig.Kind.GRAB and not hit.unbreakable and _reacted(ReactionAbility.Trigger.GRAB, source, hit, frozen, damage, in_combo):
		return false

	if _blocks(hit):
		if hit.knocks_down:
			damage = roundi(damage * KNOCKDOWN_FATIGUE_SCALE)
			if not is_committed:
				_block_pushback = dir * KNOCKDOWN_BLOCK_PUSHBACK
		_spawn_shield_effect(dir)
		hit_defended.emit(damage, 0)
		source.hit_blocked.emit(hit, damage, use, is_second_hit)
		Hitstop.freeze(frozen, hit.hitstop)
		if not is_committed:
			_play_block(dir)
		add_fatigue(damage)
		return true

	# A benched teammate's reaction can cancel the hit (supers, and
	# reactions' own hits, never set one off).
	if hit.kind != HitConfig.Kind.SUPER:
		if attack_type == Ability.AttackType.AERIAL and _reacted(ReactionAbility.Trigger.AERIAL_HIT, source, hit, frozen, damage, in_combo):
			return false
		# Launched: knocked down, or hit again while already in the air.
		if (knocks_down or is_knocked_down) and hit.kind != HitConfig.Kind.GRAB and _reacted(ReactionAbility.Trigger.LAUNCH, source, hit, frozen, damage, in_combo):
			return false
		if in_combo and _reacted(ReactionAbility.Trigger.COMBO, source, hit, frozen, damage, in_combo):
			return false

	last_hit_use = use
	was_second_hit = is_second_hit
	source.entity_config.damage_dealt += damage
	_credit_hit(source, damage, in_combo)
	combo_hits = combo_hits + 1 if in_combo else 1
	source.entity_config.best_combo = maxi(source.entity_config.best_combo, combo_hits)
	is_resisting = resists_type or resists_light
	damage_taken.emit(damage)
	if is_resisting:
		_pop_up_resisted(use)
	is_resisting = false
	lose_health(damage, source, hit.kind != HitConfig.Kind.SUPER)

	if is_dead and not (knocks_down or is_knocked_down):
		state_machine.transition_to(death_state)
	elif hit.kind == HitConfig.Kind.GRAB and not is_unstoppable:
		# The grabber's GrabState holds and throws from here
		launch_entity(Vector2.ZERO, 0.0, source)
	elif knocks_down or is_knocked_down:
		var launch_x := hit.launch.x * LAUNCH_SCALE
		launch_entity(dir * launch_x, hit.launch.y if hit.launch.y != 0.0 else JUGGLE_LAUNCH, source)
	elif state_machine.state == exhausted_state:
		# Downed by a broken guard: they stay down and take it.
		exhausted_state.take_hit()
	elif hit.staggers and not is_armored and not entity_config.is_stagger_immune:
		state_machine.transition_to(hurt_state, {"dir": dir, "hitstun": hitstun, "pushback": pushback})

	Hitstop.freeze(frozen, hit.hitstop)
	if knocks_down:
		ScreenShake.shake_horizontal(12, 0.1, 12)
	if entity_config.thorns_damage > 0:
		source.take_thorns(entity_config.thorns_damage)
	took_hit.emit(combo_hits, is_punish)
	source.hit_landed.emit(hit, damage, use, is_second_hit)
	return true

# They resist the type of the last move that hit them. Returns whether this
# hit is resisted, which is the same for every hit of one move.
func _adapt(attack_type: int, use: int, source: SkirmishEntity) -> bool:
	if entity_config.type_resistance <= 0.0 or attack_type < 0:
		return false
	if use < 0 or use != _resisted_use:
		_resists_use = attack_type == resisted_type
		resisted_type = attack_type
		_resisted_use = use
		if _resists_use and entity_config.repeat_damage > 0:
			source.take_thorns(entity_config.repeat_damage)
	return _resists_use

# Once for all the hits of one move
func _pop_up_resisted(use: int) -> void:
	if use >= 0 and use == _resisted_popup_use:
		return
	_resisted_popup_use = use
	var offset := Vector2(0.0, z) + SkirmishEntityUI.DAMAGE_NUMBER_OFFSET * 1.25
	EffectManager.spawn_popup(global_position + offset, "Resisted", SkirmishEntityUI.DEFENDED_DAMAGE_NUMBER_COLOR)

# For as long as the hit freezes them. Then their move goes on from where it was.
func _play_block(dir: Vector2) -> void:
	var player := rig.anim_player
	if player.assigned_animation != BLOCK_ANIM:
		_blocked_anim = {"name": player.assigned_animation}
		if player.is_playing():
			_blocked_anim.position = player.current_animation_position
			_blocked_anim.start = player.get_section_start_time()
			_blocked_anim.end = player.get_section_end_time()
			_blocked_anim.speed = player.get_playing_speed() / player.speed_scale if player.speed_scale > 0.0 else 1.0
	if state_machine.state == move_state and dir.x != 0.0:
		rig_wrapper.scale.x = -dir.x
	player.play_section_with_markers(BLOCK_ANIM, "active")
	player.speed_scale = 1.0

func _resume_blocked_anim() -> void:
	var player := rig.anim_player
	if not _blocked_anim.has("position"):
		# It had already finished, so hold its last frame
		player.play(_blocked_anim.name)
		player.seek(player.current_animation_length, true, true)
		return
	player.play_section(_blocked_anim.name, _blocked_anim.start, _blocked_anim.end, -1.0, _blocked_anim.speed)
	player.seek(_blocked_anim.position, true, true)

func _spawn_shield_effect(dir: Vector2) -> void:
	var effect := EffectConfig.new()
	effect.pos = hurtbox.collision_shape.global_position
	effect.anim = HitEffectRegistry.HIT_BLOCKED
	effect.dir = dir
	effect.angle_range_rad = Hitbox.EFFECT_ANGLE_RANGE
	EffectManager.spawn_effect(effect)

## Damage that doesn't make them flinch or break their combo.
func take_thorns(damage: int) -> void:
	if is_dead:
		return
	lose_health(damage)
	damage_taken.emit(damage)
	if is_dead:
		state_machine.transition_to(death_state)

## Whether a benched teammate's reaction answers `trigger` from
## `source`'s hit (see Skirmish.try_reaction), which cancels the hit.
func _reacted(trigger: ReactionAbility.Trigger, source: SkirmishEntity, hit: HitConfig, frozen: Array, damage: int, in_combo: bool) -> bool:
	if skirmish == null or not skirmish.try_reaction(self, trigger, source, damage, combo_hits if in_combo else 0):
		return false
	Hitstop.freeze(frozen, hit.hitstop)
	return true

func _is_support(fighter: SkirmishEntity) -> bool:
	return skirmish != null and skirmish.is_support(fighter)

## Assist utility (EntityConfig) for `damage` done to this fighter: all of it
## if `source` came off the bench, otherwise their boosters' part, and all of
## it again for whoever set up the combo.
func _credit_hit(source: SkirmishEntity, damage: float, in_combo: bool) -> void:
	if not in_combo:
		set_up_by = null
	if _is_support(source):
		source.entity_config.assist_utility += damage
		set_up_by = source.entity_config
		return
	source.entity_config.credit_boosts(damage)
	if set_up_by != null:
		set_up_by.assist_utility += damage

## The same for a wall slam: boosts don't add to those.
func credit_wall_slam(launched_by: SkirmishEntity, damage: int) -> void:
	if _is_support(launched_by):
		launched_by.entity_config.assist_utility += damage
	elif set_up_by != null:
		set_up_by.assist_utility += damage

## The damage `hit` would do if nothing stopped it: to poise if this fighter
## would block it, otherwise to health. Leaves out boosts on damage taken.
func hit_value(hit: HitConfig, source: SkirmishEntity, attack_type: int, knocks_down: bool, power := 1.0) -> float:
	var unblockable := hit.kind == HitConfig.Kind.SUPER or hit.kind == HitConfig.Kind.GRAB \
		or (knocks_down and attack_type == Ability.AttackType.WALL_SLAM)
	if unblockable or not can_block() or is_airborne() or state_machine.state == ragdoll_state or state_machine.state == super_state:
		return roundi(hit.damage * power * source.entity_config.damage_multiplier())
	return hit.damage * power * source.entity_config.pressure_multiplier() * EntityConfig.POISE_UTILITY

## Takes `amount` off this fighter's team health (their own health outside
## a skirmish), and fills both teams' super meters. A super's own hits
## (`builds_meter` false) don't refill the meter of the side that used it.
## Returns true if that knocked them out, which ends the round.
func lose_health(amount: int, source: SkirmishEntity = null, builds_meter := true) -> bool:
	if amount <= 0:
		return false
	entity_config.damage_taken += amount
	var knocked_out := false
	if skirmish != null and skirmish.health_for(side) != null:
		var share := float(amount) / skirmish.health_for(side).max_value
		skirmish.add_meter(side, share * SuperMeter.PER_HEALTH_BAR_TAKEN)
		if builds_meter and source != null and is_instance_valid(source):
			skirmish.add_meter(source.side, share * SuperMeter.PER_HEALTH_BAR_DEALT)
		knocked_out = skirmish.deal_team_damage(side, amount)
		if knocked_out and source != null and is_instance_valid(source):
			source.entity_config.knockout = true
	else:
		entity_config.curr_health = maxi(entity_config.curr_health - amount, 0)
		knocked_out = entity_config.curr_health <= 0
	if knocked_out:
		is_dead = true
		died.emit()
	return knocked_out

func stagger(seconds: float) -> void:
	if is_committed or entity_config.is_unstoppable():
		return
	stagger_left = seconds
	_stagger_seconds = seconds
	# A fighter who shrugged off the hit still staggers
	if not is_dead and not is_airborne() and state_machine.state != hurt_state and state_machine.state != ragdoll_state:
		state_machine.transition_to(hurt_state)

## Heals their own health, not a team's (see Skirmish.heal_team).
func heal(amount: int) -> void:
	amount = mini(amount, entity_config.get_max_health() - entity_config.curr_health)
	if amount <= 0 or is_dead:
		return
	entity_config.curr_health += amount
	healed.emit(amount)
	EffectManager.spawn_popup(global_position + Vector2(0.0, z) + SkirmishEntityUI.DAMAGE_NUMBER_OFFSET, "+%d" % amount, UIStyle.WIN)

## The body's colour when nothing's tinting it.
func base_tint() -> Color:
	if entity_config != null and entity_config.tint.a > 0.0:
		return entity_config.tint
	return VILLAIN_TINT if entity_type == EntityConfig.EntityType.VILLAIN else Color.WHITE

## Whether they're down on one knee from a broken guard (the first part of
## a poise break, before they get up slowed).
func is_kneeling() -> bool:
	return state_machine.state == exhausted_state

## Whether their poise bar broke and hasn't refilled yet.
func is_poise_broken() -> bool:
	return exhausted_time_left > 0.0 or guard_broken

## Whether a grounded hit on this fighter would be blocked: not exhausted,
## and their poise bar isn't broken.
func can_block() -> bool:
	if is_poise_broken():
		return false
	return poise == null or poise.can_block()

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
