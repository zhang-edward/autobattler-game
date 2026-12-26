class_name PlayerBrain
extends ChainBrain

## Fights for the player with their chains. It dashes into reach, and keeps away from the
## enemy while every chain is on cooldown.

# TUNE: while no chain is ready, it backs off when the enemy is closer than the first,
# until they're as far as the second
const BACK_OFF_START := 315.0
const BACK_OFF_STOP := 405.0
const KEEP_AWAY_SPEED := 0.95

var _backing_off := false

func _can_reach(ability: Ability, target: SkirmishEntity) -> bool:
	return super(ability, target) or MagnetState.can_reach(entity, target, ability)

func _move_between_chains(to_target: float) -> Vector2:
	var away := -signf(to_target) if to_target != 0.0 else -entity.facing()
	_backing_off = absf(to_target) < (BACK_OFF_STOP if _backing_off else BACK_OFF_START) and not is_against_wall(away)
	return Vector2(away * KEEP_AWAY_SPEED, 0.0) if _backing_off else Vector2.ZERO
