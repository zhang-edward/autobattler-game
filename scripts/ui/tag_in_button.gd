class_name TagInButton
extends PanelContainer

@onready var button: Button = $Button
@onready var hero_name_label: Label = %HeroName
@onready var tag_label: Label = %TagLabel
var hero_to_switch_to: SkirmishEntity

signal on_click(hero: SkirmishEntity)

func _ready() -> void:
	button.pressed.connect(click)
	
func click():
	print("Clicked!")
	on_click.emit(hero_to_switch_to)

func init(entity: SkirmishEntity):
	hero_to_switch_to = entity
	hero_name_label.text = entity.entity_config.entity_name

func refresh(cooldown_left: float, can_tag: bool) -> void:
	tag_label.text = ("Tag In (%d)" % ceili(cooldown_left)) if cooldown_left > 0.0 else "Tag In"
	button.disabled = not can_tag
	modulate.a = 1.0 if can_tag else 0.5
