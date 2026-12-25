class_name Fight
extends Node2D

const REWARD_SCENE := "res://scenes/move_reward.tscn"
const RUN_END_SCENE := "res://scenes/run_end.tscn"
# As shares of the screen: both sides, so the player starts between them
const SPAWN_POINTS: Array[Vector2] = [
	Vector2(0.73, 0.6), Vector2(0.86, 0.74), Vector2(0.1, 0.69), Vector2(0.8, 0.87),
	Vector2(0.18, 0.85), Vector2(0.92, 0.55), Vector2(0.05, 0.5), Vector2(0.95, 0.9),
]

@export var hero: SkirmishEntity
@export var villain_scene: PackedScene
# TUNE
@export var hero_startup_scale := 0.5
@export var hero_dash_time_scale := 0.5
@export var villain_min_startup := 0.5

var villains: Array[SkirmishEntity] = []
var _finished := false

@onready var hero_combo_counter: ComboCounter = %HeroComboCounter
@onready var villain_combo_counter: ComboCounter = %VillainComboCounter
@onready var _ability_bar: AbilityBar = %AbilityBar
@onready var _stamina_bar: StaminaBar = %StaminaBar

func _ready() -> void:
	get_viewport().size_changed.connect(_update_walls)
	_update_walls()
	var run := Run.current()
	if run.node == null:
		# The fight scene was run on its own
		run.node = run.next_nodes()[0]
		run.sequence = run.library.duplicate()
	var hero_config := EntityConfig.new()
	hero_config.entity_type = EntityConfig.EntityType.HERO
	hero_config.abilities = run.sequence.duplicate()
	hero_config.max_health_override = Run.MAX_HEALTH
	hero_config.curr_health = run.health
	hero_config.startup_scale = hero_startup_scale
	hero_config.dash_time_scale = hero_dash_time_scale
	hero.configure_from_entity_config(hero_config)
	hero.took_hit.connect(_on_took_hit.bind(villain_combo_counter))
	hero.combo_ended.connect(villain_combo_counter.end_combo)
	hero.died.connect(_finish)
	_ability_bar.configure(hero.brain as PlayerBrain)
	_stamina_bar.configure(hero.brain as PlayerBrain)

	for i in run.node.enemies.size():
		_spawn(run.node.enemies[i], SPAWN_POINTS[i % SPAWN_POINTS.size()])

func _spawn(type: EnemyType, at: Vector2) -> void:
	var villain := villain_scene.instantiate() as SkirmishEntity
	villain.entity_type = EntityConfig.EntityType.VILLAIN
	villain.position = at * get_viewport_rect().size
	$Battlefield.add_child(villain)
	var config := type.create_config()
	config.min_startup = villain_min_startup
	villain.configure_from_entity_config(config)
	(villain.brain as AIBrain).max_attackers = type.max_attackers
	villain.took_hit.connect(_on_took_hit.bind(hero_combo_counter))
	villain.combo_ended.connect(_on_villain_combo_ended)
	villain.died.connect(_on_villain_died)
	villains.append(villain)

func _process(_delta: float) -> void:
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
	if villains.all(func(v): return v.is_dead):
		_finish()

func _finish() -> void:
	if _finished:
		return
	_finished = true
	await get_tree().create_timer(Skirmish.OUTRO_SECONDS).timeout
	# Health at 0 loses the run, even if the last enemy went down too
	if hero.is_dead:
		get_tree().change_scene_to_file(RUN_END_SCENE)
		return
	Run.current().clear_node(hero.entity_config.curr_health)
	get_tree().change_scene_to_file(RUN_END_SCENE if Run.current().is_won() else REWARD_SCENE)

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
