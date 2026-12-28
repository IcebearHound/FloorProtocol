shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
// Never paint the HUD, background or an imagined floor. Reconstruct the
// actual surface hit and let a single blood supply cross corners and steps.
uniform sampler2D scene_depth: hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D scuff: repeat_enable, filter_linear_mipmap;
uniform mat4 house_frame;
uniform vec3 lower;
uniform vec3 upper;
uniform vec3 outlet;
uniform float time;
uniform float beat;
uniform float inspection;
uniform float weight;

void vertex(){
	POSITION=vec4(VERTEX.xy,1.,1.);
}

void fragment(){
	float z=textureLod(scene_depth,SCREEN_UV,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc=vec3(SCREEN_UV,z)*2.-1.;
	#else
		vec3 ndc=vec3(SCREEN_UV*2.-1.,z);
	#endif
	vec4 eye=INV_PROJECTION_MATRIX*vec4(ndc,1.);
	vec3 shift=mat3(INV_VIEW_MATRIX)*(eye.xyz/max(.00001,eye.w));
	vec3 here=CAMERA_POSITION_WORLD+shift;
	vec3 local=(house_frame*vec4(here,1.)).xyz;
	vec3 bound=min(upper-local,local-lower);
	float room=smoothstep(0.,.24,min(min(bound.x,bound.y),bound.z));
	float dist=length(shift);
	vec3 delta=here-outlet;
	float d=length(delta);
	float reveal=room*weight*smoothstep(.39,.71,dist)*(1.-smoothstep(7.,10.,dist))*smoothstep(.31,.71,d);
	if(reveal<.003){ discard; }
	vec2 xz=delta.xz;
	vec2 sample_at=xz+delta.y*vec2(.61,-.46);
	vec2 grit=texture(scuff,sample_at*.411).rg-vec2(.5);
	float pore=texture(scuff,sample_at*2.827).g;
	// Fade out before the polar axis: the convergence must be on the
	// physical contact, not on whatever happens to sit above that point.
	reveal*=smoothstep(.08,.37,length(xz)/(d+.032));
	// Split each stem at a different distance. As the floor flexes, the
	// branches stay attached to the brickwork instead of drifting with aim.
	float a=atan(xz.y,xz.x+.00002);
	float curve=.32*sin(d*2.077+sin(5.*a))+.131*sin(d*5.874+.43*cos(d*5.21+4.*a))+.059*sin(d*11.41+a);
	float taper=max(.87,length(xz));
	float branch=6.*a+curve*1.37/sqrt(taper)+(.57*grit.x+.048*beat)/taper;
	float span=sin(branch)*min(taper*.151,.759);
	float salt=floor((branch+1.570796)/3.141593);
	float cap=sin(3.26*d+2.618*salt+.37*sin(a*6.));
	float fork_at=.223*max(0.,cap);
	float fork=abs(span-fork_at+.02*grit.y);
	float vein=abs(span+.63*fork_at+.022*sin(d*11.7+salt));
	float twig=abs(fork-.112*max(0.,sin(8.4*d+salt)));
	float pulse=fract(time/1.58+d*.186+.021*sin(a*6.));
	float flow=exp(-pow(abs(pulse-.14)*10.2,2.))+.65*exp(-pow(abs(pulse-.309)*14.,2.));
	float gauge=(.012+.004*beat+.011*flow)*mix(.56,1.,smoothstep(.52,3.2,d));
	float aa=max(.0022,.00097*dist);
	float artery=1.-smoothstep(gauge-aa,gauge+aa,abs(span));
	float hair=1.-smoothstep(.0025,.006+aa,min(fork,vein));
	float roots=max(hair*.85,.63*(1.-smoothstep(.001,.0034+aa,twig))*smoothstep(.18,.7,cap));
	float wire=max(artery,roots*smoothstep(.02,.34,cap));
	float line=exp(-abs(span)*26.);
	float lumen=exp(-abs(span)*167.);
	float bruise=exp(-abs(span)*10.)*(.47+.58*pore);
	float ridge=exp(-abs(span+.006)*112.)*smoothstep(.28,.86,pore);
	vec3 raw=vec3(.068,.005,.008);
	vec3 hot=vec3(1.03,.076,.022);
	vec3 blood=raw+hot*(lumen*.102+ridge*.11+flow*(.41*wire+.68*lumen+.08*line));
	vec3 tracing=vec3(.008,.058,.102)+vec3(.056,.55,1.19)*(lumen*.47+flow*(wire+.38*line));
	ALBEDO=mix(blood,tracing,inspection);
	ALPHA=reveal*min(.86,.55*wire+.42*bruise+.164*flow*line+.086*beat*bruise);
}
