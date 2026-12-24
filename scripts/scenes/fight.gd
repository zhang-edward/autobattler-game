class_name Fight
extends Node2D

# Made in SequenceBuilder. Empty: the hero uses hero_abilities.
static var built_sequence: Array[Ability] = []

@export var hero: SkirmishEntity
@export var hero_abilities: Array[Ability] = []
@export var villain_abilities: Array[Ability] = []
# TUNE
@export var hero_startup_scale := 0.5
@export var hero_dash_time_scale := 0.5
@export var villain_min_startup := 0.5

var villains: Array[SkirmishEntity] = []
var _finished := false

@onready var hero_combo_counter: ComboCounter = %HeroComboCounter
@onready var villain_combo_counter: ComboCounter = %VillainComboCounter
@onready var _ability_bar: AbilityBar = %AbilityBar

func _ready() -> void:
	get_viewport().size_changed.connect(_update_walls)
	_update_walls()
	var hero_config := _create_config(EntityConfig.EntityType.HERO, hero_abilities if built_sequence.is_empty() else built_sequence)
	hero_config.startup_scale = hero_startup_scale
	hero_config.dash_time_scale = hero_dash_time_scale
	hero.configure_from_entity_config(hero_config)
	hero.took_hit.connect(_on_took_hit.bind(villain_combo_counter))
	hero.combo_ended.connect(villain_combo_counter.end_combo)
	hero.died.connect(_finish)
	_ability_bar.configure(hero.brain as PlayerBrain)
	%EditButton.pressed.connect(_edit_sequence)

	for node in $Battlefield.get_children():
		var villain := node as SkirmishEntity
		if villain == null or villain == hero:
			continue
		var config := _create_config(EntityConfig.EntityType.VILLAIN, villain_abilities)
		config.min_startup = villain_min_startup
		villain.configure_from_entity_config(config)
		villain.took_hit.connect(_on_took_hit.bind(hero_combo_counter))
		villain.combo_ended.connect(_on_villain_combo_ended)
		villain.died.connect(_on_villain_died)
		villains.append(villain)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_edit_sequence()

func _edit_sequence() -> void:
	get_tree().change_scene_to_file("res://scenes/sequence_builder.tscn")

func _process(_delta: float) -> void:
	var sorted := $Battlefield.get_children()
	sorted.sort_custom(func(a, b): return a.position.y < b.position.y)
	for i in sorted.size():
		# A fighter's own layers run from -3 (HeroOutline) to 1.
		sorted[i].z_index = (i + 1) * 5

func _create_config(entity_type: EntityConfig.EntityType, abilities: Array[Ability]) -> EntityConfig:
	var config := EntityConfig.new()
	config.entity_type = entity_type
	config.abilities = abilities
	config.curr_health = config.get_max_health()
	return config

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
	get_tree().reload_current_scene()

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
