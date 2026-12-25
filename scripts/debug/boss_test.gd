class_name BossTest
extends SequenceSetup

## Fight any elite or boss with any moves, to see how a moveset does. Run
## scenes/debug/boss_test.tscn. Escape leaves a fight early.

const SCENE := "res://scenes/debug/boss_test.tscn"
const ENEMIES_PATH := "res://enemies/"
const RESULTS_SHOWN := 3
const BUTTON_SIZE := Vector2(112.0, 38.0)

@onready var _bosses: Container = %Bosses
@onready var _results: Container = %Results

func _ready() -> void:
	if Run.current().debug_scene == "":
		Run.start_debug(SCENE)
	var run := Run.current()
	var types := _boss_types()
	if run.node == null:
		_set_boss(types[0])
	super()
	_map_button.hide()
	_library_count_label.text = str(run.library.size())
	for type in types:
		_add_boss_button(type)
	for result in run.debug_results.slice(0, RESULTS_SHOWN):
		_results.add_child(_result_row(result))

# Elites first, then act bosses
func _boss_types() -> Array[EnemyType]:
	var types: Array[EnemyType] = []
	for file in ResourceLoader.list_directory(ENEMIES_PATH):
		if file.ends_with(".tres"):
			var type := load(ENEMIES_PATH + file) as EnemyType
			if type.tier != EnemyType.Tier.REGULAR:
				types.append(type)
	types.sort_custom(func(a: EnemyType, b: EnemyType) -> bool:
		return a.tier < b.tier if a.tier != b.tier else a.enemy_name < b.enemy_name)
	return types

func _set_boss(type: EnemyType) -> void:
	var node := MapNode.new(0, 0.0)
	var wave: Array[EnemyType] = [type]
	node.waves.append(wave)
	Run.current().node = node

func _add_boss_button(type: EnemyType) -> void:
	var is_selected: bool = Run.current().node.waves[0][0] == type
	var button := Button.new()
	button.text = type.enemy_name
	button.custom_minimum_size = BUTTON_SIZE
	button.focus_mode = FOCUS_NONE
	button.theme_type_variation = &"PrimaryButton" if is_selected else &"SecondaryButton"
	button.add_theme_font_size_override("font_size", 16)
	button.pressed.connect(func() -> void:
		_set_boss(type)
		get_tree().reload_current_scene())
	_bosses.add_child(button)

func _result_row(result: Dictionary) -> Control:
	var row := UIStyle.hbox(14)
	row.add_child(UIStyle.label("Won" if result.won else "Lost", 15, UIStyle.WIN if result.won else UIStyle.LOSS, 700))
	row.add_child(UIStyle.label("%s %d / %d" % [result.boss, result.boss_health, result.boss_max_health], 15))
	row.add_child(UIStyle.label("You %d / %d" % [result.health, Run.MAX_HEALTH], 15))
	row.add_child(UIStyle.label("%ds" % roundi(result.seconds), 15))
	var moves := UIStyle.label(", ".join(result.moves), 15, UIStyle.MUTED)
	moves.size_flags_horizontal = SIZE_EXPAND_FILL
	moves.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(moves)
	return row
