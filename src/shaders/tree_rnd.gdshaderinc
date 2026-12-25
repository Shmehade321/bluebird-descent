// Two random numbers from where a tree stands. Whole numbers only: a sine rounds differently on each graphics chip, which gave each chip its own snowy trees.
vec2 place_rnd(vec2 at) {
	uvec2 v = uvec2(ivec2(round(at * 4.0))) * 1664525u + 1013904223u;
	v.x += v.y * 1664525u; v.y += v.x * 1664525u;
	v ^= v >> uvec2(16u);
	v.x += v.y * 1664525u; v.y += v.x * 1664525u;
	v ^= v >> uvec2(16u);
	return vec2(v & uvec2(65535u)) / 65536.0;
}
