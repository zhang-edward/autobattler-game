extends Node2D

## Debug tool: step through a move frame by frame, see its hitboxes and frame
## data, edit its fields and save them back to its .tres file.
## The timeline is worked out from the move's data, so it can scrub backward.
## Play live runs the real move on a real fighter against an idle dummy.

const ABILITIES_PATH := "res://abilities/"
const PASSIVES_PATH := "res://passives/"
const ENTITY_SCENE := preload("res://prefabs/skirmish_entity.tscn")
const PROJECTILE_SCENE := preload("res://prefabs/projectile.tscn")
const FPS := 60.0
const HERO_START := Vector2(560, 640)
const AERIAL_HEIGHT := -200.0
const SPEEDS: Array[float] = [1.0, 0.5, 0.25, 0.1]

const STARTUP_COLOR := Color(0.35, 0.75, 0.4)
const ACTIVE_COLOR := Color(0.9, 0.3, 0.3)
const RECOVERY_COLOR := Color(0.35, 0.55, 0.9)
const HITBOX_COLOR := Color(1.0, 0.2, 0.2)
const HURTBOX_COLOR := Color(0.3, 0.6, 1.0)
const RANGE_COLOR := Color(1.0, 0.85, 0.2)
const PATH_COLOR := Color(0.4, 0.9, 1.0)
const CANCEL_COLOR := Color(0.75, 0.45, 0.95)

@onready var _world: Node2D = $World
@onready var _overlay: Node2D = $Overlay
@onready var _move_list: ItemList = %MoveList
@onready var _passive: OptionButton = %Passive
@onready var _distance: SpinBox = %Distance
@onready var _height: SpinBox = %Height
@onready var _move_title: Label = %MoveTitle
@onready var _fields: VBoxContainer = %Fields
@onready var _save: Button = %Save
@onready var _revert: Button = %Revert
@onready var _save_status: Label = %SaveStatus
@onready var _back: Button = %Back
@onready var _play: Button = %Play
@onready var _forward: Button = %Forward
@onready var _speed: OptionButton = %Speed
@onready var _play_live: Button = %PlayLive
@onready var _frame_label: Label = %FrameLabel
@onready var _timeline: Control = %Timeline
@onready var _frame_data: Label = %FrameData

var _abilities: Array[Ability] = []
var _passives: Array[Passive] = []
var _ability: Ability
var _dirty := {}
var _hero: SkirmishEntity
var _dummy: SkirmishEntity
var _time := 0.0
var _playing := false
var _live := false

# Worked out from the move's data by _build_timeline
var _startup_end := 0.0
var _active_end := 0.0
var _total := 0.0
## {start, end, anim, from, to, speed}: which part of which animation plays when
var _sections: Array[Dictionary] = []
## {start, end, config}
var _hitboxes: Array[Dictionary] = []
var _hit_times: Array[float] = []
var _releases: Array[float] = []
## [time, Vector2]: phase and step velocities, applied like AbilityState._apply_velocity
var _impulses: Array = []
## [time, friction]
var _frictions: Array = []
var _xs := PackedFloat32Array()
var _zs := PackedFloat32Array()
## Projectile hitbox centers each frame after release, relative to where it spawns
var _projectile_path := PackedVector2Array()
var _note := ""

func _ready() -> void:
	for file_name in ResourceLoader.list_directory(ABILITIES_PATH):
		if not file_name.ends_with(".tres"):
			continue
		var ability := load(ABILITIES_PATH + file_name) as Ability
		if ability != null:
			_abilities.append(ability)
	_abilities.sort_custom(func(a: Ability, b: Ability): return a.ability_name < b.ability_name)
	for ability in _abilities:
		_move_list.add_item("%s  (%s)" % [ability.ability_name, ability.resource_path.get_file()])

	_passive.add_item("None")
	for file_name in ResourceLoader.list_directory(PASSIVES_PATH):
		if not file_name.ends_with(".tres"):
			continue
		var passive := load(PASSIVES_PATH + file_name) as Passive
		_passives.append(passive)
		_passive.add_item(passive.passive_name)
		_passive.set_item_tooltip(_passive.item_count - 1, passive.get_description())

	for speed in SPEEDS:
		_speed.add_item("%sx" % speed)

	_move_list.item_selected.connect(_select)
	_passive.item_selected.connect(_reset_fighters.unbind(1))
	_distance.value_changed.connect(_reset_fighters.unbind(1))
	_height.value_changed.connect(_reset_fighters.unbind(1))
	_save.pressed.connect(_on_save)
	_revert.pressed.connect(_on_revert)
	_back.pressed.connect(_step.bind(-1))
	_forward.pressed.connect(_step.bind(1))
	_play.pressed.connect(_on_play)
	_speed.item_selected.connect(_on_speed_selected.unbind(1))
	_play_live.pressed.connect(_on_play_live)
	_timeline.draw.connect(_draw_timeline)
	_timeline.gui_input.connect(_on_timeline_input)
	_overlay.draw.connect(_draw_overlay)

	if not _abilities.is_empty():
		_move_list.select(0)
		_select(0)

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _process(delta: float) -> void:
	if _live:
		# delta is already slowed by Engine.time_scale
		_time = minf(_time + delta, _total)
		_refresh_frame_label()
		_timeline.queue_redraw()
		_overlay.queue_redraw()
		return
	if not _playing:
		return
	_time += delta * SPEEDS[_speed.selected]
	if _time > _total:
		_time = 0.0
	_pose()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	match (event as InputEventKey).keycode:
		KEY_LEFT:
			_step(-1)
		KEY_RIGHT:
			_step(1)
		KEY_SPACE:
			_on_play()

# ----- Move selection -----

func _select(index: int) -> void:
	_ability = _abilities[index]
	_move_title.text = _ability.ability_name
	_height.set_value_no_signal(AERIAL_HEIGHT if _ability.user_state == Ability.UserState.AERIAL else 0.0)
	_distance.set_value_no_signal(roundf((_ability.min_range + _ability.ability_range) * 0.5))
	_time = 0.0
	_set_playing(false)
	_rebuild_fields()
	_refresh_save_status()
	_reset_fighters()

## Respawns both fighters in preview mode and redraws everything
func _reset_fighters() -> void:
	_live = false
	Engine.time_scale = 1.0
	_spawn_fighters(false)
	_build_timeline()
	_time = minf(_time, _total)
	_frame_data.text = _frame_data_text()
	_pose()

func _on_move_edited() -> void:
	_dirty[_ability] = true
	_refresh_save_status()
	_reset_fighters()

# ----- Fighters -----

func _spawn_fighters(active: bool) -> void:
	for child in _world.get_children():
		_world.remove_child(child)
		child.queue_free()
	var loadout := FighterLoadout.new()
	loadout.abilities.assign([_ability])
	loadout.passive = _passives[_passive.selected - 1] if _passive.selected > 0 else null
	_hero = _spawn_fighter(loadout, EntityConfig.EntityType.HERO, "Hero", HERO_START, active)
	_dummy = _spawn_fighter(FighterLoadout.new(), EntityConfig.EntityType.VILLAIN, "Dummy", HERO_START + Vector2(_distance.value, 0.0), active)
	_dummy.rig_wrapper.scale.x = -1.0

func _spawn_fighter(loadout: FighterLoadout, entity_type: EntityConfig.EntityType, fighter_name: String, pos: Vector2, active: bool) -> SkirmishEntity:
	var entity := ENTITY_SCENE.instantiate() as SkirmishEntity
	entity.name = fighter_name
	_world.add_child(entity)
	entity.configure_from_entity_config(loadout.to_entity_config(entity_type, fighter_name))
	entity.position = pos
	entity.z = _height.value
	entity.rig_wrapper.position.y = entity.z
	if not active:
		# Frozen: the editor poses it by hand
		entity.set_active(false)
		entity.visible = true
		return entity
	# A brain that never asks for anything, so neither fighter acts on its own
	var idle := Brain.new()
	entity.brain.queue_free()
	entity.add_child(idle)
	entity.brain = idle
	entity.set_active(true)
	return entity

func _on_play_live() -> void:
	_set_playing(false)
	_spawn_fighters(true)
	_live = true
	_time = 0.0
	Engine.time_scale = SPEEDS[_speed.selected]
	var state: AbilityState = _hero.ability_to_state.get(_ability)
	if state != null:
		_hero.state_machine.transition_to(state, {"target": _dummy})

func _end_live() -> void:
	if _live:
		_reset_fighters()

# ----- Timeline -----

func _build_timeline() -> void:
	_sections.clear()
	_hitboxes.clear()
	_hit_times.clear()
	_releases.clear()
	_impulses.clear()
	_frictions.clear()
	_projectile_path.clear()
	_note = ""

	var first_anim := _ability.anim
	var multi_hit := _ability as MultiHitAbility
	if multi_hit != null and not multi_hit.steps.is_empty():
		first_anim = multi_hit.steps[0].anim
	var last_anim := first_anim

	var t := 0.0
	if _ability.startup.duration > 0.0:
		_add_timed_section(t, _ability.startup.duration, first_anim, &"", &"active")
		_impulses.append([t, _ability.startup.velocity])
		_frictions.append([t, _ability.startup.friction])
		t += _ability.startup.duration
	_startup_end = t

	if _ability is MeleeAbility:
		var melee := _ability as MeleeAbility
		var active := melee.hitbox.lifetime if melee.hitbox != null else 0.0
		_add_section(t, active, melee.anim, _marker_time(melee.anim, &"active", 0.0), _marker_time(melee.anim, &"recovery", _anim_length(melee.anim)), 1.0)
		_impulses.append([t, melee.velocity])
		_frictions.append([t, melee.friction])
		if melee.hitbox != null:
			_hitboxes.append({start = t, end = t + active, config = melee.hitbox})
			_hit_times.append(t)
		t += active
	elif multi_hit != null:
		_frictions.append([t, 0.0])
		for i in multi_hit.steps.size():
			var step := multi_hit.steps[i]
			# The first step's windup played during startup
			var active_at := _marker_time(step.anim, &"active", 0.0)
			var start_time := active_at if i == 0 else 0.0
			var end_time := _marker_time(step.anim, &"recovery", _anim_length(step.anim))
			_add_section(t, end_time - start_time, step.anim, start_time, end_time, 1.0)
			var hit_at := t + active_at - start_time
			_hit_times.append(hit_at)
			_impulses.append([hit_at, step.velocity])
			if step.hitbox != null:
				_hitboxes.append({start = hit_at, end = hit_at + step.hitbox.lifetime, config = step.hitbox})
			t += end_time - start_time
			last_anim = step.anim
	elif _ability is ProjectileAbility:
		var shooter := _ability as ProjectileAbility
		var active := maxf(shooter.active_duration, shooter.burst_interval * (shooter.count - 1))
		_add_section(t, active, shooter.anim, _marker_time(shooter.anim, &"active", 0.0), _marker_time(shooter.anim, &"recovery", _anim_length(shooter.anim)), 1.0)
		_impulses.append([t, shooter.velocity])
		_frictions.append([t, shooter.friction])
		for k in shooter.count:
			_releases.append(t + k * shooter.burst_interval)
		t += active
	else:
		_note = "The active part of this move isn't previewed yet. Use Play live to see it."
	_active_end = t

	if _ability.recovery.duration > 0.0:
		_add_timed_section(t, _ability.recovery.duration, last_anim, &"recovery", &"")
		_impulses.append([t, _ability.recovery.velocity])
		_frictions.append([t, _ability.recovery.friction])
		t += _ability.recovery.duration
	_total = maxf(t, 1.0 / FPS)

	_simulate_movement()
	if _ability is ProjectileAbility:
		_build_projectile_path()

## Startup and recovery stretch their part of the animation to fit the phase
func _add_timed_section(start: float, duration: float, anim: String, from_marker: StringName, to_marker: StringName) -> void:
	var from := _marker_time(anim, from_marker, 0.0)
	var to := _marker_time(anim, to_marker, _anim_length(anim))
	_add_section(start, duration, anim, from, to, (to - from) / duration)

func _add_section(start: float, duration: float, anim: String, from: float, to: float, speed: float) -> void:
	if duration <= 0.0:
		return
	_sections.append({start = start, end = start + duration, anim = anim if _animation(anim) != null else "", from = from, to = to, speed = speed})

func _animation(anim: String) -> Animation:
	var player := _hero.rig.anim_player
	return player.get_animation(anim) if not anim.is_empty() and player.has_animation(anim) else null

func _anim_length(anim: String) -> float:
	var animation := _animation(anim)
	return animation.length if animation != null else 0.0

func _marker_time(anim: String, marker: StringName, fallback: float) -> float:
	var animation := _animation(anim)
	if animation == null or marker.is_empty() or not animation.has_marker(marker):
		return fallback
	return animation.get_marker_time(marker)

## Same order as the fighter: velocities kick in at their phase, friction each frame, gravity while airborne
func _simulate_movement() -> void:
	_xs.clear()
	_zs.clear()
	var x := 0.0
	var z := _height.value
	var vx := 0.0
	var vz := 0.0
	var impulses := _impulses.duplicate()
	for f in _frames(_total) + 1:
		var t := f / FPS
		while not impulses.is_empty() and impulses[0][0] <= t + 0.0001:
			var v: Vector2 = impulses.pop_front()[1]
			if v.x != 0.0:
				vx = v.x
			if v.y != 0.0:
				vz = v.y
		_xs.append(x)
		_zs.append(z)
		vx *= 1.0 - _friction_at(t)
		if z < 0.0 or vz != 0.0:
			z += vz / FPS
			vz += SkirmishEntity.GRAVITY / FPS
			if z >= 0.0 and vz > 0.0:
				z = 0.0
				vz = 0.0
		x += vx / FPS

func _friction_at(t: float) -> float:
	var friction := 0.0
	for entry in _frictions:
		if entry[0] <= t + 0.0001:
			friction = entry[1]
	return friction

## Runs the projectile's motion on a projectile that never enters the scene, so nothing can hit
func _build_projectile_path() -> void:
	var config := (_ability as ProjectileAbility).projectile
	if config == null:
		return
	var projectile := PROJECTILE_SCENE.instantiate() as Projectile
	projectile.config = config
	projectile.source = _hero
	projectile.direction = 1.0
	projectile.position = _projectile_spawn(_releases[0] if not _releases.is_empty() else 0.0)
	var start := projectile.position
	projectile.motion = config.motion.duplicate() if config.motion != null else StraightMotion.new()
	projectile.motion.start(projectile)
	for f in ceili(config.lifespan * FPS):
		_projectile_path.append(projectile.position - start + Vector2(0.0, config.height + projectile.z))
		projectile.motion.step(projectile, 1.0 / FPS)
		if projectile.is_queued_for_deletion():
			return
	projectile.free()

func _projectile_spawn(time: float) -> Vector2:
	var shooter := _ability as ProjectileAbility
	if shooter.spawn_point == ProjectileAbility.SpawnPoint.TARGET:
		return _dummy.position
	return HERO_START + Vector2(_xs[_frame_of(time)] + ProjectileState.SPAWN_OFFSET_X, 0.0)

func _frame_of(time: float) -> int:
	return clampi(floori(time * FPS + 0.0001), 0, _frames(_total))

func _frames(seconds: float) -> int:
	return roundi(seconds * FPS)

# ----- Scrubbing -----

func _set_playing(value: bool) -> void:
	_playing = value
	_play.text = "Pause" if value else "Play"

func _on_play() -> void:
	_end_live()
	if _time >= _total:
		_time = 0.0
	_set_playing(not _playing)

func _step(frames: int) -> void:
	_end_live()
	_set_playing(false)
	_time = clampf((_frame_of(_time) + frames) / FPS, 0.0, _frames(_total) / FPS)
	_pose()

func _seek(time: float) -> void:
	_end_live()
	_set_playing(false)
	_time = clampf(floorf(time * FPS) / FPS, 0.0, _total)
	_pose()

func _on_speed_selected() -> void:
	if _live:
		Engine.time_scale = SPEEDS[_speed.selected]

func _on_timeline_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_seek(button.position.x / _timeline.size.x * _total)
		return
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_seek(motion.position.x / _timeline.size.x * _total)

## Puts the frozen fighter in its pose and place for the current frame
func _pose() -> void:
	var f := _frame_of(_time)
	_hero.position = HERO_START + Vector2(_xs[f], 0.0)
	_hero.z = _zs[f]
	_hero.rig_wrapper.position.y = _hero.z
	var section: Dictionary = {}
	for s in _sections:
		if s.start <= _time + 0.0001:
			section = s
	if not section.is_empty() and not section.anim.is_empty():
		var player := _hero.rig.anim_player
		if player.assigned_animation != section.anim:
			player.play(section.anim)
			player.pause()
		player.seek(minf(section.from + (_time - section.start) * section.speed, section.to), true)
	_refresh_frame_label()
	_timeline.queue_redraw()
	_overlay.queue_redraw()

func _refresh_frame_label() -> void:
	var phase := "Startup" if _time < _startup_end else "Active" if _time < _active_end else "Recovery"
	_frame_label.text = "Frame %d / %d  ·  %s%s" % [_frame_of(_time) + 1, _frames(_total), phase, "  ·  live" if _live else ""]

func _frame_data_text() -> String:
	var lines: Array[String] = []
	lines.append("Startup %d  ·  Active %d  ·  Recovery %d  ·  Total %d frames" % [_frames(_startup_end), _frames(_active_end - _startup_end), _frames(_total - _active_end), _frames(_total)])
	if not _hitboxes.is_empty():
		var windows: Array[String] = []
		for hitbox in _hitboxes:
			windows.append("%d–%d" % [_frames(hitbox.start) + 1, maxi(_frames(hitbox.end), _frames(hitbox.start) + 1)])
		lines.append("Hitbox live on frames %s" % ", ".join(windows))
	if not _releases.is_empty():
		var frames: Array[String] = []
		for release in _releases:
			frames.append(str(_frames(release) + 1))
		lines.append("Projectile released on frame %s" % ", ".join(frames))
	var hitstops: Array[String] = []
	for hit in _hits():
		hitstops.append(str(_frames(hit.hitstop)))
	if not hitstops.is_empty():
		lines.append("Hitstop %s frames" % ", ".join(hitstops))
	if _ability.roles.has(Ability.Role.FINISHER):
		lines.append("Cancel window: none (Finisher)")
	elif _total > _active_end:
		var condition := "always" if _ability is ProjectileAbility else "after a hit"
		lines.append("Cancel window: frames %d–%d, %s, into Combo or Finisher moves" % [_frames(_active_end) + 1, _frames(_total), condition])
	lines.append("Cooldown %.2fs  ·  Range %d–%d" % [_ability.cooldown, _ability.min_range, _ability.ability_range])
	if not _note.is_empty():
		lines.append(_note)
	return "\n".join(lines)

func _hits() -> Array[HitConfig]:
	var hits: Array[HitConfig] = []
	if _ability is MultiHitAbility:
		for step in (_ability as MultiHitAbility).steps:
			if step.hitbox != null and step.hitbox.hit != null:
				hits.append(step.hitbox.hit)
	elif _ability is MeleeAbility or _ability is ProjectileAbility:
		var hit := _ability.get_hit()
		if hit != null:
			hits.append(hit)
	return hits

# ----- Drawing -----

func _draw_timeline() -> void:
	if _ability == null:
		return
	var w := _timeline.size.x
	var px := w / _total
	var font := ThemeDB.fallback_font
	_timeline_bar(0.0, _startup_end, 0.0, 26.0, STARTUP_COLOR, "Startup %d" % _frames(_startup_end), px, font)
	_timeline_bar(_startup_end, _active_end, 0.0, 26.0, ACTIVE_COLOR, "Active %d" % _frames(_active_end - _startup_end), px, font)
	_timeline_bar(_active_end, _total, 0.0, 26.0, RECOVERY_COLOR, "Recovery %d" % _frames(_total - _active_end), px, font)
	for hitbox in _hitboxes:
		_timeline_bar(hitbox.start, maxf(hitbox.end, hitbox.start + 1.0 / FPS), 30.0, 10.0, HITBOX_COLOR, "", px, font)
	for release in _releases:
		_timeline.draw_rect(Rect2(release * px, 30.0, maxf(px / FPS, 2.0), 10.0), PATH_COLOR)
	if not _ability.roles.has(Ability.Role.FINISHER) and _total > _active_end:
		_timeline_bar(_active_end, _total, 44.0, 6.0, CANCEL_COLOR, "", px, font)
	var frame_px := px / FPS
	if frame_px >= 3.0:
		for f in _frames(_total) + 1:
			var tall := f % 10 == 0
			_timeline.draw_line(Vector2(f * frame_px, 54.0), Vector2(f * frame_px, 62.0 if tall else 58.0), Color(1, 1, 1, 0.5 if tall else 0.2))
	var x := _time * px
	_timeline.draw_line(Vector2(x, 0.0), Vector2(x, _timeline.size.y), Color.WHITE, 2.0)

func _timeline_bar(start: float, end: float, y: float, height: float, color: Color, text: String, px: float, font: Font) -> void:
	if end <= start:
		return
	var rect := Rect2(start * px, y, (end - start) * px, height)
	_timeline.draw_rect(rect, color)
	if not text.is_empty() and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 8.0 < rect.size.x:
		_timeline.draw_string(font, rect.position + Vector2(4.0, 18.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.BLACK)

func _draw_overlay() -> void:
	if _hero == null:
		return
	_overlay.draw_line(Vector2(0.0, HERO_START.y), Vector2(1920.0, HERO_START.y), Color(1, 1, 1, 0.15), 2.0)
	var band := _ability.get_range_band()
	var hero_x := _hero.position.x
	_overlay.draw_rect(Rect2(hero_x + band.x, HERO_START.y - 4.0, band.y - band.x, 8.0), Color(RANGE_COLOR, 0.5))
	for fighter in [_hero, _dummy]:
		_draw_shape(fighter.hurtbox.collision_shape, HURTBOX_COLOR)
	if _live:
		_draw_live_boxes()
		return
	for hitbox in _hitboxes:
		if hitbox.start <= _time + 0.0001 and _time < hitbox.end:
			var config: HitboxConfig = hitbox.config
			var center := _hero.rig_wrapper.global_transform * config.offset
			_draw_box(Rect2(center - config.size * 0.5, config.size), HITBOX_COLOR)
	_draw_projectiles()

## The real hitboxes and projectiles while the move runs live
func _draw_live_boxes() -> void:
	for child in _hero.rig_wrapper.get_children():
		if child is Hitbox:
			_draw_shape(child.get_node("CollisionShape2D"), HITBOX_COLOR)
	for child in _world.get_children():
		if child is Projectile:
			_draw_shape(child.get_node("CollisionShape2D"), HITBOX_COLOR)

func _draw_projectiles() -> void:
	if _projectile_path.is_empty():
		return
	var config := (_ability as ProjectileAbility).projectile
	var first_spawn := _projectile_spawn(_releases[0])
	if _projectile_path.size() > 1:
		var points := PackedVector2Array()
		for point in _projectile_path:
			points.append(first_spawn + point)
		_overlay.draw_polyline(points, Color(PATH_COLOR, 0.5), 2.0)
	for release in _releases:
		var f := floori((_time - release) * FPS + 0.0001)
		if _time + 0.0001 < release or f >= _projectile_path.size():
			continue
		var center := _projectile_spawn(release) + _projectile_path[f]
		var color := Color(PATH_COLOR, 0.4) if _time - release < config.delay else HITBOX_COLOR
		_draw_box(Rect2(center - config.size * 0.5, config.size), color)

func _draw_shape(shape_node: CollisionShape2D, color: Color) -> void:
	if shape_node == null or shape_node.shape == null:
		return
	var rect := shape_node.shape.get_rect()
	var xform := shape_node.global_transform
	_draw_box(Rect2(xform * rect.position, Vector2.ZERO).expand(xform * rect.end), color)

func _draw_box(rect: Rect2, color: Color) -> void:
	_overlay.draw_rect(rect, Color(color, 0.25))
	_overlay.draw_rect(rect, color, false, 2.0)

# ----- Field editor -----

func _rebuild_fields() -> void:
	for child in _fields.get_children():
		_fields.remove_child(child)
		child.queue_free()
	_add_fields(_ability, _fields)

func _add_fields(resource: Resource, box: VBoxContainer) -> void:
	for prop in resource.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and prop.usage & PROPERTY_USAGE_EDITOR:
			_add_field(resource, prop, box)

func _add_field(resource: Resource, prop: Dictionary, box: VBoxContainer) -> void:
	var prop_name: String = prop.name
	var value = resource.get(prop_name)
	match prop.type:
		TYPE_OBJECT:
			if _is_editable(value):
				box.add_child(_section(prop_name, value))
			else:
				box.add_child(_row(prop_name, _resource_label(value)))
		TYPE_ARRAY:
			var enum_prefix := "%d/%d:" % [TYPE_INT, PROPERTY_HINT_ENUM]
			if (prop.hint_string as String).begins_with(enum_prefix):
				box.add_child(_row(prop_name, _enum_flags(resource, prop_name, (prop.hint_string as String).trim_prefix(enum_prefix))))
				return
			var items: Array = value
			if items.is_empty():
				box.add_child(_row(prop_name, _resource_label(null)))
			for i in items.size():
				if _is_editable(items[i]):
					box.add_child(_section("%s %d" % [prop_name, i + 1], items[i]))
				else:
					box.add_child(_row("%s %d" % [prop_name, i + 1], _resource_label(items[i])))
		TYPE_BOOL:
			var check := CheckBox.new()
			check.button_pressed = value
			check.toggled.connect(_set_field.bind(resource, prop_name))
			box.add_child(_row(prop_name, check))
		TYPE_INT:
			if prop.hint == PROPERTY_HINT_ENUM:
				box.add_child(_row(prop_name, _enum_picker(resource, prop_name, prop.hint_string, value)))
			else:
				var spin := _spin_box(value, 1.0)
				spin.value_changed.connect(func(v: float): _set_field(roundi(v), resource, prop_name))
				box.add_child(_row(prop_name, spin))
		TYPE_FLOAT:
			var spin := _spin_box(value, 0.001)
			spin.value_changed.connect(_set_field.bind(resource, prop_name))
			box.add_child(_row(prop_name, spin))
		TYPE_STRING:
			var edit := LineEdit.new()
			edit.text = value
			edit.text_submitted.connect(_set_field.bind(resource, prop_name))
			edit.focus_exited.connect(func():
				if edit.text != resource.get(prop_name):
					_set_field(edit.text, resource, prop_name))
			box.add_child(_row(prop_name, edit))
		TYPE_VECTOR2:
			var pair := HBoxContainer.new()
			var x_spin := _spin_box(value.x, 0.1)
			var y_spin := _spin_box(value.y, 0.1)
			x_spin.value_changed.connect(func(v: float): _set_field(Vector2(v, resource.get(prop_name).y), resource, prop_name))
			y_spin.value_changed.connect(func(v: float): _set_field(Vector2(resource.get(prop_name).x, v), resource, prop_name))
			pair.add_child(x_spin)
			pair.add_child(y_spin)
			box.add_child(_row(prop_name, pair))
		TYPE_COLOR:
			var picker := ColorPickerButton.new()
			picker.color = value
			picker.custom_minimum_size = Vector2(60.0, 0.0)
			picker.color_changed.connect(_set_field.bind(resource, prop_name))
			box.add_child(_row(prop_name, picker))
		_:
			box.add_child(_row(prop_name, _plain_label(str(value))))

func _set_field(value: Variant, resource: Resource, prop_name: String) -> void:
	resource.set(prop_name, value)
	_on_move_edited()

## Resources saved inside the move's file. Shared files like statuses and state scenes stay read-only here.
func _is_editable(value: Variant) -> bool:
	var resource := value as Resource
	if resource == null or resource.get_script() == null:
		return false
	return resource.resource_path.is_empty() or resource.resource_path.contains("::")

func _section(title: String, resource: Resource) -> Control:
	var section := VBoxContainer.new()
	var header := Button.new()
	header.flat = true
	header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var class_title := "%s (%s)" % [title.capitalize(), (resource.get_script() as Script).get_global_name()]
	header.text = "[-] " + class_title
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	var inner := VBoxContainer.new()
	margin.add_child(inner)
	header.pressed.connect(func():
		margin.visible = not margin.visible
		header.text = ("[-] " if margin.visible else "[+] ") + class_title)
	section.add_child(header)
	section.add_child(margin)
	_add_fields(resource, inner)
	return section

func _row(label_text: String, control: Control) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = label_text.capitalize()
	label.custom_minimum_size = Vector2(170.0, 0.0)
	label.clip_text = true
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row

func _plain_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.modulate = Color(1, 1, 1, 0.65)
	label.clip_text = true
	return label

func _resource_label(value: Variant) -> Label:
	var resource := value as Resource
	if resource == null:
		return _plain_label("none")
	if not resource.resource_path.is_empty() and not resource.resource_path.contains("::"):
		return _plain_label(resource.resource_path.get_file())
	return _plain_label(resource.get_class())

func _spin_box(value: float, step: float) -> SpinBox:
	var spin := SpinBox.new()
	spin.step = step
	spin.min_value = -100000.0
	spin.max_value = 100000.0
	spin.allow_greater = true
	spin.allow_lesser = true
	spin.value = value
	return spin

## Names from an enum hint, with their values: "Strike,Projectile" or "Strike:0,Projectile:1"
func _enum_options(hint_string: String) -> Array:
	var options := []
	var parts := hint_string.split(",")
	for i in parts.size():
		var bits := parts[i].split(":")
		options.append([bits[0], int(bits[1]) if bits.size() > 1 else i])
	return options

func _enum_picker(resource: Resource, prop_name: String, hint_string: String, value: int) -> OptionButton:
	var picker := OptionButton.new()
	for option in _enum_options(hint_string):
		picker.add_item(option[0], option[1])
	picker.select(picker.get_item_index(value))
	picker.item_selected.connect(func(index: int): _set_field(picker.get_item_id(index), resource, prop_name))
	return picker

## One check box per enum value, for typed enum arrays like roles
func _enum_flags(resource: Resource, prop_name: String, hint_string: String) -> Control:
	var flow := HFlowContainer.new()
	for option in _enum_options(hint_string):
		var check := CheckBox.new()
		check.text = option[0]
		check.button_pressed = (resource.get(prop_name) as Array).has(option[1])
		check.toggled.connect(func(on: bool):
			var values: Array = resource.get(prop_name).duplicate()
			values.erase(option[1])
			if on:
				values.append(option[1])
			_set_field(values, resource, prop_name))
		flow.add_child(check)
	return flow

# ----- Saving -----

func _refresh_save_status() -> void:
	var dirty: bool = _dirty.get(_ability, false)
	_save_status.text = "Unsaved changes" if dirty else ""
	_save.text = "Save*" if dirty else "Save"
	for i in _abilities.size():
		_move_list.set_item_text(i, "%s%s  (%s)" % ["* " if _dirty.get(_abilities[i], false) else "", _abilities[i].ability_name, _abilities[i].resource_path.get_file()])

func _on_save() -> void:
	var path := _ability.resource_path
	var before := FileAccess.get_file_as_string(path)
	var err := ResourceSaver.save(_ability, path)
	if err != OK:
		_save_status.text = "Save failed (error %d)" % err
		return
	# A saver outside the Godot editor drops every uid, which would break links to this file
	var text := _with_uids(FileAccess.get_file_as_string(path), before)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	_dirty.erase(_ability)
	_refresh_save_status()
	_save_status.text = "Saved %s" % path.get_file()

func _with_uids(text: String, before: String) -> String:
	var uid_regex := RegEx.create_from_string("uid=\"(uid://[^\"]+)\"")
	var path_regex := RegEx.create_from_string("path=\"([^\"]+)\"")
	var uids := {}
	for line in before.split("\n"):
		var uid := uid_regex.search(line)
		if uid == null:
			continue
		if line.begins_with("[gd_resource"):
			uids[""] = uid.get_string(1)
		elif line.begins_with("[ext_resource"):
			var path := path_regex.search(line)
			if path != null:
				uids[path.get_string(1)] = uid.get_string(1)
	var lines := text.split("\n")
	for i in lines.size():
		var line := lines[i]
		if line.contains("uid=\""):
			continue
		if line.begins_with("[gd_resource") and uids.has(""):
			lines[i] = line.trim_suffix("]") + " uid=\"%s\"]" % uids[""]
		elif line.begins_with("[ext_resource"):
			var path := path_regex.search(line)
			if path != null and uids.has(path.get_string(1)):
				lines[i] = line.replace(" path=\"", " uid=\"%s\" path=\"" % uids[path.get_string(1)])
	return "\n".join(lines)

func _on_revert() -> void:
	# Refreshes the cached move in place, so every holder of it sees the file's values again
	ResourceLoader.load(_ability.resource_path, "", ResourceLoader.CACHE_MODE_REPLACE)
	_dirty.erase(_ability)
	_rebuild_fields()
	_refresh_save_status()
	_reset_fighters()
