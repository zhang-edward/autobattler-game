class_name HeroDialog
extends Control

## Base for the pop-ups about one hero's training (TrainingResultDialog,
## LearnAttackDialog): the dimmed backdrop, a gold-bordered panel, the hero's
## header and one button at the bottom right. Emits `finished` and closes.

signal finished

var hero: Hero


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var content := _content()
	content.custom_minimum_size.x = _panel_width() - 64
	var panel := UIStyle.panel(content, 32)
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.border_color = UIStyle.GOLD
	s.set_corner_radius_all(14)
	center.add_child(panel)


func _panel_width() -> float:
	return 600.0


func _content() -> Control:
	return Control.new()


## The hero's portrait, `kicker` ("TRAINED"), name, stars, type and age.
func _hero_header(kicker: String) -> Control:
	var top := UIStyle.hbox(16)
	top.add_child(UIStyle.portrait(hero, 72))
	var title := UIStyle.vbox(0)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_child(UIStyle.label(kicker, 14, UIStyle.GOLD, 800))
	title.add_child(UIStyle.label(hero.hero_name, 32, UIStyle.TEXT, 800))
	var sub := UIStyle.hbox(6)
	sub.add_child(UIStyle.stars(hero.stars, 15))
	sub.add_child(UIStyle.label("%s · Age %d" % [hero.type_text(), hero.age], 15, UIStyle.MUTED))
	title.add_child(sub)
	top.add_child(title)
	return top


## A row with the pop-up's button at its right end.
func _bottom_row(button: Button) -> Control:
	var bottom := UIStyle.hbox(0)
	bottom.add_child(UIStyle.spacer())
	button.custom_minimum_size = Vector2(150, 54)
	bottom.add_child(button)
	return bottom


func _close() -> void:
	finished.emit()
	queue_free()
