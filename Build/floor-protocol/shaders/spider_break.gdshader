shader_type canvas_item;
render_mode unshaded;
// Failure belongs to the little camera, not to the human viewer. Start with
// one broken sync line, let the blocks fill it, then stop sampling the lens.
uniform bool lost;
uniform bool quiet;
uniform float clock;
float random_at(vec2 p) {
	vec3 t=fract(p.xyx*vec3(.103,.119,.0973));
	t+=dot(t,t.zyx+32.33);
	return fract((t.x+t.z)*t.y);
}
void fragment() {
	vec3 night=vec3(.024,.048,.057);
	if(lost) {
		COLOR=vec4(night,1.);
	} else {
		vec2 p=UV;
		float age=quiet ? 1. : clock;
		float phase=floor(age*11.);
		float hit=smoothstep(.38,.425,clock)*(1.-smoothstep(.48,.78,clock));
		float fault=smoothstep(1.6,3.85,clock);
		float noise=random_at(floor(p*vec2(960.,448.))+phase);
		float row=random_at(vec2(floor(p.y*41.),phase));
		float band=random_at(vec2(floor(p.y*19.),floor(phase*.46)));
		float slice=(row-.5)*step(.59,band)*.115*(hit+fault*.79);
		p.x+=slice*(quiet ? .04 : 1.);
		float block=random_at(floor(p*vec2(50.,20.))+floor(age*5.));
		float miss=step(1.-.24*fault,block);
		vec2 q=mix(p,(floor(p*vec2(128.,64.))+.5)/vec2(128.,64.),miss);
		vec3 live=texture(TEXTURE,clamp(q,vec2(0.),vec2(1.))).rgb;
		float d=.001+.0042*(hit+.4*fault);
		live.r=texture(TEXTURE,clamp(q-vec2(d,0.),vec2(0.),vec2(1.))).r;
		float luma=dot(live,vec3(.26,.62,.12));
		live=mix(live,luma*vec3(.82,.91,.94),.12+fault*.72);
		float tear=1.-smoothstep(.008,.066,abs(p.y-fract(age*.63+.27)));
		vec3 signal=live+vec3(.94,.95,.87)*(noise-.5)*(.034+.19*fault+.18*tear*(hit+fault));
		signal=mix(signal,night+.11*noise,(.23*miss+.12*row)*fault);
		signal*=1.-.36*hit*(quiet ? .1 : 1.);
		signal*=1.-.64*smoothstep(3.48,3.8,clock);
		COLOR=vec4(signal,1.);
	}
}
