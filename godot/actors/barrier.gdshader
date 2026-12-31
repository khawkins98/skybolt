shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float time = 0.0;
void fragment() {
	float bands = smoothstep(0.55, 0.92, sin(UV.y * 34.0 - time * 5.0));
	float grid_x = smoothstep(0.86, 0.98, abs(sin(UV.x * 32.0)));
	float edge = smoothstep(0.40, 0.50, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
	ALBEDO = mix(vec3(0.08, 0.72, 1.0), vec3(0.85, 1.0, 1.0), bands * 0.55 + edge * 0.8 + grid_x * 0.35);
	ALPHA = clamp(0.28 + bands * 0.22 + grid_x * 0.16 + edge * 0.42, 0.0, 0.85);
}
