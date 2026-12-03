class_name EntityConfig
extends RefCounted

enum EntityType {
	HERO,
	VILLAIN,
	MOB
}

enum EntityPowerType {
	ELEMENTAL,
	PHYSICAL,
	TRANSFORMATION,
	PSYCHIC,
	GOD
}

enum Gender {
	MALE,
	FEMALE
}

# Static variables
var gender: Gender
var entity_name: String = ""
var entity_type: EntityType
var entity_power_type: EntityPowerType # TODO: Does nothing currently

## Stats
var launch: int = 0
var hitstun: int = 0
var dash: int = 0
var defense: int = 0
var recovery: int = 0

var abilities: Array[Ability] = []
var tag_in_ability: Ability
var tag_out_ability: Ability
var portrait_config: PortraitConfig

# In-round state
var curr_health := 0
var damage_dealt := 0

const BASE_HEALTH := 180


func reset_all_in_round_vars():
	damage_dealt = 0

func get_max_health() -> int:
	return BASE_HEALTH
