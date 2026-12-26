class_name Fight
extends Node2D

const REWARD_SCENE := "res://scenes/move_reward.tscn"
const RUN_END_SCENE := "res://scenes/run_end.tscn"
# As shares of the screen: both sides, so the player starts between them
const SPAWN_POINTS: Array[Vector2] = [
	Vector2(0.73, 0.6), Vector2(0.86, 0.74), Vector2(0.1, 0.69), Vector2(0.8, 0.87),
	Vector2(0.18, 0.85), Vector2(0.92, 0.55), Vector2(0.05, 0.5), Vector2(0.95, 0.9),
]

# TUNE: the next wave comes when this many enemies are left
const NEXT_WAVE_AT := 1
# TUNE: then overtime starts
const FIGHT_SECONDS := 60.0
# TUNE: overtime hurts everyone this often, and the damage doubles after this many hits
const OVERTIME_HIT_SECONDS := 0.25
const OVERTIME_HITS_PER_STEP := 8

@export var hero: SkirmishEntity
@export var villain_scene: PackedScene
# TUNE
@export var hero_startup_scale := 0.5
@export var hero_dash_time_scale := 0.5
@export var villain_min_startup := 0.5
# TUNE: how long a broken guard keeps them down
@export var hero_break_seconds := 4.0
@export var villain_break_seconds := 6.0

var villains: Array[SkirmishEntity] = []
## Or the elite, if there is one
var boss: SkirmishEntity
var _finished := false
var _waves: Array[Array] = []
# How many have come
var _wave := 0
var _seconds := 0.0
var _is_wave_coming := false
var _time_left := FIGHT_SECONDS
var _is_overtime := false
var _overtime_hits := 0

@onready var hero_combo_counter: ComboCounter = %HeroComboCounter
@onready var villain_combo_counter: ComboCounter = %VillainComboCounter
@onready var _ability_bar: AbilityBar = %AbilityBar
@onready var _hero_bar: HeroBar = %HeroBar
@onready var _boss_bar: BossBar = %BossBar
@onready var _wave_label: Label = %WaveLabel
@onready var _timer_label: Label = %TimerLabel
@onready var _fight_log: FightLog = %FightLog
@onready var _speed_controls: FightSpeedControls = %SpeedControls
@onready var _stats_panel: FightStatsPanel = %StatsPanel

func _ready() -> void:
	get_viewport().size_changed.connect(_update_walls)
	_update_walls()
	var run := Run.current()
	if run.node == null:
		# The fight scene was run on its own
		run.node = run.next_nodes()[0]
	var hero_config := EntityConfig.new()
	hero_config.entity_type = EntityConfig.EntityType.HERO
	hero_config.abilities = run.chain_moves()
	hero_config.max_health_override = Run.MAX_HEALTH
	hero_config.curr_health = run.health
	hero_config.startup_scale = hero_startup_scale
	hero_config.dash_time_scale = hero_dash_time_scale
	hero.configure_from_entity_config(hero_config)
	hero.set_fatigue(Run.MAX_FATIGUE, hero_break_seconds)
	hero.took_hit.connect(_on_took_hit.bind(villain_combo_counter))
	hero.combo_ended.connect(villain_combo_counter.end_combo)
	hero.died.connect(_finish)
	(hero.brain as PlayerBrain).configure(run.chains)
	_ability_bar.configure(hero.brain as PlayerBrain)
	_hero_bar.configure(hero)

	_fight_log.start(self)
	_waves = run.node.waves
	_wave_label.visible = _waves.size() > 1
	_next_wave()

# The first is already there, the rest come in from the sides
func _next_wave() -> void:
	_is_wave_coming = false
	if _finished or _wave == _waves.size():
		return
	var enemies := _waves[_wave]
	for i in enemies.size():
		_spawn(enemies[i], SPAWN_POINTS[i % SPAWN_POINTS.size()] if _wave == 0 else _side_point(i))
	_wave += 1
	_wave_label.text = "Wave %d / %d" % [_wave, _waves.size()]

func _side_point(index: int) -> Vector2:
	return Vector2(0.04 if index % 2 == 0 else 0.96, randf_range(0.5, 0.9))

func _spawn(type: EnemyType, at: Vector2) -> SkirmishEntity:
	var villain := villain_scene.instantiate() as SkirmishEntity
	villain.entity_type = EntityConfig.EntityType.VILLAIN
	villain.position = at * get_viewport_rect().size
	$Battlefield.add_child(villain)
	var config := type.create_config()
	config.min_startup = villain_min_startup
	villain.configure_from_entity_config(config)
	if type.max_fatigue > 0:
		villain.set_fatigue(type.max_fatigue, villain_break_seconds)
	(villain.brain as AIBrain).max_attackers = type.max_attackers
	if not type.phases.is_empty():
		var phases := EnemyPhases.new()
		villain.add_child(phases)
		phases.start(type, villain, _summon)
	if type.tier != EnemyType.Tier.REGULAR:
		boss = villain
		villain.has_top_bar = true
		_boss_bar.configure(type, villain)
	villain.took_hit.connect(_on_took_hit.bind(hero_combo_counter))
	villain.combo_ended.connect(_on_villain_combo_ended)
	villain.died.connect(_on_villain_died)
	villains.append(villain)
	_fight_log.add_enemy(villain)
	return villain

# From the sides, up to `limit` of the type at once
func _summon(type: EnemyType, count: int, limit: int) -> Array[SkirmishEntity]:
	var summoned: Array[SkirmishEntity] = []
	var alive := villains.filter(func(v: SkirmishEntity) -> bool: return not v.is_dead and v.entity_config.entity_name == type.enemy_name).size()
	for i in mini(count, limit - alive):
		summoned.append(_spawn(type, _side_point(i)))
	return summoned

# A test fight can be left early
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and Run.current().debug_scene != "" and not _finished:
		_finished = true
		get_tree().change_scene_to_file(Run.current().debug_scene)

func _physics_process(delta: float) -> void:
	if _finished:
		return
	_time_left -= delta
	if not _is_overtime:
		_timer_label.text = str(ceili(_time_left))
	if _time_left > 0.0:
		return
	_timer_label.text = "Overtime"
	_timer_label.add_theme_color_override("font_color", UIStyle.LOSS)
	_time_left += OVERTIME_HIT_SECONDS
	_is_overtime = true
	_deal_overtime_damage()

func _deal_overtime_damage() -> void:
	var damage := 1 << (_overtime_hits / OVERTIME_HITS_PER_STEP)
	_overtime_hits += 1
	for fighter: SkirmishEntity in villains.duplicate() + [hero]:
		fighter.take_thorns(damage)

func _process(delta: float) -> void:
	if not _finished:
		_seconds += delta
	var sorted := $Battlefield.get_children()
	sorted.sort_custom(func(a, b): return a.position.y < b.position.y)
	for i in sorted.size():
		# A fighter's own layers run from -3 (HeroOutline) to 1.
		sorted[i].z_index = (i + 1) * 5

func _on_took_hit(combo_hits: int, is_punish: bool, counter: ComboCounter) -> void:
	if combo_hits >= 2:
		counter.show_hits(combo_hits)
	if is_punish:
		counter.show_punish()

func _on_villain_combo_ended() -> void:
	if villains.all(func(v): return v.combo_hits == 0):
		hero_combo_counter.end_combo()

func _on_villain_died() -> void:
	# The rest go down with the boss
	if boss != null and boss.is_dead:
		for villain in villains:
			villain.take_thorns(villain.entity_config.curr_health)
	var alive := villains.filter(func(v: SkirmishEntity) -> bool: return not v.is_dead).size()
	if alive <= NEXT_WAVE_AT and _wave < _waves.size():
		# Bodies can't be added in the middle of a hit. Several enemies can die at once.
		if not _is_wave_coming:
			_is_wave_coming = true
			_next_wave.call_deferred()
	elif alive == 0:
		_finish()

func is_won() -> bool:
	return _wave == _waves.size() and villains.all(func(v: SkirmishEntity) -> bool: return v.is_dead)

func _finish() -> void:
	if _finished:
		return
	_finished = true
	await get_tree().create_timer(Skirmish.OUTRO_SECONDS).timeout
	_speed_controls.queue_free()
	await _stats_panel.open(Run.current().chain_moves(), _fight_log.stats)
	if Run.current().debug_scene != "":
		_finish_debug()
		return
	# Health at 0 loses the run, even if the last enemy went down too
	if hero.is_dead:
		get_tree().change_scene_to_file(RUN_END_SCENE)
		return
	Run.current().clear_node(hero.entity_config.curr_health)
	if Run.current().is_won():
		get_tree().change_scene_to_file(RUN_END_SCENE)
	else:
		get_tree().change_scene_to_file(REWARD_SCENE)

func _finish_debug() -> void:
	var run := Run.current()
	run.debug_results.push_front({
		"won": not hero.is_dead,
		"boss": boss.entity_config.entity_name,
		"boss_health": boss.entity_config.curr_health,
		"boss_max_health": boss.entity_config.get_max_health(),
		"health": hero.entity_config.curr_health,
		"seconds": _seconds,
		"moves": run.chain_moves().map(func(a: Ability) -> String: return a.ability_name),
	})
	get_tree().change_scene_to_file(run.debug_scene)

func _update_walls() -> void:
	var vp := get_viewport_rect().size
	var scale_y := vp.y / Skirmish.WALL_BASE_SIZE.y
	_place_wall($VWall, Vector2(0.0, vp.y * 0.5), Vector2(Skirmish.SIDE_WALL_THICKNESS, vp.y))
	_place_wall($VWall2, Vector2(vp.x, vp.y * 0.5), Vector2(Skirmish.SIDE_WALL_THICKNESS, vp.y))
	_place_wall($HWall, Vector2(vp.x * 0.5, Skirmish.BOTTOM_WALL_CENTER_Y * scale_y), Vector2(vp.x, Skirmish.BOTTOM_WALL_HEIGHT * scale_y))
	_place_wall($HWall2, Vector2(vp.x * 0.5, Skirmish.TOP_WALL_CENTER_Y * scale_y), Vector2(vp.x - Skirmish.TOP_WALL_SIDE_INSET * 2.0, Skirmish.TOP_WALL_HEIGHT * scale_y))

func _place_wall(wall: StaticBody2D, center: Vector2, size: Vector2) -> void:
	wall.position = center
	var collider := wall.get_node("CollisionShape2D") as CollisionShape2D
	collider.position = Vector2.ZERO
	(collider.shape as RectangleShape2D).size = size
