class_name MoveBrowser
extends Control

## Every move in a table, to compare them. Click a column to sort by it, and a move to see what it does.

const SCENE := "res://scenes/debug/move_browser.tscn"
const FIGHT_SCENE := "res://scenes/skirmish.tscn"
const ENEMIES_PATH := "res://enemies/"
const FOLDERS: Array[String] = ["", "sequence/", "evolved/"]
# Has no special rule, so it doesn't get in the way of the move
const TEST_ENEMY := "brawler"
const ROW_FONT_SIZE := 17
const FACT_FONT_SIZE := 16

enum Column {NAME, RARITY, TYPE, DAMAGE, HITS, TOTAL, COOLDOWN, PER_SECOND}
const TITLES: Dictionary[Column, String] = {
	Column.NAME: "Move",
	Column.RARITY: "Rarity",
	Column.TYPE: "Type",
	Column.DAMAGE: "Damage",
	Column.HITS: "Hits",
	Column.TOTAL: "Total",
	Column.COOLDOWN: "Cooldown",
	Column.PER_SECOND: "Total / cooldown",
}
const WIDTHS: Dictionary[Column, int] = {
	Column.NAME: 200,
	Column.RARITY: 120,
	Column.TYPE: 190,
	Column.DAMAGE: 110,
	Column.HITS: 80,
	Column.TOTAL: 90,
	Column.COOLDOWN: 120,
	Column.PER_SECOND: 170,
}

# Kept while trying a move in a fight
static var _sorted_by := Column.RARITY
static var _is_descending := true
static var _shows_enemy_moves := false
static var _shows_upgraded := false
static var _selected: Ability

var _enemies: Array[EnemyType] = []

@onready var _table: Tree = %Table
@onready var _enemy_toggle: CheckButton = %EnemyToggle
@onready var _upgrade_toggle: CheckButton = %UpgradeToggle
@onready var _try_button: Button = %TryButton
@onready var _card: AbilityCard = %Card
@onready var _facts: Container = %Facts

func _ready() -> void:
	for file in ResourceLoader.list_directory(ENEMIES_PATH):
		if file.ends_with(".tres"):
			_enemies.append(load(ENEMIES_PATH + file) as EnemyType)
	UIStyle.ignore_mouse(_card)
	_table.columns = Column.size()
	for column: Column in TITLES:
		_table.set_column_custom_minimum_width(column, WIDTHS[column])
		_table.set_column_title_alignment(column, _alignment(column))
	_table.column_title_clicked.connect(_on_title_clicked)
	_table.item_selected.connect(func() -> void: _select(_table.get_selected().get_metadata(0) as Ability))
	_enemy_toggle.button_pressed = _shows_enemy_moves
	_enemy_toggle.toggled.connect(func(is_on: bool) -> void:
		_shows_enemy_moves = is_on
		_fill_table())
	_upgrade_toggle.button_pressed = _shows_upgraded
	_upgrade_toggle.toggled.connect(func(is_on: bool) -> void:
		_shows_upgraded = is_on
		_show_details())
	_try_button.pressed.connect(_try_in_fight)
	_fill_table()

# ----- table -----

func _all_moves() -> Array[Ability]:
	var moves: Array[Ability] = []
	for folder in FOLDERS:
		for file in ResourceLoader.list_directory(Run.ABILITIES_PATH + folder):
			var move := load(Run.ABILITIES_PATH + folder + file) as Ability if file.ends_with(".tres") else null
			if move != null and (_shows_enemy_moves or not _is_enemy_only(move)):
				moves.append(move)
	return moves

# "sequence/flurry", the way Run lists moves
func _file_name(move: Ability) -> String:
	return move.resource_path.trim_prefix(Run.ABILITIES_PATH).trim_suffix(".tres")

func _is_enemy_only(move: Ability) -> bool:
	return Run.CUT_MOVES.has(_file_name(move))

func _fill_table() -> void:
	var moves := _all_moves()
	moves.sort_custom(_is_before)
	if not moves.has(_selected):
		_selected = moves[0]
	for column: Column in TITLES:
		var arrow := (" ▼" if _is_descending else " ▲") if column == _sorted_by else ""
		_table.set_column_title(column, TITLES[column] + arrow)
	_table.clear()
	var root := _table.create_item()
	for move in moves:
		var row := _table.create_item(root)
		row.set_metadata(0, move)
		for column: Column in TITLES:
			row.set_text(column, _text(move, column))
			row.set_text_alignment(column, _alignment(column))
			row.set_custom_font_size(column, ROW_FONT_SIZE)
		if not _is_enemy_only(move):
			for column: Column in [Column.NAME, Column.RARITY]:
				row.set_custom_color(column, UIStyle.RARITY_COLORS[move.rarity])
		row.set_custom_color(Column.TYPE, UIStyle.types_color(move.types))
		if move == _selected:
			row.select(0)
			_table.scroll_to_item(row)
	_show_details()

func _alignment(column: Column) -> HorizontalAlignment:
	return HORIZONTAL_ALIGNMENT_LEFT if column in [Column.NAME, Column.RARITY, Column.TYPE] else HORIZONTAL_ALIGNMENT_RIGHT

# What the column sorts by
func _value(move: Ability, column: Column) -> float:
	match column:
		Column.RARITY:
			return -1.0 if _is_enemy_only(move) else float(move.rarity)
		Column.TYPE:
			return move.types
		Column.DAMAGE:
			return 0.0 if move.is_passive() else float(move.get_hit().damage)
		Column.HITS:
			return 0.0 if move.is_passive() else float(move.get_hit_count())
		Column.TOTAL:
			return _damage(move)
		Column.COOLDOWN:
			return move.chain_cooldown
		Column.PER_SECOND:
			return _damage(move) / move.chain_cooldown if move.chain_cooldown > 0.0 else 0.0
	return 0.0

func _text(move: Ability, column: Column) -> String:
	match column:
		Column.NAME:
			return move.ability_name
		Column.RARITY:
			return "Enemy" if _is_enemy_only(move) else _rarity_name(move)
		Column.TYPE:
			return Ability.types_name(move.types)
		Column.COOLDOWN:
			return AbilityCard.seconds(move.chain_cooldown)
	return "–" if move.is_passive() else String.num(_value(move, column), 1).trim_suffix(".0")

func _rarity_name(move: Ability) -> String:
	return (Ability.Rarity.find_key(move.rarity) as String).capitalize()

# Moves that are the same in the column go by name
func _is_before(a: Ability, b: Ability) -> bool:
	var value_a := _value(a, _sorted_by)
	var value_b := _value(b, _sorted_by)
	if _sorted_by == Column.NAME:
		return a.ability_name > b.ability_name if _is_descending else a.ability_name < b.ability_name
	if value_a == value_b:
		return a.ability_name < b.ability_name
	return value_a > value_b if _is_descending else value_a < value_b

func _on_title_clicked(column: int, mouse_button: int) -> void:
	if mouse_button != MOUSE_BUTTON_LEFT:
		return
	_is_descending = not _is_descending if column == _sorted_by else column != Column.NAME
	_sorted_by = column as Column
	_fill_table()

func _select(move: Ability) -> void:
	if move != _selected:
		_selected = move
		_show_details()

# ----- details -----

func _show_details() -> void:
	_upgrade_toggle.disabled = not _selected.can_upgrade()
	var move := _selected.upgraded() if _shows_upgraded and _selected.can_upgrade() else _selected
	_card.configure(move)
	for child in _facts.get_children():
		_facts.remove_child(child)
		child.queue_free()
	_add_effects(move)
	if not move.is_passive():
		_add_damage(move)
	_add_numbers(move)
	_add_sources()

func _add_effects(move: Ability) -> void:
	var lines: Array[String] = []
	for effect in move.effects:
		for text: String in [effect.get_text(), effect.get_pill_text(), effect.get_uses_text()]:
			if text != "":
				lines.append(text)
		var speed := effect as SpeedBonus
		if speed != null:
			lines.append("Speed boost: moves, attacks and recharges %s× as fast for %s" % [String.num(speed.scale), AbilityCard.seconds(speed.seconds)])
	var projectile := move as ProjectileAbility
	if projectile != null:
		for behavior in projectile.projectile.behaviors:
			var explosion := behavior as ExplodeBehavior
			if explosion != null:
				lines.append("Explodes for %d damage if it didn't hit" % explosion.hit.damage)
	var hit := move.get_hit()
	if hit != null and (hit.kind == HitConfig.Kind.GRAB or hit.ignores_block):
		lines.append("Can't be blocked")
	if hit != null and hit.state != HitConfig.Status.NONE:
		lines.append(hit.get_state_text())
	if lines.is_empty():
		return
	_add_heading("EFFECTS")
	for line in lines:
		var label := UIStyle.label(line, FACT_FONT_SIZE)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_facts.add_child(label)
	for effect in move.effects:
		var turn_into := effect as TurnIntoEffect
		if turn_into != null:
			_add_link(turn_into)

# Opens the move it turns into
func _add_link(effect: TurnIntoEffect) -> void:
	var button := Button.new()
	button.text = "Show " + effect.next.ability_name
	button.theme_type_variation = &"SecondaryButton"
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size.y = 34.0
	button.size_flags_horizontal = SIZE_SHRINK_BEGIN
	var next_name := effect.next.ability_name.trim_suffix("+")
	button.pressed.connect(func() -> void:
		for row in _table.get_root().get_children():
			if (row.get_metadata(0) as Ability).ability_name == next_name:
				row.select(0)
				_table.scroll_to_item(row))
	_facts.add_child(button)

## All its hits together, each with `extra` more damage
func _damage(move: Ability, extra := 0, scale_ := 1.0) -> int:
	if move.is_passive():
		return 0
	var multi_hit := move as MultiHitAbility
	if multi_hit == null:
		return roundi((move.get_hit().damage + extra) * scale_) * move.get_hit_count()
	var total := 0
	for step in multi_hit.steps:
		total += roundi((step.hitbox.hit.damage + extra) * scale_)
	return total

# What it does in every situation that changes it
func _add_damage(move: Ability) -> void:
	_add_heading("TOTAL DAMAGE")
	_add_fact("By itself", str(_damage(move)))
	var best_extra := 0
	var best_scale := 1.0
	for effect in move.effects:
		if effect is DamageBonus:
			var bonus := effect as DamageBonus
			best_scale *= bonus.scale
			_add_fact("After %d %s moves" % [bonus.count, Ability.types_name(bonus.type).to_lower()], str(_damage(move, 0, bonus.scale)))
		elif effect is StackingDamageBonus:
			var bonus := effect as StackingDamageBonus
			best_extra += bonus.damage_per_move * bonus.count
			_add_fact("After %d %s moves" % [bonus.count, Ability.types_name(bonus.type).to_lower()], str(_damage(move, best_extra)))
		elif effect is FullFatigueDamageEffect:
			var bonus := effect as FullFatigueDamageEffect
			best_extra += bonus.damage
			_add_fact("With full fatigue", str(_damage(move, bonus.damage)))
		elif effect is SpentDamageEffect:
			best_scale *= 8.0
			_add_fact("After 1, 2 or 3 spent moves", "%d, %d, %d" % [_damage(move, 0, 2.0), _damage(move, 0, 4.0), _damage(move, 0, 8.0)])
	if move.hits(Ability.Type.AERIAL):
		best_scale *= SkirmishEntity.AIRBORNE_AERIAL_DAMAGE_SCALE
		_add_fact("Airborne enemy", str(_damage(move, 0, SkirmishEntity.AIRBORNE_AERIAL_DAMAGE_SCALE)))
	if _is_enemy_only(_selected):
		return
	var rally := (load(Run.ABILITIES_PATH + "sequence/rally.tres") as Ability).next_damage()
	_add_fact("After Rally", str(_damage(move, rally)))
	_add_fact("After Lead Jab", str(_damage_after_lead_jab(move)))
	_add_fact("With all of these", str(_damage_after_lead_jab(move, best_extra + rally, best_scale)))

# Its first hit lands twice
func _damage_after_lead_jab(move: Ability, extra := 0, scale_ := 1.0) -> int:
	return _damage(move, extra, scale_) + roundi((move.get_hit().damage + extra) * scale_)

func _add_numbers(move: Ability) -> void:
	_add_heading("NUMBERS")
	_add_fact("Cooldown", AbilityCard.seconds(move.chain_cooldown))
	if not move.is_passive():
		_add_fact("Range", "%d to %d" % [move.min_range, move.ability_range])
		_add_fact("Wind-up", AbilityCard.seconds(move.startup.duration))
	_add_fact("Recovery", AbilityCard.seconds(move.recovery.duration))
	if _selected.can_upgrade():
		_add_fact("Upgrade", _selected.upgrade.get_text(_selected).replace("\n", ", "))

func _add_sources() -> void:
	_add_heading("WHERE IT'S FROM")
	var file_name := _file_name(_selected)
	var is_evolved := file_name.begins_with("evolved/")
	if not _is_enemy_only(_selected):
		_add_fact("Rarity", _rarity_name(_selected))
		_add_fact("Reward", "No" if is_evolved else "Yes")
		_add_fact("Starting move", "Yes" if Run.BASIC_MOVES.has(file_name) or Run.STARTING_SPECIALS.has(file_name) else "No")
	var users := _enemies.filter(_uses_selected).map(func(type: EnemyType) -> String: return type.enemy_name)
	if not users.is_empty():
		_add_fact("Enemies", ", ".join(users))
	_add_fact("File", file_name + ".tres")

func _uses_selected(type: EnemyType) -> bool:
	var chains: Array[Chain] = type.chains.duplicate()
	chains.append(type.punish_chain)
	for phase in type.phases:
		chains.append(phase.punish_chain)
	return chains.any(func(chain: Chain) -> bool: return chain != null and chain.abilities.has(_selected))

func _add_heading(text: String) -> void:
	var label := UIStyle.label(text, 13, UIStyle.MUTED, 700)
	if _facts.get_child_count() > 0:
		label.custom_minimum_size.y = 34.0
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_facts.add_child(label)

func _add_fact(title: String, value: String) -> void:
	var row := UIStyle.hbox(16)
	row.add_child(UIStyle.label(title, FACT_FONT_SIZE, UIStyle.MUTED))
	var label := UIStyle.label(value, FACT_FONT_SIZE, UIStyle.TEXT, 600)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)
	_facts.add_child(row)

# ----- trying it -----

## A real fight that comes back here. Escape leaves it early.
func _try_in_fight() -> void:
	Run.start_debug(SCENE)
	var run := Run.current()
	var node := MapNode.new(0, 0.0)
	node.enemy = load(ENEMIES_PATH + TEST_ENEMY + ".tres") as EnemyType
	run.node = node
	for move in _test_chain():
		run.chains[0].abilities.append(move.duplicate() as Ability)
	get_tree().change_scene_to_file(FIGHT_SCENE)

# The move, with the ones it needs to do something
func _test_chain() -> Array[Ability]:
	var jab := load(Run.ABILITIES_PATH + "jab.tres") as Ability
	var uppercut := load(Run.ABILITIES_PATH + "uppercut.tres") as Ability
	var air_jab := load(Run.ABILITIES_PATH + "air_jab.tres") as Ability
	var chain: Array[Ability] = []
	var bonus := _selected.get_combo_bonus()
	if bonus != null and bonus.type == Ability.Type.GROUNDED:
		for i in bonus.count:
			chain.append(jab)
	elif bonus != null:
		chain.append_array([uppercut, air_jab] as Array[Ability])
	elif not _selected.hits(Ability.Type.GROUNDED) and not _selected.is_passive():
		chain.append(uppercut)
	chain.append(_selected.upgraded() if _shows_upgraded and _selected.can_upgrade() else _selected)
	var helps_next := _selected.effects.any(func(e: AbilityEffect) -> bool: return e is DoubleNextEffect)
	if _selected.is_passive() or helps_next:
		chain.append(jab)
	return chain
