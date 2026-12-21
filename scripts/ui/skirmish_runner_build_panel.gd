class_name SkirmishRunnerBuildPanel
extends PanelContainer

signal build_changed

const ABILITIES_PATH := "res://abilities/"

@export var entity_type: EntityConfig.EntityType

@onready var _title_label: Label = %TitleLabel
@onready var _moves: GridContainer = %Moves
@onready var _reaction: OptionButton = %Reaction
@onready var _assist: OptionButton = %Assist
@onready var _archetype: OptionButton = %Archetype
## Every move's mastery rank (Mastery), for testing how ranks play.
@onready var _rank: SpinBox = %Rank

var _move_toggles: Dictionary[Ability, CheckBox] = {}

func _ready() -> void:
	_title_label.text = _build_name()
	_build_move_toggles()
	_build_reaction_picker()
	_build_assist_picker()
	_archetype.add_item("Any")
	for archetype in Ability.Archetype.values():
		_archetype.add_item(Ability.archetype_name(archetype))
	_archetype.item_selected.connect(_on_archetype_selected.unbind(1))

func has_moves() -> bool:
	return not _selected_abilities().is_empty()

func build_config() -> EntityConfig:
	var config: EntityConfig = EntityGenerator.generate_random_entity_configs(1, entity_type)[0]
	config.entity_name = _build_name()
	if _archetype.selected > 0:
		config.archetype = (_archetype.selected - 1) as Ability.Archetype
	config.curr_health = config.get_max_health()
	config.abilities = _selected_abilities()
	config.reaction = _picked_reaction()
	config.assist_move = LeagueGenerator.all_assists()[_assist.selected - 1] if _assist.selected > 0 else null
	var rank := int(_rank.value)
	for ability in config.abilities:
		config.ranks[Mastery.move_key(ability)] = rank
	for key in [Mastery.ASSIST, Mastery.REACTION, Mastery.SUPER]:
		config.ranks[key] = mini(rank, Mastery.MAX_SUPPORT_RANK)
	return config

func _build_move_toggles() -> void:
	for file_name in ResourceLoader.list_directory(ABILITIES_PATH):
		if not file_name.ends_with(".tres"):
			continue
		var ability := load(ABILITIES_PATH + file_name) as Ability
		if ability == null:
			continue
		var toggle := CheckBox.new()
		toggle.text = "%s (%s, %s)" % [ability.ability_name, Ability.AttackType.keys()[ability.attack_type].capitalize(),
				", ".join(ability.roles.map(func(r): return Ability.Role.keys()[r][0]))]
		toggle.tooltip_text = ability.get_description()
		toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggle.toggled.connect(_on_build_changed.unbind(1))
		_moves.add_child(toggle)
		_move_toggles[ability] = toggle

func _build_reaction_picker() -> void:
	_reaction.add_item("None")
	for reaction in LeagueGenerator.all_reactions():
		_reaction.add_item(reaction.reaction_name)
		_reaction.set_item_tooltip(_reaction.item_count - 1, reaction.get_description())
	_reaction.item_selected.connect(_on_build_changed.unbind(1))

func _build_assist_picker() -> void:
	_assist.add_item("None")
	for assist in LeagueGenerator.all_assists():
		_assist.add_item(assist.ability_name)
		_assist.set_item_tooltip(_assist.item_count - 1, MoveInfo.for_assist(assist, null).description)
	_assist.item_selected.connect(_on_build_changed.unbind(1))

func _picked_reaction() -> ReactionAbility:
	return LeagueGenerator.all_reactions()[_reaction.selected - 1] if _reaction.selected > 0 else null

## Shows only the chosen archetype's moves; the others are unticked.
func _on_archetype_selected() -> void:
	for ability in _move_toggles:
		var toggle := _move_toggles[ability]
		toggle.visible = _archetype.selected == 0 or ability.available_to((_archetype.selected - 1) as Ability.Archetype)
		if not toggle.visible:
			toggle.button_pressed = false
	_on_build_changed()

func _selected_abilities() -> Array[Ability]:
	var abilities: Array[Ability] = []
	for ability in _move_toggles:
		if _move_toggles[ability].button_pressed:
			abilities.append(ability)
	return abilities

func _build_name() -> String:
	return EntityConfig.EntityType.keys()[entity_type].capitalize()

func _on_build_changed() -> void:
	build_changed.emit()
