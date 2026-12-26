class_name HeroBar
extends HBoxContainer

## The hero's health and fatigue at the top of the screen.

var _hero: SkirmishEntity

@onready var _fatigue_bar: FatigueBar = %HeroFatigueBar
@onready var _bar: ProgressBar = %HeroHealthBar
@onready var _label: Label = %HeroHealthLabel

func configure(hero: SkirmishEntity) -> void:
	_hero = hero
	hero.has_top_bar = true
	_bar.max_value = hero.entity_config.get_max_health()
	_fatigue_bar.configure(hero)

func _process(_delta: float) -> void:
	var health := _hero.entity_config.curr_health
	_bar.value = health
	_label.text = "%d / %d" % [health, roundi(_bar.max_value)]
