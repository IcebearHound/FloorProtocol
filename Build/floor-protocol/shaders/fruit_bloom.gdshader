shader_type spatial;
render_mode specular_schlick_ggx;

varying vec3 local_point;

void vertex(){
	local_point=VERTEX;
	float edge=length(vec2(UV2.x*1.31,(UV.x-.19)*1.58));
	NORMAL=normalize(mix(NORMAL,vec3(0.,0.,-1.),UV.y*.43*(1.-smoothstep(.63,.79,edge))));
}

// Polar bands live on the surface even while the hand turns. Cull the
// sub-millimetre pores before they could glitter from across the room.
void fragment(){
	vec3 skin=COLOR.rgb;
	if (!OUTPUT_IS_SRGB){
		skin=pow((skin+vec3(.055))/1.055,vec3(2.4));
	}
	vec3 p=local_point*282.;
	vec3 cell=floor(p);
	vec3 h=fract(cell*vec3(.1031,.11369,.13787));
	h+=dot(h,h.yzx+19.19);
	vec3 pore=fract((h.xxy+h.yxx)*h.zyx);
	vec3 diff=fract(p)-(.16+pore*.68);
	float grid=max(.03,length(fwidth(p)));
	float pea=1.-smoothstep(.093,.115+grid*.28,length(diff));
	// The exposed flesh has a fine scalloped rim, not the coarse
	// interpolated outline of each silhouette triangle.
	float d=length(vec2(UV2.x*1.31,(UV.x-.19)*1.58))+.044*cos(22.*UV2.x);
	float bite=smoothstep(.43,.78,UV.y)*(1.-smoothstep(.768,.799,d));
	float fruit=1.-bite;
	float freckles=pea*fruit*(1.-smoothstep(.43,1.26,grid));
	float band=sin(dot(local_point,vec3(503.,36.,385.))+1.8*sin(12.*UV.x));
	ALBEDO=mix(skin*(1.+.056*band*fruit),vec3(.87,.62,.32),freckles*.73);
	vec3 meat=mix(vec3(.89,.64,.304),vec3(.999,.888,.62),smoothstep(-.82,-.54,UV2.y));
	float flake=sin(136.*UV2.x)*sin(134.*UV.x);
	float edge=smoothstep(.71,.755,d);
	float ridges=.945+.038*sin(UV2.x*54.+.76*sin(6.*UV.x))+.023*flake-.18*edge;
	ALBEDO=mix(ALBEDO,meat*ridges,bite);
	ROUGHNESS=mix(.46+.023*flake,.36+band*.03,fruit)+freckles*.19;
	SPECULAR=.38;
}
