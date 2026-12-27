class_name EnemyBar
extends HBoxContainer

const MARK_WIDTH := 4.0
const ICON_SIZE := 72.0

var _enemy: SkirmishEntity
var _has_shell := false

@onready var _name_label: Label = %NameLabel
@onready var _pill: Pill = %Pill
@onready var _bar: ProgressBar = %Bar
@onready var _fatigue_bar: FatigueBar = %EnemyFatigueBar
@onready var _shell_bar: ProgressBar = %ShellBar
@onready var _icon_frame: CenterContainer = %EnemyIcon

func configure(type: EnemyType, enemy: SkirmishEntity) -> void:
	_enemy = enemy
	_name_label.text = type.enemy_name
	_icon_frame.add_child(EnemyIcon.create(type, ICON_SIZE))
	_bar.max_value = enemy.entity_config.max_health
	_fatigue_bar.configure(enemy)
	_has_shell = enemy.shell_left > 0
	_shell_bar.max_value = enemy.shell_left
	for phase in type.phases:
		if phase.below_health < 1.0:
			var mark := ColorRect.new()
			mark.color = UIStyle.BG
			mark.mouse_filter = MOUSE_FILTER_IGNORE
			mark.anchor_left = phase.below_health
			mark.anchor_right = phase.below_health
			mark.anchor_bottom = 1.0
			mark.offset_left = -MARK_WIDTH * 0.5
			mark.offset_right = MARK_WIDTH * 0.5
			_bar.add_child(mark)

func _process(_delta: float) -> void:
	if _enemy == null:
		return
	_bar.value = _enemy.entity_config.curr_health
	_shell_bar.value = _enemy.shell_left
	# They share a spot, as hits on a shell don't cause fatigue
	_shell_bar.visible = _has_shell and (_enemy.shell_left > 0 or _enemy.max_fatigue == 0)
	_fatigue_bar.visible = _enemy.max_fatigue > 0 and not _shell_bar.visible
	if _enemy.resisted_type >= 0:
		_show_pill("Resists " + Ability.attack_type_name(_enemy.resisted_type), UIStyle.ATTACK_TYPE_COLORS[_enemy.resisted_type])
	else:
		_pill.visible = false

func _show_pill(text: String, color: Color) -> void:
	_pill.visible = true
	if _pill.text != text:
		_pill.text = text
		_pill.color = color
