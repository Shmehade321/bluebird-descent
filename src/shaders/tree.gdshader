shader_type spatial;
render_mode cull_disabled;
#include "res://src/shaders/tree_rnd.gdshaderinc"
// Vertex colour: rgb bark or needles, a sway (0 at the trunk).
uniform float snow = 0.75;
uniform float wind = 1.0;
uniform vec3 lamp = vec3(0.0);
varying vec3 tint;
varying float cap;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = place_rnd(o.xz).x;
	float a = COLOR.a * wind;
	VERTEX.x += sin(TIME * (1.1 + h) + o.x * 0.7 + VERTEX.y * 0.25) * 0.085 * a;
	VERTEX.z += cos(TIME * (0.9 + h) + o.z * 0.6) * 0.06 * a;
	tint = COLOR.rgb * mix(0.72, 1.22, h);
	tint.r *= mix(0.85, 1.25, fract(h * 7.3));
	cap = snow * smoothstep(0.02, 0.10, COLOR.a) * mix(0.55, 1.0, fract(h * 13.7));
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) n = -n;
	float up = (INV_VIEW_MATRIX * vec4(FRONT_FACING ? n : -n, 0.0)).y;
	float s = smoothstep(0.42, 0.86, up) * cap * (FRONT_FACING ? 1.0 : 0.35);
	ALBEDO = mix(tint, vec3(0.90, 0.94, 0.99), s);
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	EMISSION = ALBEDO * lamp;
	NORMAL = n;
}

void light() {
	float lit = clamp((dot(NORMAL, LIGHT) + 0.35) / 1.35, 0.0, 1.0);
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
