shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never;

uniform vec3 tint : source_color = vec3(.15, .95, 1.0);
uniform float time;
uniform float strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float facing = max(dot(NORMAL, VIEW), 0.0);
	float contour = pow(1.0 - facing, 3.2);
	float wave = smoothstep(.925, .985, cos(UV.y * 14.0 - time * 3.0));
	ALBEDO = tint;
	ALPHA = (.032 + contour * .96 + wave * .095) * strength;
}
