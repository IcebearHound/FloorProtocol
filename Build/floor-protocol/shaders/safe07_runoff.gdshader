shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx;

// UV.x is transverse position in metres. UV.y goes from the high end
// to the low end along the treads, vertical faces and the turning apron.
// All longitudinal frequencies tile exactly over one repeating section.
uniform sampler2D room : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D eddies : repeat_enable, filter_linear_mipmap;
uniform float course_m;
uniform float drop_m;
uniform float advance_m;
uniform float front_m;
uniform float volume;
uniform float turbulence;
varying vec3 cross_view;
varying float depth;
varying float roll;
varying float crest;
varying float front;

void vertex() {
	float along=UV.y/course_m;
	float cycles=floor(course_m/1.42+.5);
	float phase=(UV.y+advance_m)/course_m;
	float turn=6.2831853*along;
	float shifted=UV.x+.061*sin(turn*3.)+.037*sin(turn*5.+1.35);
	float pulse=sin(6.2831853*phase*cycles+1.34*sin(8.*shifted+turn*2.));
	float swell=pow(.5+.5*pulse,3.);
	float width=.612+.068*sin(turn*4.+.65)+.041*sin(turn*9.)+.054*swell;
	// Span origins differ only by whole storeys. The initial bore
	// passes the joint once rather than restarting on each copy.
	float station=UV.y-MODEL_MATRIX[3].y*course_m/drop_m;
	front=station-front_m;
	float filled=smoothstep(-.20,.15,front);
	float surge=1.-smoothstep(.0,.39,abs(front));
	float bank=min(width*sqrt(volume*filled)-abs(shifted),.747-abs(UV.x));
	float margin=smoothstep(-.09,.14,bank);
	crest=COLOR.r;
	roll=swell;
	// The outer rows sink into the stone. At a rounded nose, the
	// interpolated extrusion turns from horizontal to vertical with it.
	float height=.012+.008*NORMAL.y+.014*swell*turbulence+.008*crest+.016*surge;
	height+=.003*turbulence*sin(6.2831853*phase*cycles*3.+18.*UV.x);
	VERTEX+=NORMAL*mix(-.003,height*volume*filled,margin);
	depth=bank;
	cross_view=mat3(MODELVIEW_MATRIX)*vec3(UV2.x,0.,UV2.y);
}

void fragment() {
	if (volume<.005 || front<-.20 || depth<-.105) { discard; }
	float phase=(UV.y+advance_m)/course_m;
	float count=floor(course_m/1.14+.5);
	vec2 flow=vec2(UV.x,phase*count);
	// Stretched threads overtake a slower layer at the banks. The broad
	// ripples and small entrained bubbles ride the same uphill current.
	vec2 slow=vec2(UV.x*1.49,(UV.y+.68*advance_m)*count/course_m);
	float bend=texture(eddies,slow).r-.5;
	flow.x+=.105*bend;
	float ripple=texture(eddies,flow*vec2(3.61,1.)).r-.5;
	float froth=texture(eddies,flow*vec2(7.35,3.)+vec2(.082*ripple,.31)).r;
	float bank=depth+.14*bend+.062*ripple;
	float coverage=smoothstep(-.058,.046,bank)*smoothstep(-.20,.04,front);
	if (coverage<.006) { discard; }
	vec3 across=normalize(cross_view);
	vec3 downhill=normalize(cross(NORMAL,across));
	float chop=(.28+.72*turbulence)*smoothstep(-.06,.12,bank);
	vec3 slopes=across*(ripple+.47*bend)+downhill*(froth-.48+.20*roll);
	vec3 n=normalize(NORMAL+slopes*chop*.68);
	if (dot(n,VIEW)<0.) { n=-n; }
	NORMAL=n;
	float fresnel=pow(1.-clamp(dot(n,VIEW),0.,1.),4.);
	vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
	float strip=exp(-76.*r.x*r.x)*smoothstep(.54,.98,r.y);
	float wall=exp(-118.*r.y*r.y)*smoothstep(.57,.96,abs(r.z));
	vec2 offset=(slopes.xy*chop+.17*n.xy)*vec2(.022,-.022)/max(1.,-VERTEX.z);
	vec3 stone=textureLod(room,SCREEN_UV+offset,0.).rgb;
	vec3 reflected=vec3(.055,.128,.172)+vec3(.77,.88,.96)*(.89*strip+.37*wall);
	float bore=1.-smoothstep(.0,.25,abs(front));
	float aerated=.09+.62*crest+.37*roll+.59*bore;
	float foam=smoothstep(.56,.84,froth+.25*ripple+.15*bend)*aerated*turbulence;
	float sheen=.035+.73*fresnel+.085*roll;
	vec3 film=mix(stone*vec3(.64,.855,.9),reflected,sheen)+vec3(.33,.45,.51)*strip*.26;
	EMISSION=mix(film,vec3(.76,.86,.88),min(.88,foam));
	ALBEDO=vec3(.006,.022,.026)+vec3(.14)*foam;
	METALLIC=0.;
	ROUGHNESS=.079+.21*foam;
	SPECULAR=.25;
	ALPHA=coverage*min(.94,.67+.23*fresnel+.26*foam)*smoothstep(.0,.3,volume);
}
