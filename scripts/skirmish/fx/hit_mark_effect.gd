class_name HitMarkEffect
extends AnimatedSprite2D

func init(ramp: GradientTexture1D) -> void:
	(material as ShaderMaterial).set_shader_parameter("ramp", ramp)

func _ready() -> void:
	animation_finished.connect(queue_free)
	play()

func _process(_delta: float) -> void:
	var t := (frame + frame_progress) / sprite_frames.get_frame_count(animation)
	(material as ShaderMaterial).set_shader_parameter("progress", lerpf(0.5, 1.0, t))
	modulate.a = 1.0 - t
