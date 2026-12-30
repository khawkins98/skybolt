shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, depth_draw_never, cull_back, shadows_disabled;

// Beacon shafts over End Crystals and sunbeams between forest canopies.
varying float rise;

void vertex() {
	rise = VERTEX.y + 0.5;
}

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fade = pow(1.0 - rise, 1.5) * smoothstep(0.0, 0.04, rise);
	ALBEDO = COLOR.rgb * fade * face * (0.88 + 0.12 * sin(TIME * 2.1 + rise * 9.0));
	// Adding light in linear space needs a softer edge for the same look.
	if (!OUTPUT_IS_SRGB) {
		ALBEDO = 1.1 * pow(ALBEDO, vec3(1.3));
	}
}
