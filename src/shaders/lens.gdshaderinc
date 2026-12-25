// Speed streaks, vignette and frost. Drawn over the 3D view, under the HUD.
uniform float speed = 0.0;
uniform float frost = 0.0;
uniform float flow = 0.0;
uniform float whiteout = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
#ifdef BLUR
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;       // makes the engine copy the whole picture every frame, so only where it is used
#endif
void fragment() {
	vec2 p = UV - vec2(0.5, 0.46);
	float r = length(p * vec2(1.15, 1.0)) * 1.55;
	float ang = atan(p.y, p.x) / 6.28318;
	float edge = smoothstep(0.45, 1.05, r);
	vec3 col = vec3(0.0); float a = 0.0;
#ifdef BLUR
	if (speed > 0.02 && edge > 0.001) {
		vec2 st = p * edge * edge * speed * 0.0022;
		vec3 s = vec3(0.0);
		float jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		for (int i = 0; i < 6; i++) s += texture(screen, SCREEN_UV - st * (float(i) + jit)).rgb;
		col = s / 6.0; a = 1.0;
	}
#endif
	float ray = texture(noise_tex, vec2(ang * 5.0, r * 0.12 - TIME * 1.7)).r;
	float streak = smoothstep(0.60, 0.80, ray) * edge * speed * 0.16;
	vec3 tint = mix(vec3(1.0), vec3(1.0, 0.80, 0.42), flow);
	col = mix(col, tint, streak); a = max(a, streak);
	float glow = edge * flow * 0.20;
	col = mix(col, vec3(1.0, 0.74, 0.30), glow); a = max(a, glow);
	float vig = smoothstep(0.85, 1.6, r) * 0.20;
	col *= 1.0 - vig; a = max(a, vig);
	float f = frost * smoothstep(1.25 - frost, 1.6 - frost * 0.7, r + texture(noise_tex, UV * 2.4).r * 0.75);
	f = max(f, whiteout);
	COLOR = vec4(mix(col, vec3(0.93, 0.96, 1.0), f), max(a, f));
}
