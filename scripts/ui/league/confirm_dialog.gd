class_name ConfirmDialog
extends Control

## A small yes/no pop-up: a title, a line of text, Cancel and a confirm
## button. `danger` makes the confirm button red (e.g. Waive).

signal confirmed

const PANEL_WIDTH := 620.0

var title := ""
var body := ""
var confirm_text := "CONFIRM"
var danger := false


static func create(title_: String, body_: String, confirm_text_: String, danger_ := false) -> ConfirmDialog:
	var dialog := ConfirmDialog.new()
	dialog.title = title_
	dialog.body = body_
	dialog.confirm_text = confirm_text_
	dialog.danger = danger_
	return dialog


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

	var v := UIStyle.vbox(14)
	v.custom_minimum_size.x = PANEL_WIDTH - 64
	v.add_child(UIStyle.label(title, 28, UIStyle.TEXT, 700))
	var text := UIStyle.label(body, 18, UIStyle.TEXT.darkened(0.08))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(text)
	v.add_child(RosterScreen._gap(6))
	var buttons := UIStyle.hbox(12)
	buttons.add_child(UIStyle.spacer())
	var cancel := UIStyle.secondary_button("Cancel", 19)
	cancel.custom_minimum_size = Vector2(130, 56)
	cancel.pressed.connect(queue_free)
	buttons.add_child(cancel)
	var ok := UIStyle.primary_button(confirm_text, 20)
	ok.custom_minimum_size = Vector2(180, 56)
	if danger:
		for state in ["normal", "hover", "pressed"]:
			var s := UIStyle.box(UIStyle.LOSS.darkened(0.1 if state == "normal" else 0.0), 10, UIStyle.LOSS, 0)
			s.content_margin_left = 20
			s.content_margin_right = 20
			ok.add_theme_stylebox_override(state, s)
	ok.pressed.connect(func() -> void:
		confirmed.emit()
		queue_free())
	buttons.add_child(ok)
	v.add_child(buttons)

	var panel := UIStyle.panel(v, 32)
	var s := panel.get_theme_stylebox("panel") as StyleBoxFlat
	s.border_color = (UIStyle.LOSS if danger else UIStyle.PLAYER).darkened(0.2)
	s.set_border_width_all(2)
	s.set_corner_radius_all(16)
	center.add_child(panel)
