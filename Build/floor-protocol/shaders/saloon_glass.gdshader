shader_type spatial;
render_mode specular_schlick_ggx;
uniform sampler2D mist : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 p;
varying vec3 side;
varying vec3 local_eye;
void vertex(){
	p=VERTEX;
	side=abs(NORMAL);
	local_eye=transpose(mat3(MODELVIEW_MATRIX))*(-MODELVIEW_MATRIX[3].xyz);
}
void fragment(){
	bool lateral=side.x>.68;
	vec2 film=vec2(lateral ? p.z : p.x,(p.y-.763)*(lateral ? 1.1 : 1.81));
	vec3 water=texture(mist,film*1.45).rgb;
	if(OUTPUT_IS_SRGB) water*=water;
	float fog=smoothstep(.016,.207,water.g);
	float speck=texture(mist,film*1.62).b;
	if(OUTPUT_IS_SRGB) speck*=speck;
	if(!lateral && p.z>.35){
		// The two arcs end where the actual blades have parked.
		float sweep=length(vec2(abs(p.x-.177)-.264,film.y));
		fog*=mix(.18,1.,smoothstep(.585,.608,sweep));
	}
	float angle=abs(dot(normalize(NORMAL),normalize(VIEW)));
	float sky=dot((INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.)).xyz,vec3(0.,1.,0.));
	float top=smoothstep(.754,1.175,p.y);
	vec3 tint=mix(vec3(.014,.023,.025),vec3(.053,.101,.111),top);
	tint+=smoothstep(-.12,.44,sky)*vec3(.027,.038,.056);
	// Headrests and rear-view mirror sit behind the glass, not on it.
	vec3 ray=normalize(p-local_eye);
	float dz=lateral ? .33/max(.25,abs(ray.x)) : abs(p.z+.16)/max(.25,abs(ray.z));
	vec3 cabin=p+ray*dz;
	float seat_x=lateral ? abs(cabin.z+.53)-.438 : abs(cabin.x)-.358;
	float back=length(vec2(seat_x,max(0.,cabin.y-.762)));
	float head=length(vec2(seat_x,(cabin.y-.939)*1.41));
	float shade=1.-smoothstep(.18,.221,back);
	shade=max(shade,1.-smoothstep(.105,.138,head));
	if(!lateral && p.z>.35) {
		vec2 here=(p+ray*.136).xy;
		float mirror=length(vec2(max(0.,abs(here.x)-.081),here.y-1.046));
		shade=max(shade,1.-smoothstep(.03,.042,mirror));
	}
	tint*=1.-.526*shade*angle;
	tint+=fog*vec3(.125,.139,.126)+pow(1.-angle,3.)*.071;
	tint+=smoothstep(.06,.245,speck)*.059;
	tint*=.53+.47*smoothstep(.765,.825,p.y);
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(tint) : tint;
	METALLIC=.43;
	ROUGHNESS=.112+.312*fog;
	SPECULAR=.7;
}
