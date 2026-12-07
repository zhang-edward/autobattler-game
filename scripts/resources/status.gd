class_name Status
extends Resource

enum StatusType {BUFF, DEBUFF}
enum BenchRule {KEPT, CLEARED}

const TICK_SECONDS := 1.0

var status_name := ""
var color := Color.WHITE
var icon: Texture2D
var side: StatusType = StatusType.DEBUFF
var bench_rule: BenchRule = BenchRule.KEPT

var stacks := 0
var source: SkirmishEntity
var tick_left := TICK_SECONDS

func damage_dealt_bonus() -> float:
	return 0.0

func damage_taken_scale() -> float:
	return 1.0

func max_block_bonus() -> float:
	return 0.0

func wall_slam_damage_scale() -> float:
	return 1.0

func on_tick(_entity: SkirmishEntity) -> void:
	pass

func on_hit_landed(_entity: SkirmishEntity) -> void:
	pass

func on_hit_taken(_entity: SkirmishEntity) -> void:
	pass

func on_wall_slam(_entity: SkirmishEntity) -> void:
	pass

func get_description() -> String:
	return ""
