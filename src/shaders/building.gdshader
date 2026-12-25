shader_type spatial;
// Lodges, cabins and barns. The flat vertex paint picks a material: planks, masonry, settled snow or window glass.
uniform sampler2D plank : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plank_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float lit = 0.1;                               // how brightly the windows glow
varying vec3 p;
varying vec3 q;
void vertex() { p = VERTEX; q = NORMAL; }
void fragment() {
	vec3 paint = COLOR.rgb; vec3 a = abs(q);
	vec2 uv = a.y > 0.75 ? p.xz : (a.x > a.z ? p.zy : p.xy);
	float hi = max(paint.r, max(paint.g, paint.b)); float lo = min(paint.r, min(paint.g, paint.b));
	vec3 n = vec3(0.0);
	if (COLOR.a > 0.9) {                               // glass
		ALBEDO = vec3(0.05, 0.06, 0.075); METALLIC = 0.55; ROUGHNESS = 0.08;
		EMISSION = vec3(1.0, 0.62, 0.28) * lit * (0.65 + 0.35 * sin(p.x * 2.1 + p.z * 1.3 + p.y));
	} else if (lo > 0.85) {                            // snow
		ALBEDO = vec3(0.86, 0.885, 0.92); ROUGHNESS = 0.7; SPECULAR = 0.2; n = texture(snow_n, p.xz * 0.35).xyz * 2.0 - 1.0; n.xy *= 0.5;
	} else if (hi - lo < 0.06 && lo > 0.3) {           // masonry
		ALBEDO = texture(stone, uv * 0.42).rgb * 0.9; ROUGHNESS = 0.9; n = texture(stone_n, uv * 0.42).xyz * 2.0 - 1.0;
	} else {                                           // stained planks
		vec3 t = texture(plank, uv * 0.40).rgb; float l = dot(t, vec3(0.3, 0.6, 0.1));
		ALBEDO = mix(vec3(l), t, 0.4) * paint * 3.4; ROUGHNESS = 0.78; n = texture(plank_n, uv * 0.40).xyz * 2.0 - 1.0;
	}
	if (dot(n, n) > 0.0) NORMAL = normalize(NORMAL + vec3(n.xy * 0.7, 0.0));
	ALBEDO *= mix(0.62, 1.0, smoothstep(0.0, 1.6, p.y));  // grime and shade near the ground
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
