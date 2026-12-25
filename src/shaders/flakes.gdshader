shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Snowflakes that wrap around the camera. Nothing is simulated on the CPU.
uniform vec3 box = vec3(26.0, 16.0, 26.0);
uniform vec3 drift = vec3(0.7, -1.5, 0.3);
uniform vec3 cam_vel = vec3(0.0);
uniform vec3 color : source_color = vec3(1.0);
uniform float size = 0.022;
varying float a;
void vertex() {
	vec3 seed = INSTANCE_CUSTOM.xyz * box;
	vec3 p = seed + drift * TIME * (0.7 + 0.6 * INSTANCE_CUSTOM.w);
	p.x += sin(TIME * 1.3 + INSTANCE_CUSTOM.w * 40.0) * 0.4;
	vec3 c = CAMERA_POSITION_WORLD;
	p = mod(p - c, box) - box * 0.5;
	vec3 streak = (drift - cam_vel) * 0.011;
	float d = length(p);
	vec3 view = normalize(p);
	vec3 along = normalize(streak + vec3(0.0, 0.0001, 0.0));
	vec3 side = normalize(cross(along, view));
	vec3 up = normalize(cross(view, side));
	vec3 w = c + p + side * VERTEX.x * size + up * VERTEX.y * size + streak * VERTEX.y;
	a = smoothstep(0.7, 2.2, d) * (1.0 - smoothstep(box.x * 0.33, box.x * 0.5, d));
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0));
}
void fragment() {
	ALBEDO = color;
	ALPHA = a * 0.85 * smoothstep(0.5, 0.12, length(UV - 0.5));
}
