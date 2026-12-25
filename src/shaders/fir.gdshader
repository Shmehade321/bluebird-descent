shader_type spatial;
render_mode cull_disabled;
#include "res://src/shaders/fir_light.gdshaderinc"
// Near conifers: branch cards cut from a scanned tree. Vertex colour alpha is how far a card sways.
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D nor : filter_linear_mipmap, repeat_disable;
varying mat3 rot;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	tree_rnd = fract(sin(vec2(dot(o.xz, vec2(12.9898, 78.233)), dot(o.xz, vec2(39.346, 11.135)))) * 43758.5453);
	VERTEX.x += sin(TIME * (1.1 + tree_rnd.x) + o.x * 0.7 + VERTEX.y * 0.4) * 0.07 * COLOR.a;
	VERTEX.y += sin(TIME * (1.7 + tree_rnd.y) + VERTEX.x * 2.0 + VERTEX.z * 1.7) * 0.03 * COLOR.a;
	rot = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
}

void fragment() {
	vec4 c = texture(map, UV);
	vec2 px = UV * vec2(textureSize(map, 0));
	float mip = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	if (c.a * (1.0 + mip * 0.22) < 0.42) discard;
	vec4 n4 = texture(nor, UV);
	vec3 wn = normalize(rot * (n4.xyz * 2.0 - 1.0));
	ALBEDO = fir_albedo(c.rgb, n4.a, wn, step(0.001, COLOR.a));
	ROUGHNESS = 0.85; SPECULAR = 0.2;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	BACKLIGHT = vec3(0.0);
}

void light() {
	float lit = clamp((dot(NORMAL, LIGHT) + 0.25) / 1.25, 0.0, 1.0);
	float through = pow(max(dot(-LIGHT, VIEW), 0.0), 3.0) * 0.35;      // sun glowing through the needles
	DIFFUSE_LIGHT += (lit + through) * ATTENUATION * LIGHT_COLOR / PI;
}
