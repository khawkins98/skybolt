shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Pixel-stepped water and lava. INSTANCE_CUSTOM.x: 0 water, 1 lava.
// INSTANCE_CUSTOM.yz is the surface flow in m/s, w a foam/crust amount along the banks.
// Side faces always pour downwards, so one box can be a river or its waterfall.
uniform sampler2DArray atlas : filter_nearest_mipmap, repeat_enable;

varying vec3 metre;
varying vec3 tiled;
varying vec3 facing;
varying flat vec3 dims;
varying flat vec4 traits;

void vertex() {
	dims = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	traits = INSTANCE_CUSTOM;
	facing = NORMAL;
	metre = VERTEX * dims;
	tiled = metre + MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec3 n = abs(facing);
	bool surface = n.y > max(n.x, n.z);
	vec2 uv;
	vec2 bank;
	vec2 flow;
	if (surface) {
		uv = tiled.xz;
		bank = dims.xz * 0.5 - abs(metre.xz);
		flow = traits.yz;
	} else {
		uv = vec2((n.x > n.z) ? tiled.z : tiled.x, -tiled.y);
		bank = vec2(((n.x > n.z) ? dims.z * 0.5 - abs(metre.z) : dims.x * 0.5 - abs(metre.x)), 9.0);
		flow = vec2(0.0, traits.x > 0.5 ? 1.5 : 6.4);
		uv.y *= 0.34;
		flow.y *= 0.34;
	}
	vec2 stepped = floor(uv * 8.0) / 8.0;
	float a = texture(atlas, vec3((stepped - flow * TIME) * 0.17, 5.0)).g;
	float cell_a = texture(atlas, vec3((stepped - flow * TIME) * 0.13, 7.0)).r;
	float cell_b = texture(atlas, vec3((stepped - flow * TIME * 0.6 + vec2(1.7, 0.4)) * 0.071, 5.0)).r;
	vec3 base = COLOR.rgb;
	float edge = min(bank.x, bank.y);
	if (traits.x > 0.5) {
		// Dark crust floats on orange melt, with yellow-hot seams.
		float heat = clamp(0.52 + (cell_b - 0.5) * 2.3 + (cell_a - 0.47) * 1.6, 0.0, 1.0);
		heat = mix(heat, 1.0, 0.35 * (1.0 - smoothstep(0.0, 0.7, edge)));
		vec3 crust = base * vec3(0.72, 0.30, 0.22);
		vec3 hot = vec3(1.0, 0.72, 0.22);
		vec3 col = mix(crust, base, smoothstep(0.18, 0.48, heat));
		col = mix(col, hot, smoothstep(0.62, 0.92, heat));
		float pulse = 0.94 + 0.08 * sin(TIME * 0.9 + tiled.x * 0.21 + tiled.z * 0.17);
		ALBEDO = vec3(0.0);
		EMISSION = col * (0.75 + 0.95 * heat) * pulse;
	} else {
		float ripple = (cell_a - 0.47) * 1.4 + (cell_b - 0.5) * 0.8;
		float shore = 1.0 - smoothstep(0.0, 1.5, edge);
		vec3 deep = base * vec3(0.42, 0.62, 0.78);
		vec3 col = mix(deep, base, 0.45 + 0.55 * shore + ripple * 0.5);
		float foam_line = traits.w * step(edge + (cell_a - 0.47) * 1.1, 0.26);
		float glint = step(0.665, cell_a + (cell_b - 0.5) * 0.35);
		float streak = surface ? 0.0 : step(0.53, cell_a) * 0.55 + 0.16;
		float foam = clamp(foam_line * 0.75 + glint * 0.55 + streak, 0.0, 1.0);
		col = mix(col, vec3(0.80, 0.96, 1.0), foam);
		ALBEDO = col * 0.80;
		EMISSION = col * (surface ? 0.20 : 0.32);
	}
	// Pigments are authored in sRGB. Vulkan and D3D12 light them in linear space.
	if (!OUTPUT_IS_SRGB) {
		ALBEDO = pow(ALBEDO, vec3(2.2));
		EMISSION = pow(EMISSION, vec3(2.2));
	}
	ROUGHNESS = 1.0;
}
