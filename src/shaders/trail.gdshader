shader_type spatial;
render_mode depth_draw_never, shadows_disabled, cull_disabled;
// A pressed ski track: darker along the groove, bright on the thrown edge.
uniform vec3 groove : source_color = vec3(0.72, 0.80, 0.92);
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	ALBEDO = mix(groove, vec3(0.97, 0.98, 1.0), smoothstep(0.55, 0.95, x));
	ALPHA = COLOR.a * (1.0 - smoothstep(0.8, 1.0, x)) * 0.55;
	ROUGHNESS = 0.8;
	SPECULAR = 0.1;
}
