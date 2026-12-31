class_name Skirmish
extends Node2D

const REWARD_SCENE := "res://scenes/move_reward.tscn"
const RUN_END_SCENE := "res://scenes/run_end.tscn"
const FLOOR_Y := 0.73
const HERO_X := 0.3
const VILLAIN_X := 0.7
const SIDE_WALL_THICKNESS := 80.0 * SkirmishEntity.BODY_SCALE
const OUTRO_SECONDS := 1.5

# TUNE: then overtime starts
const FIGHT_SECONDS := 90.0
# TUNE: overtime hurts both this often, and the damage doubles after this many hits
const OVERTIME_HIT_SECONDS := 0.25
const OVERTIME_HITS_PER_STEP := 8

@export var hero: SkirmishEntity
@export var villain_scene: PackedScene
# TUNE
@export var hero_startup_scale := 0.5
@export var hero_dash_time_scale := 0.5
@export var villain_min_startup := 0.5
# TUNE: how long exhaustion keeps them down
@export var hero_exhausted_seconds := 4.0
@export var villain_exhausted_seconds := 3.0

var villain: SkirmishEntity
var _finished := false
var _seconds := 0.0
var _time_left := FIGHT_SECONDS
var _is_overtime := false
var _overtime_hits := 0

@onready var hero_combo_counter: ComboCounter = %HeroComboCounter
@onready var villain_combo_counter: ComboCounter = %VillainComboCounter
@onready var _ability_bar: AbilityBar = %AbilityBar
@onready var _hero_bar: HeroBar = %HeroBar
@onready var _enemy_bar: EnemyBar = %EnemyBar
@onready var _timer_label: Label = %TimerLabel
@onready var _skirmish_log: SkirmishLog = %SkirmishLog
@onready var _speed_controls: SkirmishSpeedControls = %SpeedControls
@onready var _stats_panel: SkirmishStatsPanel = %StatsPanel
@onready var _leave_button: Button = %LeaveButton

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
	hero_config.max_health = Run.MAX_HEALTH
	hero_config.curr_health = run.health
	hero_config.startup_scale = hero_startup_scale
	hero_config.dash_time_scale = hero_dash_time_scale
	hero.configure_from_entity_config(hero_config)
	hero.set_fatigue(Run.MAX_FATIGUE, hero_exhausted_seconds)
	hero.took_hit.connect(_on_took_hit.bind(villain_combo_counter))
	hero.combo_ended.connect(villain_combo_counter.end_combo)
	hero.died.connect(_finish)
	(hero.brain as PlayerBrain).configure(run.chains)
	_ability_bar.configure(hero.brain as PlayerBrain)
	_hero_bar.configure(hero)

	# Only a test fight can be left. Its shortcut is Escape, and it works while paused.
	_leave_button.visible = run.debug_scene != ""
	_leave_button.pressed.connect(_leave)

	_skirmish_log.start(self)
	_spawn_villain(run.node)
	_place(hero, HERO_X)

func _spawn_villain(node: MapNode) -> void:
	var type := node.enemy
	villain = villain_scene.instantiate() as SkirmishEntity
	villain.entity_type = EntityConfig.EntityType.VILLAIN
	$Battlefield.add_child(villain)
	$Battlefield.move_child(villain, 0)
	_place(villain, VILLAIN_X)
	var config := type.create_config()
	config.min_startup = villain_min_startup
	villain.configure_from_entity_config(config)
	(villain.brain as EnemyBrain).configure(type.chains)
	villain.shell_left = type.shell_hits
	var traits := EnemyTraits.new()
	villain.add_child(traits)
	traits.start(type, villain, hero)
	if type.max_fatigue > 0:
		villain.set_fatigue(type.max_fatigue, villain_exhausted_seconds)
	if not type.phases.is_empty():
		var phases := EnemyPhases.new()
		villain.add_child(phases)
		phases.start(type, villain, traits)
	_enemy_bar.configure(type, villain)
	villain.took_hit.connect(_on_took_hit.bind(hero_combo_counter))
	villain.combo_ended.connect(hero_combo_counter.end_combo)
	villain.died.connect(_finish)
	_skirmish_log.add_enemy(villain)

func _place(fighter: SkirmishEntity, x: float) -> void:
	fighter.position = Vector2(x, FLOOR_Y) * get_viewport_rect().size

func _leave() -> void:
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
	villain.take_damage(damage)
	hero.take_damage(damage)

func _process(delta: float) -> void:
	if not _finished:
		_seconds += delta
	for child: Node2D in $Battlefield.get_children():
		# A fighter's own layers run from -3 (HeroOutline) to 1.
		child.z_index = (child.get_index() + 1) * 5

func _on_took_hit(combo_hits: int, is_punish: bool, counter: ComboCounter) -> void:
	if combo_hits >= 2:
		counter.show_hits(combo_hits)
	if is_punish:
		counter.show_punish()

func is_won() -> bool:
	return villain.is_dead

func _finish() -> void:
	if _finished:
		return
	_finished = true
	await get_tree().create_timer(OUTRO_SECONDS).timeout
	_speed_controls.queue_free()
	await _stats_panel.open((hero.brain as PlayerBrain).moves, _skirmish_log.stats)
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
		"boss": villain.entity_config.entity_name,
		"boss_health": villain.entity_config.curr_health,
		"boss_max_health": villain.entity_config.max_health,
		"health": hero.entity_config.curr_health,
		"seconds": _seconds,
		"moves": run.chain_moves().map(func(a: Ability) -> String: return a.ability_name),
	})
	get_tree().change_scene_to_file(run.debug_scene)

func _update_walls() -> void:
	var vp := get_viewport_rect().size
	_place_wall($VWall, Vector2(0.0, vp.y * 0.5), Vector2(SIDE_WALL_THICKNESS, vp.y))
	_place_wall($VWall2, Vector2(vp.x, vp.y * 0.5), Vector2(SIDE_WALL_THICKNESS, vp.y))
	for fighter: SkirmishEntity in [hero, villain]:
		if fighter != null:
			fighter.position.y = vp.y * FLOOR_Y

func _place_wall(wall: StaticBody2D, center: Vector2, size: Vector2) -> void:
	wall.position = center
	var collider := wall.get_node("CollisionShape2D") as CollisionShape2D
	collider.position = Vector2.ZERO
	(collider.shape as RectangleShape2D).size = size
