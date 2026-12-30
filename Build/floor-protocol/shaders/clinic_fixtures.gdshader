shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The stock carries linear vertex colour and contact occlusion. Printing,
// satin and sheet metal share the same metre scale across all three levels.
uniform sampler2D surface : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D plate : source_color, hint_default_white, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D late_shift : source_color, hint_default_white, repeat_disable, filter_linear_mipmap_anisotropic;
uniform bool print_face = false;
uniform bool silver_print = false;
uniform float exposure_lock = 0.;
uniform vec2 call_shift = vec2(0.);
uniform bool cloth = false;
uniform bool veneer = false;
uniform bool failing = false;
uniform float glow = .028;
uniform float alloy = .043;
uniform float satin = .467;
varying vec3 site;
varying vec3 facing;

void vertex() {
	site=VERTEX;
	facing=NORMAL;
}

void fragment() {
	vec3 pigment=COLOR.rgb;
	vec3 n=abs(facing);
	vec2 p=n.y>max(n.x,n.z) ? site.xz : vec2(n.x>n.z ? site.z : site.x, site.y);
	if(veneer) p*=vec2(.694,2.61);
	else if(cloth) p*=vec2(1.89,1.32);
	else p*=vec2(1.35,.856);
	float detail=1.-smoothstep(6.,18.,length(VERTEX));
	float grit=texture(surface,p).g-.53;
	if(cloth) grit+=.109*(sin(p.x*449.)+sin(p.y*524.));
	float relief=grit*detail;
	if(print_face) {
		vec3 ink=texture(plate,UV+call_shift).rgb;
		if(silver_print) {
			// Face the photograph and the red seat is empty. Walk on and
			// the other exposure emerges, confined to the centre of the print.
			float glance=1.-smoothstep(.56,.84,abs(dot(normalize(NORMAL),VIEW)));
			glance=clamp(glance+exposure_lock,0.,1.);
			float centre=1.-smoothstep(.14,.29,abs(UV.x-.5));
			ink=mix(ink,texture(late_shift,UV).rgb,glance*centre);
		}
		if(OUTPUT_IS_SRGB) ink*=ink;
		pigment*=ink;
		relief*=.24;
	}
	float tooth=cloth ? .44 : (veneer ? .62 : .25);
	pigment*=max(.36,1.+tooth*relief);
	float power=glow;
	if(failing) {
		// A lazy ballast dip, not a strobe. Does not touch room lights.
		float dip=smoothstep(.895,.993,sin(TIME*.901)*cos(TIME*1.441));
		power*=1.-dip*.51;
	}
	vec3 vx=dFdx(VERTEX),vy=dFdy(VERTEX);
	vec3 slope=vx*dFdx(relief)/max(dot(vx,vx),1e-8)+vy*dFdy(relief)/max(dot(vy,vy),1e-8);
	NORMAL=normalize(NORMAL-clamp(slope*.00049,vec3(-.146),vec3(.146)));
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(max(pigment,vec3(0.))) : pigment;
	EMISSION=ALBEDO*power;
	ROUGHNESS=clamp(satin+.212*relief,.19,.95);
	SPECULAR=.32;
	METALLIC=alloy;
}
