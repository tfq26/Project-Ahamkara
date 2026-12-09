shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.72, 0.02, 0.04, 1.0);

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float edge_distance = length(centered * vec2(1.0, 0.85));
	float vignette = smoothstep(0.5, 1.15, edge_distance);
	COLOR = vec4(tint.rgb, vignette * intensity);
}