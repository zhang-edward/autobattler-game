class_name Skirmish
extends Node2D

signal finished(winner: EntityConfig.EntityType)

const HERO_START := Vector2(400.0, 700.0)
const VILLAIN_START := Vector2(1400.0, 700.0)
const HERO_BENCH := Vector2(400.0, 1200.0)
const VILLAIN_BENCH := Vector2(1400.0, 1200.0)
const SPAWN_Y_SPACING := 100.0
const TAG_OUT_COOLDOWN := 10.0
# Delay between the last death and `finished`, so the body can land and fade first
const OUTRO_SECONDS := 1.5
const STATUS_ROW := preload("res://prefabs/ui/skirmish/skirmish_status_row.tscn")

# Wall layout, authored at this resolution and scaled to the current viewport
const WALL_BASE_SIZE := Vector2(1920.0, 1080.0)
const SIDE_WALL_THICKNESS := 80.0
const BOTTOM_WALL_CENTER_Y := 1000.0
const BOTTOM_WALL_HEIGHT := 136.375
# The top wall's lower edge sits on the horizon (see Background/Ground band fractions)
const TOP_WALL_CENTER_Y := 150.0
const TOP_WALL_HEIGHT := 320.0
const TOP_WALL_SIDE_INSET := 15.0

@export var entity_scene: PackedScene

var hero_statuses: VBoxContainer
var villain_statuses: VBoxContainer

@export_group("Standalone testing")
@export var debug_hero_count := 1
@export var debug_bench_count := 1
@export var debug_villain_count := 1

var hero_configs: Array[EntityConfig] = []
var bench_configs: Array[EntityConfig] = []
var villain_configs: Array[EntityConfig] = []
var villain_bench_configs: Array[EntityConfig] = []
var time_limit := 90.0
var hero_team: Array[SkirmishEntity] = []
var hero_bench: Array[SkirmishEntity] = []
var villain_team: Array[SkirmishEntity] = []
var villain_bench: Array[SkirmishEntity] = []
var active_hero: SkirmishEntity
var active_villain: SkirmishEntity
var _finished := false
var _status_rows: Array[SkirmishStatusRow] = []
var _time_left := 0.0
var _overtime := false
var _tag_cooldowns: Dictionary[SkirmishEntity, float] = {}
var _tagging_out: Dictionary[SkirmishEntity, SkirmishEntity] = {}

@onready var director: TagDirector = $TagDirector

@onready var _left_wall: StaticBody2D = $VWall
@onready var _right_wall: StaticBody2D = $VWall2
@onready var _bottom_wall: StaticBody2D = $HWall
@onready var _top_wall: StaticBody2D = $HWall2

@onready var tag_in_buttons: HBoxContainer = %TagInButtons
@onready var special_moves: HBoxContainer = %SpecialMoves
@onready var hero_combo_counter: ComboCounter = %HeroComboCounter
@onready var villain_combo_counter: ComboCounter = %VillainComboCounter
@onready var timer_label: Label = %TimerLabel

@export_group("UI Elements")
@export var tag_in_button_scene: PackedScene
@export var special_move_button_scene: PackedScene

func _ready() -> void:
	get_viewport().size_changed.connect(_update_walls)
	_update_walls()
	if hero_configs.is_empty() and villain_configs.is_empty():
		print("[WARN] No teams passed in - using random debug heroes and villains...")
		hero_configs = EntityGenerator.generate_random_entity_configs(debug_hero_count, EntityConfig.EntityType.HERO)
		bench_configs = EntityGenerator.generate_random_entity_configs(debug_bench_count, EntityConfig.EntityType.HERO)
		villain_configs = EntityGenerator.generate_random_entity_configs(debug_villain_count, EntityConfig.EntityType.VILLAIN)
	setup(hero_configs, bench_configs, villain_configs, villain_bench_configs)
	_time_left = time_limit
	_build_status_rows()
	_build_tag_in_buttons()
	_build_special_move_buttons()

func _exit_tree() -> void:
	get_tree().paused = false

func _process(delta: float) -> void:
	if not _finished and not _overtime:
		_time_left = maxf(_time_left - delta, 0.0)
		if _time_left == 0.0:
			_on_time_up()
	timer_label.text = "OVERTIME" if _overtime else str(ceili(_time_left))
	for entity in hero_team + villain_team:
		if is_instance_valid(entity):
			entity.tick_statuses(delta)
	for row in _status_rows:
		row.refresh()
		var is_active := is_instance_valid(row.entity) and row.entity.is_active and not row.entity.is_dead
		row.set_active_highlight(is_active)
	for hero in _tag_cooldowns:
		_tag_cooldowns[hero] = maxf(_tag_cooldowns[hero] - delta, 0.0)
	for outgoing in _tagging_out.keys():
		var active := active_for(outgoing.entity_type) if is_instance_valid(outgoing) else null
		if not is_instance_valid(outgoing) or outgoing.is_dead or not outgoing.is_active:
			_tagging_out.erase(outgoing)
		elif not is_instance_valid(active) or active.is_dead:
			_tagging_out.erase(outgoing)
			swap_refs(outgoing.entity_type, outgoing)
		elif outgoing.state_machine.state == outgoing.move_state:
			_start_tag_out(outgoing)
	for button in tag_in_buttons.get_children():
		var tag_button := button as TagInButton
		var hero := tag_button.hero_to_switch_to
		tag_button.visible = not _finished and is_instance_valid(hero) and not hero.is_dead and not hero.is_active
		if tag_button.visible:
			tag_button.refresh(_tag_cooldowns.get(hero, 0.0), _can_manual_tag(hero))

	var sorted := $Battlefield.get_children()
	sorted.sort_custom(func(a, b): return a.position.y < b.position.y)
	for i in sorted.size():
		sorted[i].z_index = (i + 1) * 4

# Re-fits the four boundary walls to the current viewport so they stay on the screen edges
func _update_walls() -> void:
	var vp := get_viewport_rect().size
	var scale_y := vp.y / WALL_BASE_SIZE.y
	_place_wall(_left_wall, Vector2(0.0, vp.y * 0.5), Vector2(SIDE_WALL_THICKNESS, vp.y))
	_place_wall(_right_wall, Vector2(vp.x, vp.y * 0.5), Vector2(SIDE_WALL_THICKNESS, vp.y))
	_place_wall(_bottom_wall, Vector2(vp.x * 0.5, BOTTOM_WALL_CENTER_Y * scale_y), Vector2(vp.x, BOTTOM_WALL_HEIGHT * scale_y))
	_place_wall(_top_wall, Vector2(vp.x * 0.5, TOP_WALL_CENTER_Y * scale_y), Vector2(vp.x - TOP_WALL_SIDE_INSET * 2.0, TOP_WALL_HEIGHT * scale_y))

# Centres the wall's body on `center` and sizes its rectangle collider to `size`
func _place_wall(wall: StaticBody2D, center: Vector2, size: Vector2) -> void:
	wall.position = center
	var collider := wall.get_node("CollisionShape2D") as CollisionShape2D
	collider.position = Vector2.ZERO
	(collider.shape as RectangleShape2D).size = size
	

func setup(heroes: Array[EntityConfig], bench: Array[EntityConfig], villains: Array[EntityConfig], bench_villains: Array[EntityConfig]) -> void:
	for h in heroes + bench:
		h.reset_all_in_round_vars()
	for v in villains + bench_villains:
		v.reset_all_in_round_vars()
	hero_team = _spawn_side(heroes, HERO_START, HERO_BENCH)
	hero_bench = _spawn_side(bench, HERO_BENCH, HERO_BENCH)
	for e in hero_bench:
		e.set_active(false)
	hero_team.append_array(hero_bench)
	villain_team = _spawn_side(villains, VILLAIN_START, VILLAIN_BENCH)
	villain_bench = _spawn_side(bench_villains, VILLAIN_BENCH, VILLAIN_BENCH)
	for e in villain_bench:
		e.set_active(false)
	villain_team.append_array(villain_bench)
	active_hero = hero_team[0] if not hero_team.is_empty() else null
	active_villain = villain_team[0] if not villain_team.is_empty() else null

func team_for(team: EntityConfig.EntityType) -> Array[SkirmishEntity]:
	return hero_team if team == EntityConfig.EntityType.HERO else villain_team

func active_for(team: EntityConfig.EntityType) -> SkirmishEntity:
	return active_hero if team == EntityConfig.EntityType.HERO else active_villain

func _build_status_rows() -> void:
	if not _status_rows.is_empty():
		return
	hero_statuses = get_node("%HeroStatuses") as VBoxContainer
	villain_statuses = get_node("%VillainStatuses") as VBoxContainer
	_add_status_rows(hero_team, hero_statuses)
	_add_status_rows(villain_team, villain_statuses)
	
func _build_tag_in_buttons() -> void:
	for h in hero_team:
		var tag_in_button = tag_in_button_scene.instantiate() as TagInButton
		tag_in_buttons.add_child(tag_in_button)
		tag_in_button.init(h)
		tag_in_button.on_click.connect(_manual_tag_in)

func _manual_tag_in(entity: SkirmishEntity):
	if not _can_manual_tag(entity):
		return
	director.request_manual_tag(EntityConfig.EntityType.HERO, entity)

func _can_manual_tag(entity: SkirmishEntity) -> bool:
	if _finished or director.is_playing or director._has_pending(EntityConfig.EntityType.HERO):
		return false
	if not is_instance_valid(entity) or entity.is_dead or entity.is_active:
		return false
	return _tag_cooldowns.get(entity, 0.0) <= 0.0

func _build_special_move_buttons() -> void:
	pass

func _add_status_rows(team: Array[SkirmishEntity], container: VBoxContainer) -> void:
	for entity in team:
		var row := STATUS_ROW.instantiate() as SkirmishStatusRow
		container.add_child(row)
		row.configure(entity)
		_status_rows.append(row)

func can_tag(team: EntityConfig.EntityType, incoming: SkirmishEntity) -> bool:
	if _finished or incoming == null or not is_instance_valid(incoming) or incoming.is_dead:
		return false
	var roster := team_for(team)
	if not roster.has(incoming):
		return false
	if incoming.is_active:
		return false
	return true

func tag_out(outgoing: SkirmishEntity, incoming: SkirmishEntity) -> void:
	_tagging_out[outgoing] = incoming

func _start_tag_out(outgoing: SkirmishEntity) -> void:
	var buff := outgoing.entity_config.tag_out_ability
	var ally := _tagging_out[outgoing]
	_tagging_out[outgoing] = null
	if buff != null and is_instance_valid(ally) and not ally.is_dead and ally.is_active:
		outgoing.state_machine.transition_to(outgoing.ability_to_state[buff], {"target": ally})
	else:
		outgoing.begin_tag_out()

func _spawn_side(configs: Array[EntityConfig], start: Vector2, bench: Vector2) -> Array[SkirmishEntity]:
	# setup() runs before this scene is added to the tree, so @onready isn't resolved yet
	var battlefield := $Battlefield as Node2D
	var team: Array[SkirmishEntity] = []
	for i in configs.size():
		var config := configs[i]
		var entity := entity_scene.instantiate() as SkirmishEntity
		entity.name = config.entity_name
		entity.skirmish = self
		battlefield.add_child(entity)
		entity.configure_from_entity_config(config)
		entity.died.connect(_on_entity_died.bind(entity))
		entity.character_moment_rolled.connect(_play_character_moment.bind(entity))
		entity.took_hit.connect(_on_entity_took_hit.bind(entity))
		entity.combo_ended.connect(_on_entity_combo_ended.bind(entity))
		if i == 0:
			entity.position = start
			entity.set_active(true)
		else:
			entity.position = bench
			entity.set_active(false)
		# Debug: 2v2 keeps everyone on the field
		# entity.position = start + Vector2(0.0, (i - (configs.size() - 1) * 0.5) * SPAWN_Y_SPACING)
		# entity.set_active(true)
		team.append(entity)
	return team

func _on_entity_took_hit(combo_hits: int, is_punish: bool, entity: SkirmishEntity) -> void:
	var counter: ComboCounter = villain_combo_counter if entity.entity_type == EntityConfig.EntityType.HERO else hero_combo_counter
	if combo_hits >= 2:
		counter.show_hits(combo_hits)
	if is_punish:
		counter.show_punish()

func _on_entity_combo_ended(entity: SkirmishEntity) -> void:
	var counter: ComboCounter = villain_combo_counter if entity.entity_type == EntityConfig.EntityType.HERO else hero_combo_counter
	counter.end_combo()

func _on_time_up() -> void:
	var hero_count := _living_count(hero_team)
	var villain_count := _living_count(villain_team)
	if hero_count == villain_count:
		_overtime = true
	else:
		_finish(EntityConfig.EntityType.HERO if hero_count > villain_count else EntityConfig.EntityType.VILLAIN)

func _on_entity_died(entity: SkirmishEntity) -> void:
	if _overtime:
		_finish(_winning_side(entity.entity_type))
		return
	var roster := team_for(entity.entity_type)
	if not _team_has_living(roster):
		_finish(_winning_side(entity.entity_type))
	elif not _team_has_active_living(roster) and not director._has_pending(entity.entity_type):
		director.request_avenge(entity.entity_type)
	# Debug: 2v2 has no tagging
	# if entity != active_for(entity.entity_type):
	# 	if not _team_has_living(roster):
	# 		_finish(_winning_side(entity.entity_type))
	# 	return
	# director.request_avenge(entity.entity_type)

func _play_character_moment(entity: SkirmishEntity) -> void:
	if _finished or director.is_playing:
		return
	await director.cutscene.darken_screen(entity.position, [entity])
	director.cutscene.speak(entity, "I won't give up!")
	ScreenShake.shake_horizontal(8.0, 1)
	await director.cutscene.character_moment(entity)
	await director.cutscene.release()

func swap_refs(team: EntityConfig.EntityType, incoming: SkirmishEntity) -> void:
	var outgoing := active_for(team)
	if outgoing != null and is_instance_valid(outgoing) and not outgoing.is_dead:
		_tag_cooldowns[outgoing] = TAG_OUT_COOLDOWN
	if team == EntityConfig.EntityType.HERO:
		active_hero = incoming
	else:
		active_villain = incoming

func _healthiest_living_entity_on_team(team: Array[SkirmishEntity]) -> SkirmishEntity:
	var best: SkirmishEntity = null
	var best_frac := -1.0
	for e in team:
		if e == null or not is_instance_valid(e) or e.is_dead or e.is_active:
			continue
		var frac := float(e.entity_config.curr_health) / float(maxi(e.entity_config.get_max_health(), 1))
		if frac > best_frac:
			best_frac = frac
			best = e
	return best

func _team_has_living(roster: Array[SkirmishEntity]) -> bool:
	for e in roster:
		if e != null and is_instance_valid(e) and not e.is_dead:
			return true
	return false

func _living_count(roster: Array[SkirmishEntity]) -> int:
	var count := 0
	for e in roster:
		if e != null and is_instance_valid(e) and not e.is_dead:
			count += 1
	return count

func _team_has_active_living(roster: Array[SkirmishEntity]) -> bool:
	for e in roster:
		if e != null and is_instance_valid(e) and not e.is_dead and e.is_active:
			return true
	return false

func _winning_side(loser: EntityConfig.EntityType) -> EntityConfig.EntityType:
	return EntityConfig.EntityType.VILLAIN if loser == EntityConfig.EntityType.HERO else EntityConfig.EntityType.HERO

func _finish(winner: EntityConfig.EntityType) -> void:
	if _finished:
		return
	_finished = true

	# Short delay before running finish logic 
	await get_tree().create_timer(OUTRO_SECONDS).timeout
	finished.emit(winner)
