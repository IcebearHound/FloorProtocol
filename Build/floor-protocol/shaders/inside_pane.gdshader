shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D mist : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D palm : filter_linear_mipmap, repeat_disable;
uniform vec2 span;
uniform bool pressed = false;

void fragment() {
	vec2 mm = (UV - .5) * span;
	vec3 damp = texture(mist, mm * vec2(.83, .63)).rgb;
	if(OUTPUT_IS_SRGB) damp *= damp;
	float frost = smoothstep(.014, .285, damp.g);
	float droplet = smoothstep(.066, .287, damp.b);
	float imprint = 0.;
	if(pressed) {
		vec2 offset = mm - vec2(-.041,-.307);
		vec2 hand = mat2(vec2(-.971, .239), vec2(.239,.971))*offset/vec2(.222,.333)+.5;
		imprint = smoothstep(.03,.55,texture(palm,hand).r);
	}
	float grazing = pow(1.-clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.,1.),3.);
	float edge = smoothstep(.31,.49,abs(UV.x));
	float foot = smoothstep(.63,1.,UV.y);
	vec3 paint = mix(vec3(.102,.184,.193),vec3(.39,.496,.513), frost) + droplet*.225;
	paint=mix(paint,vec3(.63,.73,.68),imprint);
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(paint) : paint;
	SPECULAR=.84;
	ROUGHNESS=.153+.266*frost+.337*imprint;
	ALPHA=min(.94,.104+.115*edge+.32*grazing+.198*frost+.125*droplet+.126*foot+.552*imprint);
}
