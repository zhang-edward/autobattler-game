extends Node

## Plays learn set matchups back to back with nobody watching, then prints and
## saves a FightStats report. Each pairing plays from both sides.
## Fastest headless, with no frame cap:
##   Godot --headless --fixed-fps 60 --path . res://scenes/debug/balance_runner.tscn -- --fights=2
## Options after "--":
##   --fights=N        fights per pairing per side (default 2)
##   --sets=Aerial,Zoner   learn sets to include (default all)
##   --random          random builds from each learn set instead of the preset teams
##   --speed=4         game speed (default 1)
##   --seed=1          first random seed; each fight adds its index
##   --time-limit=90   fight clock in seconds
##   --out=user://balance/report   writes report.txt and report.json
##   --shard=0/8       play every 8th fight, starting at fight 0. Results match an unsplit run.
##   --merge=user://balance/a.json,user://balance/b.json   combine saved reports into --out

const SKIRMISH_SCENE := preload("res://scenes/skirmish.tscn")

var _options := {}
var _queue: Array = []
var _stats := FightStats.new()
var _fight_index := 0
var _total := 0
var _skirmish: Skirmish
var _current: Array = []

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else "true"
	if _options.has("merge"):
		for path in (_options.merge as String).split(","):
			_stats.merge(JSON.parse_string(FileAccess.get_file_as_string(path)))
		_finish()
		return
	Skirmish.set_game_speed(float(_options.get("speed", "1")))
	var sets := _learn_sets()
	var fights := int(_options.get("fights", "2"))
	var shard := (_options.get("shard", "0/1") as String).split("/")
	var index := 0
	for hero in sets:
		for villain in sets:
			if hero == villain:
				continue
			for i in fights:
				if index % int(shard[1]) == int(shard[0]):
					_queue.append([hero, villain, index])
				index += 1
	_total = _queue.size()
	print("[balance] %d fights, speed %sx" % [_total, _options.get("speed", "1")])
	_next_fight.call_deferred()

func _exit_tree() -> void:
	Skirmish.set_game_speed(1.0)

func _learn_sets() -> Array[int]:
	var keys := EntityConfig.EntityPowerType.keys()
	var sets: Array[int] = []
	if not _options.has("sets"):
		for i in keys.size():
			sets.append(i)
		return sets
	for set_name in (_options.sets as String).split(","):
		for i in keys.size():
			if keys[i].capitalize().to_lower() == set_name.strip_edges().to_lower():
				sets.append(i)
	return sets

func _next_fight() -> void:
	if _skirmish != null:
		# Out of the tree now: at 2x and 4x it would otherwise keep running for the rest of this frame
		remove_child(_skirmish)
		_skirmish.queue_free()
		_skirmish = null
	if _queue.is_empty():
		_finish()
		return
	_current = _queue.pop_front()
	seed(int(_options.get("seed", "1")) + _current[2])
	_fight_index += 1
	var hero_team := _team(_current[0])
	var villain_team := _team(_current[1])
	var heroes := _configs(hero_team, EntityConfig.EntityType.HERO)
	var villains := _configs(villain_team, EntityConfig.EntityType.VILLAIN)
	_skirmish = SKIRMISH_SCENE.instantiate() as Skirmish
	_skirmish.hero_configs = heroes.slice(0, 1)
	_skirmish.bench_configs = heroes.slice(1)
	_skirmish.villain_configs = villains.slice(0, 1)
	_skirmish.villain_bench_configs = villains.slice(1)
	_skirmish.time_limit = float(_options.get("time-limit", "90"))
	_skirmish.auto_tag_side_a = true
	add_child(_skirmish)
	_stats.watch(_skirmish, hero_team.team_name, villain_team.team_name)
	_skirmish.finished.connect(_on_finished)

func _team(archetype: int) -> TeamLoadout:
	var team_name: String = EntityConfig.EntityPowerType.keys()[archetype].capitalize()
	if not _options.has("random") and TeamLoadout.saved_names().has(team_name):
		return TeamLoadout.load_named(team_name)
	var team := TeamLoadout.new()
	team.team_name = team_name
	for i in SkirmishRunnerRoster.MAX_FIGHTERS:
		team.fighters.append(FighterLoadout.random(archetype))
	return team

func _configs(team: TeamLoadout, entity_type: EntityConfig.EntityType) -> Array[EntityConfig]:
	var configs: Array[EntityConfig] = []
	for i in team.fighters.size():
		configs.append(team.fighters[i].to_entity_config(entity_type, "%s %d" % [team.team_name, i + 1]))
	return configs

func _on_finished(_winner: Skirmish.Side) -> void:
	var fight: Dictionary = _stats.fights.back()
	print("[balance] %d/%d %s vs %s -> %s (%ds, %d HP left)" % [_fight_index, _total, fight.hero_team, fight.villain_team, fight.winner_team, roundi(fight.seconds), fight.winner_hp])
	_next_fight.call_deferred()

func _finish() -> void:
	var report := _stats.report()
	print(report)
	var out: String = _options.get("out", "user://balance/report")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
	var text := FileAccess.open(out + ".txt", FileAccess.WRITE)
	text.store_string(report)
	text.close()
	var json := FileAccess.open(out + ".json", FileAccess.WRITE)
	json.store_string(JSON.stringify(_stats.to_dict(), "\t"))
	json.close()
	print("[balance] wrote %s.txt and .json" % ProjectSettings.globalize_path(out))
	get_tree().quit()
