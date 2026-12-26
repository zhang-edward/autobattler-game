class_name BossAttack
extends Resource

## An attack for bosses and some elites. It warns the player where it hits, and nothing
## interrupts it unless it says so. BossAttackState runs a copy, so it can keep its own state.

const WINDUP_ANIM := "male-rig/punch_big"

## Only used when the player is this close, and then before any other. 0: any distance.
@export var max_range := 0.0
## How long the boss is stunned afterwards
@export var stun_seconds := 0.0
## Whether a stagger or knockdown that isn't light (EntityConfig.flinch_damage) stops it
@export var can_be_interrupted := false

var e: SkirmishEntity
var _telegraphs: Array[Telegraph] = []

func start(entity: SkirmishEntity) -> void:
	e = entity
	_begin()

func _begin() -> void:
	pass

## Returns true when it's over
func update(_delta: float) -> bool:
	return true

func stop() -> void:
	for telegraph in _telegraphs:
		telegraph.queue_free()
	_telegraphs.clear()

func _target() -> SkirmishEntity:
	return (e.brain as AIBrain).nearest_opponent()

func _face(x: float) -> void:
	if x != e.global_position.x:
		e.rig_wrapper.scale.x = signf(x - e.global_position.x)

func _mark(telegraph: Telegraph) -> Telegraph:
	_telegraphs.append(telegraph)
	return telegraph

func _unmark(telegraph: Telegraph) -> void:
	_telegraphs.erase(telegraph)
	telegraph.queue_free()

func _play_windup(seconds: float) -> void:
	var player := e.rig.anim_player
	var windup := player.get_animation(WINDUP_ANIM).get_marker_time(&"active")
	player.play_section_with_markers(WINDUP_ANIM, &"", &"active", -1, windup / seconds)

func _play_strike() -> void:
	e.rig.anim_player.play_section_with_markers(WINDUP_ANIM, &"active")

func _hit(telegraph: Telegraph, damage: int, launch: Vector2, knocks_down: bool) -> void:
	for target in e.brain.opponents():
		if telegraph.covers(target.global_position):
			target.take_hit(HitConfig.create(damage, launch, knocks_down), e)
