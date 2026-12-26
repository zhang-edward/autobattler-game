class_name EnemyPhases
extends Node

## Runs an enemy's phases: its traits and its boss attacks. Also keeps bosses from
## being hit without end.

# TUNE
const BREAK_OUT_SECONDS := 2.5
const REGEN_DELAY := 2.0
const RUSH_DISTANCE := 120.0
const RUSH_DEADZONE := 40.0
const RUSH_SPEED := 2.5
const RUSH_COOLDOWN_SCALE := 0.5
const KEEP_AWAY_SPEED := 2.0
const DEFAULT_DISTANCE := 500.0
const DEFAULT_DEADZONE := 200.0

var _type: EnemyType
var _entity: SkirmishEntity
var _attack_state: BossAttackState
var _last_attack: BossAttack
var _attack_timer := 0.0
var _phase: EnemyPhase
var _next := 0
var _since_hit := 0.0
var _regen_timer := 0.0

func start(type: EnemyType, entity: SkirmishEntity) -> void:
	_type = type
	_entity = entity
	_entity.took_hit.connect(_on_took_hit)
	_attack_state = BossAttackState.new()
	_attack_state.name = "BossAttackState"
	_entity.state_machine.add_child(_attack_state)
	# StateMachine._ready already ran, so wire manually.
	_attack_state.state_machine = _entity.state_machine
	_enter_next()

func _physics_process(delta: float) -> void:
	delta *= _entity.hitstop_scale
	if _entity.is_dead or delta == 0.0:
		return
	var share := float(_entity.entity_config.curr_health) / _entity.entity_config.get_max_health()
	if _next < _type.phases.size() and share <= _type.phases[_next].below_health:
		_enter_next()
		_pop_up(_phase.popup)
		ScreenShake.shake_horizontal(12, 0.1, 12)
		_break_out()
	_since_hit += delta
	_regenerate(delta)
	_attack(delta)

func _enter_next() -> void:
	_phase = _type.phases[_next]
	_next += 1
	var config := _entity.entity_config
	config.flinch_damage = _phase.flinch_damage
	config.is_stagger_immune = _phase.is_stagger_immune
	config.light_resistance = _phase.light_resistance
	config.thorns_damage = _phase.thorns_damage
	config.type_resistance = _phase.type_resistance
	if _phase.type_resistance <= 0.0:
		_entity.resisted_type = -1
	if _phase.tint.a > 0.0:
		config.tint = _phase.tint
		_entity.rig.modulate = _entity.base_tint()
	_attack_timer = _phase.attack_seconds * 0.5
	_set_pace()

func _set_pace() -> void:
	var brain := _entity.brain as EnemyBrain
	_entity.entity_config.cooldown_scale = RUSH_COOLDOWN_SCALE if _phase.rushes else 1.0
	if _phase.rushes:
		brain.keep_distance(RUSH_DISTANCE, RUSH_DEADZONE, RUSH_SPEED)
	elif _phase.distance > 0.0:
		brain.keep_distance(_phase.distance, RUSH_DEADZONE, KEEP_AWAY_SPEED)
	else:
		brain.keep_distance(DEFAULT_DISTANCE, DEFAULT_DEADZONE, EnemyBrain.WALK_SPEED)

func _attack(delta: float) -> void:
	var state := _entity.state_machine.state
	if _phase.attacks.is_empty() or state == _attack_state:
		return
	_attack_timer -= delta
	if _attack_timer > 0.0 or state != _entity.move_state or _entity.is_airborne():
		return
	# It would cut its own chain short
	if not (_entity.brain as EnemyBrain).is_between_chains():
		return
	var target := _entity.brain.opponent()
	if target == null:
		return
	var attack := _pick_attack(absf(target.global_position.x - _entity.global_position.x))
	if attack == null:
		return
	_attack_timer = _phase.attack_seconds
	_last_attack = attack
	_entity.state_machine.transition_to(_attack_state, {"attack": _last_attack})

# One for close range goes first if the player is close, and none twice in a row if there's another.
# Null if the player is too far away for all of them.
func _pick_attack(distance: float) -> BossAttack:
	var options := _phase.attacks.filter(func(a: BossAttack) -> bool: return a.max_range <= 0.0 or distance <= a.max_range)
	if options.is_empty():
		return null
	var others := options.filter(func(a: BossAttack) -> bool: return a != _last_attack)
	if not others.is_empty():
		options = others
	var close := options.filter(func(a: BossAttack) -> bool: return a.max_range > 0.0)
	return close.pick_random() if not close.is_empty() else options.pick_random()

func _pop_up(text: String) -> void:
	EffectManager.spawn_popup(_entity.global_position + SkirmishEntityUI.DAMAGE_NUMBER_OFFSET * 1.5, text, UIStyle.GOLD)

func _regenerate(delta: float) -> void:
	if _phase.regen_per_second <= 0 or _since_hit < REGEN_DELAY:
		_regen_timer = 0.0
		return
	_regen_timer += delta
	if _regen_timer >= 1.0:
		_regen_timer -= 1.0
		_entity.heal(_phase.regen_per_second)

func _on_took_hit(combo_hits: int, _is_punish: bool) -> void:
	_since_hit = 0.0
	if combo_hits >= _type.hits_to_break_out and not _entity.is_dead and not _entity.is_poise_broken():
		_break_out()

# Hits still hurt it, but for a moment nothing makes it flinch or fall
func _break_out() -> void:
	_entity.entity_config.add_boost(EntityConfig.UNSTOPPABLE, BREAK_OUT_SECONDS, 1.0, 1.0, 1.0, 1.0, true)
	_entity.stagger_left = 0.0
	if _entity.state_machine.state == _entity.hurt_state:
		_entity.state_machine.transition_to(_entity.move_state)
