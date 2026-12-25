shader_type spatial;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.6);
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	vec2 uv = abs(wn.x) > abs(wn.z) ? wp.zy : wp.xy;
	vec3 r = texture(rock_tex, uv * 0.22).rgb * tint * 1.5 * COLOR.r;
	ALBEDO = mix(r, vec3(0.92, 0.95, 0.99), smoothstep(0.55, 0.80, wn.y + r.r * 0.12));
	ROUGHNESS = 0.92; SPECULAR = 0.2;
}
