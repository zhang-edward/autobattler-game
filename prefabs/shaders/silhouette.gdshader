shader_type canvas_item;

// Draws a texture's shape in one flat colour: the colour it's drawn with.

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR = vec4(tint.rgb, texture(TEXTURE, UV).a * tint.a);
}
