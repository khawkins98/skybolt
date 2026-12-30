shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Soft blob under props. Cheap grounding that also works with shadows switched off.
uniform vec3 tint = vec3(0.06, 0.05, 0.22);
uniform float strength = 0.47;

void fragment() {
	vec2 d = abs(UV - 0.5) * 2.0;
	ALBEDO = tint;
	ALPHA = strength * (1.0 - smoothstep(0.15, 1.0, mix(length(d), max(d.x, d.y), 0.6)));
}
