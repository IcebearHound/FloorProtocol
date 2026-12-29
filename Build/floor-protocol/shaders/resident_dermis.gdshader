shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/salt_skin.gdshaderinc"

// Mouth / reversed gravity / lift in darkness / wetness. Per copy, not
// per surface: a procession can turn and breathe at different moments.
instance uniform vec4 gesture = vec4(0.);
varying vec3 rest_mm;
varying float layer;

void vertex() {
	rest_mm=VERTEX*1000.;
	layer=round(UV2.y*32.);
	vec3 travel=(vec3(UV,UV2.x)-vec3(.5))*.512;
	VERTEX+=travel*(layer==5. ? gesture.y : gesture.x);
}

void fragment() {
	vec3 p=rest_mm;
	float size=max(length(dFdx(p)),length(dFdy(p)));
	float detail=1.-smoothstep(.44,2.2,size);
	float stains=salt_cloud(p*.094);
	float grain=salt_cloud(p*1.34)*detail;
	vec2 bump=vec2(dFdx(grain),dFdy(grain));
	float surface=round(layer);
	vec3 ink=COLOR.rgb;
	float rough=.64;
	float gloss=.26;
	float metallic=0.;
	float lamp=.066+gesture.z;
	float relief=.112;
	vec3 glow=vec3(0.);
	if (surface==0.) {
		ink=salt_tone(ink,p,stains,grain,detail);
		rough=.62+.18*grain+.14*stains;
		gloss=.29;
		BACKLIGHT=ink*vec3(.17,.057,.035);
	} else if (surface==6. || surface==7.) {
		// Cornea and the two points of the reflected bulb.
		rough=.179;
		gloss=.51;
		relief=.004;
		lamp+=.172;
		if (surface==7.) { glow=ink*1.06; }
	} else if (surface==5.) {
		float strand=sin(3.72*p.x+.18*p.y+2.16*p.z);
		ink*=.91+.22*stains+detail*.17*strand;
		rough=.47+.12*grain;
		gloss=.21;
		relief=.061;
	} else if (surface==8. || surface==4. || surface==10.) {
		float warp=sin(dot(p,vec3(6.39,1.23,4.45)));
		float weft=cos(dot(p,vec3(1.47,7.21,1.16)));
		ink*=.95+.41*stains+.29*grain+.12*warp*weft*detail;
		rough=.81+.13*grain;
		gloss=.17;
		relief=.23;
	} else if (surface==9.) {
		metallic=.69;
		rough=.44+.28*stains;
		gloss=.39;
		ink*=.92+.52*stains+.23*grain;
	} else if (surface==2. || surface==12.) {
		rough=.48+.13*grain;
		gloss=.27;
		ink*=.9+.37*stains+.16*grain;
	} else if (surface==13.) {
		rough=.83;
		gloss=.086;
		ink*=.8+.28*stains+.183*grain;
	} else {
		// Gums, mouth cavity, sinews and saliva.
		ink*=.88+.35*stains+.18*grain;
		rough=surface==3. ? .69 : .404+.12*stains;
		gloss=surface==3. ? .14 : .297;
		relief=.084;
	}
	ALBEDO=ink;
	METALLIC=metallic;
	SPECULAR=gloss;
	ROUGHNESS=clamp(rough-.105*gesture.w,.145,.989);
	EMISSION=ink*lamp+glow;
	NORMAL=normalize(NORMAL+vec3(relief*bump,0.));
}
