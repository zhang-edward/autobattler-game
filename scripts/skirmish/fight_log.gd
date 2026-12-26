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
var _waiting_seconds := 0.0
## Each copy of a move has its own
var stats: Dictionary[Ability, MoveStats] = {}
# Each use of a move, by SkirmishEntity.move_use
var _uses: Dictionary[int, Dictionary] = {}
# The last move that makes the next one hit twice
var _doubler: Ability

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
		"chains": _brain.chains.map(func(c: Chain) -> Dictionary: return {
			"moves": c.abilities.map(func(a: Ability) -> String: return a.ability_name),
			"cooldown": c.cooldown(), "finished": 0, "interrupted": 0,
		}),
		"health_before": run.health,
		"health_after": 0,
		"damage_dealt": 0,
		"waiting_seconds": 0.0,
		"moves": {},
		"blocks": 0,
		"damage_blocked": 0,
		"breaks": 0,
		"enemies": [],
	}
	fight.hero.hit_landed.connect(_on_hit_landed)
	fight.hero.hit_blocked.connect(_on_hit_blocked)
	fight.hero.hit_defended.connect(_on_hit_defended)
	fight.hero.got_exhausted.connect(func() -> void: _data.breaks += 1)
	_brain.ability_used.connect(_on_ability_used)
	fight.hero.healed.connect(func(amount: int) -> void: _add_to_current(&"healing", amount))
	fight.hero.fatigue_recovered.connect(func(amount: int) -> void: _add_to_current(&"fatigue_recovered", amount))
	_brain.exhaustion_recovered.connect(func(ability: Ability) -> void: _stats(ability).recoveries += 1)
	_brain.chain_ended.connect(_on_chain_ended)

func add_enemy(villain: SkirmishEntity) -> void:
	var enemy := {"name": villain.entity_config.entity_name, "health": villain.entity_config.curr_health, "first_hit": null, "died": null, "breaks": 0}
	_data.enemies.append(enemy)
	villain.damage_taken.connect(func(_amount: int, _is_resisted: bool) -> void: enemy.first_hit = _now() if enemy.first_hit == null else enemy.first_hit)
	villain.died.connect(func() -> void: enemy.died = _now())
	villain.got_exhausted.connect(func() -> void: enemy.breaks += 1)

func _physics_process(delta: float) -> void:
	if _data.is_empty() or _is_over():
		return
	_seconds += delta
	if _brain.next_chain() == null:
		_waiting_seconds += delta

func _exit_tree() -> void:
	if _data.is_empty():
		return
	var hero := _fight.hero
	_data.result = "lost" if hero.is_dead else ("won" if _is_over() else "left")
	_data.seconds = _now()
	_data.health_after = hero.entity_config.curr_health
	_data.damage_dealt = _damage
	_data.waiting_seconds = snappedf(_waiting_seconds, 0.1)
	_data.moves = _stats_by_name()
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

func _stats(ability: Ability) -> MoveStats:
	return stats.get_or_add(ability, MoveStats.new())

func _stats_by_name() -> Dictionary:
	var by_name := {}
	for ability in stats:
		var move := stats[ability]
		var totals: Dictionary = by_name.get_or_add(ability.ability_name,
			{"uses": 0, "landed": 0, "powered_up": 0, "hits": 0, "damage": 0, "fatigue": 0,
			"healing": 0, "fatigue_recovered": 0, "doubled": 0, "speed_boosts": 0, "recoveries": 0})
		for key: String in totals:
			totals[key] += move.get(key)
	return by_name

func _on_ability_used(ability: Ability, was_empowered: bool) -> void:
	var move := _stats(ability)
	move.uses += 1
	move.powered_up += int(was_empowered)
	_uses[_fight.hero.move_use] = {
		"ability": ability,
		"bonus": _brain.charged_bonus(ability),
		"doubler": _doubler if _brain.hits_twice() else null,
		"has_landed": false,
	}
	if ability.doubles_next:
		_doubler = ability

func _on_hit_landed(hit: HitConfig, damage: int, use: int, is_second_hit: bool) -> void:
	_damage += damage
	if _uses.has(use):
		_stats(_uses[use].ability).damage += damage
		_count_hit(hit, use, is_second_hit)

func _on_hit_blocked(hit: HitConfig, damage: int, use: int, is_second_hit: bool) -> void:
	if _uses.has(use):
		_stats(_uses[use].ability).fatigue += damage
		_count_hit(hit, use, is_second_hit)

func _count_hit(hit: HitConfig, use: int, is_second_hit: bool) -> void:
	var used := _uses[use]
	var move := _stats(used.ability)
	if hit != null:
		move.hits += 1
	if not used.has_landed:
		used.has_landed = true
		move.landed += 1
		move.speed_boosts += int(used.bonus is SpeedBonus)
	if is_second_hit and used.doubler != null:
		_stats(used.doubler).doubled += 1
		used.doubler = null

func _on_chain_ended(chain: Chain, was_interrupted: bool) -> void:
	_data.chains[_brain.chains.find(chain)]["interrupted" if was_interrupted else "finished"] += 1

# The move the hero is doing
func _add_to_current(what: StringName, amount: int) -> void:
	var state := _fight.hero.state_machine.state as AbilityState
	if state != null:
		var move := _stats(state.ability)
		move.set(what, move.get(what) + amount)

func _on_hit_defended(hit_damage: int) -> void:
	_data.blocks += 1
	_data.damage_blocked += hit_damage
