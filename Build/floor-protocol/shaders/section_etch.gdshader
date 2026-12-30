shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_burley;

uniform sampler2D mask_print : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
void fragment() {
	float ink = texture(mask_print, UV).r;
	float rim = pow(1. - clamp(abs(dot(VIEW, NORMAL)),0.,1.), 3.);
	ALBEDO = vec3(.84, .85, .83);
	ROUGHNESS = .52;
	SPECULAR = .26;
	ALPHA = ink * (.78 + .22*rim);
}
