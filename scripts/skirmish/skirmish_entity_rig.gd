class_name SkirmishEntityRig
extends Node2D

@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var back_fist: Sprite2D = %BackFist
@onready var front_fist: Sprite2D = %FrontFist
@onready var fx_start: Marker2D = $FxStart
@onready var fx_end: Marker2D = $FxEnd

signal on_throw_release()

func _ready() -> void:
	# Grab throws release on an animation marker, so animations step with the fight logic
	anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS

func play_animation(anim_name: String):
	anim_player.play(anim_name)

func emit_throw_release():
	on_throw_release.emit()
