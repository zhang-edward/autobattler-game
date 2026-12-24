class_name LearnAttackDialog
extends HeroDialog

## The attacks a hero can learn from a session they've paid for: pick one
## and press Learn (Training.learn_attack).

var _choices: Array[Ability] = []
var _picked: Ability
var _cards: Array[PanelContainer] = []
var _learn: Button


static func create(hero_: Hero, choices_: Array[Ability]) -> LearnAttackDialog:
	var dialog := LearnAttackDialog.new()
	dialog.hero = hero_
	dialog._choices = choices_
	return dialog


func _panel_width() -> float:
	return 960.0


func _content() -> Control:
	var v := UIStyle.vbox(22)
	v.add_child(_hero_header("NEW ATTACK"))
	var grid := GridContainer.new()
	grid.columns = _choices.size()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	var config := EntityConfig.from_hero(hero)
	for ability in _choices:
		grid.add_child(_choice_card(ability, config))
	v.add_child(grid)
	_learn = UIStyle.primary_button("Learn", 19)
	_learn.disabled = true
	_learn.pressed.connect(func() -> void:
		Training.learn_attack(hero, _picked)
		_close())
	v.add_child(_bottom_row(_learn))
	return v


func _choice_card(ability: Ability, config: EntityConfig) -> Control:
	var info := MoveInfo.for_ability(ability, config)
	var v := UIStyle.vbox(10)
	var head := UIStyle.hbox(8)
	var name := UIStyle.label(info.move_name, 18, UIStyle.TEXT, 800)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name)
	var type := UIStyle.pill(Ability.AttackType.keys()[ability.attack_type].capitalize(), UIStyle.BADGE, true, 11)
	type.text_color = UIStyle.TEXT.darkened(0.1)
	type.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(type)
	v.add_child(head)
	v.add_child(UIStyle.label(info.subline, 12, UIStyle.MUTED))
	var description := UIStyle.label(info.description, 13, UIStyle.TEXT.darkened(0.15))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.x = 240
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(description)
	var numbers := UIStyle.hbox(14)
	numbers.add_child(UIStyle.label(info.power, 13, UIStyle.TEXT, 700))
	numbers.add_child(UIStyle.label("%s cooldown" % TrainingResultDialog.seconds(config.cooldown_of(ability)), 13, UIStyle.MUTED))
	v.add_child(numbers)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(270, 190)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_child(v)
	UIStyle.ignore_mouse(v)
	_cards.append(card)
	_style_card(card, false)
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_pick(ability, card))
	return card


func _pick(ability: Ability, card: PanelContainer) -> void:
	_picked = ability
	for c in _cards:
		_style_card(c, c == card)
	_learn.disabled = false


func _style_card(card: PanelContainer, selected: bool) -> void:
	var s := UIStyle.box(UIStyle.PLAYER_ROW if selected else UIStyle.PANEL_RAISED, 10, UIStyle.PLAYER if selected else UIStyle.BORDER, 2 if selected else 1)
	s.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", s)
