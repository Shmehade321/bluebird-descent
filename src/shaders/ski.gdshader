shader_type spatial;
render_mode cull_disabled;
// Ski top sheet: base colour, a running graphic and a steel edge. White paint takes the graphic, other paint is kept.
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform vec3 lamp = vec3(0.0);
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	vec3 c = COLOR.rgb; float top = step(0.99, min(c.r, min(c.g, c.b)));
	float w = fwidth(p.z) + 0.001;
	float a = p.z + abs(p.x) * 1.6;
	float chev = smoothstep(-w, w, abs(fract(a * 3.2) - 0.5) - 0.30) * smoothstep(0.02, -0.30, p.z);
	float tail = smoothstep(0.42, 0.42 + w, a);
	vec3 g = mix(tint_b, tint, clamp(chev + tail, 0.0, 1.0));
	g = mix(g, vec3(0.02), smoothstep(-w, w, 0.011 - abs(p.x)) * step(-0.62, p.z) * step(p.z, -0.32));
	float foot = smoothstep(-0.40 - w, -0.40 + w, a) * smoothstep(0.30 + w, 0.30 - w, a);
	g = mix(g * 0.82, vec3(0.018, 0.02, 0.025), foot);
	if (top < 0.5 && c.b > 0.7) c = vec3(0.035, 0.037, 0.042);      // sidewalls
	c = mix(c, g, top);
	ALBEDO = c; ROUGHNESS = mix(0.45, 0.22, top); SPECULAR = 0.5; EMISSION = c * lamp;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
