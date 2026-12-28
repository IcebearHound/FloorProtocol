shader_type spatial;
render_mode cull_back, specular_disabled;

uniform sampler2D veil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D guest : hint_default_black, repeat_disable, filter_linear_mipmap;
uniform vec4 colour : source_color;
uniform vec4 call = vec4(0.);
varying vec2 roll;
varying float gather;

void vertex(){
	// One continuous length of cotton behind all the bars of the bay.
	float x=UV.x;
	float a=53.52*x+.4*sin(19.42*x)+.42*sin(9.31*x+UV.y);
	gather=sin(a)+.223*sin(2.*a+.312);
	roll=vec2(x+.0061*gather,UV.y-.005*sin(9.31*x));
	vec3 axis=normalize(cross(vec3(0.,1.,0.),NORMAL));
	VERTEX+=NORMAL*.047*gather;
	NORMAL=normalize(NORMAL-axis*.79*cos(a));
}

float shadow(vec2 metres) {
	// A diffuse shadow sharpens as the palm reaches the cloth. The
	// shoulder and tied-back hair move first; the raised hand stays put.
	float step_in=call.y;
	float knuckle=call.z;
	float turn=call.w;
	float walk=smoothstep(.0,.74,step_in);
	vec2 centre=vec2(mix(-1.14,-.032,walk),-.477-.03*sin(12.3*step_in));
	vec2 here=metres-centre;
	vec2 uv=here/(vec2(1.,1.5)*mix(.901,1.133,step_in))+vec2(.5,.0);
	float face=1.-smoothstep(.383,.521,uv.y);
	face*=1.-smoothstep(.635,.792,uv.x);
	float hinge=turn*face;
	uv+=hinge*vec2((uv.y-.365)*.61,(.493-uv.x)*.264);
	uv.x+=.05*hinge;
	uv.y+=.019*turn*turn*face;
	uv.y+=.047*knuckle*smoothstep(.636,.809,uv.x);
	float border=min(uv.x,min(1.-uv.x,uv.y));
	float contact=smoothstep(.764,.97,step_in);
	float opacity=textureLod(guest,uv,mix(5.62,3.11,contact)-knuckle*.79).a;
	return smoothstep(.08,.947,opacity)*smoothstep(.0,.041,border)*(.67+contact*.319);
}

void fragment(){
	vec2 p=roll;
	float seam=abs(sin(3.141593*p.x*2.));
	float cord=1.-smoothstep(.0025,.008,abs(fract(abs(p.y)*2.)-.826));
	float fibres=texture(veil,p*vec2(.84,1.32)).r;
	float pleat=clamp(.826+.229*gather+.31*(fibres-.21),.48,1.12);
	float hem=mix(.6,1.,smoothstep(.0,.058,seam))*(1.-.19*cord);
	ALBEDO=colour.rgb*pleat*hem*.293;
	ROUGHNESS=.96;
	if(call.x>.0){
		vec2 anchor=(p-.5)*vec2(1.371,1.903);
		float stain=shadow(anchor);
		float edge=clamp(1.-.78*dot(anchor,anchor),.093,1.);
		float lamp=1.-smoothstep(.044,1.058,length(anchor+vec2(-.317,.125)));
		vec3 hot=mix(vec3(.945,.281,.071),vec3(1.69,.899,.308),lamp);
		vec3 flame=hot*(.713+.424*lamp)*edge*pleat*hem;
		EMISSION=(OUTPUT_IS_SRGB ? sqrt(flame) : flame)*call.x*(1.-stain);
		ALBEDO*=1.-stain*.82;
	}
}
