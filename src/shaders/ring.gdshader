shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 color : source_color = vec3(1.0, 0.7, 0.2);
uniform float fade = 1.0;
void fragment() { ALBEDO = color * 1.25; ALPHA = fade * 0.92; }
