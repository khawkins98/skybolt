shader_type sky;

uniform float night_mix : hint_range(0.0, 1.0) = 0.0;
uniform float nether_mix : hint_range(0.0, 1.0) = 0.0;
uniform float end_mix : hint_range(0.0, 1.0) = 0.0;
// Set where the renderer expects linear light, so the sky keeps its deep colours.
uniform bool to_linear = false;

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

	if (night_mix > 0.001) {
		// Moonlit village sky: the same clouds in deep blue, with sparse stars.
		float shape = dot(base, vec3(0.30, 0.40, 0.30));
		vec3 dusk = mix(vec3(0.20, 0.26, 0.52), vec3(0.03, 0.05, 0.17), smoothstep(0.0, 0.55, elevation));
		dusk += vec3(0.10, 0.12, 0.20) * smoothstep(0.72, 1.0, shape);
		if (v.y > 0.02) {
			float star = random2d(floor((v.xz / (0.30 + elevation)) * 74.0) + 5.3);
			dusk += vec3(0.85, 0.90, 1.0) * smoothstep(0.988, 0.999, star) * smoothstep(0.05, 0.3, elevation) * (1.0 - smoothstep(0.70, 0.9, shape));
		}
		float moon = max(dot(v, normalize(vec3(0.52, 0.62, -0.58))), 0.0);
		dusk += vec3(0.75, 0.85, 1.0) * (pow(moon, 60.0) * 0.22 + smoothstep(0.9970, 0.9978, moon));
		base = mix(base, dusk, night_mix);
	}

	if (nether_mix > 0.001) {
		vec3 n_col = mix(vec3(0.98, 0.44, 0.14), vec3(0.46, 0.12, 0.12), smoothstep(0.0, 0.42, elevation));
		n_col = mix(n_col, vec3(0.20, 0.06, 0.08), smoothstep(0.35, 0.95, elevation));
		if (v.y > 0.01) {
			vec2 nuv = 1.8 * v.xz / (0.16 + elevation);
			float ash = clouds(nuv);
			float n_op = smoothstep(0.46, 0.64, ash) * smoothstep(0.02, 0.18, elevation) * 0.55;
			n_col = mix(n_col, mix(vec3(0.38, 0.10, 0.11), vec3(1.0, 0.56, 0.20), smoothstep(0.50, 0.68, ash)), n_op);
		} else {
			vec2 muv = 2.1 * v.xz / (0.28 + abs(v.y));
			float magma = clouds(muv + vec2(4.2, -1.7));
			vec3 chasm = mix(vec3(0.72, 0.20, 0.07), vec3(0.98, 0.48, 0.12), smoothstep(0.42, 0.72, magma));
			n_col = mix(n_col, chasm, smoothstep(0.02, 0.55, -v.y));
		}
		float ember_glow = pow(max(0.0, 1.0 - abs(v.y)), 4.5);
		n_col += vec3(0.38, 0.14, 0.04) * ember_glow;
		base = mix(base, n_col, nether_mix);
	}

	if (end_mix > 0.001) {
		float abs_e = abs(v.y);
		vec3 e_col = mix(vec3(0.28, 0.11, 0.44), vec3(0.07, 0.03, 0.17), smoothstep(0.0, 0.45, abs_e));
		e_col = mix(e_col, vec3(0.03, 0.01, 0.09), smoothstep(0.40, 0.96, abs_e));
		// Extend nebula clouds and crisp stars across BOTH upper sky and downward void
		// so the 3/4 isometric camera sees cosmic space beneath floating End islands.
		vec2 euv = 1.65 * v.xz / (0.28 + abs_e);
		float neb = clouds(euv + vec2(3.1, -2.4) + sign(v.y) * 0.4);
		float n_band = smoothstep(0.44, 0.72, neb);
		e_col += mix(vec3(0.18, 0.05, 0.34), vec3(0.54, 0.18, 0.72), neb) * n_band * 0.72;
		vec2 sc = floor((v.xz / (0.30 + abs_e)) * 66.0 + vec2(v.y < 0.0 ? 19.3 : 0.0, 7.1));
		float st = random2d(sc);
		if (st > 0.985) {
			e_col += vec3(0.95, 0.88, 1.0) * smoothstep(0.985, 0.999, st) * 1.25;
		}
		float void_halo = pow(max(0.0, 1.0 - abs_e), 5.0);
		e_col += vec3(0.32, 0.10, 0.46) * void_halo * 0.55;
		base = mix(base, e_col, end_mix);
	}

	COLOR = to_linear ? pow(base, vec3(2.2)) : base;
}
