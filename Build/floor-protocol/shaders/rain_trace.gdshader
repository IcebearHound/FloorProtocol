shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, blend_mix;
// The hand is upside down. Condensation runs *back* up to the sill overhead.
// The original fingerprint stays fixed on the actual moving leaf.
uniform sampler2D palm : repeat_disable, filter_linear_mipmap;
uniform float elapsed = 0.;
uniform float dry_at = 9.;
uniform float side = 1.;

void fragment(){
	vec2 q=(UV-.5)*vec2(side,1.)+.5;
	float drag=.064*smoothstep(.1,.57,elapsed);
	float finger=texture(palm,q).r;
	float smear=texture(palm,q+vec2(.084*drag,-drag)).r;
	float dew=texture(palm,q+vec2(.003,-.003)).r;
	float ridge=clamp((dew-finger)*4.,0.,1.);
	float lit=clamp(.63+.26*VIEW.x+.38*VIEW.y,.12,1.);
	float frost=smoothstep(.036,.59,finger);
	float bead=smoothstep(.012,.28,smear);
	vec3 ink=mix(vec3(.002,.005,.006),vec3(.048,.075,.073),ridge*lit);
	ink+=vec3(.076,.093,.092)*lit*frost*frost;
	float glint=exp(-29.*abs(q.y-.46+.235*VIEW.x-.17*q.x));
	ink+=vec3(.108,.116,.114)*glint*frost;
	ink*=.74+.26*sin(63.*q.x+18.*q.y);
	float touch=smoothstep(0.,.178,elapsed);
	float slide=1.-smoothstep(.61,.79,q.y-.28*smoothstep(.29,3.9,elapsed));
	float drying=1.-smoothstep(dry_at*.62,dry_at,elapsed+q.y*.41);
	ALBEDO=OUTPUT_IS_SRGB ? pow(ink,vec3(.4545)) : ink;
	ALPHA=touch*slide*drying*max(.245*bead,.79*smoothstep(.028,.344,finger+.5*dew));
}
