shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform float elapsed = 0.0;
uniform vec2 extent;

float grain(vec2 p) {
	vec3 a=fract(p.xyx*vec3(.1031,.1030,.0973));
	a+=dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

float field(vec2 p) {
	vec2 q=floor(p);
	vec2 t=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(grain(q),grain(q+vec2(1.,0.)),t.x),
		mix(grain(q+vec2(0.,1.)),grain(q+1.),t.x),t.y);
}

void fragment() {
	// Metres on the *outside* of Glass_003. Noise stays on the glass
	// instead of swimming upwards with the mouth or facing the camera.
	vec2 p=(UV-.5)*extent*vec2(1.,-1.);
	float px=max(.0004,length(fwidth(p))*.46);
	float coarse=field(p*19.);
	float fleck=field(p*89.);
	float film=.52+.28*coarse+.2*fleck;
	vec2 fog_at=p+vec2(.012,-.008)*(coarse-.5);
	float first=smoothstep(.91,1.56,elapsed);
	float second=smoothstep(2.06,2.74,elapsed);
	float noise_edge=.12*(coarse-.5)+.06*(fleck-.5);
	vec2 left=(fog_at-vec2(-.028,-.136+.048*first))/vec2(.14+.152*first,.064+.095*first);
	vec2 right=(fog_at-vec2(.106,-.129+.061*second))/vec2(.12+.173*second,.069+.086*second);
	float pool=first*(1.-smoothstep(.26,1.16,length(left)+noise_edge));
	float next=second*(1.-smoothstep(.32,1.17,length(right)+noise_edge));
	float veil=(pool+next*.88-pool*next*.88)*(1.-smoothstep(3.12,4.,elapsed));
	// A dragged fingertip clears a channel and leaves a darker meniscus
	// at either edge. The uneven heel of each stroke survives the fog.
	float pull=smoothstep(2.67,3.60,elapsed);
	float wipe=0.;
	float ridge=0.;
	for (int i=0;i<4;i++) {
		float n=float(i)-1.4;
		float tip=.208-.021*n*n;
		float travel=.311-.015*n*n;
		float along=clamp(tip-p.y,0.,travel*pull);
		float u=along/travel;
		float center=.183+n*.054-.061*u+.019*sin(3.63*u+.24*n);
		float radius=.012+.007*(1.-u)+.001*fleck;
		float d=length(p-vec2(center,tip-along))-radius;
		wipe=max(wipe,1.-smoothstep(-.008,.004+px,d));
		ridge=max(ridge,1.-smoothstep(.0004,.004+px,abs(d)));
	}
	float drag=smoothstep(2.66,2.83,elapsed);
	wipe*=drag;
	ridge*=drag;
	veil*=1.-.93*wipe;
	// Thin, rounded beads form only in wet areas. No emissive flecks.
	vec2 cell=p*vec2(85.,72.);
	vec2 seed=floor(cell);
	float place=grain(seed);
	vec2 bead=fract(cell)-.5+.39*(vec2(grain(seed+8.),grain(seed+14.))-.5);
	float dew=1.-smoothstep(.07,.178+px*50.,length(bead*vec2(1.,.83)));
	dew*=smoothstep(.79,.99,place)*veil*(1.-smoothstep(.002,.006,px));
	float damp=clamp(wipe*.44+ridge*.6+dew,0.,1.);
	ALBEDO=mix(vec3(.191,.236,.241),vec3(.057,.077,.073),damp);
	ROUGHNESS=mix(.57,.32,damp);
	SPECULAR=.19+.06*damp;
	ALPHA=clamp(veil*(.13+.16*film)+(.062*wipe+.206*ridge)*film+.08*dew,0.,.34);
}
