shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Garment, hair and hands share the same wet nap, but not the same motion.
// Movement is driven by the encounter's clock, not TIME (pauses and menus).
uniform sampler2D fibre : source_color, filter_linear_mipmap, repeat_enable;
uniform int fabric; // 0 shroud, 1 hands, 2 hair
uniform float clock;
uniform float catch_up;
uniform float beam;
uniform float curl;
uniform float reach = 1.;
varying vec3 local;

void vertex() {
	local=VERTEX;
	if (fabric==2) {
		float end=smoothstep(-.018,.40,VERTEX.y);
		VERTEX.x+=end*(.014*sin(clock*4.+VERTEX.y*9.+VERTEX.x*17.)+.025*catch_up);
		VERTEX.z+=end*(.019*cos(clock*2.+VERTEX.x*21.)+.079*catch_up);
	} else {
		// The wrists flex independently, with a wave crossing the fingers.
		if (fabric==1 && VERTEX.y<.0) {
			// Bend around the knuckles on an arc. Rotating the nail beds
			// with the cross-section keeps the fingertips round in close-up.
			float span=-VERTEX.y;
			float digit=round(COLOR.a*5.);
			float rate=curl*(10.3+3.3*sin(digit*1.57+clock*8.));
			float a=max(.0001,span*rate);
			float ca=cos(a), sa=sin(a);
			VERTEX.yz=vec2(-span*sa/a,-span*(1.-ca)/a)+VERTEX.z*vec2(-sa,ca);
			NORMAL.yz=mat2(vec2(ca,sa),vec2(-sa,ca))*NORMAL.yz;
			VERTEX.x*=1.-.13*a;
		}
		VERTEX.y+=max(0.,VERTEX.y-.52)*(reach-1.);
	}
}

void fragment() {
	vec2 at=vec2(.485,.154)+.126*fract(local.xy*vec2(4.,1.7)+local.zz*2.);
	vec3 cloth=texture(fibre,at).rgb;
	float grain=OUTPUT_IS_SRGB ? pow(cloth.g,2.2) : cloth.g;
	vec3 dye=pow(COLOR.rgb,vec3(2.2));
	float matte=1.;
	float k=clamp(1.5*grain+.405,.29,1.31);
	float rim=pow(1.-abs(dot(NORMAL,VIEW)),2.);
	float cloth_band=1.-smoothstep(.08,.19,max(dye.r,max(dye.g,dye.b)));
	if (fabric==2) {
		k*=.72;
		matte=.57;
	} else {
		if (fabric==1 && local.y<.153) {
			float veins=texture(fibre,vec2(.19,.47)+.26*vec2(local.x,local.y)*5.).r;
			k*=.72+.57*(OUTPUT_IS_SRGB ? pow(veins,2.2) : veins);
		} else {
			k*=.94+.055*sin(local.x*1950.)+.04*cos(local.y*1340.);
		}
		matte=.70+.17*cloth_band;
	}
	float light=max(.0,dot(NORMAL,normalize(vec3(-.79,-.31,.45))));
	vec3 surface=mix(dye,vec3(dot(dye,vec3(.27,.65,.08))),.36)*k;
	vec3 fill=surface*vec3(.58,.78,.92)*(.054+.25*light+.13*rim+.2*beam);
	fill+=vec3(.006,.009,.012)*rim*cloth_band;
	surface*=vec3(.51,.61,.63);
	ALBEDO=OUTPUT_IS_SRGB ? pow(surface,vec3(.455)) : surface;
	EMISSION=OUTPUT_IS_SRGB ? pow(fill,vec3(.455)) : fill;
	ROUGHNESS=matte;
	SPECULAR=.28;
}
