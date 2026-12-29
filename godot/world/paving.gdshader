shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
varying vec3 world_p;
void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float noise2d(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

void fragment() {
	vec2 grid = world_p.xz / vec2(1.86,1.3);
	grid.x += 0.47 * floor(grid.y);
	vec2 edge = abs(fract(grid)-0.5);
	float seam = smoothstep(0.455,0.499,max(edge.x,edge.y));
	float tile = noise2d(floor(grid));
	float fleck = noise2d(floor(grid*17.));
	float fade = 1.-smoothstep(8.,39.,distance(CAMERA_POSITION_WORLD,world_p));
	vec3 warm = mix(vec3(0.918,0.816,0.728),vec3(1.,1.,1.),tile);
	ALBEDO = COLOR.rgb * warm * (1.-fade*(0.1*seam+0.07*step(0.95,fleck)));
	ROUGHNESS = 1.0;
}
