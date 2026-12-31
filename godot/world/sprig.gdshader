shader_type spatial;
render_mode diffuse_lambert, specular_disabled, shadows_disabled;

// Grass blades, ferns, flowers and vines. They sway at the tip and borrow the ground
// normal so dense clumps blend into the turf instead of sparkling.
varying float tip;

void vertex() {
	tip = VERTEX.y + 0.5;
	vec3 at = MODEL_MATRIX[3].xyz;
	float height = length(MODEL_MATRIX[1].xyz);
	float gust = sin(TIME * 1.6 + at.x * 0.45 + at.z * 0.31) + 0.5 * sin(TIME * 2.9 + at.x * 1.3);
	float width = max(length(MODEL_MATRIX[0].xyz), 0.02);
	VERTEX.x += tip * tip * gust * min(0.075 * height, 0.09) / width;
	VERTEX.xz *= 1.0 - 0.35 * tip * step(height, 0.9);
	NORMAL = normalize(vec3(NORMAL.x * 0.35, 1.0, NORMAL.z * 0.35));
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(0.62, 1.12, tip);
	// Pigments are authored in sRGB. Vulkan and D3D12 light them in linear space.
	if (!OUTPUT_IS_SRGB) {
		ALBEDO = pow(ALBEDO, vec3(2.2));
	}
	ROUGHNESS = 1.0;
}
