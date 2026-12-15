shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D skyline_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float daylight = 1.0;
uniform vec4 air_horizon : source_color = vec4(0.0);
void fragment() {
	// Filter premultiplied color so transparent texels cannot create dark fringes.
	vec4 filtered = vec4(0.0);
	vec2 texel = 2.2/vec2(textureSize(skyline_texture,0));
	for (int x=-2;x<=2;x++) {
		for (int y=-2;y<=2;y++) {
			vec4 s = texture(skyline_texture,clamp(UV+vec2(float(x),float(y))*texel,vec2(0.0),vec2(1.0)),1.5);
			filtered += vec4(s.rgb*s.a,s.a)/25.0;
		}
	}
	vec3 color = filtered.rgb/max(filtered.a,0.001);
	vec3 horizon = mix(vec3(0.012,0.018,0.032),vec3(0.52,0.62,0.70),daylight);
	horizon = mix(horizon,air_horizon.rgb,air_horizon.a);
	ALBEDO = mix(color*mix(vec3(0.10,0.14,0.22),vec3(0.8),daylight),horizon,0.76);
	ALPHA = 0.65*filtered.a*(1.0-smoothstep(0.76,1.0,UV.y));
}
