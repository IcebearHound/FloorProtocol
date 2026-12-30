#include "res://shaders/puddle.gdshaderinc"
#include "res://shaders/paving_joint.gdshaderinc"
uniform sampler2D flecks : filter_linear_mipmap, repeat_enable;
uniform sampler2D exposed : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D posts : filter_nearest, repeat_disable, hint_default_black;
uniform vec3 map_origin = vec3(0.);
uniform float wetness = 0.;
uniform float shower = 0.;
uniform float street = 0.;
uniform float lantern_height;
uniform bool dressed = false;

// Sample into the same basins on either side of a change of material.
// The finer of the two fields breaks up the reflection near the listener.
float water_table(vec2 p, vec2 dx, vec2 dy, out vec2 grain) {
	grain=textureGrad(flecks,p*.632,dx*.632,dy*.632).rg-vec2(.608,.641);
	vec2 scale=vec2(.083,.071);
	return textureGrad(flecks,p.yx*scale,dx.yx*scale,dy.yx*scale).r-.608;
}

// The same physical depth of surface water drives roughness, darkening,
// the drops and the broken reflection, even on a remote camera.
vec4 rain_pool(vec3 at, vec3 eye, vec2 footprint, vec2 grain, float level) {
	vec3 delta=at-eye;
	float d2=dot(delta,delta);
	// The shop forecourt rises continuously to the door at +.697 m.
	if(wetness<=.01 || at.y<=-.22 || at.y>=.74 || d2>=3600.) return vec4(0.);
	vec2 city=vec2(420.,300.);
	float sky_view=textureLod(exposed,at.xz/city+.5,0.).r;
	if(sky_view<.1) return vec4(0.);
	float d=sqrt(d2);
	float wet=wetness*(1.-smoothstep(36.,60.,d));
	float water=smoothstep(.024,.092,level+wet*.098-.057);
	float film=wet*mix(.22,1.,water);
	// Road strips already have a distant lamp pass. Reflect only
	// the low courtyard lanterns here, never in the adjoining turf.
	if(sky_view>.60 || delta.y>=-.25 || d>=26.) return vec4(0.,0.,0.,film);
	float crown=0.;
	if(shower>0. && d<9.) crown=drop_rings(at.xz,footprint)*shower*(1.-smoothstep(4.,9.,d));
	float spec=0.;
	if(street>.01) {
		vec2 ray=delta.xz/(-delta.y);
		vec2 hit=at.xz+ray*(lantern_height-at.y);
		vec4 bulb=textureLod(posts,hit/city+.5,0.);
		if(bulb.a>.5) {
			vec2 miss=at.xz+ray*(bulb.z-at.y)-bulb.xy;
			vec2 fwd=normalize(delta.xz+.0001);
			float depth=dot(miss,fwd)+grain.y*11.;
			float side=dot(miss,vec2(-fwd.y,fwd.x))+grain.x*4.;
			float taper=1.-smoothstep(2.8,4.,max(abs(miss.x),abs(miss.y)));
			spec=exp(-abs(side)*3.65-abs(depth)*.67)*taper*street*(1.+1.67*crown);
		}
	}
	vec3 reflection=(OUTPUT_IS_SRGB ? vec3(.96,.72,.34) : vec3(.93,.46,.13))*spec;
	reflection+=vec3(.068,.087,.11)*crown;
	return vec4(reflection*film*(1.-smoothstep(13.,26.,d)),film);
}
