shader_type spatial;
render_mode cull_disabled;

uniform vec3 tint : source_color;
uniform float time;
uniform float wind;
uniform bool banner;
uniform float phase;

void vertex() {
	float t = time * (banner ? 4.2 : 9.0) + phase;
	float s = UV.x;
	if (banner) {
		float angle = t - s * 6.5 + UV.y * .6;
		VERTEX.z += s * sin(angle) * .28;
		VERTEX.y += s * (.10 * cos(angle) - .08);
		NORMAL = normalize(vec3((s * 6.5 * cos(angle) - sin(angle)) * .12, -.06 * s * cos(angle), 1.0));
	} else {
		// In the local XZ plane, pinned at the collar and free at the tip.
		float angle = t - s * 6.0;
		float fall = .72 - .80 * wind;
		VERTEX.x += .07 * s * sin(t * .75 - s * 3.0);
		VERTEX.y += s * (.09 * sin(angle) - fall);
		VERTEX.z *= .49 + .65 * wind;
		NORMAL = normalize(vec3(0., .49 + .65 * wind, fall + .09 * (6.0 * s * cos(angle)-sin(angle))));
	}
}

void fragment() {
	vec3 base = tint;
	if (banner) {
		vec2 p = (UV - vec2(.52, .47)) * vec2(1.57,1.0);
		p.x += .55 * p.y;
		bool top = p.y < .078 && p.y > -.336 && p.x >= -.19 && p.x <= .023;
		bool bottom = p.y >= -.073 && p.y < .32 && p.x <= .078 + (.32 - p.y) * .32 && p.x >= .078 - (.32 - p.y) * .58;
		if (top || bottom) base = vec3(1.);
		if (UV.y > .934 && UV.y < .968) base = mix(base,vec3(1.),.78);
	} else if (UV.x > .78 && UV.x < .89) {
		base = mix(base,vec3(1.),.78);
	}
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = base;
	EMISSION = base * .23;
	ROUGHNESS = .78;
}
