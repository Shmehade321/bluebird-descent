shader_type spatial;
render_mode cull_disabled;
#include "res://src/shaders/fir_light.gdshaderinc"
// Distant conifers: one upright card that turns to the camera and shows the nearest of eight photographs of the tree.
uniform sampler2D map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D nor : filter_linear_mipmap, repeat_disable;
varying mat3 rot;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float k = length(MODEL_MATRIX[1].xyz);
	tree_rnd = fract(sin(vec2(dot(o.xz, vec2(12.9898, 78.233)), dot(o.xz, vec2(39.346, 11.135)))) * 43758.5453);
	rot = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	vec3 to = CAMERA_POSITION_WORLD - o; to.y = 0.0; to = normalize(to);
	vec3 side = vec3(to.z, 0.0, -to.x);
	vec3 l = transpose(rot) * to;
	float view = mod(round(atan(l.x, l.z) / 0.785398163), 8.0);
	UV.x = UV.x + view / 8.0 ;
	vec3 w = o + (side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0)) * k;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = transpose(rot) * to;
}

void fragment() {
	vec4 c = texture(map, UV);
	vec2 px = UV * vec2(textureSize(map, 0));
	float mip = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	if (c.a * (1.0 + mip * 0.15) < 0.42) discard;
	vec4 n4 = texture(nor, UV);
	n4.a = min(n4.a * 1.35, 1.0);
	if (UV.y > 0.5 && UV.y < 0.75) c.rgb *= 0.72;                    // the third tree's photographs are brighter than the rest
	vec3 wn = normalize(rot * (n4.xyz * 2.0 - 1.0));
	ALBEDO = fir_albedo(c.rgb, n4.a, wn, 1.0);
	ROUGHNESS = 0.9; SPECULAR = 0.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}

void light() {
	float lit = clamp((dot(NORMAL, LIGHT) + 0.25) / 1.25, 0.0, 1.0);
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
