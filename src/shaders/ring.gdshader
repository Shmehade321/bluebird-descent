shader_type spatial;
render_mode cull_back;
// Inflatable course ring with white bands. Fades out when the camera passes through.
uniform vec3 color : source_color = vec3(1.0, 0.7, 0.2);
uniform float fade = 1.0;
void fragment() {
	float band = smoothstep(0.47, 0.49, abs(fract(UV.x * 6.0) - 0.5) + 0.105);
	vec3 c = mix(color, vec3(0.95), band);
	ALBEDO = c; ROUGHNESS = 0.38; SPECULAR = 0.5; EMISSION = c * 0.22;
	ALPHA = fade * smoothstep(1.5, 5.0, length(VERTEX));
}
