class_name MomentumPassive
extends Passive

## The Momentum status as a permanent rule

var stacks := 0

func _init() -> void:
	passive_name = "Momentum"

func damage_dealt_bonus(_entity: SkirmishEntity) -> float:
	return stacks * Momentum.DAMAGE_DEALT_PER_STACK

func on_hit_landed(_entity: SkirmishEntity, _target: SkirmishEntity) -> void:
	stacks += 1

func on_hit_taken(_entity: SkirmishEntity, _source: SkirmishEntity) -> void:
	stacks = 0

func on_tag_out(_entity: SkirmishEntity) -> void:
	stacks = 0

func get_description() -> String:
	return "%s: Deal %d%% more damage per hit landed in a row. Resets when hit or tagged out." % [passive_name, roundi(Momentum.DAMAGE_DEALT_PER_STACK * 100.0)]
