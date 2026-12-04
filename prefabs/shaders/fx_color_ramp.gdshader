shader_type canvas_item;
render_mode blend_add;

uniform sampler2D ramp : source_color, filter_nearest, repeat_disable;
uniform float progress = 0.0;

varying vec4 modulate;

void vertex() {
	modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float value = max(tex.r, max(tex.g, tex.b));
	float heat = (value > 0.93 ? 1.0 : value > 0.78 ? 0.5 : 0.0) - progress;
	vec4 col = texture(ramp, vec2(clamp(heat, 0.0, 1.0), 0.5));
	COLOR = vec4(col.rgb, col.a * tex.a * step(0.0, heat)) * modulate;
}
