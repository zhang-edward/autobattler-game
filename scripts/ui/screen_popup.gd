class_name ScreenPopup
extends ColorRect

## Covers the screen with something to look at, until the next click or Esc.

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var click := event as InputEventMouseButton
	if event.is_action_pressed("ui_cancel") or (click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT):
		hide()
		get_viewport().set_input_as_handled()
