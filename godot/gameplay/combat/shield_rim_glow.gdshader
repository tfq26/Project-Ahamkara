shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;

uniform vec4 rim_color : source_color = vec4(0.75, 0.9, 1.0, 1.0);
uniform float intensity = 1.0;
uniform float rim_power = 2.2;
uniform float rim_grow = 0.015;
uniform float alpha_scale = 0.9;

void vertex() {
	VERTEX += NORMAL * rim_grow;
}

void fragment() {
	float facing = clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(facing, rim_power);
	ALBEDO = rim_color.rgb * intensity;
	ALPHA = clamp(rim * alpha_scale, 0.0, 1.0) * clamp(intensity, 0.0, 1.0);
}