class_name FightHud
extends Control

## The fight HUD, built in code over a Skirmish:
##   Top     each team's hero on the field (portrait, name), team health,
##           poise, super meter and the cooldowns of the hero's moves; in the
##           middle the rounds won, VS and the round number.
##   Bottom  each benched hero's assist (and Support 1's reaction) with its
##           cooldown: the player's on the left, where clicking one calls the
##           assist, and the opponent's on the right. The Super button is in
##           the middle.
## It only reads the Skirmish and calls request_assist / request_super.

const MARGIN := 36.0
const TOP := 26.0
const PORTRAIT_SIZE := 100.0
const SIDE_WIDTH := 740.0
const BOTTOM_MARGIN := 24.0
const MOVE_CHIP_HEIGHT := 34.0
const ASSIST_TILE_SIZE := Vector2(108, 108)
const ASSIST_PORTRAIT_SIZE := 68.0
const INFO_SIZE := Vector2(34, 34)
const SUPER_CARD_SIZE := Vector2(420, 76)
## An assist tile fades while a fighter is behind it.
const COVERING_ALPHA := 0.35
const FADE_PER_SECOND := 5.0
## Roughly the space a fighter takes up, from the point between their feet.
const FIGHTER_RECT := Rect2(-75, -200, 150, 210)
const POISE_COLOR := Color("5aa8f5")
const POISE_BROKEN := Color("4a5263")
const SUPER_READY_PULSE := 0.35
const SPEED_CONTROLS_SCENE := preload("res://prefabs/ui/skirmish/speed_controls.tscn")


var skirmish: Skirmish

## Per side: {portrait, hero, name, health_text, health, poise, poise_dividers, meter, move_row, moves}
var _views := {}
var _dots := {}
var _round_label: Label
var _timer_label: Label
var _speed_controls: SpeedControls
## One per benched hero: {entity, tile, name, icon, reaction, reaction_icon, ready}
var _assist_tiles: Array[Dictionary] = []
var _assist_rows: Array[Control] = []
var _super_name: Label
var _super_status: Label
var _super_fill: SuperFill
var _super_card: PanelContainer


static func create(skirmish_: Skirmish) -> FightHud:
	var hud := FightHud.new()
	hud.skirmish = skirmish_
	return hud


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UIStyle.theme()
	_build_top()
	for side: Skirmish.Side in [Skirmish.Side.A, Skirmish.Side.B]:
		_build_assist_row(side)
	_build_super_card()


func _process(delta: float) -> void:
	if skirmish == null or not is_instance_valid(skirmish):
		return
	for side: Skirmish.Side in [Skirmish.Side.A, Skirmish.Side.B]:
		_update_side(side)
	_update_round()
	var fighting := not skirmish.is_finished()
	for row in _assist_rows:
		row.visible = fighting
	if fighting:
		_update_assist_tiles(delta)
	_update_super()


# ----- top -----

func _build_top() -> void:
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = MARGIN
	row.offset_right = -MARGIN
	row.offset_top = TOP
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	row.add_child(_side_view(Skirmish.Side.A))
	var middle := UIStyle.vbox(4)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vs_row := UIStyle.hbox(22)
	vs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots[Skirmish.Side.A] = RoundDots.create(UIStyle.PLAYER, false)
	_dots[Skirmish.Side.B] = RoundDots.create(UIStyle.OPPONENT, true)
	vs_row.add_child(_dots[Skirmish.Side.A])
	vs_row.add_child(_outlined(UIStyle.label("VS", 60, UIStyle.GOLD, 700, true)))
	vs_row.add_child(_dots[Skirmish.Side.B])
	middle.add_child(vs_row)
	_round_label = _outlined(UIStyle.label("", 18, UIStyle.TEXT))
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(_round_label)
	_timer_label = _outlined(UIStyle.label("", 40, UIStyle.TEXT, 700))
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(_timer_label)
	row.add_child(middle)
	row.add_child(_side_view(Skirmish.Side.B))
	UIStyle.ignore_mouse(row)
	_speed_controls = SPEED_CONTROLS_SCENE.instantiate() as SpeedControls
	_speed_controls.skirmish = skirmish
	middle.add_child(_speed_controls)


func _side_view(side: Skirmish.Side) -> Control:
	var is_a := side == Skirmish.Side.A
	var color := UIStyle.PLAYER if is_a else UIStyle.OPPONENT
	var h := UIStyle.hbox(16)
	h.custom_minimum_size.x = SIDE_WIDTH

	var frame := PanelContainer.new()
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 10, color, 2)
	s.set_content_margin_all(2)
	frame.add_theme_stylebox_override("panel", s)
	frame.custom_minimum_size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var v := UIStyle.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_row := UIStyle.hbox(10)
	var name := _outlined(UIStyle.label("", 28, UIStyle.TEXT, 700))
	var health_text := _outlined(UIStyle.label("", 18, UIStyle.TEXT.darkened(0.1)))
	health_text.size_flags_vertical = Control.SIZE_SHRINK_END
	if is_a:
		name_row.add_child(name)
		name_row.add_child(UIStyle.spacer())
		name_row.add_child(health_text)
	else:
		name_row.add_child(health_text)
		name_row.add_child(UIStyle.spacer())
		name_row.add_child(name)
	v.add_child(name_row)
	var health := _bar(color, 28, not is_a)
	v.add_child(health)
	var poise := _bar(POISE_COLOR, 7, not is_a)
	var dividers := Control.new()
	dividers.set_anchors_preset(Control.PRESET_FULL_RECT)
	dividers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dividers.draw.connect(_draw_segment_dividers.bind(dividers, poise))
	poise.add_child(dividers)
	v.add_child(_labelled_bar("POISE", POISE_COLOR, poise, is_a))
	var meter := _bar(UIStyle.GOLD, 7, not is_a)
	v.add_child(_labelled_bar("SUPER", UIStyle.GOLD, meter, is_a))
	var move_row := UIStyle.hbox(8)
	v.add_child(move_row)

	if is_a:
		h.add_child(frame)
		h.add_child(v)
	else:
		h.add_child(v)
		h.add_child(frame)
	_views[side] = {
		"frame": frame, "hero": null, "name": name, "health_text": health_text,
		"health": health, "poise": poise, "poise_dividers": dividers, "meter": meter, "move_row": move_row, "moves": [],
	}
	return h


func _draw_segment_dividers(dividers: Control, bar: ProgressBar) -> void:
	for i in range(1, PoiseBar.SEGMENTS):
		var x := dividers.size.x * i / PoiseBar.SEGMENTS
		dividers.draw_line(Vector2(x, 0), Vector2(x, dividers.size.y), Color(UIStyle.BG, 0.9), 2.0)


func _labelled_bar(title: String, color: Color, bar: ProgressBar, label_first: bool) -> Control:
	var row := UIStyle.hbox(10)
	var label := _outlined(UIStyle.label(title, 12, color, 700))
	label.custom_minimum_size.x = 64
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if label_first else HORIZONTAL_ALIGNMENT_RIGHT
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if label_first:
		row.add_child(label)
		row.add_child(bar)
	else:
		row.add_child(bar)
		row.add_child(label)
	return row


static func _bar(color: Color, height: float, from_right: bool) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN if from_right else ProgressBar.FILL_BEGIN_TO_END
	var radius := int(minf(height * 0.5, 6.0))
	bar.add_theme_stylebox_override("background", UIStyle.box(Color(UIStyle.BG, 0.85), radius, UIStyle.BORDER, 1))
	bar.add_theme_stylebox_override("fill", UIStyle.box(color, radius, color, 0))
	return bar


## Text over the arena needs an outline to read against the background.
static func _outlined(label: Label) -> Label:
	label.add_theme_color_override("font_outline_color", Color(UIStyle.BG, 0.9))
	label.add_theme_constant_override("outline_size", 6)
	return label


func _update_side(side: Skirmish.Side) -> void:
	var view: Dictionary = _views[side]
	var active := skirmish.active_for(side)
	if not is_instance_valid(active):
		active = null
	if active != view["hero"]:
		view["hero"] = active
		_set_active_hero(side, active)
	var health := skirmish.health_for(side)
	if health != null:
		var bar: ProgressBar = view["health"]
		bar.max_value = health.max_value
		bar.value = health.value
		(view["health_text"] as Label).text = "%s / %s" % [UIStyle.thousands(roundi(health.value)), UIStyle.thousands(roundi(health.max_value))]
	var poise := active.poise if active != null else null
	(view["poise"] as Control).get_parent().visible = poise != null
	if poise != null:
		var bar: ProgressBar = view["poise"]
		if bar.max_value != poise.max_value:
			(view["poise_dividers"] as Control).queue_redraw()
		bar.max_value = poise.max_value
		bar.value = poise.value
		(bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = POISE_BROKEN if poise.is_broken else POISE_COLOR
	var meter := skirmish.meter_for(side)
	(view["meter"] as Control).get_parent().visible = meter != null
	if meter != null:
		var bar: ProgressBar = view["meter"]
		bar.max_value = SuperMeter.MAX_VALUE
		bar.value = meter.value
		bar.modulate = Color(1, 1, 1).lightened(_pulse()) if meter.is_full() else Color.WHITE
	if active != null:
		for chip: MoveChip in view["moves"]:
			chip.charge = active.ability_charge(chip.ability)


## The fighter on the field changed: new portrait, name and moves. Fighters
## from the Skirmish Runner have no league hero, so no portrait.
func _set_active_hero(side: Skirmish.Side, active: SkirmishEntity) -> void:
	var hero: Hero = active.entity_config.hero if active != null else null
	var view: Dictionary = _views[side]
	var frame: PanelContainer = view["frame"]
	for child in frame.get_children():
		child.queue_free()
	if hero != null:
		var portrait := UIStyle.portrait(hero, PORTRAIT_SIZE - 4)
		_make_inspectable(portrait, active)
		frame.add_child(portrait)
	(view["name"] as Label).text = active.entity_config.entity_name if active != null else ""
	var move_row: HBoxContainer = view["move_row"]
	for child in move_row.get_children():
		child.queue_free()
	var chips: Array[MoveChip] = []
	if active != null:
		for ability in active.entity_config.abilities:
			if ability != null:
				var chip := MoveChip.create(ability, side, active.entity_config.rank_for(ability))
				chips.append(chip)
				move_row.add_child(chip)
	view["moves"] = chips


## Clicking `control` with `button` opens `entity`'s info, with the fight
## paused until it closes.
func _make_inspectable(control: Control, entity: SkirmishEntity, button := MOUSE_BUTTON_LEFT) -> void:
	UIStyle.ignore_mouse(control)
	control.mouse_filter = Control.MOUSE_FILTER_STOP
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.process_mode = Node.PROCESS_MODE_ALWAYS
	control.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == button:
			_inspect(entity))


func _inspect(entity: SkirmishEntity) -> void:
	var hero := entity.entity_config.hero
	var was_paused := skirmish.is_paused
	skirmish.set_paused(true)
	var dialog := HeroInfoDialog.open(get_tree(), hero, League.team_of(hero), get_parent(), skirmish.match_line(entity))
	dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	_speed_controls.set_process_unhandled_key_input(false)
	dialog.tree_exiting.connect(func() -> void:
		_speed_controls.set_process_unhandled_key_input(true)
		skirmish.set_paused(was_paused))


## One of the hero's moves: its name, filling up as it recharges and
## outlined in the side's colour when it's ready.
class MoveChip extends PanelContainer:
	var ability: Ability
	## 0 just after the move was used, 1 when it can be used again.
	var charge := -1.0:
		set(value):
			# Exact, not approximate: 0.99999 to 1.0 is the step that makes it
			# ready, and skipping it left a full chip grayed out.
			if value == charge:
				return
			var was_ready := charge >= 1.0
			var first := charge < 0.0
			charge = value
			if first or was_ready != (charge >= 1.0):
				_restyle()
			queue_redraw()
	var _side: Skirmish.Side
	var _color: Color
	var _label: Label

	## `rank` is the move's mastery (Mastery); the fight doesn't show it.
	static func create(ability_: Ability, side: Skirmish.Side, rank := Mastery.MIN_RANK) -> MoveChip:
		var chip := MoveChip.new()
		chip.ability = ability_
		chip._side = side
		chip._color = UIStyle.PLAYER if side == Skirmish.Side.A else UIStyle.OPPONENT
		chip.custom_minimum_size.y = MOVE_CHIP_HEIGHT
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip._label = UIStyle.label(ability_.ability_name, 16, UIStyle.TEXT, 600)
		chip._label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.add_child(chip._label)
		chip.charge = 1.0
		return chip

	func _restyle() -> void:
		var ready_now := charge >= 1.0
		add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PANEL_RAISED if ready_now else UIStyle.PANEL, 8,
			_color if ready_now else UIStyle.BORDER, 1))
		_label.add_theme_color_override("font_color", UIStyle.TEXT if ready_now else UIStyle.MUTED)

	func _draw() -> void:
		if charge >= 1.0 or charge <= 0.0:
			return
		# Fills the same way as the side's bars
		var fill := UIStyle.box(Color(_color, 0.26), 7, _color, 0)
		var width := (size.x - 2.0) * charge
		var x := 1.0 if _side == Skirmish.Side.A else size.x - 1.0 - width
		draw_style_box(fill, Rect2(x, 1, width, size.y - 2))


func _update_round() -> void:
	_timer_label.text = "OVERTIME" if skirmish.is_overtime() else str(ceili(skirmish.time_left()))
	var info := skirmish.round_info
	if info.is_empty():
		_round_label.text = ""
		_dots[Skirmish.Side.A].visible = false
		_dots[Skirmish.Side.B].visible = false
		return
	var to_win: int = info.get("to_win", LeagueMatch.ROUNDS_TO_WIN)
	_round_label.text = "Round %d" % info["round"]
	(_dots[Skirmish.Side.A] as RoundDots).set_won(info["wins_a"], to_win)
	(_dots[Skirmish.Side.B] as RoundDots).set_won(info["wins_b"], to_win)


## One dot per round needed to win (2, or 3 in the post-season): filled for
## each round that side has won.
class RoundDots extends Control:
	const SPACING := 24.0
	var color := Color.WHITE
	var mirrored := false
	var won := 0
	var to_win := LeagueMatch.ROUNDS_TO_WIN

	static func create(color_: Color, mirrored_: bool) -> RoundDots:
		var d := RoundDots.new()
		d.color = color_
		d.mirrored = mirrored_
		d.custom_minimum_size = Vector2(18 + (d.to_win - 1) * SPACING, 20)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return d

	func set_won(count: int, to_win_: int) -> void:
		if count != won or to_win_ != to_win:
			won = count
			to_win = to_win_
			custom_minimum_size.x = 18 + (to_win - 1) * SPACING
			queue_redraw()

	func _draw() -> void:
		for i in to_win:
			# Fill from the VS outwards
			var slot := i if mirrored else to_win - 1 - i
			var center := Vector2(9 + slot * 24, size.y * 0.5)
			if i < won:
				draw_circle(center, 8, color)
			else:
				draw_circle(center, 8, Color(UIStyle.BG, 0.7))
				draw_arc(center, 7.5, 0, TAU, 24, UIStyle.MUTED, 1.5, true)


# ----- bottom -----

## A row of `side`'s benched heroes in its bottom corner. Support 1 is
## nearest the edge of the screen on both sides.
func _build_assist_row(side: Skirmish.Side) -> void:
	var row := UIStyle.hbox(12)
	for entity in skirmish.team_for(side):
		if entity != skirmish.active_for(side) and entity.entity_config.assist_move != null:
			row.add_child(_assist_tile(entity))
			if side == Skirmish.Side.B:
				row.move_child(row.get_child(-1), 0)
	if side == Skirmish.Side.A:
		row.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		row.offset_left = MARGIN
	else:
		row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		row.offset_right = -MARGIN
		row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.offset_bottom = -BOTTOM_MARGIN
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_assist_rows.append(row)


## A benched hero: portrait and assist name, with a ring for the assist
## recharging and a small one for Support 1's reaction. Clicking one of the
## player's calls the assist, and right-clicking it opens the hero's info.
## Clicking one of the opponent's opens the hero's info.
func _assist_tile(entity: SkirmishEntity) -> Control:
	var config := entity.entity_config
	var is_player := entity.side == Skirmish.Side.A
	var tile := Panel.new()
	tile.custom_minimum_size = ASSIST_TILE_SIZE
	var portrait := UIStyle.portrait(config.hero, ASSIST_PORTRAIT_SIZE)
	portrait.position = Vector2((ASSIST_TILE_SIZE.x - ASSIST_PORTRAIT_SIZE) * 0.5, 8)
	tile.add_child(portrait)
	var assist_name := UIStyle.label(config.assist_move.ability_name, 13, UIStyle.TEXT, 600)
	assist_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	assist_name.position = Vector2(0, 80)
	assist_name.size = Vector2(ASSIST_TILE_SIZE.x, 18)
	tile.add_child(assist_name)
	var reaction := config.reaction if skirmish.team_for(entity.side).find(entity) == Skirmish.REACTION_SLOT else null
	var reaction_icon: BoostIcon = null
	if reaction != null:
		reaction_icon = _ring_icon(tile, "guard_boost", Vector2(22, 62), 0.74)
		# Coloured like the reaction tag elsewhere (MoveInfo.tag_color).
		reaction_icon.color = UIStyle.PLAYER
	var boost := config.assist_move as BoostAssist
	var icon := _ring_icon(tile, boost.boost_name if boost != null else "strike_boost", Vector2(83, 61), 1.0)
	icon.color = UIStyle.EXP
	UIStyle.ignore_mouse(tile)
	if config.hero != null:
		_make_inspectable(tile, entity, MOUSE_BUTTON_RIGHT if is_player else MOUSE_BUTTON_LEFT)
	if is_player:
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tile.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				skirmish.request_assist(Skirmish.Side.A, entity))
	if is_player and config.hero != null:
		tile.add_child(_info_icon(entity))
	_assist_tiles.append({"entity": entity, "tile": tile, "name": assist_name, "icon": icon,
		"reaction": reaction, "reaction_icon": reaction_icon, "ready": null})
	return tile


## The ⓘ on the player's tiles. Its tooltip says how to open the hero's info;
## left-clicking it does nothing.
func _info_icon(entity: SkirmishEntity) -> Control:
	var label := UIStyle.label("ⓘ", 18, UIStyle.MUTED)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = INFO_SIZE
	label.position = Vector2(ASSIST_TILE_SIZE.x - INFO_SIZE.x, 0)
	_make_inspectable(label, entity, MOUSE_BUTTON_RIGHT)
	label.mouse_default_cursor_shape = Control.CURSOR_HELP
	label.tooltip_text = "Right-click to show stats"
	return label


static func _ring_icon(tile: Control, style: String, at: Vector2, scale_: float) -> BoostIcon:
	var icon := BoostIcon.new()
	icon.boost_name = style
	icon.position = at
	icon.scale = Vector2(scale_, scale_)
	tile.add_child(icon)
	return icon


func _update_assist_tiles(delta: float) -> void:
	var fighters := _fighter_rects()
	for entry in _assist_tiles:
		var entity: SkirmishEntity = entry["entity"]
		var tile: Panel = entry["tile"]
		tile.visible = is_instance_valid(entity) and not entity.is_dead
		if not tile.visible:
			continue
		var rect := tile.get_global_rect()
		var hovered := rect.has_point(get_global_mouse_position())
		var covering := fighters.any(func(fighter: Rect2) -> bool: return fighter.intersects(rect)) \
			and not hovered
		tile.modulate.a = move_toward(tile.modulate.a, COVERING_ALPHA if covering else 1.0, FADE_PER_SECOND * delta)
		_set_charge(entry["icon"], skirmish.assist_charge(entity))
		if entry["reaction"] != null:
			var reaction_charge := skirmish.reaction_charge(entity, entry["reaction"])
			_set_charge(entry["reaction_icon"], reaction_charge)
			(entry["reaction_icon"] as BoostIcon).modulate.a = 1.0 if reaction_charge >= 1.0 else 0.55
		var ready := skirmish.can_assist(entity.side, entity)
		if ready == entry["ready"]:
			continue
		entry["ready"] = ready
		var color := UIStyle.PLAYER if entity.side == Skirmish.Side.A else UIStyle.OPPONENT
		tile.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PANEL_RAISED if ready else UIStyle.PANEL, 10,
			color if ready else UIStyle.BORDER, 1))
		(entry["name"] as Label).add_theme_color_override("font_color", UIStyle.TEXT if ready else UIStyle.MUTED)
		(entry["icon"] as BoostIcon).modulate.a = 1.0 if ready else 0.55


static func _set_charge(icon: BoostIcon, charge: float) -> void:
	if not is_equal_approx(icon.fraction, charge):
		icon.fraction = charge


## Where each fighter in the arena is on the screen.
func _fighter_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for side: Skirmish.Side in [Skirmish.Side.A, Skirmish.Side.B]:
		for entity in skirmish.team_for(side):
			if is_instance_valid(entity) and entity.is_active and not entity.is_dead:
				rects.append(entity.rig.get_global_transform_with_canvas() * FIGHTER_RECT)
	return rects


func _build_super_card() -> void:
	_super_card = PanelContainer.new()
	_super_card.custom_minimum_size = SUPER_CARD_SIZE
	_super_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_super_card.offset_left = -SUPER_CARD_SIZE.x * 0.5
	_super_card.offset_right = SUPER_CARD_SIZE.x * 0.5
	_super_card.offset_top = -BOTTOM_MARGIN - SUPER_CARD_SIZE.y
	_super_card.offset_bottom = -BOTTOM_MARGIN
	_super_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var s := UIStyle.box(UIStyle.PANEL_RAISED, 10, UIStyle.GOLD.darkened(0.55), 1)
	s.set_content_margin_all(0)
	_super_card.add_theme_stylebox_override("panel", s)
	_super_fill = SuperFill.new()
	_super_card.add_child(_super_fill)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	var h := UIStyle.hbox(14)
	var bolt := UIStyle.label("⚡", 26, UIStyle.GOLD)
	bolt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bolt)
	_super_name = UIStyle.label("", 21, UIStyle.TEXT, 700)
	_super_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_super_name)
	h.add_child(UIStyle.spacer())
	_super_status = UIStyle.label("", 16, UIStyle.TEXT.darkened(0.1))
	_super_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_super_status)
	margin.add_child(h)
	_super_card.add_child(margin)
	UIStyle.ignore_mouse(margin)
	_super_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_super_card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			skirmish.request_super(Skirmish.Side.A))
	add_child(_super_card)


func _update_super() -> void:
	var hero := skirmish.active_for(Skirmish.Side.A)
	_super_name.text = hero.entity_config.super_name() if hero != null and is_instance_valid(hero) else ""
	var meter := skirmish.meter_for(Skirmish.Side.A)
	_super_card.visible = meter != null and not skirmish.is_finished()
	if meter == null:
		return
	var fraction := meter.value / SuperMeter.MAX_VALUE
	_super_fill.fraction = fraction
	# Full, but not while they're kneeling from a broken guard.
	var ready_now := meter.is_full() and not (is_instance_valid(hero) and hero.is_kneeling())
	if ready_now:
		_super_status.text = "READY!"
		_super_status.add_theme_color_override("font_color", UIStyle.GOLD.lightened(_pulse()))
	else:
		_super_status.text = "%d%%" % floori(fraction * 100.0)
		_super_status.add_theme_color_override("font_color", UIStyle.TEXT.darkened(0.1))
	if ready_now:
		_super_card.modulate = Color(1, 1, 1).lightened(_pulse() * 0.5)
	else:
		_super_card.modulate = Color(1, 1, 1, 0.5) if meter.is_full() else Color.WHITE


## The super card's charge: a gold wash filling from the left and a bright
## line along the bottom.
class SuperFill extends Control:
	var fraction := 0.0:
		set(value):
			if not is_equal_approx(value, fraction):
				fraction = value
				queue_redraw()

	func _draw() -> void:
		var w := size.x * clampf(fraction, 0.0, 1.0)
		if w <= 0.0:
			return
		draw_rect(Rect2(1, 1, maxf(w - 2, 0), size.y - 2), Color(UIStyle.GOLD, 0.2))
		draw_rect(Rect2(1, size.y - 5, maxf(w - 2, 0), 4), UIStyle.GOLD)


## 0 to SUPER_READY_PULSE and back, about once a second.
static func _pulse() -> float:
	return (sin(Time.get_ticks_msec() / 160.0) * 0.5 + 0.5) * SUPER_READY_PULSE
