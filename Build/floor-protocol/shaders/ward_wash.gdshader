shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Strata in order of application: substrate, whitewash, service band,
// mineral drips. Metric joints wrap in plan even across the mitred rooms.
uniform sampler2D substrate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D deposit : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 pigment : source_color;
uniform vec3 lime : source_color;
uniform int finish;
uniform vec3 rail : source_color;
uniform float wear = .65;
uniform bool service = false;
uniform float height;
uniform float datum = 0.;
varying vec3 p;
varying vec3 face;

void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	p.y-=datum;
	face=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

float strip(float d, float half_width, float aa){
	return 1.-smoothstep(half_width-aa,half_width+aa,abs(d));
}

void fragment(){
	bool roof=finish==4;
	bool cap=abs(face.y)>.68;
	vec3 h=cap ? vec3(1.,0.,0.) : normalize(vec3(face.z,0.,-face.x));
	vec3 v=cap ? vec3(0.,0.,1.) : vec3(0.,1.,0.);
	vec2 extent=vec2(dot(p,h),dot(p,v));
	float level=p.y;
	float drop=height-level;
	vec2 grain=extent*(finish==1 ? vec2(.4,.39124) : vec2(.353,.386));
	vec3 core=texture(substrate,grain).rgb;
	vec3 pad=texture(deposit,extent*.263+vec2(.021,.66)).rgb;
	vec3 flake=texture(deposit,extent*vec2(.41,.362)).rgb;
	vec3 small=texture(deposit,extent*.838).rgb;
	vec3 profile=texture(relief,finish==1 ? grain : extent*.667).rgb;
	vec3 ox=pigment;
	vec3 chalk=lime;
	vec3 trim_color=rail;
	if (OUTPUT_IS_SRGB){ core*=core; ox*=ox; chalk*=chalk; trim_color*=trim_color; }
	float foot=1.-smoothstep(.19,.867,level+.29*(small.r-.48));
	float eave=1.-smoothstep(.02,.48,drop+.12*(pad.g-.5));
	float moisture=clamp(.92-1.33*pad.r-.58*(flake.g-.5)-.37*(small.g-.5),0.,1.);
	moisture*=wear;
	float leak=smoothstep(.418,.822,flake.b+moisture*.45);
	float draw=leak*smoothstep(.34,.91,moisture+.53*eave-.26*pad.g)*smoothstep(.01,.65,level);
	float crack=clamp(.89*moisture+.51*eave+.38*foot+.52*(small.r-.5)+.83*(small.g-.5),0.,1.3);
	float outer=smoothstep(.666,.765,crack);
	float pit=smoothstep(.737,.821,crack);
	vec2 unit=roof ? vec2(.606) : service ? vec2(1.2,.60) : vec2(.6,.30);
	vec2 cell=extent/unit;
	vec2 xy=abs(fract(cell+.5)-.5);
	vec2 size=clamp(fwidth(extent)*.615,vec2(.000435),vec2(.084));
	float aa=max(size.x,size.y);
	float step0=roof ? .006 : service ? .0004 : .00145;
	vec2 dist=xy*unit;
	vec2 depth=smoothstep(vec2(step0)-size,vec2(step0)+size,dist);
	float glass=depth.x*depth.y;
	float clarity=1.-smoothstep(.023,.097,aa);
	float seam=clarity*(1.-glass);
	vec2 roll=sign(fract(cell)-.5)*(1.-smoothstep(vec2(.00173),vec2(.0074),dist));
	vec2 grad=profile.rg*2.-1.;
	vec3 color;
	vec2 slope;
	float rough;
	if (roof){
		float ash=clamp(.61*moisture+.47*draw+1.68*max(.0,pad.g-.52),0.,1.);
		color=chalk*mix(.83,.55,ash)*(.622+.681*core.g);
		color=mix(color,vec3(.069,.068,.071),.87*seam);
		slope=grad*.149+.14*roll*clarity;
		rough=.703;
	}else{
		vec3 backing=core*vec3(.79,.764,.73)+vec3(.027,.024,.025);
		color=chalk*clamp(.629+core.g*.601+.62*(small.r-.5)+.37*(pad.r-.5),.28,1.15);
		if (finish==1){color=mix(color,backing,.31);}
		if (finish==3 && wear>.8){
			float repeat_x=abs(fract(extent.x*6.6)-.5);
			float thread=strip(repeat_x-.28,.031,min(.33,aa*6.61));
			color*=1.-.21*thread*clarity;
		}
		color*=1.-.421*outer;
		color=mix(color,backing,pit);
		color*=mix(vec3(1.),vec3(.57,.514,.374),.31*moisture+.653*draw);
		slope=grad*(finish==1 ? .694 : .344+.54*outer);
		rough=.823-.122*draw;
		if (finish==5){
			// Impact-resistant kick plate.
			color=ox*(.62+.74*core.g);
			color*=.52+.4*smoothstep(.002,.157,level);
			color=mix(color,vec3(.46,.46,.48),.64*strip(level-.215,.007,aa));
			slope=grad*.193;
			rough=.372;
		}else if (level<1.414){
			vec2 id=floor(cell);
			float variation=fract(52.982*fract(dot(id,vec2(.0672,.00583))));
			vec3 glaze=ox*(.935+.093*variation+.33*(small.g-.5)+.27*(flake.r-.5));
			float damage=wear*smoothstep(.782,.87,crack+.176*seam-.125);
			glaze=mix(glaze,vec3(.223,.219,.219)*(.706+small.g),.67*seam);
			float bumper=strip(level-1.164,.048,aa);
			float pin=strip(level-1.110,.006,aa);
			glaze=mix(glaze,trim_color*(.68+.49*pad.g),bumper);
			glaze=mix(glaze,vec3(.54,.55,.59),.83*pin);
			glaze=mix(glaze,backing*.64,damage);
			glaze*=1.-.32*foot-.378*draw;
			float height_mix=1.-smoothstep(1.21-aa,1.21+aa,level);
			float rim=strip(level-1.21,.007,aa);
			color=mix(color,glaze,height_mix);
			color*=1.-.45*rim;
			vec2 camber=(fract(cell)-.5)*(.049+.104*variation);
			vec2 bevel=(.18*roll+camber)*clarity*(service ? .23 : 1.);
			bevel.y+=.45*rim;
			slope=mix(slope,grad*(.057+.097*damage)+bevel,height_mix);
			rough=mix(rough,(service ? .66 : .34)+.78*seam+.253*damage+.207*(small.r-.5),height_mix);
		}
		color*=1.-.24*eave-.24*foot;
	}
	vec3 n=roof ? vec3(0.,-1.,0.) : face;
	NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(n+h*slope.x+v*slope.y));
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(max(color,vec3(0.))) : color;
	ROUGHNESS=clamp(rough,.181,.96);
	SPECULAR=roof ? .187 : .384;
	AO=roof ? 1.-.41*seam : 1.-.178*eave-.158*foot;
}
