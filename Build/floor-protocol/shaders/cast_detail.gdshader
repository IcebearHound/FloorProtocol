shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

// Rest-space coordinates follow the skin even when the head turns.
// UV2 is millimetres from the nose; COLOR.g feathers into the original hair and ears.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D plate : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tailoring : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 panel = vec4(0.0);
uniform float collar;
uniform vec4 registration;
uniform vec2 vertical_bounds;
uniform vec4 cloth_color : source_color = vec4(0.0);
instance uniform float expression = 0.0;

void fragment() {
	vec3 base = texture(atlas, UV).rgb;
	float dye = COLOR.r;
	if (panel.z > 0.0) {
		vec2 cloth = vec2(UV2.x, -UV2.y) * panel.zw;
		cloth.y -= collar;
		vec2 cut = clamp(cloth * vec2(1.20, .99), vec2(-224.0, 5.0), vec2(224.0, 505.0));
		vec3 fabric = texture(tailoring, (panel.xy + cut) / vec2(1536.0, 1024.0)).rgb;
		float hem = 1.0 - smoothstep(372.0, 495.0, cloth.y);
		float cutout = smoothstep(.002, .016, max(fabric.r, max(fabric.g, fabric.b)));
		float neckline = smoothstep(24.0, 48.0, cloth.y)
			* smoothstep(0.0, 15.0, cloth.y - 83.0 + abs(cloth.x)*.60)
			* mix(cutout, 1.0, smoothstep(84.0, 128.0, cloth.y));
		base = mix(base, fabric, COLOR.a * hem * neckline);
		dye *= mix(1.0, neckline, COLOR.a);
	}
	float luma = dot(base, vec3(.299, .587, .114));
	base = mix(base, cloth_color.rgb * (.45 + luma * .9), dye * cloth_color.a);
	vec2 p = UV2;
	float mouth = p.y + 30.0;
	float reach = 1.0 - smoothstep(21.0, 38.0, abs(p.x));
	float smile = max(expression, 0.0) * reach * (1.0 - smoothstep(9.0, 26.0, abs(mouth)));
	p.x *= 1.0 - .18 * smile;
	p.y -= smile * (.5 + 12.0 * smoothstep(4.0, 26.0, abs(p.x)));
	float gap = max(-expression, 0.0) * 7.5 * (1.0 - smoothstep(.0, 26.0, abs(p.x)));
	p.y -= sign(mouth) * min(abs(mouth), gap) * (1.0 - smoothstep(12.0, 32.0, abs(mouth)));
	vec2 sample_uv = registration.xy + clamp(p, vec2(-77.0,-90.0),vec2(77.0,115.0)) * registration.zw;
	sample_uv.y = clamp(sample_uv.y, vertical_bounds.x, vertical_bounds.y);
	vec3 skin = texture(plate, sample_uv).rgb;
	skin = mix(skin, vec3(.024,.007,.008), smoothstep(.0, 1.2, gap - abs(mouth)));
	float coverage = COLOR.g;
	vec3 albedo = mix(base * .80, skin, coverage);
	ALBEDO = albedo * COLOR.b;
	// Soft light around cheeks, a broader fabric response at the shoulder.
	// Both lobes follow the incident light, including its colour and shadows.
	ROUGHNESS = mix(.79, .64, coverage);
	SPECULAR = mix(.22, .30, coverage);
	RIM = mix(.18, .09, coverage);
	RIM_TINT = mix(.68, .85, coverage);
}
