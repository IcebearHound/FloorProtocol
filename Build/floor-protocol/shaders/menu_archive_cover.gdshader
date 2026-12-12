shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D notebook_texture : source_color, filter_linear_mipmap_anisotropic;
uniform int archive_kind = 0;
uniform vec3 mesh_min;
uniform vec3 mesh_size;
varying vec3 authored_position;
varying float upward_face;

float stroke(float distance_to_line, float width) {
	float aa = max(fwidth(distance_to_line), 0.0003);
	return 1.0 - smoothstep(width, width + aa, abs(distance_to_line));
}

float rectangle(vec2 p, vec2 lo, vec2 hi, float width) {
	vec2 center = (lo + hi) * 0.5;
	vec2 q = abs(p - center) - (hi - lo) * 0.5;
	float distance_to_edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
	return stroke(distance_to_edge, width);
}

void vertex() {
	authored_position = VERTEX;
	upward_face = max(NORMAL.y, 0.0);
}

void fragment() {
	vec3 original = texture(notebook_texture, UV).rgb;
	vec2 p = (authored_position.xz - mesh_min.xz) / mesh_size.xz;
	// The upper-left atlas island is the author's front leather cover.
	// Paper, underside, spine and buckle retain their original atlas colours.
	float cover = step(UV.x, 0.495) * step(UV.y, 0.387) * step(0.65, upward_face);
	float grain = dot(original, vec3(0.2126, 0.7152, 0.0722));
	vec3 dyed = archive_kind == 0
		? mix(original, grain * vec3(1.45, 0.46, 0.50), 0.78)
		: mix(original, grain * vec3(0.42, 0.78, 0.76), 0.87);
	vec3 foil = archive_kind == 0 ? vec3(0.51, 0.35, 0.18) : vec3(0.48, 0.52, 0.43);
	float print = 0.0;
	if (archive_kind == 0) {
		// A restrained double gilt frame and a small personnel seal.
		print = rectangle(p, vec2(0.20, 0.085), vec2(0.93, 0.915), 0.0016);
		print = max(print, rectangle(p, vec2(0.217, 0.102), vec2(0.913, 0.898), 0.0008));
		float seal = length((p - vec2(0.565, 0.215)) * vec2(0.8, 1.0));
		print = max(print, stroke(seal - 0.047, 0.0015));
		print = max(print, stroke(seal - 0.038, 0.0008));
		print = max(print, stroke(p.y - 0.435, 0.0011) * step(0.31, p.x) * step(p.x, 0.82));
	} else {
		// A utilitarian printed title panel and ruled handover ledger.
		print = rectangle(p, vec2(0.25, 0.15), vec2(0.91, 0.39), 0.0014);
		float rules = max(stroke(p.y - 0.565, 0.001), stroke(p.y - 0.66, 0.001));
		print = max(print, rules * step(0.29, p.x) * step(p.x, 0.87));
		print = max(print, stroke(p.x - 0.55, 0.001) * step(0.49, p.y) * step(p.y, 0.715));
		// Small interruptions suggest rubbed and worn ink, without hiding labels.
		float rub = sin(p.x * 217.0 + sin(p.y * 49.0) * 5.0) * sin(p.y * 151.0);
		print *= smoothstep(-0.72, -0.25, rub);
	}
	ALBEDO = mix(original, mix(dyed, foil, print * 0.78), cover);
	float worn = clamp(grain * 1.8, 0.0, 1.0);
	ROUGHNESS = mix(0.82, (archive_kind == 0 ? 0.63 : 0.86) + worn * 0.06 - print * 0.14, cover);
	METALLIC = cover * print * (archive_kind == 0 ? 0.28 : 0.0);
	SPECULAR = 0.35;
	vec2 texel = 1.0 / vec2(textureSize(notebook_texture, 0));
	float gx = dot(texture(notebook_texture, UV + vec2(texel.x, 0.0)).rgb, vec3(0.2126, 0.7152, 0.0722)) - grain;
	float gy = dot(texture(notebook_texture, UV + vec2(0.0, texel.y)).rgb, vec3(0.2126, 0.7152, 0.0722)) - grain;
	NORMAL_MAP = normalize(vec3(-gx, -gy, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.35 * cover;
}
