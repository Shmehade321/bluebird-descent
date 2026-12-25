shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
// Soft round puff for snow spray and cloud. Billboarded; colour and fade come from the particle.
uniform vec3 color : source_color = vec3(1.0);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float density = 1.0;
uniform float streak = 0.0;                            // stretch along the flight path
varying float rnd;
void vertex() {
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float sc = length(MODEL_MATRIX[0].xyz);
	vec2 d = (VIEW_MATRIX * vec4(normalize(MODEL_MATRIX[1].xyz + vec3(0.0, 1e-5, 0.0)), 0.0)).xy * step(0.001, streak) + vec2(0.0, 1e-4);
	float l = length(d); d /= l; float ln = sc * (1.0 + streak * l);
	MODELVIEW_MATRIX = mv * mat4(vec4(d.y * sc, -d.x * sc, 0, 0), vec4(d.x * ln, d.y * ln, 0, 0), vec4(0, 0, sc, 0), vec4(0, 0, 0, 1));
	rnd = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(1.7, 9.2))) * 437.5);
	rnd = float(INSTANCE_ID % 17) / 17.0;
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float n = texture(noise_tex, UV * 0.55 + rnd * 3.0).r;
	float a = smoothstep(1.0, 0.15, r + (n - 0.5) * 0.9);
	ALBEDO = color * COLOR.rgb * mix(0.86, 1.05, 1.0 - UV.y);
	ALPHA = clamp(a * COLOR.a * density, 0.0, 1.0);
}
