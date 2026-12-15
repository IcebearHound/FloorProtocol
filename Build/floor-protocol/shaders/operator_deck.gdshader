shader_type canvas_item;

// Coordinates on the original recorder negative. Keep the transparent
// edges and stationary spindle screws; only the two reels move.
uniform float run = 0.0;
uniform float peak : hint_range(0.,1.) = 0.0;
uniform float key = -1.0;
uniform float press = 0.0;
uniform float armed = 0.0;
const vec2 FRAME = vec2(1122.0,1402.0);

void fragment() {
	vec2 p=UV*FRAME;
	vec2 hub=vec2(p.x<584.0?364.0:810.0,735.0);
	vec2 local=p-hub;
	float radius=length(local);
	vec2 sample_at=p;
	if (radius>50.0 && radius<131.0) {
		float spin=run*(hub.x<600.0?2.46:1.98);
		vec2 turn=vec2(cos(spin),sin(spin));
		sample_at=hub+vec2(dot(local,turn),dot(local,vec2(-turn.y,turn.x)));
	}
	vec2 button=p-vec2(268.0+217.0*key,1222.);
	float match_key=key<0.0?0.:1.0-smoothstep(.91,1.,length(max(abs(button)-vec2(85.,59.),vec2(0.)))/14.);
	sample_at.y-=press*match_key*5.;
	vec4 base=texture(TEXTURE,sample_at/FRAME);
	if (p.y>235.0 && p.y<340.0 && p.x>199.0 && p.x<536.0) {
		// The printed rest line is under the glass. Restore just that
		// narrow stroke from the neighbouring scale, then drive the needle.
		vec2 a=p-vec2(362.,352.);
		float old_mark=1.-smoothstep(3.,5.,abs(a.x-.399*a.y));
		if (old_mark>0.) {
			vec4 brass=texture(TEXTURE,(p+vec2(10.,-1.))/FRAME);
			base=mix(base,brass,old_mark);
		}
		float d=abs(a.x-(.89-1.73*peak)*a.y);
		base.rgb*=.20+.80*smoothstep(2.3,4.,d);
	}
	vec2 light=(p-vec2(344.,262.))/vec2(183.,87.);
	base.rgb+=vec3(.16,.095,.019)*peak*max(0.,1.-dot(light,light));
	base.rgb+=vec3(.36,.045,.009)*armed*(1.-smoothstep(12.,66.,length(p-vec2(922.,1224.))));
	base.rgb=mix(base.rgb,base.rgb+vec3(.14,.094,.057),match_key*(1.-press));
	base.rgb*=1.-.26*match_key*press;
	COLOR=base;
}
