class_name HitSparkEffect
extends AnimatedSprite2D

func init(ramp: GradientTexture1D) -> void:
	(material as ShaderMaterial).set_shader_parameter("ramp", ramp)

func _ready() -> void:
	animation_finished.connect(queue_free)
	play(Array(sprite_frames.get_animation_names()).pick_random())

func _process(_delta: float) -> void:
	var t := (frame + frame_progress) / sprite_frames.get_frame_count(animation)
	(material as ShaderMaterial).set_shader_parameter("progress", lerpf(0, 0.5, t))
