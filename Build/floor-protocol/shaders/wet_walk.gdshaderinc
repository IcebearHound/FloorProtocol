#include "res://shaders/puddle.gdshaderinc"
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
float water_table(vec2 p, out vec2 grain) {
	grain=texture(flecks,p*.632).rg-vec2(.608,.641);
	return texture(flecks,p.yx*vec2(.083,.071)).r-.608;
}

vec2 joint_profile(vec2 part, vec2 pixel, out float seam, out float rim, out float wear) {
	// A narrow recessed bed with a light-catching arris on each side.
	// Fade the two directions independently when looking along a joint.
	vec2 gap=.5-abs(part-.5);
	vec2 near_joint=1.-smoothstep(vec2(.006),vec2(.034),pixel);
	vec2 cut=(1.-smoothstep(vec2(.0006),.0038+pixel*.5,gap))*near_joint;
	vec2 lip=(1.-smoothstep(vec2(.002),.011+pixel*.45,gap))*near_joint*(1.-cut);
	seam=max(cut.x,cut.y);
	rim=max(lip.x,lip.y);
	vec2 edges=(1.-smoothstep(vec2(.004),vec2(.036),gap))*(1.-smoothstep(vec2(.018),vec2(.086),pixel));
	wear=max(edges.x,edges.y);
	return (2.*step(.5,part)-1.)*lip*.095;
}

// The same physical depth of surface water drives roughness, darkening,
// the drops and the broken reflection, even on a remote camera.
vec4 rain_pool(vec3 at, vec3 eye, vec2 grain, float level) {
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
	if(shower>0. && d<9.) crown=drop_rings(at.xz)*shower*(1.-smoothstep(4.,9.,d));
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
