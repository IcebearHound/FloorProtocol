shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

// Seconds from capture / release / ground contact. The contact fan is
// gated by the host, not by an extrapolated client clock reaching zero.
uniform vec3 phase;
uniform float height;
varying float opacity;
varying vec3 tint;

void vertex(){
	vec4 seed=INSTANCE_CUSTOM;
	float t=phase.x;
	float u=UV.x*2.-1.;
	float v=UV.y*2.-1.;
	float sheet=step(.74,seed.z);
	float gather=smoothstep(0.,.27,t);
	float split=smoothstep(0.,.71,phase.y);
	float cycle=fract(seed.y+t*(.46+.39*seed.w));
	float width=mix(.015,.17,sheet)*(.65+seed.w);
	float arc=mix(.18,.78,sheet)*(.58+seed.w);
	float strand=arc*u;
	float high=cycle+strand*.105;
	float angle=seed.x*TAU+strand+t*(4.6+seed.z*2.)-high*2.3;
	float radius=.71+seed.w*.61+1.29*high*high+.57*(1.-gather)+split*.67;
	float y=.11+high*(height+1.63)+v*width;
	opacity=gather*(1.-split)*smoothstep(0.,.13,high)*(1.-smoothstep(.77,1.,high));
	opacity*=mix(.58,.16,sheet)*(.54+.46*seed.w);
	tint=mix(vec3(.39,.72,.72),vec3(.8,.95,.93),seed.y);
	if(seed.x>.942 && sheet<.5) tint=vec3(.93,.29,.13);

	// At impact the same strips turn into a low, spreading crown of rain.
	if(phase.z>=0.){
		float spray=clamp(phase.z/(.26+.25*seed.w),0.,1.);
		angle=seed.x*TAU+u*(.015+.14*sheet)+.37*spray;
		radius=.26+(.42+seed.y*1.57)*spray;
		y=.04+spray*(1.-spray)*(.37+2.16*seed.z)+v*width*.37;
		opacity=(1.-smoothstep(.12,1.,spray))*(.68-.41*sheet);
	}
	VERTEX=vec3(cos(angle)*radius,y,sin(angle)*radius);
}

void fragment(){
	vec2 d=UV*2.-1.;
	ALBEDO=tint;
	ALPHA=opacity*(1.-d.x*d.x)*(1.-abs(d.y));
}
