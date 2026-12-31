shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled;

// Unlimited fake firelight: a soft additive pool on the ground around each lamp,
// brazier or lava bank. Only the six strongest per zone also get an OmniLight3D.
varying flat float phase;

void vertex() {
	phase = dot(MODEL_MATRIX[3].xz, vec2(1.31, 0.77));
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float fall = pow(clamp(1.0 - d, 0.0, 1.0), 1.9);
	float flicker = 0.93 + 0.05 * sin(TIME * 7.0 + phase) + 0.04 * sin(TIME * 13.0 + phase * 2.0);
	ALBEDO = COLOR.rgb * fall * flicker;
	// Adding light in linear space needs a softer edge for the same look.
	if (!OUTPUT_IS_SRGB) {
		ALBEDO = 1.1 * pow(ALBEDO, vec3(1.3));
	}
}
