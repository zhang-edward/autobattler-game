class_name HitSmearEffect
extends Sprite2D

const LEAD_SECONDS := 0.05
const FULL_SECONDS := 0.05
const DECAY_SECONDS := 0.05

var entity: SkirmishEntity
var elapsed := 0.0

func init(entity_: SkirmishEntity, ramp: GradientTexture1D, smear_texture: Texture2D, smear_flip: bool, elapsed_: float) -> void:
	entity = entity_
	elapsed = elapsed_
	if smear_texture != null:
		texture = smear_texture
	flip_v = smear_flip
	(material as ShaderMaterial).set_shader_parameter("ramp", ramp)

func _process(delta: float) -> void:
	elapsed += delta * entity.hitstop_scale
	if elapsed >= LEAD_SECONDS + FULL_SECONDS + DECAY_SECONDS:
		queue_free()
		return
	if elapsed >= LEAD_SECONDS + FULL_SECONDS:
		frame = 2
		return
	frame = 0 if elapsed < LEAD_SECONDS else 1
	var parent := get_parent() as Node2D
	var from := parent.to_local(entity.rig.fx_start.global_position)
	var to := parent.to_local(entity.rig.fx_end.global_position)
	position = (from + to) * 0.5
	rotation = (to - from).angle()
	scale.x = (to - from).length() * hframes / texture.get_width()
