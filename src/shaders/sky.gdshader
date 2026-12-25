shader_type sky;
uniform vec3 top : source_color;
uniform vec3 mid : source_color;
uniform vec3 low : source_color;
uniform vec3 sun_color : source_color;
uniform vec3 cloud_lit : source_color;
uniform vec3 cloud_dark : source_color;
uniform float cover = 0.3;
uniform float stars = 0.0;
uniform float aurora = 0.0;
uniform float sun_glow = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
// Photographed sky: upper half of a panorama with the sun at u = 0.5, stored as L / (1 + L).
uniform sampler2D pano : filter_linear, repeat_enable;
uniform float photo = 0.0;
uniform vec3 gain = vec3(1.0);
uniform float warp = 1.0;
uniform float haze_top = 0.085;
uniform float sun_az = 0.0;
uniform vec3 bounce : source_color = vec3(0.7);

vec3 base_sky(vec3 d) {
	float y = max(d.y, 0.0);
	vec3 c = mix(low, mid, smoothstep(0.0, 0.17, y));
	return mix(c, top, smoothstep(0.10, 0.75, y));
}
void sky() {
	vec3 d = EYEDIR;
	vec3 c = base_sky(d);
	if (photo > 0.5) {
		float el = clamp(asin(clamp(d.y, 0.0, 1.0)) / 1.5707963, 0.0, 1.0);
		float az = atan(d.x, -d.z) + sun_az;
		vec3 e = textureLod(pano, vec2(az / 6.2831853 + 0.5, clamp(1.0 - pow(el, warp), 0.001, 0.998)), 0.0).rgb;
		c = e / max(vec3(1.0) - e, vec3(0.02)) * gain;
		c = mix(c, low, 0.90 * (1.0 - smoothstep(haze_top * 0.4 - 0.034, haze_top, d.y)));      // haze where the sky meets the land
	}
	if (LIGHT0_ENABLED) {
		float s = max(dot(d, LIGHT0_DIRECTION), 0.0);
		c += sun_color * (pow(s, 6.0) * 0.12 + pow(s, 48.0) * 0.30 + pow(s, 700.0) * 1.2) * sun_glow * (photo > 0.5 ? 0.35 : 1.0);
		if (!AT_CUBEMAP_PASS) c += sun_color * smoothstep(0.99972, 0.99988, s) * 14.0 * sun_glow;
	}
	if (photo < 0.5 && !AT_CUBEMAP_PASS && d.y > 0.01) {
		vec2 uv = d.xz / (d.y + 0.16);
		if (stars > 0.01) {
			vec2 g = uv * 95.0; vec2 id = floor(g);
			float h = fract(sin(dot(id, vec2(127.1, 311.7))) * 43758.5453);
			vec2 off = vec2(fract(h * 57.0), fract(h * 91.0)) * 0.6 + 0.2;
			float tw = 0.75 + 0.25 * sin(TIME * (1.0 + h * 3.0) + h * 50.0);
			c += vec3(0.8, 0.9, 1.0) * step(0.955, h) * smoothstep(0.20, 0.0, length(fract(g) - off)) * tw * stars * smoothstep(0.02, 0.25, d.y);
		}
		if (aurora > 0.01) {
			float t = TIME * 0.012;
			float w = texture(noise_tex, vec2(uv.x * 0.10 + t, uv.y * 0.035)).r;
			float w2 = texture(noise_tex, vec2(uv.x * 0.55 - t * 3.0, uv.y * 0.02 + 0.4)).r;
			float band = smoothstep(0.13, 0.0, abs(w - 0.5 + 0.10 * sin(uv.y * 0.9))) ;
			float ray = 0.45 + 0.9 * w2;
			float hgt = smoothstep(0.06, 0.22, d.y) * (1.0 - smoothstep(0.35, 0.85, d.y));
			c += mix(vec3(0.10, 0.95, 0.50), vec3(0.45, 0.25, 0.95), smoothstep(0.18, 0.55, d.y)) * band * ray * hgt * aurora;
		}
		float n = texture(noise_tex, uv * 0.055 + TIME * 0.0006).r * 0.62 + texture(noise_tex, uv * 0.19 - TIME * 0.0009).r * 0.28 + texture(noise_tex, uv * 0.6).r * 0.10;
		float a = smoothstep(1.0 - cover, 1.0 - cover + 0.24, n + 0.16);
		float thick = smoothstep(1.0 - cover + 0.05, 1.0 - cover + 0.42, n + 0.16);
		c = mix(c, mix(cloud_lit, cloud_dark, thick * 0.8), a * smoothstep(0.015, 0.16, d.y) * 0.92);
	}
	if (d.y < 0.0) c = AT_CUBEMAP_PASS ? bounce : low;
	COLOR = c;
}
