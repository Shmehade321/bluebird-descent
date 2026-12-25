shader_type spatial;
// Vertex colour: r groomed, g distant peak (rockier, larger texture), b floodlight, a occlusion.
uniform sampler2D detail_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 snow_tint : source_color = vec3(0.93, 0.95, 0.98);
uniform vec3 rock_tint : source_color = vec3(0.55, 0.53, 0.52);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.86, 0.66);
uniform vec3 shade_tint = vec3(0.60, 0.74, 1.0);
uniform float sparkle = 1.0;
uniform float ice = 0.0;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	float dist = length(VERTEX);
	vec3 n = normalize(wn);
	float near = 1.0 - smoothstep(18.0, 90.0, dist);
	float broad = texture(noise_tex, wp.xz * 0.011).r;
	vec3 d2 = texture(detail_nor, wp.xz * 0.045).xyz * 2.0 - 1.0;
	vec3 d3 = texture(detail_nor, wp.xz * 0.0061).xyz * 2.0 - 1.0;
	vec2 bump = d2.xy * 0.30 + d3.xy * 0.26;
	if (near > 0.01) {
		vec3 d1 = texture(detail_nor, wp.xz * 0.32).xyz * 2.0 - 1.0;
		bump += d1.xy * mix(0.55, 0.16, COLOR.r) * near;
		float cord = COLOR.r * (1.0 - smoothstep(6.0, 34.0, dist)) * (1.0 - ice * 0.7);
		bump.x += sin(wp.x * 25.0) * 0.17 * cord;
	}
	n = normalize(n + vec3(bump.x, 0.0, -bump.y));
	float steep = 1.0 - wn.y;
	float rock = clamp(smoothstep(0.30 - COLOR.g * 0.13, 0.42 - COLOR.g * 0.08, steep + (broad - 0.5) * 0.18 + (d3.x + d3.y) * 0.10 * COLOR.g), 0.0, 1.0);
	vec3 alb = snow_tint * (0.90 + 0.10 * broad);
	alb = mix(alb, alb * vec3(0.78, 0.90, 1.0), ice * COLOR.r * smoothstep(0.42, 0.68, broad) * 0.75);
	float rough = mix(0.72, 0.30, ice * COLOR.r);
	if (rock > 0.02) {
		vec2 uv = abs(wn.x) > abs(wn.z) ? wp.zy : wp.xy;
		vec3 r = texture(rock_tex, uv * mix(0.07, 0.0045, COLOR.g)).rgb * rock_tint * mix(1.5, 1.05, COLOR.g);
		float cap = smoothstep(0.62, 0.86, n.y + (broad - 0.5) * 0.5 - COLOR.g * 0.10);
		alb = mix(alb, r, rock * (1.0 - cap));
		rough = mix(rough, 0.95, rock);
	}
	vec3 vdir = normalize(CAMERA_POSITION_WORLD - wp);
	float glint = 0.0;
	if (dist < 26.0) {
		vec3 cell = floor(wp * 46.0);
		float h = hash(cell);
		glint = smoothstep(0.985, 1.0, fract(h * 7.0 + dot(vdir, vec3(h, h * 3.1, h * 5.7)) * 2.2)) * step(0.86, h) * (1.0 - smoothstep(6.0, 26.0, dist));
	}
	ALBEDO = alb;
	ROUGHNESS = rough;
	SPECULAR = mix(0.28, 0.55, ice * COLOR.r);
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.25;
	EMISSION = alb * lamp_color * COLOR.b * 0.85 + vec3(glint * sparkle * (1.0 - rock));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = clamp((ndl + 0.18) / 1.18, 0.0, 1.0);
	// Light scatters inside snow, so the terminator and shadow edges glow slightly blue.
	vec3 scatter = shade_tint * 0.10 * (1.0 - lit);
	DIFFUSE_LIGHT += (lit * ATTENUATION + scatter * mix(0.4, 1.0, ATTENUATION)) * LIGHT_COLOR / PI;
	vec3 hv = normalize(LIGHT + VIEW);
	float shin = mix(28.0, 240.0, 1.0 - ROUGHNESS);
	SPECULAR_LIGHT += pow(max(dot(NORMAL, hv), 0.0), shin) * (1.1 - ROUGHNESS) * 0.55 * ATTENUATION * LIGHT_COLOR / PI;
}
