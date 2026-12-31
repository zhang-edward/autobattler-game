class_name EnemyTraits
extends Node

## What some enemies do to the player for how they fight: cut long chains off, weaken
## them over time, or punish exhaustion. A boss does several.

# TUNE
const INTERRUPTED_SECONDS := 0.6
const DECAY_SECONDS := 5.0
const MIN_DAMAGE_SCALE := 0.2

var _enemy: SkirmishEntity
var _hero: SkirmishEntity
var _interrupts_after := 0
var _decay := 0.0
var _punish_chain: Chain
var _moves_in_a_row := 0
var _decay_timer := 0.0

func start(type: EnemyType, enemy: SkirmishEntity, hero: SkirmishEntity) -> void:
	_enemy = enemy
	_hero = hero
	set_rules(type.interrupts_after, type.decay, type.punish_chain)
	hero.brain.ability_used.connect(_on_ability_used)
	hero.brain.chain_ended.connect(func(_chain: Chain, _was_interrupted: bool) -> void: _moves_in_a_row = 0)
	hero.got_exhausted.connect(_on_hero_exhausted)

func set_rules(interrupts_after: int, decay: float, punish_chain: Chain) -> void:
	_interrupts_after = interrupts_after
	_decay = decay
	_punish_chain = punish_chain

func _on_hero_exhausted() -> void:
	if _punish_chain != null:
		(_enemy.brain as EnemyBrain).punish(_punish_chain)

func _on_ability_used(_ability: Ability, _was_empowered: bool) -> void:
	_moves_in_a_row += 1
	if _interrupts_after > 0 and _moves_in_a_row > _interrupts_after:
		# The move is only just starting
		_interrupt.call_deferred()

func _interrupt() -> void:
	if _enemy.is_dead or _hero.is_dead or _hero.state_machine.state in [_hero.ragdoll_state, _hero.knockdown_state]:
		return
	var away := Vector2(signf(_hero.position.x - _enemy.position.x), 0.0)
	_hero.state_machine.transition_to(_hero.hurt_state, {"dir": away, "hitstun": INTERRUPTED_SECONDS})
	_hero.pop_up("Interrupted", UIStyle.LOSS, 1.25)

func _physics_process(delta: float) -> void:
	if _decay <= 0.0 or _enemy.is_dead or _hero.is_dead:
		return
	_decay_timer += delta
	if _decay_timer < DECAY_SECONDS:
		return
	_decay_timer -= DECAY_SECONDS
	var config := _hero.entity_config
	if config.damage_scale > MIN_DAMAGE_SCALE:
		config.damage_scale = maxf(config.damage_scale - _decay, MIN_DAMAGE_SCALE)
		_hero.pop_up("-%d%% damage" % roundi(_decay * 100.0), UIStyle.LOSS, 1.25)
