class_name PlayerBrain
extends Brain

## Fights for the player: does the moves of their sequence in order, each on
## the nearest enemy it can hit.

const SPEED := 2.5
const MAX_STAMINA := 100.0
# TUNE: it always refills, attacking or not
const STAMINA_REFILL_PER_SECOND := 15.0

var ability_index := 0
var stamina := MAX_STAMINA
# Types of the moves landed in a row. A miss or getting hit clears it.
var landed_types: Array[Ability.AttackType] = []

func _ready() -> void:
	entity.took_hit.connect(func(_combo_hits: int, _is_punish: bool) -> void: landed_types.clear())

func _physics_process(delta: float) -> void:
	stamina = minf(stamina + STAMINA_REFILL_PER_SECOND * delta * entity.hitstop_scale, MAX_STAMINA)

func next_ability() -> Ability:
	return entity.entity_config.abilities[ability_index]

func get_intent(_delta: float) -> Intent:
	var ability := next_ability()
	var target := _pick_target(ability)
	if target == null:
		return null
	var intent := Intent.new()
	var to_target := target.global_position - entity.global_position
	intent.facing = signf(to_target.x)
	if stamina < ability.stamina_cost:
		return intent
	# It only hits enemies in the air and there are none, so it misses and the sequence goes on
	var has_no_target := not ability.can_target(target) and not ability.hits_grounded
	if has_no_target or ability.in_reach(entity, target, true) or MagnetState.can_reach(entity, target, ability):
		intent.ability = ability
		intent.target = null if has_no_target else target
		return intent
	intent.direction = _approach(ability, to_target)
	return intent

# The nearest one the move can hit now, or just the nearest
func _pick_target(ability: Ability) -> SkirmishEntity:
	var others := opponents()
	var hittable := others.filter(func(other: SkirmishEntity) -> bool: return ability.can_target(other))
	return _nearest(others if hittable.is_empty() else hittable)

func _nearest(others: Array) -> SkirmishEntity:
	var nearest: SkirmishEntity = null
	var nearest_distance := INF
	for other: SkirmishEntity in others:
		var distance := entity.global_position.distance_to(other.global_position)
		if distance < nearest_distance:
			nearest = other
			nearest_distance = distance
	return nearest

# Only as close as the move needs, so a ranged one keeps its distance
func _approach(ability: Ability, to_target: Vector2) -> Vector2:
	var direction := Vector2.ZERO
	if absf(to_target.x) > ability.get_range_band().y:
		direction.x = to_target.x
	if absf(to_target.y) > IsometryUtils.Y_AXIS_HIT_RANGE * 0.5:
		direction.y = to_target.y / IsometryUtils.DEPTH_SCALE
	return direction.normalized() * SPEED

func ability_started(ability: Ability) -> void:
	stamina -= ability.stamina_cost
	ability_index = (ability_index + 1) % entity.entity_config.abilities.size()

# A move can't charge itself, so a sequence has to be longer than the bonus needs
func bonus_progress(ability: Ability) -> int:
	if ability.combo_bonus == null or entity.entity_config.abilities.size() <= ability.combo_bonus.count:
		return 0
	return ability.combo_bonus.progress(landed_types)

func charged_bonus(ability: Ability) -> ComboBonus:
	if ability.combo_bonus == null or bonus_progress(ability) < ability.combo_bonus.count:
		return null
	return ability.combo_bonus

func ability_landed(ability: Ability) -> void:
	landed_types.append(ability.attack_type)

func ability_missed(_ability: Ability) -> void:
	landed_types.clear()
