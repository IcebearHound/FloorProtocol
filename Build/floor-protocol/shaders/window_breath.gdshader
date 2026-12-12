shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float elapsed = 0.0;

float noise(vec2 p) {
	vec3 f=fract(p.xyx*vec3(.1031,.1030,.0973));
	f+=dot(f,f.yzx+33.33);
	return fract((f.x+f.y)*f.z);
}

void fragment() {
	// A breath starts low on the pane; a second, shorter one crosses it.
	vec2 p=UV-vec2(.5,.56);
	p.x*=1.23;
	float t=smoothstep(.82,2.56,elapsed);
	float breath=smoothstep(.95,1.89,elapsed)+.33*smoothstep(2.28,2.90,elapsed);
	float grain=noise(floor(UV*vec2(590.,430.)));
	float crest=length(p+vec2(.035,.086*t))+.016*sin(p.x*54.)+.019*sin(p.y*32.+p.x*15.)+.024*grain;
	float haze=breath*(1.-smoothstep(.07,.13+.30*t,crest));
	float droplets=smoothstep(.944,.998,noise(floor(UV*vec2(192.,134.))));
	// Four streaks wipe through the condensation only as it slips away.
	vec2 finger=p+vec2(.07,.16-.41*smoothstep(2.6,3.8,elapsed));
	float marks=0.;
	for(int i=0;i<4;i++){
		vec2 s=finger-vec2(float(i)*.040+.015*sin(p.y*9.),.026*abs(float(i)-1.5));
		marks+=1.-smoothstep(.009,.019,length(s*vec2(1.,.07)));
	}
	float body=haze*(1.-.92*min(marks,1.)*smoothstep(2.52,3.15,elapsed));
	ALBEDO=vec3(.44,.56,.60)+vec3(.17)*droplets;
	ALPHA=clamp(body*(.23+.115*grain+.18*droplets),0.,.7)*(1.-smoothstep(3.33,4.,elapsed));
}
