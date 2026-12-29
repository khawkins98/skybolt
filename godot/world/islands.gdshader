shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Stable world-space texture, snapped to small blocks to match the island geometry.
varying vec3 world_p;
varying vec3 world_n;
varying float top;

float grain(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

void vertex(){
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	top = VERTEX.y + 0.5;
}

void fragment(){
	vec3 n = abs(world_n);
	vec2 grid = (n.y > 0.75) ? world_p.xz : (n.z > n.x ? world_p.xy : world_p.zy);
	float d = distance(CAMERA_POSITION_WORLD, world_p);
	float near = clamp(1.0 - d * 0.022, 0., 1.);
	float speck = grain(floor(grid * 9.0));
	float tile = grain(floor(grid * 1.4));
	vec3 shade = mix(vec3(0.78, 0.81, 0.94), vec3(1.), top);
	vec3 base = COLOR.rgb * shade * (0.945 + tile * 0.083 + near * (speck - 0.42) * 0.085);
	ALBEDO = base;
	ROUGHNESS = 0.96;
}
