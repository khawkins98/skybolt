shader_type sky;

uniform float nether_mix : hint_range(0.0, 1.0) = 0.0;
uniform float end_mix : hint_range(0.0, 1.0) = 0.0;

// Layer two altitude bands of sunlit cumulus above a pale horizon. Blend smoothly
// into crimson-amber Nether skies and star-lit obsidian-violet End void skies.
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

	if (nether_mix > 0.001) {
		vec3 n_col = mix(vec3(0.96, 0.36, 0.12), vec3(0.38, 0.07, 0.09), smoothstep(0.0, 0.42, elevation));
		n_col = mix(n_col, vec3(0.16, 0.04, 0.07), smoothstep(0.35, 0.95, elevation));
		if (v.y > 0.01) {
			vec2 nuv = 1.8 * v.xz / (0.16 + elevation);
			float ash = clouds(nuv);
			float n_op = smoothstep(0.46, 0.64, ash) * smoothstep(0.02, 0.18, elevation) * 0.58;
			n_col = mix(n_col, mix(vec3(0.34, 0.08, 0.10), vec3(0.98, 0.48, 0.16), smoothstep(0.50, 0.68, ash)), n_op);
		} else {
			n_col = mix(n_col, vec3(0.55, 0.12, 0.08), smoothstep(0.02, 0.70, -v.y));
		}
		float ember_glow = pow(max(0.0, 1.0 - abs(v.y)), 5.0);
		n_col += vec3(0.35, 0.10, 0.02) * ember_glow;
		base = mix(base, n_col, nether_mix);
	}

	if (end_mix > 0.001) {
		vec3 e_col = mix(vec3(0.24, 0.09, 0.36), vec3(0.06, 0.03, 0.14), smoothstep(0.0, 0.45, elevation));
		e_col = mix(e_col, vec3(0.02, 0.01, 0.07), smoothstep(0.40, 0.96, elevation));
		if (v.y > -0.15) {
			vec2 euv = 1.65 * v.xz / (0.25 + elevation);
			float neb = clouds(euv + vec2(3.1, -2.4));
			float n_band = smoothstep(0.48, 0.70, neb) * smoothstep(-0.1, 0.35, v.y);
			e_col += mix(vec3(0.16, 0.04, 0.28), vec3(0.48, 0.16, 0.64), neb) * n_band * 0.65;
			vec2 sc = floor((v.xz / (0.35 + elevation)) * 68.0);
			float st = random2d(sc);
			if (st > 0.986 && v.y > 0.04) {
				e_col += vec3(0.95, 0.86, 1.0) * smoothstep(0.986, 0.999, st) * 1.15;
			}
		} else {
			e_col = mix(e_col, vec3(0.12, 0.05, 0.20), smoothstep(0.05, 0.75, -v.y));
		}
		float void_halo = pow(max(0.0, 1.0 - abs(v.y)), 6.0);
		e_col += vec3(0.28, 0.08, 0.38) * void_halo * 0.55;
		base = mix(base, e_col, end_mix);
	}

	COLOR = base;
}
