class_name HeroOutline
extends Node2D

## An outline around a whole fighter, in their health bar's colour. The rig is
## made of separate body parts, so this draws all their shapes in one flat
## colour behind them, shifted WIDTH each way: only the edge of the
## silhouette shows.

# TUNE: in pixels.
const WIDTH := 4.0
const DIRECTIONS := 12
## Under every body part (their animations use layers -2 to 1).
const LAYER := -3
const SILHOUETTE := preload("res://prefabs/shaders/silhouette.gdshader")

static var _material: ShaderMaterial

var color := Color.WHITE
var _entity: SkirmishEntity
var _parts: Array[Sprite2D] = []


static func create(entity: SkirmishEntity) -> HeroOutline:
	var outline := HeroOutline.new()
	outline._entity = entity
	for part in entity.rig.find_children("*", "Sprite2D"):
		outline._parts.append(part)
	outline.z_index = LAYER
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SILHOUETTE
	outline.material = _material
	# The fighter changes pose as a super's cutscene pauses the fight
	outline.process_mode = Node.PROCESS_MODE_ALWAYS
	return outline


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	# While a fighter fades, their body is see-through: fade the fill behind
	# it faster so it doesn't show.
	var body_alpha := _entity.rig.modulate.a
	modulate.a = pow(body_alpha, 3.0) * pow(_entity.modulate.a, 2.0)
	queue_redraw()


func _draw() -> void:
	var to_local := get_global_transform().affine_inverse()
	for part in _parts:
		if not part.is_visible_in_tree():
			continue
		var shape := to_local * part.get_global_transform()
		for i in DIRECTIONS:
			var shift := Vector2.from_angle(TAU * i / DIRECTIONS) * WIDTH
			draw_set_transform_matrix(shape.translated(shift))
			draw_texture(part.texture, part.get_rect().position, color)
