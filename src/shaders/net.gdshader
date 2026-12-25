shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Knotted safety netting. The cords live in a mipmapped texture, so distant nets blend into a tint instead of shimmering.
uniform sampler2D cords : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 color : source_color = vec3(0.80, 0.10, 0.03);
void fragment() {
	vec4 t = texture(cords, vec2(UV.x, UV.y * 1.86));
	float edge = smoothstep(0.045, 0.030, min(UV.y, 1.0 - UV.y));
	ALBEDO = mix(color * t.r, vec3(0.75, 0.10, 0.05), edge);
	ALPHA = max(clamp(t.a * 0.95, 0.0, 1.0), edge) * 0.95;
	ROUGHNESS = 0.8; SPECULAR = 0.2;
}
