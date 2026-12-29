shader_type sky;

// Layer two altitude bands of sunlit cumulus above a pale horizon. The
// cloud lining is lit from screen left in the opening view, like the world.
float random2d(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise2d(vec2 p) {
	vec2 a = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(random2d(a), random2d(a + vec2(1.,0.)), f.x),
		mix(random2d(a + vec2(0.,1.)), random2d(a + vec2(1.)), f.x),
		f.y
	);
}

float clouds(vec2 p) {
	float q = noise2d(p) * 0.5;
	q += noise2d(p * 2.11 + 12.5) * 0.29;
	q += noise2d(p * 4.7 - 2.2) * 0.14;
	q += noise2d(p * 9.7 - 9.4) * 0.07;
	return q;
}

void sky() {
	vec3 v = EYEDIR;
	float elevation = max(0.0, v.y);
	vec3 base = mix(vec3(0.71,0.93,1.),vec3(0.26,0.72,1.0),smoothstep(0.0,0.27,elevation));
	base = mix(base,vec3(0.025,0.32,0.88),smoothstep(0.14,0.93,elevation));
	if(v.y>0.02) {
		vec2 uv = 1.47 * v.xz / (0.12 + elevation);
		float density = clouds(uv);
		float rim = clouds(uv + vec2(0.06,0.11));
		float opacity = smoothstep(0.52,0.62,density) * smoothstep(0.03,0.16,elevation);
		float glow = smoothstep(-0.02,0.05,density - rim);
		vec3 hue = mix(vec3(0.80,0.89,0.99), vec3(1.0,0.995,0.95),glow);
		base = mix(base,hue,opacity);
	} else {
		base = mix(base,vec3(0.41,0.68,0.98),smoothstep(0.03,0.84,-v.y));
	}
	float sun = max(dot(v,normalize(vec3(-0.74,0.95,0.4))),0.0);
	base += vec3(1.0,0.88,0.64)*(pow(sun,21.) * 0.27 + pow(sun,190.) * 0.72 + smoothstep(0.9978,0.9985,sun));
	COLOR = base;
}
