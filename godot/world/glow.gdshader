shader_type spatial;
render_mode unshaded, shadows_disabled;

// Lanterns, flames, runes and crystals. INSTANCE_CUSTOM.x: 0 steady, 1 flame, 2 pulse.
// INSTANCE_CUSTOM.y scales the energy that feeds the bloom pass.
varying flat vec3 trait;
varying float rise;

void vertex() {
	vec3 dims = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	float bevel = min(0.05, 0.2 * min(dims.x, min(dims.y, dims.z)));
	VERTEX -= sign(VERTEX) * (vec3(1.0) - abs(NORMAL)) * bevel / max(dims, vec3(0.001));
	float phase = dot(MODEL_MATRIX[3].xyz, vec3(1.7, 2.3, 1.1));
	trait = vec3(INSTANCE_CUSTOM.xy, phase);
	rise = VERTEX.y + 0.5;
	if (INSTANCE_CUSTOM.x > 0.5 && INSTANCE_CUSTOM.x < 1.5) {
		float lick = 0.82 + 0.22 * sin(TIME * 9.0 + phase) + 0.10 * sin(TIME * 17.0 + phase * 2.1);
		VERTEX.y = -0.5 + rise * lick;
		VERTEX.xz *= 1.0 - 0.34 * rise;
		VERTEX.x += rise * rise * 0.18 * sin(TIME * 6.0 + phase * 1.3);
	}
}

void fragment() {
	vec3 col = COLOR.rgb;
	float energy = trait.y;
	if (trait.x > 0.5 && trait.x < 1.5) {
		col = mix(col * vec3(1.15, 1.35, 1.6), col * vec3(1.0, 0.62, 0.45), rise);
		energy *= 0.92 + 0.12 * sin(TIME * 13.0 + trait.z);
	} else if (trait.x > 1.5) {
		energy *= 0.86 + 0.20 * sin(TIME * 1.9 + trait.z * 0.4);
	}
	ALBEDO = col * energy;
	// Pigments are authored in sRGB. Vulkan and D3D12 light them in linear space.
	if (!OUTPUT_IS_SRGB) {
		ALBEDO = pow(ALBEDO, vec3(2.2));
	}
}
