class_name BossBar
extends HBoxContainer

## An elite's or boss's health and fatigue at the top of the screen, with a mark where each
## phase starts, and whether it's guarded or which type of move it resists.

const MARK_WIDTH := 4.0
const ICON_SIZE := 72.0

var _boss: SkirmishEntity

@onready var _name_label: Label = %NameLabel
@onready var _pill: Pill = %Pill
@onready var _bar: ProgressBar = %Bar
@onready var _fatigue_bar: FatigueBar = %BossFatigueBar
@onready var _icon_frame: CenterContainer = %BossIcon

func _ready() -> void:
	visible = false

func configure(type: EnemyType, boss: SkirmishEntity) -> void:
	_boss = boss
	visible = true
	_name_label.text = type.enemy_name
	_icon_frame.add_child(EnemyIcon.create(type, ICON_SIZE))
	_bar.max_value = type.get_max_health()
	_fatigue_bar.configure(boss)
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
	if _boss == null:
		return
	_bar.value = _boss.entity_config.curr_health
	if _boss.entity_config.is_guarded:
		_show_pill("Guarded", UIStyle.MUTED)
	elif _boss.entity_config.summon_protection > 0.0:
		_show_pill("Guarded %d%%" % roundi(_boss.entity_config.summon_protection * 100.0), UIStyle.MUTED)
	elif _boss.resisted_type >= 0:
		_show_pill("Resists " + Ability.attack_type_name(_boss.resisted_type), UIStyle.ATTACK_TYPE_COLORS[_boss.resisted_type])
	else:
		_pill.visible = false

func _show_pill(text: String, color: Color) -> void:
	_pill.visible = true
	if _pill.text != text:
		_pill.text = text
		_pill.color = color
