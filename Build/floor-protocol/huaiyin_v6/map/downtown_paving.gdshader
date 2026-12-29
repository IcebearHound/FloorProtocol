shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://shaders/wet_walk.gdshaderinc"

uniform sampler2D source_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool crossing_strip = false;
varying vec3 here;
varying vec3 bearing;

void vertex() {
	here=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-map_origin;
	bearing=MODEL_NORMAL_MATRIX*NORMAL;
}

vec3 batch_mark(vec2 tile) {
	vec3 seed=fract(tile.xyx*vec3(.1031,.1030,.0973));
	seed+=dot(seed,seed.yxz+33.33);
	return fract((seed.xxy+seed.yzz)*seed.zyx);
}

void fragment() {
	// Bottom atlas strip: three 1 m tiles. Differentiate the unwrapped
	// metres, not fract(), so the lip stays narrow at a grazing angle.
	vec2 p=here.xz;
	bool upper_face=bearing.y>.5;
	vec2 span=upper_face ? p/3. : vec2((p.x+p.y)/3.,(.15-here.y)*(.051434/.31));
	vec2 dx=dFdx(span);
	vec2 dy=dFdy(span);
	vec2 uv=vec2(fract(span.x),upper_face ? .665663+fract(p.y)*.333327 : .565265+clamp(span.y,0.,.051434));
	vec3 base=textureGrad(source_texture,uv,dx,dy).rgb;
	if (crossing_strip && upper_face) {
		// The relief is optical: worn brass-coloured concrete buttons on
		// the ramp, flush curb stones elsewhere. No extra collision plane.
		vec2 pixel=max(fwidth(UV),vec2(.0001));
		float band=1.-smoothstep(.139-pixel.y,.14+pixel.y,UV.y);
		float mouth=1.-smoothstep(.89-pixel.x,.9+pixel.x,UV.x);
		float inset=abs(UV.y-.51);
		float pad=mouth*(1.-smoothstep(.238-pixel.y,.24+pixel.y,inset));
		vec2 d=fract((UV-vec2(0.,.27))/.06)-.5;
		float detail=1.-smoothstep(.009,.035,max(pixel.x,pixel.y));
		float stud=(1.-smoothstep(.18,.27,length(d)))*detail;
		float shine=stud*(.11+.64*(d.x-d.y));
		vec3 colour=mix(vec3(1.),vec3(.83,.86,.88),band*(1.-mouth));
		colour=mix(colour,vec3(1.52,1.12,.55)*(1.+shine),pad);
		base*=OUTPUT_IS_SRGB ? sqrt(colour) : colour;
	}
	float rough=.88;
	if(dressed) {
		vec2 face=textureGrad(mineral,uv,dx,dy).rg;
		vec2 slope=2.*textureGrad(relief,uv,dx,dy).rg-1.;
		vec3 seed=batch_mark(floor(p));
		vec2 grain=texture(flecks,p*.632).rg-vec2(.608,.641);
		float bleed=texture(flecks,p.yx*vec2(.083,.071)).r-.608;
		vec2 joint=.5-abs(fract(p)-.5);
		float edge=min(joint.x,joint.y);
		float lime=1.-smoothstep(.004,.048,edge+grain.x*.17+bleed*.09);
		float grade=upper_face ? .85+seed.x*.27 : .89;
		// Some slabs have been replaced. Salt and moss collect on the
		// sheltered sides of the arrises, not across the entire footway.
		vec3 tint=upper_face ? mix(vec3(.85,.96,1.),vec3(1.07,.98,.87),seed.y) : vec3(.9,.9,.87);
		float mottling=clamp(1.+1.64*bleed+grain.x*.94,.64,1.24);
		float bloom=lime*smoothstep(-.047,.087,bleed+.064*(seed.z-.5));
		vec3 cast=tint*grade*mottling*mix(.62,1.,face.x);
		cast*=mix(vec3(1.),vec3(.48,.61,.39),bloom);
		base*=OUTPUT_IS_SRGB ? sqrt(cast) : cast;
		rough=clamp(face.y*.91+grain.y,.51,.99);
		if (upper_face) {
			vec2 normal_xz=slope*vec2(.64,-.64)+grain*.37;
			float fill_level=bleed+grain.x*.31+.048*(seed.z-.5)+.052*lime;
			vec4 pools=rain_pool(here,CAMERA_POSITION_WORLD-map_origin,grain,fill_level);
			base*=1.-pools.a*(OUTPUT_IS_SRGB ? .27 : .49);
			rough=mix(rough,.195,pools.a);
			normal_xz*=1.-pools.a*.57;
			EMISSION=pools.rgb;
			// Access strips and MultiMesh walks do not share tangent bases.
			NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(normal_xz.x,0.,normal_xz.y));
		}
	}
	ALBEDO=base;
	ROUGHNESS=rough;
	SPECULAR=.37;
}
