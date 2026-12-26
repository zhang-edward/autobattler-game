class_name FightLog
extends Node

## Adds a line of stats about each fight to a file, to help balance the game.
## Every line is JSON.

const FOLDER := "res://telemetry"
const FILE := "fights.jsonl"

var _fight: Fight
var _brain: PlayerBrain
var _data := {}
var _seconds := 0.0
var _damage := 0
var _loop_start := 0.0
var _loop_start_damage := 0
# The last move of a loop has started, but can still do damage
var _is_loop_ending := false
var _longest_combo := 0
# By move name
var _moves := {}
# Moves whose last use hasn't landed yet
var _not_landed := {}
var _hit_to_move: Dictionary[HitConfig, String] = {}

func start(fight: Fight) -> void:
	_fight = fight
	_brain = fight.hero.brain as PlayerBrain
	var run := Run.current()
	_data = {
		"time": Time.get_datetime_string_from_system(false, true),
		"run": run.started_at,
		"fight": run.fights_won + 1,
		"is_test": run.debug_scene != "",
		"result": "",
		"seconds": 0.0,
		"sequence": _names(run.sequence),
		"health_before": run.health,
		"health_after": 0,
		"damage_dealt": 0,
		"loops": [],
		"unfinished_loop": {},
		"moves": _moves,
		"longest_combo": 0,
		"blocks": 0,
		"damage_blocked": 0,
		"breaks": 0,
		"enemies": [],
	}
	for ability in run.sequence:
		for hit in _hits_of(ability):
			_hit_to_move[hit] = ability.ability_name
	fight.hero.hit_landed.connect(_on_hit_landed)
	fight.hero.hit_defended.connect(_on_hit_defended)
	fight.hero.guard_broke.connect(func() -> void: _data.breaks += 1)
	_brain.ability_used.connect(_on_ability_used)
	_brain.looped.connect(func() -> void: _is_loop_ending = true)

func add_enemy(villain: SkirmishEntity) -> void:
	var enemy := {"name": villain.entity_config.entity_name, "health": villain.entity_config.curr_health, "first_hit": null, "died": null, "breaks": 0}
	_data.enemies.append(enemy)
	villain.damage_taken.connect(func(_amount: int) -> void: enemy.first_hit = _now() if enemy.first_hit == null else enemy.first_hit)
	villain.died.connect(func() -> void: enemy.died = _now())
	villain.guard_broke.connect(func() -> void: enemy.breaks += 1)

func _physics_process(delta: float) -> void:
	if _data.is_empty() or _is_over():
		return
	_seconds += delta
	_longest_combo = maxi(_longest_combo, _brain.landed_types.size())

func _exit_tree() -> void:
	if _data.is_empty():
		return
	var hero := _fight.hero
	_data.result = "lost" if hero.is_dead else ("won" if _is_over() else "left")
	_data.seconds = _now()
	_data.health_after = hero.entity_config.curr_health
	_data.damage_dealt = _damage
	if _is_loop_ending:
		_end_loop()
	_data.unfinished_loop = _loop_stats()
	_data.longest_combo = _longest_combo
	_write(JSON.stringify(_data, "", false))

func _write(line: String) -> void:
	var folder := FOLDER if OS.has_feature("editor") else "user://"
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join(FILE)
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		push_warning("Couldn't write %s" % path)
		return
	file.seek_end()
	file.store_line(line)

func _is_over() -> bool:
	return _fight.hero.is_dead or _fight.is_won()

func _now() -> float:
	return snappedf(_seconds, 0.1)

func _loop_stats() -> Dictionary:
	return {"seconds": snappedf(_seconds - _loop_start, 0.1), "damage": _damage - _loop_start_damage}

func _stats(move_name: String) -> Dictionary:
	return _moves.get_or_add(move_name, {"uses": 0, "landed": 0, "powered_up": 0, "hits": 0, "damage": 0})

func _on_ability_used(ability: Ability) -> void:
	if _is_loop_ending:
		_end_loop()
	var stats := _stats(ability.ability_name)
	stats.uses += 1
	stats.powered_up += int(_brain.is_next_empowered())
	_not_landed[ability.ability_name] = true

func _end_loop() -> void:
	_is_loop_ending = false
	_data.loops.append(_loop_stats())
	_loop_start = _seconds
	_loop_start_damage = _damage

func _on_hit_landed(hit: HitConfig, damage: int) -> void:
	var move_name: String = _hit_to_move.get(hit, "Other")
	var stats := _stats(move_name)
	stats.hits += 1
	stats.damage += damage
	stats.landed += int(_not_landed.erase(move_name))
	_damage += damage

func _on_hit_defended(hit_damage: int, _chip: int) -> void:
	_data.blocks += 1
	_data.damage_blocked += hit_damage

func _names(abilities: Array[Ability]) -> Array:
	return abilities.map(func(a: Ability) -> String: return a.ability_name)

func _hits_of(ability: Ability) -> Array[HitConfig]:
	var hits: Array[HitConfig] = []
	if ability.get_hit() != null:
		hits.append(ability.get_hit())
	if ability is MultiHitAbility:
		for step in (ability as MultiHitAbility).steps:
			hits.append(step.hitbox.hit)
	if ability is ProjectileAbility:
		for behavior in (ability as ProjectileAbility).projectile.behaviors:
			if behavior is ExplodeBehavior:
				hits.append((behavior as ExplodeBehavior).hit)
	return hits
