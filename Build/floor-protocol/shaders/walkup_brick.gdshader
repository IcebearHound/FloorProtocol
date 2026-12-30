shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
#include "res://shaders/walkup_rooms.gdshaderinc"

// 6, 9 and 12 retain their authored three-dimensional street fronts.
// 0: original masonry, 1: actual room backs, 2: five-view horizon proxy.
uniform int family;
uniform int layer_kind;
uniform sampler2D undercoat : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bedding : hint_normal, filter_linear_mipmap;
uniform vec3 uv_scale = vec3(1.);
uniform vec3 uv_offset = vec3(0.);
uniform vec4 base_tint : source_color = vec4(1.);
uniform float rough = .87;
uniform float normal_depth = 0.;
varying vec3 site;
varying vec3 axis;

void vertex() {
	site=VERTEX;
	axis=NORMAL;
	plot=dwelling(MODEL_MATRIX[3].xz);
}

// A street-facing opening already has a frame and a real inset pane. The
// proxy uses the same physical aperture, mullion, curtain and room number.
vec3 interior(vec3 original,vec2 metre,vec2 dx,vec2 dy,bool side,out vec3 light) {
	float tall=family==6 ? 4. : 6.;
	float pitch=family==9 && site.y>=24. ? 2. : 4.;
	vec2 cell=(metre-vec2(family==12 ? 1. : 0.,tall))/vec2(pitch,3.);
	vec2 q=fract(cell);
	vec2 size=vec2(.356,.397);
	vec2 center=vec2(.5,.413);
	if (family==6) {
		size=site.y>=13. ? vec2(.091,.192) : vec2(.286,.265);
		center.y=site.y>=13. ? .419 : .452;
	} else if (family==12) {
		size=vec2(.123,.337);
		center.y=.439;
	} else if (pitch<3.) {
		size=vec2(.455,.419);
		center.y=.461;
	}
	vec2 sx=dx/vec2(pitch,3.);
	vec2 sy=dy/vec2(pitch,3.);
	vec2 px=max(vec2(.0002),(abs(sx)+abs(sy))*.5);
	float pane=pane_rect(q-center,size,px);
	if (pane<=0.) {
		light=vec3(0.);
		return original;
	}
	vec3 room=household(64.+floor(cell.x)+(side ? 12. : 0.),floor(cell.y));
	vec2 unit=(q-center)/size*.5+.5;
	float edge=room.z>.5 ? unit.x : 1.-unit.x;
	float curtain=1.-smoothstep(.708*room.y,.708*room.y+.054,edge);
	vec3 painted=original*vec3(.79,.904,.98);
	if (curtain>0.) {
		vec2 crop=vec2(.258,.37);
		vec2 copy=vec2(.196,.358)+vec2(edge,1.-unit.y)*crop;
		vec2 jacobian=vec2(room.z>.5 ? 1. : -1.,-1.)*crop*.5/size;
		vec3 address=atlas_guard(copy,(abs(sx)+abs(sy))*abs(jacobian),.012);
		vec2 uv=vec2(room.y>.837 ? .5 : 0.,0.)+address.xy*.25;
		vec2 rate=jacobian*(.25*address.z);
		vec3 fabric=textureGrad(sheet,uv,sx*rate,sy*rate).rgb;
		if (OUTPUT_IS_SRGB) fabric*=fabric;
		painted=mix(painted,fabric*.729,curtain);
	}
	light=bulb(room,false)*occupied(room.x)*pane*(1.-.612*curtain);
	if (layer_kind==2) {
		// The glass over the true room uses 0.586 opacity. Its baked
		// counterpart already contains that filter, so only add the spill.
		light*=.414;
		painted=mix(original,painted,.414);
	}
	return mix(original,painted,pane);
}

void fragment() {
	vec2 tex=UV*uv_scale.xy+uv_offset.xy;
	vec2 du=dFdx(tex);
	vec2 dv=dFdy(tex);
	bool side=abs(axis.x)>.81;
	bool wall=side || abs(axis.z)>.81;
	bool back=axis.z<-.81;
	bool flank=back || axis.x>.81 || (axis.x<-.81 && family!=9);
	float base=family==6 ? 4. : 0.;
	float roof=family==6 ? 16. : (family==9 ? 27. : 24.);
	vec2 span=family==6 ? vec2(12.) : (family==9 ? vec2(20.,16.) : vec2(14.,12.));
	float along=site.x+(family==9 ? 9. : 7.);
	float front=family==12 && layer_kind!=2 ? .0402 : 0.;
	float deep=front-site.z;
	float run=side ? span.y : span.x;
	float face=side ? (axis.x>0. ? deep : span.y-deep) : (back ? span.x-along : along);
	vec2 metre=vec2(face,site.y);
	// Differentiate continuous distances, never the discontinuous atlas.
	vec2 dx=dFdx(metre);
	vec2 dy=dFdy(metre);
	vec3 light=vec3(0.);
	vec3 paint;
	vec3 normals=vec3(.5,.5,1.);
	float strength=0.;
	float finish=rough;
	float offset=side ? (axis.x>0. ? span.x-along : along) : span.y-deep;
	if (flank && abs(offset)<.051 && site.y>=base && site.y<roof) {
		float n=floor(run/3.+.5);
		vec2 rate=vec2(n/run,1./3.);
		vec2 grid=(metre-vec2(0.,base))*rate;
		float bay=floor(grid.x);
		float core=floor(n*.5);
		float kind=0.;
		if (back) {
			if (bay==core) kind=family==6 ? 5. : 2.;
			else if (bay==0. || bay==n-1.) kind=1.;
			else if (bay==core-1.) kind=3.;
		} else {
			if (bay==core) kind=3.;
			else if (bay==0.) kind=4.;
			else if (bay==n-1. && axis.x>0.) kind=5.;
		}
		float key=bay+(back ? 24. : (axis.x>0. ? 36. : 48.));
		paint=suite(kind,key,grid,dx*rate,dy*rate,light);
		paint*=1.-.214*smoothstep(roof-.44,roof,site.y);
		finish=.879;
	} else {
		paint=textureGrad(undercoat,tex,du,dv).rgb;
		if (OUTPUT_IS_SRGB) paint*=paint;
		paint*=base_tint.rgb*COLOR.rgb;
		if (normal_depth>0.) {
			strength=normal_depth*(1.-smoothstep(37.,102.,length(VERTEX)));
			if (strength>0.) normals=textureGrad(bedding,tex,du,dv).rgb;
		}
		if (layer_kind!=0 && wall && !flank && site.y>=(family==6 ? 4. : 6.) && site.y<roof) {
			paint=interior(paint,metre,dx,dy,side,light);
		}
	}
	paint=wash(paint,wetness);
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(paint) : paint;
	EMISSION=light;
	NORMAL_MAP=normals;
	NORMAL_MAP_DEPTH=strength;
	ROUGHNESS=clamp(finish-.117*wetness,.34,.99);
	SPECULAR=.218;
}
