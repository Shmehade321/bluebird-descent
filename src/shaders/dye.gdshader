shader_type spatial;
render_mode depth_draw_never, cull_disabled;
// Sprayed marker dye along the lip of a jump.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 up;
void vertex() { up = mat3(MODELVIEW_MATRIX) * NORMAL; vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0); v.xyz *= 0.997; POSITION = PROJECTION_MATRIX * v; }
void fragment() {
	NORMAL = normalize(up);
	float n = texture(noise_tex, UV * vec2(0.45, 0.9)).r - 0.5;
	float d = abs(UV.y - 0.5) * 2.0 + n * 0.9;
	ALBEDO = vec3(0.045, 0.20, 0.62); ROUGHNESS = 0.7;
	ALPHA = (1.0 - smoothstep(0.35, 1.0, d)) * 0.85;
}
