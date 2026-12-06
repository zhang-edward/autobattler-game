class_name Skirmish
extends Node2D

## One round between two teams. Each team has its lead on the field and the
## rest on the bench, ready to tag in. Side A is the player's (left, the
## HERO entity type), side B the opponent's (right, VILLAIN). Each team
## shares one health bar, one block bar (see BlockBar) and one super meter
## (see SuperMeter); the round ends
## when a team's health is empty, or
## when time runs out (the team with more health left wins, a tie goes to
## overtime and the next hit wins).
##
## Note: inside this file, always write the enum as `Skirmish.Side`, not
## `Side`. Skirmish and SkirmishEntity reference each other, and GDScript
## then treats the short and long names as different types.

signal finished(winner: Skirmish.Side)

enum Side { A, B }

const HERO_START := Vector2(400.0, 700.0)
const VILLAIN_START := Vector2(1400.0, 700.0)
# Benched heroes wait off-screen below the arena.
const HERO_BENCH := Vector2(400.0, 1200.0)
const VILLAIN_BENCH := Vector2(1400.0, 1200.0)
# A hero who tags out can't tag back in until they've rested this long.
const TAG_OUT_COOLDOWN := 10.0
# Delay between the deciding hit and `finished`, so the body can land and fade first
const OUTRO_SECONDS := 1.5

const SUPER_BAR_COLOR := Color(1.0, 0.8, 0.25)
# The super announcement: camera zoom on the hero and a big banner
const SUPER_BANNER_SECONDS := 0.9
const SUPER_CAMERA_ZOOM := 1.35
const SUPER_BANNER_TOP := 215.0
# AI supers that need range wait until the target is this close (horizontally).
const AI_SUPER_RANGE := {
	Hero.PowerType.ELEMENTAL: 900.0,
	Hero.PowerType.PHYSICAL: 450.0,
}
const HEAL_COLOR := Color(0.35, 1.0, 0.45)
const HEAL_POPUP_OFFSET := Vector2(0.0, -200.0)

# Wall layout, authored at this resolution and scaled to the current viewport
const WALL_BASE_SIZE := Vector2(1920.0, 1080.0)
const SIDE_WALL_THICKNESS := 80.0
const BOTTOM_WALL_CENTER_Y := 1000.0
const BOTTOM_WALL_HEIGHT := 136.375
# The top wall's lower edge sits on the horizon (see Background/Ground band fractions)
const TOP_WALL_CENTER_Y := 150.0
const TOP_WALL_HEIGHT := 320.0
const TOP_WALL_SIDE_INSET := 15.0
# TUNE: how far from a wall a fighter's position is kept when it's placed
# directly (tag-ins and tag-outs), so their body doesn't poke past it.
const ARENA_EDGE_MARGIN := 40.0

@export var entity_scene: PackedScene

@export_group("Standalone testing")
@export var debug_hero_count := 1
@export var debug_bench_count := 1
@export var debug_villain_count := 1

@export_group("UI Elements")
## Unused since the FightHud. Kept so skirmish.tscn still loads.
@export var tag_in_button_scene: PackedScene
@export var special_move_button_scene: PackedScene

## Fighters for a standalone fight (Skirmish Runner, or the scene on its
## own). configure() fills these from league heroes instead.
var hero_configs: Array[EntityConfig] = []
var bench_configs: Array[EntityConfig] = []
var villain_configs: Array[EntityConfig] = []
var villain_bench_configs: Array[EntityConfig] = []
var time_limit := 90.0
## Whether side A tags on its own too (side B always does).
var auto_tag_side_a := false
## {round, wins_a, wins_b, to_win} for the HUD, or empty outside a match.
var round_info := {}

var hero_team: Array[SkirmishEntity] = []
var hero_bench: Array[SkirmishEntity] = []
var villain_team: Array[SkirmishEntity] = []
var villain_bench: Array[SkirmishEntity] = []
var active_hero: SkirmishEntity
var active_villain: SkirmishEntity
var _finished := false
var _time_left := 0.0
var _overtime := false
var _tag_cooldowns: Dictionary[SkirmishEntity, float] = {}
var _tagging_out: Dictionary[SkirmishEntity, SkirmishEntity] = {}
## Each side's shared health and block bar.
var _team_health := {}
var _team_block := {}
var _meters := {}
## Supers asked for (by the player's button) and waiting for the hero to be free.
var _super_requested := {Skirmish.Side.A: false, Skirmish.Side.B: false}
var _super_playing := false
var _super_banner: VBoxContainer
var _super_banner_title: Label
var _super_banner_hero: Label
var _hud: FightHud

@onready var director: TagDirector = $TagDirector

@onready var _left_wall: StaticBody2D = $VWall
@onready var _right_wall: StaticBody2D = $VWall2
@onready var _bottom_wall: StaticBody2D = $HWall
@onready var _top_wall: StaticBody2D = $HWall2

@onready var hero_combo_counter: ComboCounter = %HeroComboCounter
@onready var villain_combo_counter: ComboCounter = %VillainComboCounter


## Call before adding the scene to the tree to fight with league heroes.
## Each lineup is lead first, then the tag-ins. Without it (and without
## hero_configs), the scene makes random debug teams.
func configure(lineup_a: Array[Hero], lineup_b: Array[Hero], auto_tag_side_a_ := false) -> void:
	var a := _configs_for(lineup_a, EntityConfig.EntityType.HERO)
	var b := _configs_for(lineup_b, EntityConfig.EntityType.VILLAIN)
	hero_configs = a.slice(0, 1)
	bench_configs = a.slice(1)
	villain_configs = b.slice(0, 1)
	villain_bench_configs = b.slice(1)
	auto_tag_side_a = auto_tag_side_a_


## Optional, for the HUD: which round of the match this is, how many rounds
## each side has won so far, and how many it takes to win the match. Call
## before adding the scene to the tree.
func set_round_info(round_number: int, wins_a: int, wins_b: int, rounds_to_win := LeagueMatch.ROUNDS_TO_WIN) -> void:
	round_info = {"round": round_number, "wins_a": wins_a, "wins_b": wins_b, "to_win": rounds_to_win}


static func _configs_for(lineup: Array[Hero], entity_type: EntityConfig.EntityType) -> Array[EntityConfig]:
	var configs: Array[EntityConfig] = []
	for hero in lineup:
		var config := EntityConfig.from_hero(hero)
		config.entity_type = entity_type
		configs.append(config)
	return configs


# ----- sides -----

static func other_side(side: Skirmish.Side) -> Skirmish.Side:
	return Skirmish.Side.B if side == Skirmish.Side.A else Skirmish.Side.A


static func side_of(entity_type: EntityConfig.EntityType) -> Skirmish.Side:
	return Skirmish.Side.A if entity_type == EntityConfig.EntityType.HERO else Skirmish.Side.B


static func start_for(side: Skirmish.Side) -> Vector2:
	return HERO_START if side == Skirmish.Side.A else VILLAIN_START


static func bench_for(side: Skirmish.Side) -> Vector2:
	return HERO_BENCH if side == Skirmish.Side.A else VILLAIN_BENCH


## Which way a tag-in runs on from: each side enters from its own edge.
static func entry_direction(side: Skirmish.Side) -> float:
	return -1.0 if side == Skirmish.Side.A else 1.0


func _ready() -> void:
	get_viewport().size_changed.connect(_update_walls)
	_update_walls()
	if hero_configs.is_empty() and villain_configs.is_empty():
		print("[WARN] No teams passed in - using random debug heroes and villains...")
		hero_configs = EntityGenerator.generate_random_entity_configs(debug_hero_count, EntityConfig.EntityType.HERO)
		bench_configs = EntityGenerator.generate_random_entity_configs(debug_bench_count, EntityConfig.EntityType.HERO)
		villain_configs = EntityGenerator.generate_random_entity_configs(debug_villain_count, EntityConfig.EntityType.VILLAIN)
	setup(hero_configs, bench_configs, villain_configs, villain_bench_configs)
	for side: Skirmish.Side in [Skirmish.Side.A, Skirmish.Side.B]:
		_team_health[side] = TeamHealth.create(_total_health(team_for(side)))
		_team_block[side] = _create_block_bar(team_for(side))
		_meters[side] = SuperMeter.new()
	_time_left = time_limit
	var auto_tag: Array[Skirmish.Side] = [Skirmish.Side.B]
	if auto_tag_side_a:
		auto_tag.append(Skirmish.Side.A)
	director.set_auto_tag_sides(auto_tag)
	_build_hud()


func _exit_tree() -> void:
	get_tree().paused = false


func _process(delta: float) -> void:
	if not _finished and not _overtime:
		_time_left = maxf(_time_left - delta, 0.0)
		if _time_left == 0.0:
			_on_time_up()
	for entity in all_entities():
		if is_instance_valid(entity):
			entity.tick_statuses(delta)
	for side: Skirmish.Side in _team_block:
		var bar: BlockBar = _team_block[side]
		var active := active_for(side)
		bar.set_bonus(active.block_bonus() if is_instance_valid(active) else 0.0)
		bar.tick(delta)
	for hero in _tag_cooldowns:
		_tag_cooldowns[hero] = maxf(_tag_cooldowns[hero] - delta, 0.0)
	for outgoing in _tagging_out.keys():
		var active := active_for(outgoing.side) if is_instance_valid(outgoing) else null
		if not is_instance_valid(outgoing) or outgoing.is_dead or not outgoing.is_active:
			_tagging_out.erase(outgoing)
		elif not is_instance_valid(active) or active.is_dead:
			_tagging_out.erase(outgoing)
			swap_refs(outgoing.side, outgoing)
		elif outgoing.state_machine.state == outgoing.move_state:
			_start_tag_out(outgoing)

	_process_supers()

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

## The area inside the four walls that fighters can stand in, less
## ARENA_EDGE_MARGIN.
func arena_rect() -> Rect2:
	var vp := get_viewport_rect().size
	var scale_y := vp.y / WALL_BASE_SIZE.y
	var left := SIDE_WALL_THICKNESS * 0.5 + ARENA_EDGE_MARGIN
	var right := vp.x - SIDE_WALL_THICKNESS * 0.5 - ARENA_EDGE_MARGIN
	var top := (TOP_WALL_CENTER_Y + TOP_WALL_HEIGHT * 0.5) * scale_y + ARENA_EDGE_MARGIN
	var bottom := (BOTTOM_WALL_CENTER_Y - BOTTOM_WALL_HEIGHT * 0.5) * scale_y - ARENA_EDGE_MARGIN
	return Rect2(left, top, maxf(right - left, 0.0), maxf(bottom - top, 0.0))


## `pos` moved inside arena_rect(). Tags place fighters directly rather than
## moving them, so the walls don't stop them.
func clamp_to_arena(pos: Vector2) -> Vector2:
	var r := arena_rect()
	return Vector2(clampf(pos.x, r.position.x, r.end.x), clampf(pos.y, r.position.y, r.end.y))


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


# ----- teams -----

## Every fighter on `side`, lead first.
func team_for(side: Skirmish.Side) -> Array[SkirmishEntity]:
	return hero_team if side == Skirmish.Side.A else villain_team


func all_entities() -> Array[SkirmishEntity]:
	return hero_team + villain_team


## The fighter on the field for `side`.
func active_for(side: Skirmish.Side) -> SkirmishEntity:
	return active_hero if side == Skirmish.Side.A else active_villain


func is_finished() -> bool:
	return _finished


func health_for(side: Skirmish.Side) -> TeamHealth:
	return _team_health.get(side)


func block_bar_for(side: Skirmish.Side) -> BlockBar:
	return _team_block.get(side)


## A blocked hit on `entity` drains their team's block bar. If that empties
## it, the guard breaks: `entity` is exhausted, and the team can't block
## until the bar refills over their guard break time.
func absorb_block(entity: SkirmishEntity, amount: float) -> void:
	var bar := block_bar_for(entity.side)
	if bar == null:
		return
	_add_block_meter(entity.side, amount)
	if not bar.absorb(amount):
		return
	bar.break_for(entity.exhausted_seconds)
	entity.guard_broken = true


## Fills `side`'s super meter from blocked damage.
func _add_block_meter(side: Skirmish.Side, amount: float) -> void:
	add_meter(side, amount * SuperMeter.PER_BLOCK_DRAIN)



## Seconds left on the clock (0 in overtime).
func time_left() -> float:
	return _time_left


func is_overtime() -> bool:
	return _overtime


## Takes `amount` off `side`'s health. Returns true if that emptied it,
## which ends the round. In overtime any damage decides it.
func deal_team_damage(side: Skirmish.Side, amount: int) -> bool:
	if _finished:
		return false
	var health := health_for(side)
	if health == null:
		return false
	var emptied := health.take(amount)
	if emptied:
		_finish(other_side(side))
	elif _overtime and amount > 0:
		_finish(other_side(side))
	return emptied


## Heals `hero`'s team and pops the amount healed over them in green.
func heal_team(hero: SkirmishEntity, amount: int) -> void:
	var health := health_for(hero.side)
	if health == null:
		return
	var before := health.value
	health.heal(amount)
	var healed := health.value - before
	hero.entity_config.healing += healed
	if healed > 0:
		EffectManager.spawn_popup(hero.global_position + Vector2(0.0, hero.z) + HEAL_POPUP_OFFSET, "+%d" % healed, HEAL_COLOR)


## Each fighter adds their block size (from Defense) to the bar, and
## refills at the rate one fighter's own meter used to, so a bigger team
## refills a bigger bar in the same time.
func _create_block_bar(team: Array[SkirmishEntity]) -> BlockBar:
	var size := 0.0
	for e in team:
		size += e.block_size
	return BlockBar.create(size, SkirmishEntity.BLOCK_REFILL_RATE * team.size())


func _total_health(team: Array[SkirmishEntity]) -> int:
	var total := 0
	for e in team:
		total += e.entity_config.get_max_health()
	return total


# ----- tags -----

## How rested a benched hero is: 0 just after tagging out, 1 once
## TAG_OUT_COOLDOWN has passed. Heroes who haven't played yet are ready.
func tag_charge(entity: SkirmishEntity) -> float:
	return 1.0 - clampf(_tag_cooldowns.get(entity, 0.0) / TAG_OUT_COOLDOWN, 0.0, 1.0)


## Whether a tag to `incoming` can be asked for: they're on `side`'s bench,
## have rested TAG_OUT_COOLDOWN, the fighter on the field isn't knocked
## down, and the round isn't over.
func can_request_tag(side: Skirmish.Side, incoming: SkirmishEntity) -> bool:
	return not _finished and incoming != null and is_instance_valid(incoming) \
		and not incoming.is_dead and not incoming.is_active and team_for(side).has(incoming) \
		and tag_charge(incoming) >= 1.0 and not is_side_down(side)


## Whether `side`'s fighter on the field is knocked down. No tags until
## they're up.
func is_side_down(side: Skirmish.Side) -> bool:
	var hero := active_for(side)
	return hero != null and is_instance_valid(hero) and hero.state_machine != null and hero.is_down()


## Whether `incoming` can tag in for `side` right now.
func can_tag(side: Skirmish.Side, incoming: SkirmishEntity) -> bool:
	return can_request_tag(side, incoming)


## The player (or the AI) asks to tag `entity` in.
func request_tag(side: Skirmish.Side, entity: SkirmishEntity) -> void:
	if director.is_busy() or not can_request_tag(side, entity):
		return
	director.request_manual_tag(side, entity)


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


## Records who's on the field after a tag.
func swap_refs(side: Skirmish.Side, incoming: SkirmishEntity) -> void:
	var outgoing := active_for(side)
	if outgoing != null and is_instance_valid(outgoing) and not outgoing.is_dead and outgoing != incoming:
		_tag_cooldowns[outgoing] = TAG_OUT_COOLDOWN
	if side == Skirmish.Side.A:
		active_hero = incoming
	else:
		active_villain = incoming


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
		entity.character_moment_rolled.connect(_play_character_moment.bind(entity))
		entity.took_hit.connect(_on_entity_took_hit.bind(entity))
		entity.combo_ended.connect(_on_entity_combo_ended.bind(entity))
		if i == 0:
			entity.position = start
			entity.set_active(true)
		else:
			entity.position = bench
			entity.set_active(false)
		team.append(entity)
	return team


# ----- UI -----

## The fight HUD replaces the scene's placeholder panels.
func _build_hud() -> void:
	for old in [$HUD/Root/StatusBarPanel, $HUD/Root/PanelContainer, $HUD/Root/TimerLabel]:
		old.queue_free()
	_hud = FightHud.create(self)
	$HUD/Root.add_child(_hud)
	$HUD/Root.move_child(_hud, 0)
	_build_super_banner()


# ----- supers -----

func meter_for(side: Skirmish.Side) -> SuperMeter:
	return _meters.get(side)


func add_meter(side: Skirmish.Side, amount: float) -> void:
	if not _finished and _meters.has(side):
		meter_for(side).add(amount)


## Whether `side` can fire its super right now: the meter is full, nothing
## else is playing, and the hero on the field is free.
func can_super(side: Skirmish.Side) -> bool:
	if _finished or _super_playing or director.is_busy() or not meter_for(side).is_full():
		return false
	var hero := active_for(side)
	return hero != null and is_instance_valid(hero) and hero.can_start_super()


## The player asks for a super. It fires as soon as the hero is free.
## Ignored while the hero is down.
func request_super(side: Skirmish.Side) -> void:
	if meter_for(side).is_full() and not is_side_down(side):
		_super_requested[side] = true


## Whether `side` has asked for a super that's waiting to fire.
func is_super_requested(side: Skirmish.Side) -> bool:
	return _super_requested[side]


func _process_supers() -> void:
	if _meters.is_empty():
		return
	for side: Skirmish.Side in [Skirmish.Side.A, Skirmish.Side.B]:
		# Going down cancels a super that was waiting to fire.
		if is_side_down(side):
			_super_requested[side] = false
		var wants: bool = _super_requested[side] \
			or (director.auto_tag_sides.has(side) and _ai_wants_super(side))
		if wants and can_super(side):
			_super_requested[side] = false
			_play_super(side)
			return


## AI sides fire as soon as the meter is full, except ranged supers, which
## wait until the opponent is lined up and close enough.
func _ai_wants_super(side: Skirmish.Side) -> bool:
	if not meter_for(side).is_full():
		return false
	var hero := active_for(side)
	var target := active_for(other_side(side))
	if hero == null or target == null or not is_instance_valid(target) or target.is_dead:
		return false
	var power_type := hero.entity_config.power_type
	if power_type == Hero.PowerType.TRANSFORMATION:
		return true
	# Attacking supers wait for a target that can be hit (not mid get-up)
	if not target.hurtbox.monitorable:
		return false
	if not AI_SUPER_RANGE.has(power_type):
		return true
	var gap := target.position - hero.position
	return absf(gap.x) <= AI_SUPER_RANGE[power_type] and absf(gap.y) <= IsometryUtils.Y_AXIS_HIT_RANGE


## The super's cutscene (the hero calls its name), then the super itself.
func _play_super(side: Skirmish.Side) -> void:
	var hero := active_for(side)
	_super_playing = true
	meter_for(side).spend()
	# Holds tags off while the cutscene plays
	director.is_playing = true
	await director.cutscene.darken_screen(hero.position + Vector2(0.0, -130.0), [hero])
	director.cutscene.focus(hero.position + Vector2(0.0, -120.0), SUPER_CAMERA_ZOOM)
	_super_banner_title.text = hero.entity_config.super_name().to_upper() + "!"
	_super_banner_hero.text = hero.entity_config.entity_name
	_super_banner.show()
	await get_tree().create_timer(SUPER_BANNER_SECONDS).timeout
	_super_banner.hide()
	await director.cutscene.release()
	director.is_playing = false
	_super_playing = false
	if not _finished and is_instance_valid(hero) and hero.is_active and not hero.is_dead:
		hero.state_machine.transition_to(hero.super_state)


## Big gold "NOVA BEAM!" with the hero's name under it, shown while a super
## is announced.
func _build_super_banner() -> void:
	_super_banner = VBoxContainer.new()
	_super_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_super_banner.offset_top = SUPER_BANNER_TOP
	_super_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_super_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_super_banner_title = _banner_label(84, SUPER_BAR_COLOR)
	_super_banner_hero = _banner_label(32, Color.WHITE)
	_super_banner.add_child(_super_banner_title)
	_super_banner.add_child(_super_banner_hero)
	_super_banner.hide()
	$HUD/Root.add_child(_super_banner)


func _banner_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", maxi(font_size / 6, 6))
	return label


# ----- fight events -----

func _on_entity_took_hit(combo_hits: int, is_punish: bool, entity: SkirmishEntity) -> void:
	# The combo belongs to the attacking side.
	var counter: ComboCounter = villain_combo_counter if entity.side == Skirmish.Side.A else hero_combo_counter
	if combo_hits >= 2:
		counter.show_hits(combo_hits)
	if is_punish:
		counter.show_punish()


func _on_entity_combo_ended(entity: SkirmishEntity) -> void:
	var counter: ComboCounter = villain_combo_counter if entity.side == Skirmish.Side.A else hero_combo_counter
	counter.end_combo()


## Time's up: the team with more of its health left wins. A tie goes to
## overtime, where the next hit decides it.
func _on_time_up() -> void:
	var a := health_for(Skirmish.Side.A).fraction()
	var b := health_for(Skirmish.Side.B).fraction()
	if is_equal_approx(a, b):
		_overtime = true
	else:
		_finish(Skirmish.Side.A if a > b else Skirmish.Side.B)


func _play_character_moment(entity: SkirmishEntity) -> void:
	if _finished or director.is_playing:
		return
	await director.cutscene.darken_screen(entity.position, [entity])
	director.cutscene.speak(entity, "I won't give up!")
	ScreenShake.shake_horizontal(8.0, 1)
	await director.cutscene.character_moment(entity)
	await director.cutscene.release()


func _finish(winner: Skirmish.Side) -> void:
	if _finished:
		return
	_finished = true
	# Short delay before running finish logic
	await get_tree().create_timer(OUTRO_SECONDS).timeout
	finished.emit(winner)
