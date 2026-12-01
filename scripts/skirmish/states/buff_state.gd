class_name BuffState
extends AbilityState

const BUFF_ANIM := "male-rig/level_up"

var buff_ability: BuffAbility
var _target: SkirmishEntity

func init(ability_: Ability) -> void:
	super.init(ability_)
	buff_ability = ability as BuffAbility

func enter(msg := {}) -> void:
	_target = msg.get("target")
	super.enter(msg)
	e.rig.play_animation(BUFF_ANIM)

func _active_entered() -> void:
	if is_instance_valid(_target) and not _target.is_dead and _target.is_active:
		_target.apply_status(buff_ability.status, buff_ability.status_stacks, e)
	_enter_phase(Phase.RECOVERY)
