class_name Passive
extends Resource

## An always-on rule a fighter has for the whole fight. Each fighter gets its
## own copy at fight start, so a passive can keep its own state.

const TICK_SECONDS := 1.0

var passive_name := ""
## Whether on_tick also runs while this fighter is on the bench
var works_on_bench := false

func get_description() -> String:
	return ""

func on_fight_start(_entity: SkirmishEntity) -> void:
	pass

func on_tick(_entity: SkirmishEntity) -> void:
	pass

func damage_dealt_bonus(_entity: SkirmishEntity) -> float:
	return 0.0

func damage_taken_scale(_entity: SkirmishEntity) -> float:
	return 1.0

func on_hit_landed(_entity: SkirmishEntity, _target: SkirmishEntity) -> void:
	pass

func on_hit_taken(_entity: SkirmishEntity, _source: SkirmishEntity) -> void:
	pass

func on_block(_entity: SkirmishEntity, _source: SkirmishEntity) -> void:
	pass

func on_counter(_entity: SkirmishEntity, _source: SkirmishEntity) -> void:
	pass

func on_wall_slam(_entity: SkirmishEntity) -> void:
	pass

func on_tag_in(_entity: SkirmishEntity) -> void:
	pass

func on_tag_out(_entity: SkirmishEntity) -> void:
	pass

## Called with a copy of a projectile's config each time this fighter fires one
func modify_projectile(_entity: SkirmishEntity, _config: ProjectileConfig) -> void:
	pass

## Whether this fighter's counters can answer an attacker in the air
func counters_aerial() -> bool:
	return false
