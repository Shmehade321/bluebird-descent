// Shared by the near and far conifers. `n4` is the object-space normal plus how open each spot is to the sky.
global uniform float tree_snow;
varying flat vec2 tree_rnd;

vec3 fir_albedo(vec3 needles, float open, vec3 wn, float amount) {
	needles = mix(vec3(dot(needles, vec3(0.3, 0.6, 0.1))), needles, 0.72) * mix(0.70, 1.15, tree_rnd.x);
	needles.r *= mix(0.88, 1.18, tree_rnd.y);
	float cover = clamp(tree_snow * mix(0.72, 1.20, tree_rnd.y) * amount, 0.0, 1.0);
	float s = smoothstep(1.0 - cover, 1.0 - cover + 0.30, open * smoothstep(-0.25, 0.45, wn.y));
	return mix(needles, vec3(0.74, 0.78, 0.83), s * 0.94);
}
