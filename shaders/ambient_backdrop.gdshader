shader_type canvas_item;

uniform vec4 accent : source_color = vec4(0.15, 0.9, 0.88, 1.0);
uniform float time_scale = 0.16;
uniform float intensity : hint_range(0.0, 1.0) = 0.35;

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

void fragment() {
    vec2 uv = UV;
    float t = TIME * time_scale;
    float beam = 0.0;
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        float center = 0.28 + fi * 0.19 + sin(t + fi * 1.7) * 0.045;
        float width = 0.055 + fi * 0.018;
        beam += smoothstep(width, 0.0, abs(uv.x + uv.y * 0.17 - center));
    }

    vec2 cell = floor(vec2(uv.x * 38.0, uv.y * 24.0));
    vec2 local = fract(vec2(uv.x * 38.0, uv.y * 24.0)) - 0.5;
    float seed = hash(cell);
    float twinkle = max(0.0, sin(TIME * (0.55 + seed * 1.4) + seed * 38.0));
    float dot_alpha = smoothstep(0.09, 0.0, length(local)) * step(0.82, seed) * twinkle;

    float vignette = smoothstep(1.0, 0.2, distance(uv, vec2(0.5)));
    vec3 rgb = accent.rgb * beam * 0.17 + vec3(0.56, 0.95, 1.0) * dot_alpha * 0.45;
    float alpha = (beam * 0.045 + dot_alpha * 0.6) * intensity * vignette;
    COLOR = vec4(rgb, alpha);
}
