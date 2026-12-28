shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
// Overcast beyond the opaque street. Reconstruct the actual camera ray
// so the drain stays above this block, rather than following mouse look.
uniform sampler2D scene_depth: hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D billows: repeat_enable, filter_linear_mipmap;
uniform vec3 bearing;
uniform float age;
uniform float strength;
uniform float pull;
uniform float flash;
uniform float outside;

void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}

mat2 spin(float t){
	return mat2(vec2(cos(t),sin(t)),vec2(-sin(t),cos(t)));
}

float cloud(vec2 p){
	return textureLod(billows,p,0.).r;
}

float mass(vec2 point){
	vec2 p=point+age*vec2(.018,-.005);
	float a=cloud(p);
	float b=cloud(p*2.35+a*.11);
	float c=cloud(p*6.31+b*.08);
	float d=cloud(p*14.51+vec2(c*.14,0.));
	return clamp(.51+(a-.5)*1.24+(b-.5)*.72+(c-.5)*.37+(d-.5)*.22,0.,1.);
}

vec3 drain(vec3 ray){
	vec3 axis=normalize(bearing+vec3(0.,.385,0.));
	vec3 right=normalize(cross(axis,vec3(0.,1.,0.)));
	vec3 up=cross(right,axis);
	float facing=dot(ray,axis);
	vec2 p=vec2(dot(ray,right),dot(ray,up)*1.76)/max(.28,facing);
	float r=length(p);
	float swirl=age*.31+.55*pull+3.13*log(.19+r);
	vec2 curl=spin(swirl)*p;
	float sky=mass(ray.xz*.36/max(.32,ray.y+.41)+ray.y*.13);
	float front=smoothstep(.37,.89,facing);
	float flank=mass(curl*.261+vec2(.16,.02*age));
	float turbulence=mix(sky,flank,front);
	float ridge=mass(curl*.86+turbulence*.096);
	float radius=r+.109*(turbulence-.5)+.026*(ridge-.5);
	float ring=.164+.049*pull;
	float band=pow(max(0.,cos(radius*30.+flank*4.1+age*.91)),3.);
	vec3 horizon=mix(vec3(.099,.14,.143),vec3(.026,.055,.074),smoothstep(.0,.3,ray.y));
	vec3 vapor=mix(vec3(.009,.016,.025),vec3(.162,.243,.23),turbulence);
	vapor*=.52+.45*ridge+band*front*.23;
	vec3 light=vec3(1.,.343,.158);
	vec3 coal=vec3(.005,.003,.006);
	vec3 under=mix(vapor,horizon,.75*(1.-smoothstep(-.017,.18,ray.y)));
	float throat=1.-smoothstep(ring-.004,ring+.031,radius);
	float fold=exp(-max(0.,radius-ring)*6.3);
	float edge=pow(1.-smoothstep(.0,.23,abs(radius-ring)),3.);
	float rumble=pow(2.*abs(flank-.5),3.);
	vec3 lining=light*((.72*edge+.36*fold)*(ridge+.23*band)+.13*rumble*fold);
	under+=lining*front;
	under=mix(under,coal*(.28+ridge),front*throat);
	// Flashes run through the folds. No white full-frame strobe.
	float fork=abs(ridge-.36+.127*sin(42.*p.y+swirl));
	float filament=(1.-smoothstep(.0,.026,fork))*smoothstep(.32,.68,turbulence);
	under+=flash*vec3(.21,.491,.46)*(.09+.5*ridge+.71*filament)*(1.-throat*front);
	float haze=.28+.72*smoothstep(.04,.23,ray.y);
	return mix(horizon*.8,under,haze);
}

void fragment(){
	float z=textureLod(scene_depth,SCREEN_UV,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc=vec3(SCREEN_UV,z)*2.-1.;
	#else
		vec3 ndc=vec3(SCREEN_UV*2.-1.,z);
	#endif
	vec4 sample_view=INV_PROJECTION_MATRIX*vec4(ndc,1.);
	vec3 offset=mat3(INV_VIEW_MATRIX)*(sample_view.xyz/max(sample_view.w,.00001));
	float depth=length(offset);
	vec3 ray=offset/max(.01,depth);
	float sky=z<=.000001 ? 1. : smoothstep(54.,133.,depth)*smoothstep(-.012,.16,ray.y);
	float fog=smoothstep(2.4,58.,depth)*(.57+.21*pull);
	float night=(.33+.19*pull-.24*flash)*smoothstep(.44,1.92,depth)*(.31+.69*outside);
	vec3 mist=mix(vec3(.006,.018,.023),vec3(.081,.151,.154),fog);
	float veil=mix(night,.97,fog);
	if(sky>.001){
		mist=mix(mist,drain(ray),sky);
		veil=mix(veil,1.,sky);
	}
	ALBEDO=OUTPUT_IS_SRGB ? pow(max(mist,vec3(0.)),vec3(.55)) : mist;
	ALPHA=strength*veil;
}
