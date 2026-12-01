class_name StatusIcon
extends HBoxContainer

@onready var _icon: TextureRect = $Icon
@onready var _stacks_label: Label = $StacksLabel

func configure(status: Status) -> void:
	_icon.modulate = status.color
	if status.icon != null:
		_icon.texture = status.icon
	tooltip_text = status.get_description()

func refresh(stacks: int) -> void:
	_stacks_label.text = str(stacks)
