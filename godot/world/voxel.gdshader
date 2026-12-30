shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Bevelled voxel material for the Dungeons style. INSTANCE_CUSTOM carries the
// material id plus moss/wear (x) and an accent colour (yzw). Boxes keep
// their pixel texture in local metres, so scaled blocks never stretch it.
uniform sampler2DArray atlas : filter_nearest_mipmap, repeat_enable;
uniform float bevel_scale = 1.0;
// Adventure roofs, arches and foliage can sit between the overhead camera and
// the runner. Cut away only that small cone, leaving opaque geometry elsewhere
// so close-up trees still self-occlude and cast shadows.
uniform bool cutaway = false;
uniform vec3 runner;

const int MAT_GRASS = 1;
const int MAT_WOOD = 6;
const int MAT_LEAF = 7;
const int MAT_OBSIDIAN = 13;
const int MAT_LOG = 14;
const int MAT_SNOW = 16;
const int MAT_METAL = 17;
const int MAT_CLOTH = 18;
const int MAT_SAND = 19;
const int MAT_NYLIUM = 20;

varying vec3 metre;
varying vec3 tiled;
varying vec3 facing;
varying vec3 world_p;
varying flat vec3 dims;
varying flat vec3 axis_x;
varying flat vec3 axis_y;
varying flat vec3 accent;
varying flat vec2 traits;

float hash12(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

void vertex() {
	dims = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	traits = vec2(floor(INSTANCE_CUSTOM.x), fract(INSTANCE_CUSTOM.x));
	accent = INSTANCE_CUSTOM.yzw;
	int id = int(traits.x);
	float bevel = (id == MAT_LEAF) ? 0.16 : 0.075;
	bevel = min(bevel, 0.24 * min(dims.x, min(dims.y, dims.z))) * bevel_scale;
	// Every vertex carries its face normal, so insetting the other two axes opens a bevel.
	VERTEX -= sign(VERTEX) * (vec3(1.0) - abs(NORMAL)) * bevel / max(dims, vec3(0.001));
	facing = NORMAL;
	metre = VERTEX * dims;
	tiled = metre + MODEL_MATRIX[3].xyz;
	axis_x = MODEL_MATRIX[0].xyz / max(dims.x, 0.0001);
	axis_y = MODEL_MATRIX[1].xyz / max(dims.y, 0.0001);
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (cutaway && PROJECTION_MATRIX[3].w == 0.0) {
		vec3 delta = world_p - runner;
		vec3 sight = CAMERA_POSITION_WORLD - runner;
		float along = dot(delta, sight) / dot(sight, sight);
		if (delta.y > -0.75 && sight.y < 55.0 && along > 0.01) {
			float radius = length(delta - sight * along) / max(0.1, 1.0 - along);
			float mask = 1.0 - smoothstep(1.0, 2.3, radius);
			if (mask > fract(dot(floor(FRAGCOORD.xy), vec2(0.75, 0.4375)))) {
				discard;
			}
		}
	}
	int id = int(traits.x + 0.5);
	float wear = traits.y;
	vec3 n = abs(facing);
	vec3 pigment = COLOR.rgb;
	vec3 half_dims = dims * 0.5;
	vec3 axis_z = cross(axis_x, axis_y);
	bool flat_face = n.y > max(n.x, n.z);
	vec2 uv;
	vec2 edge;
	vec3 tangent;
	vec3 bitangent;
	if (flat_face) {
		uv = tiled.xz;
		edge = half_dims.xz - abs(metre.xz);
		tangent = axis_x;
		bitangent = axis_z;
	} else if (n.x > n.z) {
		uv = vec2(tiled.z, -tiled.y);
		edge = half_dims.zy - abs(metre.zy);
		tangent = axis_z;
		bitangent = -axis_y;
	} else {
		uv = vec2(tiled.x, -tiled.y);
		edge = half_dims.xy - abs(metre.xy);
		tangent = axis_x;
		bitangent = -axis_y;
	}
	float drop = half_dims.y - metre.y;
	float lift = half_dims.y + metre.y;

	int tile = id;
	float relief = 0.55;
	float contrast = 1.0;
	bool capped = id == MAT_GRASS || id == MAT_SNOW || id == MAT_SAND || id == MAT_NYLIUM;
	if (capped) {
		// Turf, snow and nylium drape a ragged lip over their dirt or rock core.
		float lip = 0.20 + 0.42 * hash12(floor(vec2(uv.x * 5.0, 3.0 + floor(uv.x * 0.7))));
		bool cap = (flat_face && facing.y > 0.0) || (!flat_face && drop < lip);
		if (!cap) {
			pigment = accent * (flat_face ? 0.6 : 1.0);
			pigment *= 1.0 - 0.34 * (1.0 - smoothstep(0.0, 0.32, drop - lip));
			tile = (id == MAT_NYLIUM) ? 9 : 2;
		} else {
			tile = (id == MAT_GRASS) ? 1 : ((id == MAT_NYLIUM) ? 9 : 0);
			pigment *= flat_face ? 1.0 : 0.90;
		}
	} else if (id == MAT_WOOD || id == 15) {
		// Grain follows the long side of whichever face is visible.
		vec2 span = flat_face ? dims.xz : ((n.x > n.z) ? dims.zy : dims.xy);
		if (span.y > span.x) {
			uv = uv.yx;
			vec3 swap = tangent;
			tangent = bitangent;
			bitangent = swap;
		}
	} else if (id == MAT_LOG) {
		if (flat_face) {
			tile = 0;
			float ring = max(abs(metre.x), abs(metre.z));
			pigment = mix(accent, accent * 0.72, step(0.5, fract(ring * 5.0)));
		}
	} else if (id == MAT_METAL) {
		tile = 0;
		relief = 0.2;
	} else if (id == MAT_CLOTH) {
		tile = 15;
		contrast = 0.45;
		relief = 0.25;
	}

	vec4 tex = texture(atlas, vec3(uv * 0.25, float(tile)));
	float macro = texture(atlas, vec3(tiled.xz * 0.021 + tiled.y * 0.013, 7.0)).r - 0.47;
	float lum = 1.0 + (tex.r - 0.5) * 2.0 * contrast;
	vec3 col = pigment * lum;
	if (!capped && id != MAT_LEAF && id != MAT_LOG && id != MAT_OBSIDIAN && id != MAT_METAL) {
		// Moss, ash or soot gathers in joints, on ledges and near the foot of a wall.
		float grow = wear * (flat_face ? 1.35 : 0.85 + 0.6 * (1.0 - smoothstep(0.0, 1.6, lift)));
		col = mix(col, accent * lum, clamp(tex.a * grow * 1.6, 0.0, 0.94));
	}
	if (id == MAT_GRASS) {
		// Sunlit and cool patches break up large lawns without visible tiling.
		col *= mix(vec3(0.90, 0.95, 1.02), vec3(1.12, 1.05, 0.88), clamp(0.5 + macro * 3.4, 0.0, 1.0));
		col = mix(col, col * vec3(1.35, 1.25, 0.8), tex.a * 0.7);
	} else {
		col *= 1.0 + macro * 0.42;
	}

	// Pale worn arrises, soft creases at the foot, darker undersides.
	float rim = 1.0 - smoothstep(0.02, 0.10, min(edge.x, edge.y));
	if (id != MAT_LEAF && !capped) {
		col *= 1.0 + 0.13 * rim;
	}
	if (!flat_face) {
		float foot = smoothstep(0.0, min(1.2, dims.y * 0.8), lift);
		col *= mix(vec3(0.66, 0.68, 0.78), vec3(1.0), foot);
	} else if (facing.y < 0.0) {
		col *= vec3(0.58, 0.60, 0.72);
	}
	if (id == MAT_LEAF) {
		float crown = clamp(lift / max(dims.y, 0.01), 0.0, 1.0);
		col *= mix(vec3(0.68, 0.76, 0.86), vec3(1.08, 1.06, 0.96), flat_face ? 1.0 : crown);
		col = mix(col, accent, tex.a * wear);
	}
	ALBEDO = col;
	if (id == MAT_OBSIDIAN) {
		EMISSION = accent * tex.a * (0.35 + 0.25 * sin(TIME * 1.3 + tiled.y * 0.8 + tiled.x));
	} else if (id == MAT_METAL) {
		vec3 view_n = NORMAL;
		EMISSION = col * (0.22 + 0.9 * pow(clamp(1.0 - dot(view_n, VIEW), 0.0, 1.0), 2.5));
	}

	// Pigments are authored in sRGB. Vulkan and D3D12 light them in linear space.
	if (!OUTPUT_IS_SRGB) {
		ALBEDO = pow(ALBEDO, vec3(2.2));
		EMISSION = pow(EMISSION, vec3(2.2));
	}

	vec2 bump = (tex.gb - vec2(0.502)) * 2.0 * relief;
	vec3 world_t = bump.x * tangent + bump.y * bitangent;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(world_t, 0.0)).xyz);
	ROUGHNESS = 1.0;
}
