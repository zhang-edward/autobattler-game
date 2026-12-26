class_name SkirmishEntityRig
extends Node2D

const BLOCK_ANIM := "male-rig/block"

# The animation a block cut into: name, position, section and speed
var _blocked_anim := {}

@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var back_fist: Sprite2D = %BackFist
@onready var fx_start: Marker2D = $FxStart
@onready var fx_end: Marker2D = $FxEnd

func _ready() -> void:
	# Held fighters follow the grabber's fist, so animations step with the fight
	anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS

func play_animation(anim_name: String) -> void:
	anim_player.play(anim_name)

# A block plays during the hitstop, and the move it cut into goes on after
func set_time_scale(time_scale: float) -> void:
	var is_blocking := anim_player.assigned_animation == BLOCK_ANIM
	anim_player.speed_scale = 1.0 if is_blocking else time_scale
	if is_blocking and time_scale > 0.0:
		_resume_blocked_anim()

func play_block() -> void:
	if anim_player.assigned_animation != BLOCK_ANIM:
		_blocked_anim = {"name": anim_player.assigned_animation}
		if anim_player.is_playing():
			_blocked_anim.position = anim_player.current_animation_position
			_blocked_anim.start = anim_player.get_section_start_time()
			_blocked_anim.end = anim_player.get_section_end_time()
			_blocked_anim.speed = anim_player.get_playing_speed() / anim_player.speed_scale if anim_player.speed_scale > 0.0 else 1.0
	anim_player.play_section_with_markers(BLOCK_ANIM, "active")
	anim_player.speed_scale = 1.0

func _resume_blocked_anim() -> void:
	if not _blocked_anim.has("position"):
		# It had already finished, so hold its last frame
		anim_player.play(_blocked_anim.name)
		anim_player.seek(anim_player.current_animation_length, true, true)
		return
	anim_player.play_section(_blocked_anim.name, _blocked_anim.start, _blocked_anim.end, -1.0, _blocked_anim.speed)
	anim_player.seek(_blocked_anim.position, true, true)
