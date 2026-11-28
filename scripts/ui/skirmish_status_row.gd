class_name SkirmishStatusRow
extends PanelContainer

const HERO_FILL := preload("res://prefabs/styles/hero_health_bar.tres")
const VILLAIN_FILL := preload("res://prefabs/styles/villain_health_bar.tres")
const MOVE_COOLDOWN_ICON := preload("res://prefabs/ui/skirmish/move_cooldown_icon.tscn")

const ACTIVE_BORDER := Color(1, 1, 0)

@onready var _name_label: Label = $HBox/NameLabel
@onready var _bar: ProgressBar = $HBox/Bars/HealthBar
@onready var _cooldowns: VBoxContainer = $HBox/Bars/Cooldowns

var entity: SkirmishEntity

func configure(e: SkirmishEntity) -> void:
	entity = e
	_name_label.text = e.entity_config.entity_name
	_bar.max_value = e.entity_config.get_max_health()
	_bar.value = e.entity_config.curr_health
	var fill := HERO_FILL if e.entity_type == EntityConfig.EntityType.HERO else VILLAIN_FILL
	_bar.add_theme_stylebox_override("fill", fill)
	for ability in e.entity_config.abilities:
		var icon := MOVE_COOLDOWN_ICON.instantiate() as MoveCooldownIcon
		_cooldowns.add_child(icon)
		icon.configure(ability)
	refresh()

func refresh() -> void:
	if entity == null or not is_instance_valid(entity) or entity.entity_config == null:
		_bar.value = 0
		return
	_bar.value = entity.entity_config.curr_health
	var ai_brain := entity.brain as AIBrain
	var target: SkirmishEntity = ai_brain.target if ai_brain != null else null
	var has_target := target != null and is_instance_valid(target)
	for icon in _cooldowns.get_children():
		var cooldown_icon := icon as MoveCooldownIcon
		var ability := cooldown_icon.ability
		var cooldown_left: float = entity.ability_cooldowns.get(ability, 0.0)
		var can_use := cooldown_left <= 0.0 and ability.can_use_from(entity) \
			and has_target and ability.in_reach(entity, target)
		cooldown_icon.refresh(cooldown_left, can_use)

func set_active_highlight(active: bool) -> void:
	var stylebox := get_theme_stylebox("panel") as StyleBoxFlat
	if active:
		stylebox.border_color = ACTIVE_BORDER
		stylebox.set_border_width_all(2)
	else:
		stylebox.set_border_width_all(0)
