shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Adventure roofs and foliage can sit between the overhead camera and
// the runner. Cut away only that small cone, leaving opaque geometry
// elsewhere so close-up trees still self-occlude and cast shadows.
uniform vec3 runner;
varying vec3 world_p;
varying float top;

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	top = VERTEX.y + 0.5;
}

void fragment() {
	vec3 delta = world_p - runner;
	vec3 sight = CAMERA_POSITION_WORLD - runner;
	if (PROJECTION_MATRIX[3].w == 0.0 && delta.y > -0.75 && sight.y < 55.0) {
		float along = dot(delta, sight) / dot(sight, sight);
		if (along > 0.01) {
			float radius = length(delta - sight * along) / max(0.1, 1.0 - along);
			float mask = 1.0 - smoothstep(1.0, 2.3, radius);
			if (mask > fract(dot(floor(FRAGCOORD.xy), vec2(0.75, 0.4375)))) {
				discard;
			}
		}
	}
	ALBEDO = COLOR.rgb * mix(vec3(0.8, 0.85, 0.94), vec3(1.0), top);
	ROUGHNESS = 0.92;
}
