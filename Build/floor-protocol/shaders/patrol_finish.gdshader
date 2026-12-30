shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D weather : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D condensation : source_color, filter_linear_mipmap, repeat_enable;
// Red half, blue half, dipped headlights, tail.
instance uniform vec4 circuit = vec4(0.);
// The +X public models have merged wheels. Both axles use 324 mm tyres.
instance uniform vec3 tyres = vec3(0.);
varying vec3 local;

void vertex() {
	local = VERTEX;
	int tag = int(UV.x * 16.);
	vec2 hub = vec2(local.x > 0.0 ? tyres.x : tyres.y, 0.32444);
	vec2 rim = local.xy - hub;
	if ((tag == 3 || tag == 4) && abs(local.z) > 0.73 && length(rim) < 0.33) {
		float c = cos(tyres.z);
		float s = sin(tyres.z);
		mat2 turn = mat2(vec2(c,s),vec2(-s,c));
		VERTEX.xy = hub + turn * rim;
		NORMAL.xy = turn * NORMAL.xy;
	}
}

void fragment() {
	int finish = int(UV.x * 16.);
	vec3 coat = COLOR.rgb;
	vec2 film = vec2(local.x + local.z, local.y);
	if (finish == 2) {
		vec3 mist = texture(condensation, film * 1.41).rgb;
		float grazing = pow(1. - clamp(dot(NORMAL, VIEW), 0., 1.), 3.);
		float sky = (mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL)).y;
		coat *= .38 + .62 * smoothstep(.96, 1.45, local.y);
		coat += smoothstep(-.12, .46, sky) * vec3(.025, .04, .054);
		coat += .07 * grazing + .09 * smoothstep(.02, .27, mist.g);
		METALLIC = .43;
		ROUGHNESS = .13 + .3 * mist.g;
	} else {
		float grain = texture(weather, (film + .37 * local.xz) * 1.36).g;
		float dirt = (1. - smoothstep(.12, .63, local.y - grain * .15)) * .62;
		coat = mix(coat * (.89 + grain * .24), vec3(.085, .062, .045), dirt);
		coat *= .49 + .51 * smoothstep(.04, .33, local.y);
		METALLIC = finish == 4 ? .78 : (finish == 3 ? .0 : .23);
		ROUGHNESS = finish == 3 ? .84 : .31 + .29 * dirt + .12 * grain;
	}
	ALBEDO = coat;
	if (finish == 5) EMISSION = vec3(1., .78, .42) * (2.6 * circuit.z);
	if (finish == 6) EMISSION = vec3(.81, .046, .021) * circuit.w;
	if (finish == 7) EMISSION = vec3(1., .041, .014) * (5.2 * circuit.x);
	if (finish == 8) EMISSION = vec3(.052, .26, 1.) * (5.2 * circuit.y);
}
