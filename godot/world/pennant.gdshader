shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// The pole edge stays fixed. Wind travels down the length of the ribbon.
varying float span;
// The Dungeons style passes sRGB pigments; the arcade style converts its own.
uniform bool authored_srgb = false;
void vertex() {
	span = VERTEX.x + 0.5;
	float wave = span * 6.4 - TIME * 4.1 + MODEL_MATRIX[3].x * 0.24;
	VERTEX.z += 1.67 * span * sin(wave);
	VERTEX.y = 0.5 + (VERTEX.y - 0.5) * (1.0 - 0.44 * span) + span * 0.05 * cos(wave);
}
void fragment() {
	ALBEDO = span >= 0.17 && span < 0.33 ? vec3(1.) : COLOR.rgb;
	if (authored_srgb && !OUTPUT_IS_SRGB) {
		ALBEDO = pow(ALBEDO, vec3(2.2));
	}
	ROUGHNESS = 0.93;
}
