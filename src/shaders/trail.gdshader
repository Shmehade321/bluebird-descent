shader_type spatial;
render_mode depth_draw_never, cull_disabled;
// A carved ski track: a pressed floor, lit walls and the ridge of snow thrown to each side.
// UV.x metres across, UV.y metres along; colour r half width of the groove, a strength.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 snow_tint = vec3(0.86, 0.885, 0.92);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.86, 0.66);
varying vec3 up;
varying vec3 side;
void vertex() {
	up = mat3(MODELVIEW_MATRIX) * NORMAL; side = mat3(MODELVIEW_MATRIX) * TANGENT;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 0.9975;                                  // sits on the snow without flickering
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	float g = COLOR.r * 0.2; float ax = abs(UV.x); float sg = UV.x < 0.0 ? -1.0 : 1.0;
	float n = texture(noise_tex, UV * vec2(3.0, 0.9)).r - 0.5; float n2 = texture(noise_tex, UV * vec2(1.1, 0.23)).r - 0.5;
	float e = ax + n * 0.014 + n2 * 0.020;
	float px = fwidth(UV.x);
	float detail = 1.0 - smoothstep(0.015, 0.06, px);   // relief averages out in the distance
	float wall = smoothstep(g - 0.022, g - 0.006, e) * (1.0 - smoothstep(g + 0.002, g + 0.014, e));
	float ridge = smoothstep(g + 0.004, g + 0.018, e) * (1.0 - smoothstep(g + 0.030, g + 0.065, e));
	float slope = sg * (wall * 0.85 - ridge * 0.55) + n * 0.35;
	NORMAL = normalize(normalize(up) - normalize(side) * slope * detail);
	float inside = 1.0 - smoothstep(g - 0.02, g + 0.006, e);
	ALBEDO = snow_tint * (1.0 - inside * 0.075 - wall * 0.05 * detail) + ridge * 0.03;
	ALPHA = COLOR.a * (1.0 - smoothstep(g + 0.035, g + 0.068, e)) * clamp(0.88 + n2 * 0.6, 0.0, 0.95);
	EMISSION = ALBEDO * lamp_color * COLOR.b * 0.85 * (1.0 - wall * 0.35 * detail);
	ROUGHNESS = 0.62; SPECULAR = 0.22;
}
