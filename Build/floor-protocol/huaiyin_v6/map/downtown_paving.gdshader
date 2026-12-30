shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://shaders/street_stone.gdshaderinc"

uniform bool crossing_strip = false;
varying vec3 here;
varying vec3 bearing;

void vertex() {
	here=mat3(MODEL_MATRIX)*VERTEX+(MODEL_MATRIX[3].xyz-map_origin);
	bearing=MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment() {
	vec3 base;
	float rough=.83;
	// Share the same world-space footprint before separating kerb and top.
	vec2 dx=dFdx(here.xz),dy=dFdy(here.xz);
	if (bearing.y>.5) {
		vec2 slope,grain;
		float level;
		base=street_stone(here.xz,dx,dy,slope,rough,grain,level);
		if (crossing_strip) {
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
			base*=colour;
		}
		EMISSION=wet_stone(here,CAMERA_POSITION_WORLD-map_origin,abs(dx)+abs(dy),grain,level,0.,base,slope,rough);
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.,slope.y));
	} else {
		// Read the narrow vertical band along the length of each return,
		// not the metre joints projected down the face.
		float run=abs(bearing.x)>abs(bearing.z) ? here.z : here.x;
		float depth=clamp((.15-here.y)/.31,0.,1.);
		base=texture(source_texture,vec2(run/3.,.567+.047*depth)).rgb;
		if (OUTPUT_IS_SRGB) base*=base;
		base*=mix(1.,.73,depth);
	}
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(base) : base;
	ROUGHNESS=rough;
	SPECULAR=.37;
}
