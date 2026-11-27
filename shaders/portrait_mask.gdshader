shader_type canvas_item;

void fragment() {
	vec4 portrait = texture(TEXTURE, UV);
	portrait.a *= 1.0 - smoothstep(0.475, 0.495, length(UV - vec2(0.5)));
	COLOR = portrait;
}
