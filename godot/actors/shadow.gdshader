shader_type spatial;
render_mode unshaded, depth_draw_never;

void fragment() {
	ALBEDO = vec3(.02, .015, .048);
	ALPHA = (1.0 - smoothstep(.08, .50, length(UV - .5))) * .49;
}
