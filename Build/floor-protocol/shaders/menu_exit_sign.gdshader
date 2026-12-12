shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D sign_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D alarm_texture : source_color, filter_linear_mipmap_anisotropic;
uniform float power : hint_range(0.0, 1.0) = 0.94;
uniform float alarm : hint_range(0.0, 1.0) = 0.0;
uniform float sign_phase = 0.0;
void fragment() {
	vec3 artwork = texture(sign_texture, UV).rgb;
	float grey = dot(artwork, vec3(0.2126, 0.7152, 0.0722));
	vec3 faded = mix(artwork, vec3(grey), 0.48) * vec3(0.58, 0.72, 0.61);
	// The fault replaces every part of the sign, including its warning and pictogram.
	vec3 red_fault = texture(alarm_texture, UV).rgb * vec3(1.0, 0.18, 0.12);
	faded = mix(faded, red_fault, alarm);
	float stain = 0.82 + 0.18 * sin(UV.x * 11.0 + sin(UV.y * 17.0));
	float tube = 0.987 + 0.013 * sin(UV.y * 265.0 + sign_phase * 0.8);
	ALBEDO = faded * power * tube * stain;
	EMISSION = faded * power * mix(0.07, 0.7, alarm);
}
