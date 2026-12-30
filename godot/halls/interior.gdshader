shader_type spatial;
render_mode unshaded;

// Tile-local UVs give the carpet and wallpaper a stable repeat. Each face
// also knows which edges touch walls, so the trim stops at a junction.
uniform vec3 paper;
uniform vec3 carpet;
uniform vec3 wood;
uniform vec3 trim;
varying float up;

void vertex() {
	up = NORMAL.y;
}

float noise_at(vec2 p) {
	vec3 v = fract(vec3(floor(p).xyx) * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float ink(float d, float width, float feather) {
	return 1.0 - smoothstep(width - feather, width + feather, abs(d));
}

vec3 rug(vec2 p, float edge, float door, float aa) {
	float light = exp(-0.15 * dot(p, p));
	vec3 c = carpet * (0.72 + 0.28 * light);
	vec2 repeat = abs(fract(p * 1.6) - 0.5);
	float rhombus = repeat.x + repeat.y;
	c *= 1.0 + 0.06 * ink(rhombus - 0.32, 0.015, aa * 1.6)
			 + 0.09 * ink(rhombus, 0.08, aa * 1.6);
	c *= 1.0 + (noise_at(p * 82.0) - 0.5) * 0.12 * (1.0 - smoothstep(0.007, 0.035, aa));
	// Gold braid follows the wall. A door leaves a pool of honey light.
	float braid = ink(edge - 0.28, 0.021, aa) + ink(edge - 0.38, 0.009, aa);
	c = mix(c, trim, braid * 0.62);
	c *= (1.0 - 0.54 * exp(-edge * 5.0));
	return c + vec3(0.58, 0.41, 0.18) * exp(-0.67 * door * door);
}

vec3 tiles(vec2 p, float edge, float aa) {
	vec2 grid = abs(fract(p * 0.8) - 0.5);
	float seam = ink(0.50 - max(grid.x, grid.y), 0.012, aa);
	vec3 c = vec3(0.98, 0.92, 0.82) * (0.73 + 0.05 * noise_at(p * 0.8) - seam * 0.19);
	c *= 1.0 - 0.32 * exp(-edge * 5.0);
	vec2 box = abs(p) - vec2(0.94, 0.43);
	float panel = max(box.x, box.y);
	c += vec3(0.30, 0.26, 0.22) * exp(-max(panel, 0.0) * 2.3);
	c *= 1.0 - 0.56 * ink(panel, 0.055, aa);
	return mix(c, vec3(1.0, 1.0, 0.94), 1.0 - smoothstep(-0.02 - aa, -0.02 + aa, panel));
}

vec3 wallpaper(vec2 p, float edge, bool portal, float aa) {
	// Interlocking golden fans, repeated ten times along each wall.
	vec2 r = vec2(p.x * 2.0, p.y * 1.5);
	vec2 q = fract(r) - 0.5;
	vec2 s = fract(r + 0.5) - 0.5;
	float fan = min(abs(length(q) - 0.49), abs(length(s) - 0.49));
	float gem = abs(q.x) + 0.60 * abs(q.y);
	float paint = ink(fan, 0.02, aa * 1.8) + ink(gem, 0.088, aa * 1.8);
	vec3 c = paper * (1.0 - 0.13 * paint);
	// Recessed panelling and brass chair rail.
	if (p.y < 1.14) {
		float inset = min(0.54 - abs(p.y - 0.62), 0.50 - abs(fract(p.x) - 0.5));
		c = wood * (0.85 + 0.15 * smoothstep(0.035, 0.105, inset));
		c *= 1.0 - 0.37 * ink(inset - 0.08, 0.018, aa);
		c += 0.14 * ink(inset - 0.105, 0.008, aa);
	}
	c = mix(c, wood * 0.64, max(ink(p.y - 1.14, 0.085, aa), ink(p.y - 4.8, 0.13, aa)));
	c = mix(c, trim, max(ink(p.y - 1.17, 0.025, aa), ink(p.y - 4.71, 0.022, aa)));
	c *= 1.0 - 0.42 * exp(-p.y * 3.2) - 0.28 * exp((p.y - 4.8) * 4.0);
	c *= 1.0 - 0.30 * exp(-edge * 2.0) - 0.18 * exp(-abs(p.y - 1.10) * 8.0);
	vec2 beam = (p - vec2(0.0, 3.8)) * vec2(0.44, 0.5);
	c *= 0.79 + 0.28 * exp(-dot(beam, beam));
	if (portal) {
		vec2 lamp = vec2(abs(p.x) - 1.87, p.y - 2.4);
		c += vec3(0.78, 0.52, 0.18) * exp(-dot(lamp, lamp) * 2.4);
	}
	return c;
}

void fragment() {
	vec2 p = (UV - 0.5) * 5.0;
	float aa = max(fwidth(p.x), fwidth(p.y)) * 0.58;
	// Edges are left, right, near and far. A higher flag marks a door.
	vec4 sides = 2.5 + vec4(p.x, -p.x, p.y, -p.y);
	vec4 walls = sides + 10.0 * (1.0 - step(vec4(0.25), COLOR));
	float edge = min(walls.x, walls.y);
	vec3 c;
	if (abs(up) > 0.5) {
		edge = min(edge, min(walls.z, walls.w));
		// Channels also mark the adjacent diagonal on each open side.
		float lower = p.x < 0.0 ? COLOR.r : COLOR.b;
		float upper = p.x < 0.0 ? COLOR.a : COLOR.g;
		if ((p.y < 0.0 ? lower : upper) > 0.05) {
			edge = min(edge, length(2.5 - abs(p)));
		}
		if (up > 0.0) {
			vec4 doors = sides + 10.0 * (1.0 - step(vec4(0.75), COLOR));
			float d = min(length(vec2(min(doors.x, doors.y), p.y)), length(vec2(min(doors.z, doors.w), p.x)));
			c = rug(p, edge, d, aa);
		} else {
			c = tiles(p, edge, aa);
		}
	} else {
		c = wallpaper(vec2(p.x, UV.y * 4.8), edge, COLOR.b > 0.5, aa);
	}
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(max(c, vec3(0.0)), vec3(2.2));
}
