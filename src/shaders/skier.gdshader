shader_type spatial;
render_mode cull_disabled;
// Vertex colour: r occlusion, g lips, a region index into the palette.
// Seams, zips and panels are drawn from the bind-pose position, so they stay sharp at any distance.
uniform vec3 pal[12] : source_color;
uniform sampler2D weave : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 lamp = vec3(0.0);
uniform float fade = 1.0;
uniform float fill = 0.0;
varying flat int region;
varying vec3 rest;
varying vec3 rest_n;

void vertex() {
	region = int(COLOR.a * 255.0 + 0.5); rest = VERTEX; rest_n = NORMAL;
}

// 1 on a line of half-width w, softened to a pixel.
float line(float d, float w) { float e = fwidth(d) + 0.0004; return 1.0 - smoothstep(w - e, w + e, abs(d)); }

void fragment() {
	if (fade < 0.99 && fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)) * 52.9829189) > fade) discard;
	vec3 p = rest; float ax = abs(p.x);
	vec3 c = pal[clamp(region, 0, 11)];
	float rough = 0.78; float spec = 0.35; float metal = 0.0; float cloth = 0.0; float ao = COLOR.r;
	bool front = rest_n.z < 0.0;
	if (region == 0) {                                // jacket
		cloth = 1.0; rough = 0.66;
		float body = 1.0 - smoothstep(0.20, 0.21, ax);
		float yoke = smoothstep(-0.0015, 0.0015, p.y - (1.330 - 0.10 * ax));
		c = mix(c, pal[1], yoke * step(p.y, 1.60));
		float seam = line(p.y - (1.330 - 0.10 * ax), 0.0016) + line(p.y - 0.885, 0.0014) * body + line(ax - 0.150 - (p.y - 1.10) * 0.10, 0.0012) * body;
		float arm = (ax - p.y + 1.22) * 0.7071;       // distance along the sleeve from the shoulder
		seam += line(arm - 0.265, 0.0014) * step(0.2, ax) + line(arm - 0.405, 0.0014) * step(0.3, ax);
		c = mix(c, pal[1], line(arm - 0.415, 0.008) * step(0.3, ax));
		if (front) {
			float zip = line(p.x - 0.004, 0.0045);
			c = mix(c, pal[10], zip);
			seam += line(abs(p.x - 0.004) - 0.013, 0.0010) * step(p.y, 1.50);
			vec2 q = vec2(ax - 0.088 + (p.y - 0.985) * 0.35, p.y - 0.985);
			c = mix(c, pal[10], line(q.x, 0.0028) * line(q.y, 0.062) * body);      // hand pockets
			vec2 cp = vec2(p.x + 0.075, p.y - 1.275); c = mix(c, pal[10], line(cp.y, 0.0026) * line(cp.x, 0.034));
			float strap = line(ax - 0.098 - 0.10 * (1.40 - p.y), 0.0155) * step(1.09, p.y);
			c = mix(c, pal[10] * 1.3, strap); cloth = mix(cloth, 0.4, strap);      // pack straps
		} else c = mix(c, pal[10] * 1.3, line(ax - 0.098, 0.0155) * step(1.40, p.y) * step(p.y, 1.47));
		ao *= 1.0 - 0.45 * clamp(seam, 0.0, 1.0);
	} else if (region == 2) {                         // trousers
		cloth = 1.0; rough = 0.72;
		float lx = ax - 0.101;
		float side = line(p.z + 0.018, 0.0055) * step(0.02, lx);
		c = mix(c, pal[1], side * 0.85);
		float seam = line(abs(p.z + 0.018) - 0.0085, 0.0010) * step(0.02, lx) + line(p.y - 0.60 - lx * 0.2, 0.0013) * (front ? 1.0 : 0.0) + line(p.y - 0.42, 0.0013) * (front ? 1.0 : 0.0) + line(p.y - 0.185, 0.0013);
		ao *= 1.0 - 0.45 * clamp(seam, 0.0, 1.0);
	} else if (region == 3) { rough = 0.38; spec = 0.5; }
	else if (region == 4) { cloth = 0.5; rough = 0.62; c = mix(c, pal[1], line(ax - 0.545, 0.004) * 0.8); }
	else if (region == 5) { rough = 0.24; spec = 0.55; }
	else if (region == 7) { rough = 0.52; spec = 0.4; c = mix(c, vec3(0.56, 0.22, 0.20), COLOR.g * 0.75); c = mix(c, vec3(0.80, 0.40, 0.33), smoothstep(0.045, 0.0, length(vec2(ax - 0.045, p.y - 1.585))) * 0.35); }
	else if (region == 8) { cloth = 1.0; rough = 0.9; }
	else if (region == 9) { rough = 0.55; c *= 0.75 + 0.5 * fract(sin(floor((p.x * 0.6 + p.y) * 420.0) * 12.9) * 43758.5); }
	else if (region == 11) { rough = 0.32; metal = 0.85; }
	vec3 n = NORMAL;
	if (cloth > 0.0) {                                // woven shell fabric, close up only
		float near = 1.0 - smoothstep(3.0, 9.0, length(VERTEX));
		if (near > 0.0) {
			vec3 a = abs(rest_n); vec2 uv = a.x > a.z ? p.zy : p.xy;
			vec2 w = texture(weave, uv * 9.0).xy * 2.0 - 1.0;
			n = normalize(n + vec3(w * 0.30 * cloth * near, 0.0));
		}
	}
	ALBEDO = c * mix(0.55, 1.0, ao);
	ROUGHNESS = rough; SPECULAR = spec; METALLIC = metal;
	AO = ao; AO_LIGHT_AFFECT = 0.25;
	if (region == 6) {                                // mirrored goggle lens: bronze straight on, blue at the edge
		float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
		ALBEDO = mix(vec3(0.95, 0.46, 0.16), vec3(0.25, 0.42, 0.95), clamp(f * 1.3 + (p.y - 1.62) * 5.0, 0.0, 1.0)) * 0.85;
		METALLIC = 1.0; ROUGHNESS = 0.07;
	}
	if (!FRONT_FACING) n = -n;
	NORMAL = n;
	EMISSION = c * (lamp + fill);
}
