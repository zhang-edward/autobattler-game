class_name EnemyPreview
extends VBoxContainer

@export var stat_label_scene: PackedScene
@onready var stat_grid: GridContainer = %StatContainer
@onready var level_value: Label = %LevelValue
@onready var power_type: Label = %PowerType
@onready var enemy_name: Label = %EnemyName
@onready var health_bar: HealthBar = %HealthBar
@onready var special_moves_label: Label = %SpecialMovesLabel
@onready var special_moves: SpecialAbilityGrid = %SpecialMoves

func configure(config: EntityConfig):
	enemy_name.text = config.entity_name
	health_bar.configure(config)
	level_value.text = str(config.level)
	power_type.text = GameVariables.get_label_from_power_type(config.entity_power_type)
	for c in stat_grid.get_children():
		c.queue_free()
	add_stat_label("STR", config.strength)
	add_stat_label("AGI", config.agility)
	add_stat_label("DEF", config.defense)
	add_stat_label("REC", config.recovery)
	special_moves.configure_from_abilities(config.abilities)

func add_stat_label(stat_name: String, stat_value: int):
	var stat_label = stat_label_scene.instantiate() as StatLabel
	stat_grid.add_child(stat_label)
	stat_label.configure(stat_name, stat_value)
