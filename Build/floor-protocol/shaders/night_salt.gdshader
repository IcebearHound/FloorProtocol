shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/die_finish.gdshaderinc"

// The paint transfer and the colour/occlusion baked into the die are
// separate. Only this material is shared by the car and the optical rooms.
uniform sampler2D transfer : source_color, hint_default_white, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D drops : repeat_enable, filter_linear_mipmap;
uniform float oxide = .6;
uniform float metal = .0;
uniform float light_output = .0;
uniform float relief_mm = .0;
uniform int warp = 0;
uniform int rig = 0;
uniform float cue = 0.;
uniform float motion = 0.;
varying vec3 local;
varying vec3 location;

mat2 rotate(float a) {
	float c=cos(a);
	float s=sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex() {
	COLOR.rgb=die_tint(COLOR.rgb);
	local=VERTEX;
	// Skin, fins, gill, teeth and lateral-line lamps use the same spinal
	// curve. Bending happens before the railcar instance transform.
	if (warp==2) {
		float u=VERTEX.z;
		// The pharynx expands before a dash. Keep the annular teeth
		// attached and straighten the snout along the locked water seam.
		float gape=cue*smoothstep(-.16,.34,u);
		VERTEX.xy*=1.+gape*vec2(.32,.53);
		float flex=1.-cue*smoothstep(-2.1,-.03,u);
		float phase=motion+u*1.136;
		float angle=atan(1.26*flex*cos(phase));
		float bulge=cos(motion*1.53+u*1.548);
		float x=VERTEX.x;
		VERTEX.x=x*cos(angle)+1.21*flex*(sin(phase)-sin(motion));
		VERTEX.z=u-x*sin(angle);
		VERTEX.y+=.182*(bulge-cos(motion*1.53))-.137*smoothstep(.11,1.1,-u);
		NORMAL.xz=rotate(-angle)*NORMAL.xz;
	} else if (rig==1) {
		// Restrained patient. Freeze the shoulders, but let a breath pass
		// through the jaw between two glances. Leave the casters grounded.
		float lean=smoothstep(1.53,2.02,local.y)*(1.-smoothstep(.29,.47,abs(local.x)));
		float turn=lean*(.107*sin(motion*2.27)+cue*.199);
		VERTEX.xy=rotate(turn)*(VERTEX.xy-vec2(-.054,1.721))+vec2(-.054,1.721);
		NORMAL.xy=rotate(turn)*NORMAL.xy;
		VERTEX.z+=lean*.042*sin(motion*3.13);
	} else if (rig==2) {
		float pull=smoothstep(.78,1.93,-local.y);
		VERTEX.x+=pull*.052*sin(motion*2.16+local.x*3.+local.y);
		VERTEX.z+=pull*pull*.088*cos(motion*2.72+local.x*4.53);
	} else if (rig==3) {
		float skirt=1.-smoothstep(.0,.69,local.y);
		VERTEX.x+=skirt*.032*cos(motion*2.82+local.x*6.3);
		VERTEX.z+=skirt*.064*sin(motion*2.14+local.x*7.12);
	} else if (rig==4) {
		float reach=smoothstep(.36,.99,abs(local.x));
		VERTEX.y+=reach*.083*sin(motion*4.41+local.x*2.9+local.y*3.78);
		VERTEX.z+=reach*.063*cos(motion*3.52+local.y*6.);
	}
	if (warp==1) {
		VERTEX.x+=.008*sin(motion*2.23+local.y*16.+local.z*12.);
	}
	location=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec3 paper=texture(transfer,UV).rgb;
	vec3 color=paper*COLOR.rgb;
	float value=dot(OUTPUT_IS_SRGB ? paper*paper : paper,vec3(.23,.63,.14));
	vec3 n=die_normal(normalize(NORMAL),VERTEX,value,relief_mm);
	float wetness=0.;
	if(location.y<.041 && abs((mat3(INV_VIEW_MATRIX)*n).y)>.81 && light_output<.05) {
		vec2 world=location.xz;
		float tide=texture(drops,world*.19).r;
		float stain=texture(drops,world*.061+vec2(.3,.71)).r;
		wetness=smoothstep(.25,.424,tide*.59+stain*.51);
		color*=1.-.27*wetness;
	}
	float energy=light_output;
	if (warp==3) {
		energy*=.48+cue*.73+.147*sin(motion*7.41+location.x*6.6+location.y);
	}
	if (warp==5) {
		// Only the silk diffusers turn red. Lettering and cage stay dark.
		color*=mix(vec3(.56,.313,.14),vec3(1.,.034,.011),cue);
		energy*=.81+cue*1.82;
	}
	if (warp==6) {
		float grazing=pow(1.-max(0.,dot(n,VIEW)),3.);
		energy+=grazing*.19;
	}
	// Oily pin highlights survive, but never white out the painted details.
	NORMAL=n;
	ALBEDO=color;
	METALLIC=metal;
	SPECULAR=.41+wetness*.074;
	ROUGHNESS=clamp(die_roughness(oxide,metal,value,relief_mm)-wetness*.144,.15,.97);
	EMISSION=color*energy;
	// Deep behind the grille the throat receives only the faint light
	// caught between the teeth, not the glare of the two front lamps.
	if (warp==7) {
		ALBEDO=vec3(0.);
		SPECULAR=0.;
	}
}
