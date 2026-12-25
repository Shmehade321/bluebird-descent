shader_type spatial;
// Vertex colour: r occlusion, a region index into the palette.
uniform vec3 pal[10] : source_color;
uniform vec3 lamp = vec3(0.0);
uniform vec3 sky_top : source_color = vec3(0.2, 0.45, 0.85);
uniform vec3 sky_low : source_color = vec3(0.9, 0.95, 1.0);
uniform float fill = 0.07;
uniform float fade = 1.0;
varying flat int region;
varying vec3 rest;
void vertex() { region = int(COLOR.a * 255.0 + 0.5); rest = VERTEX; }
void fragment() {
	if (fade < 0.99 && fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)) * 52.9829189) > fade) discard;
	int part = region;                       // cut hems on a clean line instead of along triangle edges
	if ((part == 0 || part == 2) && abs(rest.x) < 0.27 && rest.y > 0.70 && rest.y < 1.04) part = rest.y > 0.865 ? 0 : 2;
	if ((part == 2 || part == 3) && rest.y > 0.15 && rest.y < 0.36) part = rest.y > 0.245 ? 2 : 3;
	vec3 c = pal[clamp(part, 0, 9)];
	ALBEDO = c * COLOR.r;
	ROUGHNESS = part == 5 ? 0.28 : (part == 3 ? 0.42 : 0.80);
	SPECULAR = part == 5 ? 0.6 : 0.3;
	vec3 nw = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 vw = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	if (part == 6) {                       // goggle lens mirrors the sky
		vec3 r = reflect(-vw, nw);
		vec3 m = mix(sky_low, sky_top, smoothstep(-0.05, 0.7, r.y));
		ALBEDO = vec3(0.04, 0.03, 0.05);
		EMISSION = m * mix(vec3(1.0, 0.45, 0.16), vec3(0.45, 0.65, 1.0), smoothstep(-0.4, 0.8, r.y)) * 0.75;
		ROUGHNESS = 0.12;
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION += c * lamp + sky_top * rim * 0.20 + c * sky_low * fill;
}
