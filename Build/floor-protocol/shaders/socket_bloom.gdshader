shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;

// A torn glaze at each planted flange. The same pulse that drives the
// diaphragm darkens the grout first; no decal projector or depth copy.
uniform sampler2D wash : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 signal_level; // elapsed seconds, amplitude, cut
varying vec2 at;
varying vec2 site;

void vertex() {
	at=VERTEX.xy-vec2(0.,.078);
	float id=float(INSTANCE_ID);
	site=vec2(fract((id+1.)*.61803),signal_level.x-.169*id);
}

void fragment() {
	float salt=texture(wash,at*2.13+vec2(site.x,.43)).g;
	if (!OUTPUT_IS_SRGB) { salt=sqrt(max(.0,salt)); }
	float grit=salt-.658;
	float width=clamp(length(fwidth(at)),.001,.016);
	float r=length(at);
	float phase=site.x*6.28318;
	float radial=r+.029*grit;
	float contact=1.-smoothstep(.057,.109,radial);
	float damp=1.-smoothstep(.061,.146,radial+.022*sin(73.*at.x+phase)*grit);
	float angle=atan(at.y,at.x+.00001)+phase;
	float crack=abs(sin(angle*3.+sin(angle*5.)+.23*sin(139.*r)+grit*.13))*r;
	float chip=(1.-smoothstep(.0008,.0022+width,crack))*(1.-smoothstep(.086,.147,r));
	float spill=abs(at.x-.037*sin(phase)-.029*grit-.006*sin(49.*at.y));
	float tail=(1.-smoothstep(.001,.013+width,spill))*smoothstep(.044,.072,-at.y);
	tail*=1.-smoothstep(.135,.22+.068*site.x,-at.y);
	float onset=smoothstep(.016,.51,site.y)*(1.-smoothstep(.13,1.05,signal_level.z));
	float alpha=.55*contact+.169*damp+.61*chip+.37*tail;
	vec3 tint=mix(vec3(.092,.057,.033),vec3(.19,.083,.044),tail);
	ALBEDO=OUTPUT_IS_SRGB?tint:tint*tint;
	ALPHA=clamp(alpha*(.82+.26*signal_level.y),0.,.89)*onset;
}
