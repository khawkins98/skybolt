shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 charge : source_color = vec3(0.0);
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
// Metres from the lens inside which a giant turns ghostly. Each camera measures
// its own distance, so the rear view still shows the pursuer in full.
uniform float lens_gap = 0.0;
uniform vec3 armor_tint : source_color = vec3(0.0);
uniform float armor_mix : hint_range(0.0, 1.0) = 0.0;
uniform float armor_metal : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// Dither occluders without sorting the overlapping parts of a moving rig.
	float seen = opacity;
	if (lens_gap > 0.0 && !IN_SHADOW_PASS) {
		seen *= mix(0.14, 1.0, smoothstep(lens_gap * 0.82, lens_gap, length(VERTEX)));
	}
	if (seen < 0.999 && fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(.06711, .00584)))) > seen) {
		discard;
	}
	vec3 pigment = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	float use_armor = (armor_mix > 0.001 && UV.x >= 0.22 && UV.y < 0.25) ? armor_mix : 0.0;
	ALBEDO = mix(pigment, armor_tint, use_armor);
	ROUGHNESS = mix(UV.x, 0.20, use_armor * 0.65);
	METALLIC = max(UV.x < .25 ? .20 : .04, armor_metal * (use_armor > 0.0 ? 1.0 : 0.0));
	EMISSION = pigment * UV.y;
	// Thin cool edge on the ceramic armour, strongest on the glossy visor.
	float rim = pow(1.0 - max(0.0, dot(NORMAL, VIEW)), 3.5);
	EMISSION += vec3(.08,.27,.54) * rim * (0.62 - UV.x);
	EMISSION += charge * (.12 + rim * 1.6);
	if (UV.x < .165) {
		// Visor glass reflects a pale sky along its upper edge.
		vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
		EMISSION += vec3(.016,.054,.107) * smoothstep(.12,.52,ray.y);
	}
}
