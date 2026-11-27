shader_type canvas_item;

uniform float reveal_amount : hint_range(0.0, 1.0) = 1.0;
uniform float shimmer_position : hint_range(-0.25, 1.25) = 1.0;
uniform vec4 accent : source_color = vec4(0.24, 0.95, 0.91, 1.0);
uniform float glow_strength : hint_range(0.0, 1.0) = 0.35;

void fragment() {
    vec4 art = texture(TEXTURE, UV);
    float reveal_edge = smoothstep(reveal_amount - 0.025, reveal_amount, UV.x);
    float edge_glow = (1.0 - reveal_edge) * step(UV.x, reveal_amount + 0.035);
    float shimmer = exp(-pow((UV.x - shimmer_position) * 11.0, 2.0));
    float top_light = smoothstep(0.75, 0.0, UV.y) * 0.08;

    art.rgb += accent.rgb * edge_glow * glow_strength * 1.8;
    art.rgb += vec3(0.75, 1.0, 1.0) * shimmer * 0.16;
    art.rgb += accent.rgb * top_light;
    art.a *= step(UV.x, reveal_amount);
    COLOR = art;
}
