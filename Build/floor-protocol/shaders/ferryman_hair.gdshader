shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert_wrap;

#include "res://shaders/cast_locks.gdshaderinc"

// Only the ferryman's silver cut is pressed flat against the sweatband.
// Work in the final skinned frame so the part follows his nod, not the
// carriage or the camera. Keep the nape and the ends of the locks free.
uniform mat4 cap;

void vertex() {
	mat3 axes = mat3(cap);
	vec3 p = transpose(axes) * (VERTEX - cap[3].xyz);
	float h = p.y - .154 * p.z;
	float tucked = smoothstep(.096, .136, h);
	vec2 radial = p.xz - vec2(0., .003);
	float reach = length(radial / vec2(.086, .096));
	vec2 fold = radial * (1. / max(1., reach) - 1.) * tucked;
	VERTEX += axes * vec3(fold.x, 0., fold.y);
	COLOR.r *= .78 - .59 * smoothstep(.09, .143, h);
}
