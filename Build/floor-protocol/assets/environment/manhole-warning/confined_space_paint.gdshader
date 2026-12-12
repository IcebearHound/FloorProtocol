shader_type spatial;
render_mode depth_draw_opaque;

uniform sampler2D stencil : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform mat4 mesh_to_cover;
uniform mat3 normal_to_cover;
uniform vec2 paint_center;
uniform vec2 paint_size;
uniform vec2 paint_rotation;
uniform float surface_floor;
uniform vec3 paint_tint : source_color = vec3(0.88, 0.83, 0.76);
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool has_surface_normal = false;
uniform vec2 surface_uv_scale = vec2(1.0);
uniform vec2 surface_uv_offset = vec2(0.0);
uniform float surface_normal_depth = 1.0;

varying vec3 cover_position;
varying float top_facing;

void vertex() {
	cover_position = (mesh_to_cover * vec4(VERTEX, 1.0)).xyz;
	top_facing = normalize(normal_to_cover * NORMAL).y;
	// Paint follows the actual cover triangles, including their grooves. The
	// tiny cover-space offset prevents fighting with the original material.
	VERTEX += inverse(mat3(mesh_to_cover)) * vec3(0.0, 0.0007, 0.0);
}

void fragment() {
	vec2 p = cover_position.xz - paint_center;
	p = vec2(paint_rotation.x * p.x - paint_rotation.y * p.y,
		paint_rotation.y * p.x + paint_rotation.x * p.y);
	vec2 projected_uv = p / paint_size + vec2(0.5);
	if (top_facing < 0.65 || cover_position.y < surface_floor ||
		any(lessThan(projected_uv, vec2(0.0))) || any(greaterThan(projected_uv, vec2(1.0)))) {
		discard;
	}
	vec4 paint = texture(stencil, projected_uv);
	ALBEDO = paint.rgb * paint_tint;
	ALPHA = paint.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
	SPECULAR = 0.16;
	if (has_surface_normal) {
		NORMAL_MAP = texture(surface_normal, UV * surface_uv_scale + surface_uv_offset).rgb;
		NORMAL_MAP_DEPTH = surface_normal_depth;
	}
}
