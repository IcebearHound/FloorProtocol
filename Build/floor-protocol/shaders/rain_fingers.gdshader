shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fibre : repeat_enable, filter_linear_mipmap;
uniform sampler2D wax : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float clock;
uniform float beam;
uniform float curl;
varying vec3 local;

void vertex(){
	local=VERTEX;
	// The fingertips clear the sill at different times. They flatten
	// against the glass, then fold in, one joint after the next.
	float span=max(0.,-VERTEX.y);
	float id=round(COLOR.b*5.);
	float flex=.48+.48*sin(1.54*id+clock*4.2);
	float a=max(.0001,span*(curl*(8.3+2.*flex)+.09));
	float ca=cos(a), sa=sin(a);
	if (VERTEX.y<.0) {
		VERTEX.yz=vec2(-span*sa/a,span*(1.-ca)/a)+VERTEX.z*vec2(sa,ca);
		NORMAL.yz=mat2(vec2(ca,-sa),vec2(sa,ca))*NORMAL.yz;
	}
	VERTEX.z=max(-.022,VERTEX.z);
}

void fragment(){
	if (dot(NORMAL,VIEW)<.0) { NORMAL=-NORMAL; }
	vec3 grain=texture(fibre,vec2(.25,.6)+local.xy*3.4+local.zz*2.).rgb;
	vec3 plate=texture(wax,UV).rgb;
	if (OUTPUT_IS_SRGB) { plate=pow(plate,vec3(2.2)); }
	float tip=COLOR.g;
	float rim=pow(1.-abs(dot(VIEW,NORMAL)),2.);
	float cold=max(.0,dot(NORMAL,normalize(vec3(-.76,.41,.51))));
	float crease=.5+.5*sin(714.*local.y+5.3*grain.r+local.x*54.);
	vec3 skin=mix(plate,vec3(plate.g),.45)*vec3(.51,.58,.56)*(.54+.48*grain.g+.12*crease)*COLOR.r;
	skin=mix(skin,vec3(.026,.019,.017)*(.56+grain.r),tip);
	skin*=1.-.68*smoothstep(.047,.13,local.y);
	float lines=cos(371.*local.y+51.*local.x+1.76*sin(local.x*50.));
	skin*=.78+.025*lines+.21*grain.g;
	vec3 light=skin*(.139+.29*cold+.22*rim+.27*beam);
	ALBEDO=OUTPUT_IS_SRGB ? pow(skin*.4,vec3(.455)) : skin*.4;
	EMISSION=OUTPUT_IS_SRGB ? pow(light,vec3(.455)) : light;
	ROUGHNESS=.69-.27*grain.r;
	SPECULAR=.24;
}
