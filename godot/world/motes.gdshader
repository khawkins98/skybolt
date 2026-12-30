shader_type spatial;
render_mode unshaded, shadows_disabled;

// Looping particle cubes animated entirely on the GPU: no nodes, no per-frame script.
// INSTANCE_CUSTOM: x kind, y phase, z travel height (m), w drift radius (m).
// Kinds: 0 ember, 1 smoke, 2 firefly, 3 drifting petal, 4 End sparkle, 5 water spray.
varying float glow;

void vertex() {
	int kind = int(INSTANCE_CUSTOM.x + 0.5);
	float phase = INSTANCE_CUSTOM.y;
	float reach = INSTANCE_CUSTOM.z;
	float drift = INSTANCE_CUSTOM.w;
	float rate = 0.30;
	if (kind == 1) { rate = 0.17; }
	else if (kind == 2) { rate = 0.10; }
	else if (kind == 3) { rate = 0.075; }
	else if (kind == 4) { rate = 0.09; }
	else if (kind == 5) { rate = 0.95; }
	float t = fract(TIME * rate * (0.8 + 0.4 * fract(phase * 7.13)) + phase);
	float swing = TIME * (0.7 + fract(phase * 3.7)) + phase * 40.0;
	vec3 offset = vec3(sin(swing), 0.0, cos(swing * 0.83)) * drift;
	float size = 1.0;
	glow = 1.0;
	if (kind == 0) {
		offset *= t;
		offset.y = t * reach;
		size = (1.0 - t) * smoothstep(0.0, 0.08, t);
		glow = 2.4 - 1.2 * t;
	} else if (kind == 1) {
		offset *= 0.3 + t;
		offset.x += t * t * reach * 0.30;
		offset.y = t * reach;
		size = smoothstep(0.0, 0.16, t) * (0.55 + 0.9 * t) * (1.0 - smoothstep(0.62, 1.0, t));
	} else if (kind == 2) {
		offset.y = reach * (0.5 + 0.5 * sin(swing * 0.61));
		size = smoothstep(0.15, 0.75, 0.5 + 0.5 * sin(TIME * 2.1 + phase * 50.0));
		glow = 2.2;
	} else if (kind == 3) {
		offset *= 0.4 + t;
		offset.y = -t * reach;
		size = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.93, 1.0, t));
	} else if (kind == 4) {
		offset.y = t * reach;
		size = sin(t * 3.14159);
		glow = 1.9;
	} else {
		float fly = phase * 40.0;
		offset = vec3(sin(fly), 0.0, cos(fly)) * drift * t;
		offset.y = reach * 4.0 * t * (1.0 - t);
		size = 1.0 - t;
	}
	float scale = length(MODEL_MATRIX[0].xyz);
	float turn = (kind == 1) ? phase * 6.0 : swing;
	mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	vec3 v = VERTEX * size;
	v.xz = spin * v.xz;
	VERTEX = v + offset / max(scale, 0.001);
}

void fragment() {
	float face = 0.84 + 0.16 * clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0);
	ALBEDO = COLOR.rgb * glow * face;
	// Pigments are authored in sRGB. Vulkan and D3D12 light them in linear space.
	if (!OUTPUT_IS_SRGB) {
		ALBEDO = pow(ALBEDO, vec3(2.2));
	}
}
