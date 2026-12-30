shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/salt_skin.gdshaderinc"

// Draw only the back of the enclosing box. Stop each ray at the street,
// a wall or a passer-by, even when the camera has stepped into the box.
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
instance uniform vec2 dispersal = vec2(0.); // exit progress, individual phase
varying vec3 eye;

void vertex(){
	eye=CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz;
}

void fragment(){
	float z=textureLod(scene_depth,SCREEN_UV,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc=vec3(SCREEN_UV,z)*2.-1.;
	#else
		vec3 ndc=vec3(SCREEN_UV*2.-1.,z);
	#endif
	vec4 hit=INV_PROJECTION_MATRIX*vec4(ndc,1.);
	float limit=length(hit.xyz)/max(hit.w,.00001);
	float t=dispersal.x;
	float width=.72+.39*sqrt(t);
	vec3 radii=vec3(width,1.51+.08*t,width);
	vec3 start=(eye-vec3(.0,.24*t,.0))/radii;
	vec3 ray=mat3(INV_VIEW_MATRIX)*(-VIEW)/radii;
	float along=clamp(-dot(start,ray)/dot(ray,ray),.0,limit);
	vec3 p=start+ray*along;
	float r=length(p);
	if(r>1.24){ discard; }

	// A dense core covers the face and hands together. Let the edges curl
	// upwards and break into wisps without pulling the mass down to the feet.
	vec3 q=p*vec3(2.3,3.7,2.3)+vec3(dispersal.y,-1.28*t,.51*t);
	float broad=salt_cloud(q);
	float fold=salt_cloud(q*2.31+broad*.91+vec3(.41*t,0.,0.));
	float grain=salt_cloud(q*5.43+fold*.72);
	float curl=broad+.54*fold+.22*grain;
	float thin=smoothstep(.29,.98,t);
	float edge=r+(.5+.4*thin)*curl+.19*thin;
	float cloud=(1.-smoothstep(.43,1.03,edge))*(1.-smoothstep(.94,1.24,r));
	vec3 ink=mix(vec3(.001,.0014,.002),vec3(.019,.022,.026),smoothstep(.24,1.,edge));
	ALBEDO=OUTPUT_IS_SRGB ? pow(ink,vec3(.455)) : ink;
	ALPHA=cloud*smoothstep(0.,.136,t)*(1.-thin)*smoothstep(.06,.46,along);
}
