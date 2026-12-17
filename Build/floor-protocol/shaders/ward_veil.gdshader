shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D roll : source_color, filter_linear_mipmap_anisotropic;

// UV is the unpleated cut in metres, centred across the panel. UV2.x is
// distance to the closer selvage; UV2.y is the free fraction below the hooks.
void fragment() {
	vec2 weave = UV * vec2(2.8, 1.4);
	vec3 thread = textureGrad(roll,fract(weave)*vec2(.47,.96)+.016,
		dFdx(weave)*vec2(.47,.96),dFdy(weave)*vec2(.47,.96)).rgb;
	float grain = clamp(thread.g*1.83,.52,1.47);
	float border = min(UV2.x,.89*min(UV2.y,1.-UV2.y));
	float px = clamp(fwidth(border)*.7,.0003,.007);
	float seam = 1.-smoothstep(.001-px,.001+px,abs(border-.013));
	float band = abs(UV2.y-.817);
	float braid = 1.-smoothstep(.021-px,.021+px,band);
	braid += 1.-smoothstep(.004-px,.004+px,abs(band-.037));
	vec3 dye = mix(vec3(.083,.301,.274),vec3(.239,.45,.381),COLOR.r);
	vec3 cloth = mix(dye,vec3(.66,.685,.51),braid*.86);
	cloth *= grain*(1.-.13*step(border,.016))+.085*seam;
	cloth *= mix(.77,1.,smoothstep(.042,.051,UV2.y));
	// Same issue mark as the hospital dressing; keep it off narrow returns.
	vec2 at = vec2(UV.x/.224+.5,(UV.y-.24)/.155+.5);
	vec3 issue = texture(roll,vec2(.527,.298)+at*vec2(.442,.627)).rgb;
	float edge = max(abs(at.x-.5),abs(at.y-.5));
	float badge = (1.-smoothstep(.49,.5,edge))*COLOR.b;
	cloth = mix(cloth,issue*mix(.86,1.14,grain-.5),badge*(FRONT_FACING ? .9 : .16));
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = cloth;
	AO = (.56+.44*COLOR.g)*mix(.68,1.,smoothstep(.03,.29,UV2.y));
	ROUGHNESS = .92;
	SPECULAR = .14;
}
