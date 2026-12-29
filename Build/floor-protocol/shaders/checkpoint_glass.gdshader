shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// One laminated pane, readable through a second pane and at crouch height.
// No screen sample: the clerk, pressure vessel and observer can overlap.
uniform sampler2D wash : filter_linear_mipmap, repeat_enable;
uniform float breath : hint_range(0.0, 1.0) = 0.0;
varying vec3 site;
void vertex() {
	site = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec2 uv = vec2(site.x + site.z, site.y);
	float film = texture(wash, uv * vec2(0.36, 0.62)).r;
	float haze = smoothstep(.28, .72, film);
	float rim = pow(1. - clamp(abs(dot(VIEW,NORMAL)),0.,1.), 3.5);
	float chill = breath * (0.52 + 0.43 * haze);
	ALBEDO = vec3(.67,.74,.86) * (.71 + .27 * haze);
	ROUGHNESS = .087 + .096 * haze + .43 * chill;
	METALLIC = .17;
	SPECULAR = .74;
	ALPHA = min(.86,.069 + .055 * haze + .41 * rim + .64 * chill);
}
