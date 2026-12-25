shader_type spatial;
// Vertex colour: r groomed, g part of the real range (uses its own normal map), b floodlight, a occlusion.
// UV: metres from the middle of the run, metres down it.
uniform sampler2D detail_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wind_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D marks : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D range_nor : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D range_sun : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D tree_shade : filter_linear, repeat_disable;
uniform vec4 tree_box = vec4(0.0, 0.0, 1.0, 1.0);
uniform float tree_dark = 0.0;
uniform float tree_from = 60.0;
uniform vec3 haze = vec3(0.8);
uniform vec2 range_org = vec2(0.0);
uniform float treeline = 300.0;
uniform vec3 snow_tint = vec3(0.86, 0.885, 0.92);
uniform vec3 rock_tint : source_color = vec3(0.50);
uniform vec3 forest = vec3(0.030, 0.045, 0.038);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.86, 0.66);
uniform vec3 shade_tint = vec3(0.60, 0.74, 1.0);
uniform float sparkle = 1.0;
uniform float ice = 0.0;
uniform float worn = 1.0;
uniform float warmth = 0.12;
varying vec3 wp;
varying vec3 wn;
varying float sunlit;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	float dist = length(VERTEX);
	vec3 n = normalize(wn);
	float broad = texture(noise_tex, wp.xz * 0.011).r;
	float cav = 0.5;
	sunlit = 1.0;
	if (COLOR.g > 0.01) {
		vec2 ruv = (wp.xz - range_org) / 16384.0 + 0.5;
		vec3 r = texture(range_nor, ruv).rgb;
		vec2 h = r.rg * 2.0 - 1.0;
		n = normalize(mix(n, vec3(h.x, sqrt(max(1.0 - dot(h, h), 0.02)), h.y), COLOR.g));
		cav = mix(0.5, r.b, COLOR.g);
		sunlit = mix(1.0, smoothstep(0.15, 0.85, texture(range_sun, ruv).r), COLOR.g);
	}
	if (dist > tree_from * 0.75) {
		vec2 tuv = (vec2(wp.x, -wp.z) - tree_box.xy) / tree_box.zw;
		sunlit *= 1.0 - texture(tree_shade, tuv).r * tree_dark * smoothstep(tree_from * 0.75, tree_from + 0.01, dist) * step(0.0, tuv.y) * step(tuv.y, 1.0);
	}
	float slope = n.y;
	float groom = COLOR.r;
	float near = 1.0 - smoothstep(30.0, 140.0, dist);

	// Snow surface: wind-packed ripples off the run, corduroy and old ski marks on it.
	vec3 w1 = texture(wind_nor, wp.xz * 0.028).xyz * 2.0 - 1.0;
	vec2 bump = w1.xy * mix(0.42, 0.10, groom);
	bump += (texture(wind_nor, wp.xz * 0.0051 + 0.3).xyz * 2.0 - 1.0).xy * 0.25 * (1.0 - groom * 0.7);
	float height = 0.0;
	if (near > 0.01) {
		vec3 d1 = texture(detail_nor, wp.xz * 0.31).xyz * 2.0 - 1.0;
		bump += d1.xy * mix(0.55, 0.28, groom) * near;
		if (groom > 0.01) {
			vec3 mk = texture(marks, UV / 24.0).rgb;
			float wear = groom * near * worn;
			bump += (mk.rg * 2.0 - 1.0) * vec2(-1.0, 1.0) * 0.85 * wear * (1.0 - ice * 0.5);
			height = (mk.b - 0.5) * wear;
			float ph = UV.x * 110.0; float px = fwidth(ph);
			float cord = groom * worn * (1.0 - smoothstep(0.8, 2.4, px)) * (1.0 - ice * 0.7) * smoothstep(0.30, 0.60, broad + 0.18) * (1.0 - smoothstep(0.0, 0.12, abs(mk.b - 0.5)));
			bump.x += cos(ph) * 0.26 * cord;
			float seam = abs(fract(UV.x / 4.6 + 0.5) - 0.5) * 4.6;      // where two groomer passes overlap
			bump.x += (1.0 - smoothstep(0.03, 0.16, seam)) * sign(fract(UV.x / 4.6 + 0.5) - 0.5) * 0.30 * groom * near;
		}
	}
	vec3 sn = normalize(n + vec3(bump.x, 0.0, -bump.y));
	vec3 alb = snow_tint * (0.94 + 0.08 * broad) * (1.0 + height * 0.35);
	alb = mix(alb, alb * vec3(0.70, 0.84, 0.95), ice * groom * smoothstep(0.42, 0.68, broad) * 0.8);
	float rough = mix(0.62, 0.26, ice * groom * smoothstep(0.35, 0.6, broad));

	// Rock shows where it is too steep for snow to lie; gullies and ledges keep theirs.
	float rock = 0.0;
	if (groom < 0.5 && slope < 0.90) {
		vec3 a = abs(n); vec2 uv = a.x > a.z ? wp.zy : wp.xy;
		float s1 = mix(0.085, 0.0060, COLOR.g);
		vec3 r1 = texture(rock_tex, uv * s1).rgb; vec3 r2 = texture(rock_tex, uv * s1 * 0.23 + 0.37).rgb;
		vec3 r = r1 * r2 * 2.6; r = mix(vec3(dot(r, vec3(0.35, 0.45, 0.2))), r, warmth);
		vec2 rn = (texture(rock_nor, uv * s1).xy * 2.0 - 1.0) + (texture(rock_nor, uv * s1 * 0.23 + 0.37).xy * 2.0 - 1.0);
		float lum = dot(r, vec3(0.33));
		float hold = slope + (cav - 0.5) * 0.55 + (broad - 0.5) * 0.14 + rn.y * 0.10 - (lum - 0.35) * 0.10;
		if (COLOR.g > 0.3) {                               // far faces: couloirs, ledges and dusted buttresses instead of flat patches
			float m1 = texture(noise_tex, vec2(uv.x * 0.0060, uv.y * 0.0021)).r; float m2 = texture(noise_tex, vec2(uv.x * 0.0230, uv.y * 0.0110)).r; float m3 = texture(noise_tex, uv * vec2(0.031, 0.094)).r;
			hold += ((m1 - 0.5) * 0.34 + (m2 - 0.5) * 0.30 + (m3 - 0.5) * 0.22) * COLOR.g;
		}
		rock = 1.0 - smoothstep(0.735 - 0.05 * COLOR.g, 0.785 + 0.03 * COLOR.g, hold);
		vec3 rnw = normalize(n + (a.x > a.z ? vec3(0.0, rn.y, rn.x) : vec3(rn.x, rn.y, 0.0)) * 0.55);
		r = mix(r, r * r * 1.5 * (0.55 + 0.9 * texture(noise_tex, vec2(uv.x * 0.0011, wp.y * 0.0130)).r), COLOR.g);   // beds and bands in the far cliffs
		alb = mix(alb, r * rock_tint + 0.022, rock);
		sn = normalize(mix(sn, rnw, rock));
		rough = mix(rough, 0.92, rock);
	}
	// Forest on the lower slopes, too far away to draw as trees.
	if (COLOR.g > 0.3) {
		float n1 = texture(noise_tex, wp.xz * 0.0009).r; float n2 = texture(noise_tex, wp.xz * 0.0043).r; float n3 = texture(noise_tex, wp.xz * 0.043).r;
		float line = treeline + (n1 - 0.5) * 420.0 + (n2 - 0.5) * 160.0 - (cav - 0.5) * 260.0;
		float f = smoothstep(60.0, -60.0, wp.y - line) * smoothstep(0.34, 0.48, n1 * 0.45 + n2 * 0.55 + 0.06 - (cav - 0.5) * 0.5) * smoothstep(0.70, 0.80, slope);
		f *= smoothstep(0.25, 0.55, n3 + f * 0.35) * smoothstep(0.35, 0.8, COLOR.g);
		alb = mix(alb, forest * (0.7 + 0.9 * n3) + vec3(0.10, 0.115, 0.13) * smoothstep(0.5, 0.75, n3), f * 0.93);
		rough = mix(rough, 0.95, f);
		rock = max(rock, f);
	}
	float glint = 0.0;
	if (dist < 30.0 && rock < 0.5) {      // single crystals that flash as the eye moves past them
		vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
		vec2 g = wp.xz * 38.0; vec2 cell = floor(g); float h = hash(cell);
		vec3 facet = normalize(vec3(fract(h * 17.0) - 0.5, 0.55, fract(h * 53.0) - 0.5));
		glint = smoothstep(0.985, 1.0, dot(facet, v) * 0.5 + 0.5 * fract(h * 91.0)) * step(0.80, h) * smoothstep(0.45, 0.1, length(fract(g) - 0.5)) * (1.0 - smoothstep(9.0, 30.0, dist));
	}
	ALBEDO = alb;
	ROUGHNESS = rough;
	SPECULAR = mix(0.25, 0.5, ice * groom) * (1.0 - rock * 0.7);
	AO = COLOR.a * mix(1.0, clamp(0.55 + cav * 0.9, 0.0, 1.0), COLOR.g) * (1.0 + min(height, 0.0) * 0.8);
	AO_LIGHT_AFFECT = 0.15;
	float gone = smoothstep(4200.0, 6900.0, dist) * COLOR.g;       // the edge of the world dissolves into the sky
	ALBEDO *= 1.0 - gone;
	EMISSION = haze * gone + alb * lamp_color * COLOR.b * 0.85 + vec3(glint * sparkle * 1.6);
	NORMAL = normalize((VIEW_MATRIX * vec4(sn, 0.0)).xyz);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float att = ATTENUATION * sunlit;
	float lit = clamp((ndl + 0.10) / 1.10, 0.0, 1.0);
	vec3 scatter = shade_tint * 0.07 * (1.0 - lit);      // light bleeding through the snow past the shadow edge
	DIFFUSE_LIGHT += (lit * att + scatter * att) * LIGHT_COLOR / PI;
	vec3 hv = normalize(LIGHT + VIEW);
	float shin = mix(20.0, 260.0, 1.0 - ROUGHNESS);
	SPECULAR_LIGHT += pow(max(dot(NORMAL, hv), 0.0), shin) * (1.1 - ROUGHNESS) * SPECULAR_AMOUNT * 1.6 * att * LIGHT_COLOR / PI;
}
