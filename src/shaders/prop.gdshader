shader_type spatial;
render_mode cull_disabled;
// Vertex colour: rgb paint, a glow. White paint takes `tint` (or the instance colour) when use_tint is on.
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform bool two_tone = false;
uniform bool use_tint = false;
uniform bool instance_tint = false;
uniform float glow = 1.0;
uniform vec3 lamp = vec3(0.0);
varying vec3 inst;
void vertex() {
	inst = instance_tint ? INSTANCE_CUSTOM.rgb : tint;
	if (instance_tint) VERTEX.y += max(0.0, sin(TIME * 7.0 + INSTANCE_CUSTOM.a * 40.0)) * 0.10;
}
void fragment() {
	vec3 c = COLOR.rgb;
	float e = COLOR.a;
	float white = step(0.99, min(c.r, min(c.g, c.b)));
	if (instance_tint) { c = mix(c, inst * c.r, step(0.4, e) * step(e, 0.6)); e = 0.0; }
	if (use_tint) { c = mix(c, inst, white); e = mix(e, 0.0, white); }
	if (two_tone) { c = mix(c, COLOR.a > 0.75 ? tint : tint_b, white); e = 0.0; }
	ALBEDO = c;
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	EMISSION = c * e * glow * 1.9 + c * lamp;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
