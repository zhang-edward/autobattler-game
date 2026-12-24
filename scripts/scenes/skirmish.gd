class_name Skirmish
extends Node2D

## One round between two teams. Each team has its lead on the field for the
## whole round and up to three supports on the bench. All can be called in for their
## assist (see request_assist); only the first also reacts on their own (see
## try_reaction). Side A is the player's (left, the
## HERO entity type), side B the opponent's (right, VILLAIN). Each team
## shares one health bar and one super meter (see SuperMeter), and each
## fighter has their own poise bar (see PoiseBar); the round ends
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
# Delay between the deciding hit and `finished`, so the body can land and fade first
const OUTRO_SECONDS := 1.5
const BASE_PHYSICS_TICKS := 60
## The place in a lineup of the support whose reaction works (0 is the lead).
const REACTION_SLOT := 1
const SPEEDS: Array[float] = [1.0, 2.0, 4.0]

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
const REFRESH_COLOR := Color(0.4, 0.95, 1.0)
const HEAL_POPUP_OFFSET := Vector2(0.0, -200.0) * SkirmishEntity.BODY_SCALE

# Wall layout, authored at this resolution and scaled to the current viewport
const WALL_BASE_SIZE := Vector2(1920.0, 1080.0)
const SIDE_WALL_THICKNESS := 80.0 * SkirmishEntity.BODY_SCALE
const BOTTOM_WALL_CENTER_Y := 1000.0
const BOTTOM_WALL_HEIGHT := 136.375
# The top wall's lower edge sits on the horizon (see Background/Ground band
# fractions), and lower for bigger fighters, to keep their heads out of the
# health bars. A fighter is about 184 pixels tall at a scale of 1.
const TOP_WALL_CENTER_Y := 150.0
const TOP_WALL_HEIGHT := 320.0 + 2.0 * 184.0 * (SkirmishEntity.BODY_SCALE - 1.0)
const TOP_WALL_SIDE_INSET := 15.0
# TUNE: how far from a wall a fighter's position is kept when it's placed
# directly (reactions and assists), so their body doesn't poke past it.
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
## Whether the AI plays side A's supers too (side B's always are).
var ai_side_a := false
## Kept from fight to fight. The rest of the game always runs at 1x.
static var game_speed := 1.0
## The player has handed side A's assists and supers to the AI. Kept from fight to fight.
static var auto_play := false
var is_paused := false
## {round, wins_a, wins_b, to_win} for the HUD, or empty outside a match.
var round_info := {}
## The match's numbers from the rounds before this one (null outside a match).
var earlier_rounds: BoxScore

var hero_team: Array[SkirmishEntity] = []
var hero_bench: Array[SkirmishEntity] = []
var villain_team: Array[SkirmishEntity] = []
var villain_bench: Array[SkirmishEntity] = []
var active_hero: SkirmishEntity
var active_villain: SkirmishEntity
var _finished := false
var _time_left := 0.0
var _overtime := false
## Seconds until each hero's assist is ready again.
var _assist_cooldowns: Dictionary[SkirmishEntity, float] = {}
## Per hero: seconds until each of their reactions is ready again.
var _reaction_cooldowns: Dictionary[SkirmishEntity, Dictionary] = {}
## AI sides: seconds each ready benched hero waits before calling their assist.
var _ai_assist_waits: Dictionary[SkirmishEntity, float] = {}
## Each side's shared health.
var _team_health := {}
var _meters := {}
## Supers asked for (by the player's button), fired on the next physics tick.
var _super_requested := {Skirmish.Side.A: false, Skirmish.Side.B: false}
var _super_playing := false
## Sides whose supers the AI fires.
var _ai_sides: Array[Skirmish.Side] = [Skirmish.Side.B]
## A cutscene (super or character moment) is playing: no reactions,
## assists or supers.
var _cutscene_playing := false
var _super_banner: VBoxContainer
var _super_banner_title: Label
var _super_banner_hero: Label
var _hud: FightHud

@onready var cutscene: CutsceneManager = $CutsceneManager

@onready var _left_wall: StaticBody2D = $VWall
@onready var _right_wall: StaticBody2D = $VWall2
@onready var _bottom_wall: StaticBody2D = $HWall
@onready var _top_wall: StaticBody2D = $HWall2

@onready var hero_combo_counter: ComboCounter = %HeroComboCounter
@onready var villain_combo_counter: ComboCounter = %VillainComboCounter


## Call before adding the scene to the tree to fight with league heroes.
## Each lineup is lead first, then the bench. Without it (and without
## hero_configs), the scene makes random debug teams.
func configure(lineup_a: Array[Hero], lineup_b: Array[Hero], ai_side_a_ := false) -> void:
	var a := _configs_for(lineup_a, EntityConfig.EntityType.HERO)
	var b := _configs_for(lineup_b, EntityConfig.EntityType.VILLAIN)
	hero_configs = a.slice(0, 1)
	bench_configs = a.slice(1)
	villain_configs = b.slice(0, 1)
	villain_bench_configs = b.slice(1)
	ai_side_a = ai_side_a_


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
		_meters[side] = SuperMeter.new()
	_time_left = time_limit
	if ai_side_a or auto_play:
		_ai_sides.append(Skirmish.Side.A)
	_run_engine_at(game_speed)
	_build_hud()


func _exit_tree() -> void:
	get_tree().paused = false
	_run_engine_at(1.0)


## A physics tick stays 1/60 of a game second at every speed. Faster speeds run
## more ticks per drawn frame, so a fight plays out the same at 4x as at 1x.
static func _run_engine_at(speed: float) -> void:
	Engine.time_scale = speed
	Engine.physics_ticks_per_second = roundi(BASE_PHYSICS_TICKS * speed)
	Engine.max_physics_steps_per_frame = maxi(8, ceili(speed * 8.0))


func set_game_speed(speed: float) -> void:
	game_speed = speed
	set_paused(false)


func set_auto_play(value: bool) -> void:
	auto_play = value
	_ai_sides.erase(Skirmish.Side.A)
	if ai_side_a or auto_play:
		_ai_sides.append(Skirmish.Side.A)


func set_paused(paused: bool) -> void:
	is_paused = paused
	_run_engine_at(game_speed)
	# Cutscenes run while the tree is paused, so a time scale of 0 is what holds them
	if paused:
		Engine.time_scale = 0.0
	get_tree().paused = paused or cutscene.is_playing


func _physics_process(delta: float) -> void:
	Hitbox.resolve_pending()
	if not _finished and not _overtime:
		_time_left = maxf(_time_left - delta, 0.0)
		if _time_left == 0.0:
			_on_time_up()
	for e in all_entities():
		if is_instance_valid(e) and e.poise != null:
			e.poise.tick(delta)
	for hero in _assist_cooldowns:
		_assist_cooldowns[hero] = maxf(_assist_cooldowns[hero] - delta, 0.0)
	for hero in _reaction_cooldowns:
		var cooldowns: Dictionary = _reaction_cooldowns[hero]
		for reaction in cooldowns:
			cooldowns[reaction] = maxf(cooldowns[reaction] - delta, 0.0)
	_process_ai_assists(delta)

	_process_supers()


func _process(_delta: float) -> void:
	var sorted := $Battlefield.get_children()
	sorted.sort_custom(func(a, b): return a.position.y < b.position.y)
	for i in sorted.size():
		# A fighter's own layers run from -3 (HeroOutline) to 1.
		sorted[i].z_index = (i + 1) * 5


# Re-fits the four boundary walls to the current viewport so they stay on the screen edges
func nearest_side_wall_x(x: float) -> float:
	var left := _left_wall.global_position.x
	var right := _right_wall.global_position.x
	return left if absf(x - left) <= absf(x - right) else right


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


## `pos` moved inside arena_rect(). Assists place fighters directly rather
## than moving them, so the walls don't stop them.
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


## Whether `entity` fights from the bench.
func is_support(entity: SkirmishEntity) -> bool:
	return entity != active_for(entity.side)


func is_finished() -> bool:
	return _finished


func health_for(side: Skirmish.Side) -> TeamHealth:
	return _team_health.get(side)


## A blocked hit on `entity` drains their poise bar. If the bar was
## already empty, it breaks: `entity` is exhausted and can't block until it
## has refilled over their exhausted time. The break counts for `source`.
func absorb_block(entity: SkirmishEntity, amount: float, source: SkirmishEntity) -> void:
	if entity.poise == null:
		return
	add_meter(entity.side, amount / entity.poise.max_value * SuperMeter.PER_POISE_BAR_BLOCKED)
	if not entity.poise.absorb(amount):
		return
	entity.poise.break_for(entity.exhausted_seconds)
	entity.guard_broken = true
	source.entity_config.poise_breaks += 1


## `entity`'s numbers for the match so far, this round included.
func match_line(entity: SkirmishEntity) -> BoxScore.Line:
	var total := BoxScore.Line.new()
	total.hero = entity.entity_config.hero
	if earlier_rounds != null:
		for line in earlier_rounds.lines:
			if line.hero == total.hero:
				total.damage_dealt = line.damage_dealt
				total.damage_taken = line.damage_taken
				total.poise_breaks = line.poise_breaks
	total.add_round(entity.entity_config)
	return total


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
	if is_support(hero):
		hero.entity_config.assist_utility += healed
	if healed > 0:
		EffectManager.spawn_popup(hero.global_position + Vector2(0.0, hero.z) + HEAL_POPUP_OFFSET, "+%d" % healed, HEAL_COLOR)


func _total_health(team: Array[SkirmishEntity]) -> int:
	var total := 0
	for e in team:
		total += e.entity_config.get_max_health()
	return total


# ----- reactions and assists -----

func show_refresh(lead: SkirmishEntity) -> void:
	EffectManager.spawn_popup(lead.global_position + Vector2(0.0, lead.z) + HEAL_POPUP_OFFSET, "REFRESH", REFRESH_COLOR)


# TUNE: the AI calls a ready assist after a random wait in this range.
const AI_ASSIST_WAIT := Vector2(5.0, 15.0)


## How ready `entity`'s `reaction` is: 0 just after it fired, 1 once its
## cooldown has passed.
func reaction_charge(entity: SkirmishEntity, reaction: ReactionAbility) -> float:
	var cooldown := entity.entity_config.reaction_cooldown() if reaction != null else 0.0
	if cooldown <= 0.0:
		return 1.0
	var left: float = _reaction_cooldowns.get(entity, {}).get(reaction, 0.0)
	return 1.0 - clampf(left / cooldown, 0.0, 1.0)


## Called when `trigger` happens to `ally`, the fighter on the field.
## `target` is the attacker, who a reaction would hit. If the support in
## REACTION_SLOT has a ready reaction to it, they dash in (ReactionState) and this returns
## true. The caller then cancels the hit (except a wall slam, which has already happened). A
## projectile is reflected here. `stopped` is the damage the hit would have
## done, and `combo` how many hits in a row `ally` had already taken.
func try_reaction(ally: SkirmishEntity, trigger: ReactionAbility.Trigger, target: SkirmishEntity,
		stopped := 0.0, combo := 0, projectile: Projectile = null) -> bool:
	if _finished or _cutscene_playing or ally != active_for(ally.side):
		return false
	# Hits from a benched hero (a reaction or an assist) set nothing off.
	if is_instance_valid(target) and target.is_helping:
		return false
	var team := team_for(ally.side)
	if team.size() <= REACTION_SLOT:
		return false
	var e := team[REACTION_SLOT]
	if not is_instance_valid(e) or e.is_dead or e.is_active:
		return false
	var reaction := _ready_reaction(e, trigger)
	if reaction == null:
		return false
	if trigger == ReactionAbility.Trigger.COMBO and combo + 1 < reaction.combo_hits:
		return false
	if not _reaction_cooldowns.has(e):
		_reaction_cooldowns[e] = {}
	_reaction_cooldowns[e][reaction] = e.entity_config.reaction_cooldown()
	e.entity_config.add_mastery(Mastery.REACTION, Mastery.REACTION_POINTS)
	e.entity_config.credit_reaction(stopped, combo)
	var threat_x := ally.position.x + ally.facing()
	if projectile != null:
		threat_x = projectile.position.x
	elif is_instance_valid(target):
		threat_x = target.position.x
	if projectile != null:
		projectile.reflect(ally, e.entity_config)
	e.set_active(true)
	e.state_machine.transition_to(e.reaction_state, {
		"reaction": reaction, "ally": ally, "target": target, "toward": signf(threat_x - ally.position.x)})
	return true


## `entity`'s reaction to `trigger`, if it has one that's ready.
func _ready_reaction(entity: SkirmishEntity, trigger: ReactionAbility.Trigger) -> ReactionAbility:
	var reaction := entity.entity_config.reaction
	if reaction != null and reaction.trigger == trigger and reaction_charge(entity, reaction) >= 1.0:
		return reaction
	return null


## How ready `entity`'s assist is: 0 just after it was called, 1 once its
## cooldown (Ability.cooldown) has passed.
func assist_charge(entity: SkirmishEntity) -> float:
	var assist := entity.entity_config.assist_move
	var cooldown := entity.entity_config.cooldown_of(assist) if assist != null else 0.0
	if cooldown <= 0.0:
		return 1.0
	return 1.0 - clampf(_assist_cooldowns.get(entity, 0.0) / cooldown, 0.0, 1.0)


## Whether `entity` can be called in for their assist: they're on `side`'s
## bench with an assist move and it's ready, and the opponent is on the field.
func can_assist(side: Skirmish.Side, entity: SkirmishEntity) -> bool:
	if _finished or _cutscene_playing or not is_instance_valid(entity) or entity.is_dead or entity.is_active:
		return false
	if not team_for(side).has(entity) or entity.entity_config.assist_move == null or assist_charge(entity) < 1.0:
		return false
	var foe := active_for(other_side(side))
	return foe != null and is_instance_valid(foe) and not foe.is_dead and foe.is_active


## The player (or the AI) calls `entity` in from the bench for their assist.
func request_assist(side: Skirmish.Side, entity: SkirmishEntity) -> void:
	if not can_assist(side, entity):
		return
	_assist_cooldowns[entity] = entity.entity_config.cooldown_of(entity.entity_config.assist_move)
	entity.entity_config.assisted = true
	entity.entity_config.add_mastery(Mastery.ASSIST, Mastery.ASSIST_POINTS)
	# A boost (heal, refresh, damage, speed, invulnerability) works from the
	# bench: only attack assists come onto the field.
	if entity.entity_config.assist_move is BoostAssist:
		entity.assist_state.apply_boost(entity.entity_config.assist_move as BoostAssist)
		return
	entity.set_active(true)
	entity.state_machine.transition_to(entity.assist_state, {"target": active_for(other_side(side))})


## AI sides call each benched hero's assist a random while after it's ready.
## A heal or a refresh waits until it's needed (BoostAssist.is_useful).
func _process_ai_assists(delta: float) -> void:
	for side: Skirmish.Side in _ai_sides:
		for e in team_for(side):
			if e == active_for(side) or not can_assist(side, e):
				continue
			if not _ai_assist_waits.has(e):
				_ai_assist_waits[e] = randf_range(AI_ASSIST_WAIT.x, AI_ASSIST_WAIT.y)
			_ai_assist_waits[e] -= delta
			var boost := e.entity_config.assist_move as BoostAssist
			if _ai_assist_waits[e] <= 0.0 and (boost == null or boost.is_useful(health_for(side), active_for(side).moves_on_cooldown())):
				_ai_assist_waits.erase(e)
				request_assist(side, e)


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


## Whether `side` can fire its super right now: the meter is full and
## nothing else is playing, and the hero on the field isn't kneeling from a
## broken guard. Otherwise it doesn't matter what they're doing: the super interrupts it,
## even being hit or knocked down.
func can_super(side: Skirmish.Side) -> bool:
	if _finished or _super_playing or _cutscene_playing or not meter_for(side).is_full():
		return false
	var hero := active_for(side)
	return hero != null and is_instance_valid(hero) and hero.is_active and not hero.is_dead \
		and hero.state_machine.state != hero.super_state and not hero.is_kneeling()


## The player asks for a super. It fires on the next physics tick.
func request_super(side: Skirmish.Side) -> void:
	if can_super(side):
		_super_requested[side] = true


func _process_supers() -> void:
	if _meters.is_empty():
		return
	for side: Skirmish.Side in [Skirmish.Side.A, Skirmish.Side.B]:
		var wants: bool = _super_requested[side] \
			or (_ai_sides.has(side) and _ai_wants_super(side))
		_super_requested[side] = false
		if wants and can_super(side):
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
	_cutscene_playing = true
	hero.stand_ready()
	await cutscene.darken_screen(hero.position + Vector2(0.0, -130.0) * SkirmishEntity.BODY_SCALE, [hero])
	cutscene.focus(hero.position + Vector2(0.0, -120.0) * SkirmishEntity.BODY_SCALE, SUPER_CAMERA_ZOOM)
	_super_banner_title.text = hero.entity_config.super_name().to_upper() + "!"
	_super_banner_hero.text = hero.entity_config.entity_name
	_super_banner.show()
	await get_tree().create_timer(SUPER_BANNER_SECONDS, true, true).timeout
	_super_banner.hide()
	await cutscene.release()
	_cutscene_playing = false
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
	if _finished or _cutscene_playing:
		return
	await cutscene.darken_screen(entity.position, [entity])
	cutscene.speak(entity, "I won't give up!")
	ScreenShake.shake_horizontal(8.0, 1)
	await cutscene.character_moment(entity)
	await cutscene.release()


func _finish(winner: Skirmish.Side) -> void:
	if _finished:
		return
	_finished = true
	var health := health_for(winner)
	if health != null and health.is_full() and active_for(winner) != null:
		active_for(winner).entity_config.flawless = true
	# Short delay before running finish logic
	await get_tree().create_timer(OUTRO_SECONDS, true, true).timeout
	finished.emit(winner)
