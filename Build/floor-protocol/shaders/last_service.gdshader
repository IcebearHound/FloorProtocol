shader_type canvas_item;
render_mode unshaded;
uniform float clock_sec=0.;
uniform float edge=.24;
uniform float bruise=0.;
uniform float flare=0.;
uniform float blackout=0.;
uniform float submerged=0.;

void fragment(){
	vec2 p=UV-.5;
	float d=dot(p,p);
	float lens=1.0+(d-.16)*.022;
	vec2 uv=clamp(p*lens+.5,vec2(.001),vec2(.999));
	uv.x+=submerged*.003*sin(clock_sec*2.4+uv.y*43.);
	vec3 col=texture(TEXTURE,uv).rgb;
	float falloff=smoothstep(.029,.45,d);
	float noise=fract(52.982*.83*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))+floor(clock_sec*17.)*.0017));
	col=mix(col,vec3(col.r*.64,col.g*.94,col.b*1.046),submerged*.85);
	col*=1.-falloff*edge;
	col+=bruise*(.04+.81*falloff)*vec3(.58,.028,.016);
	col+=flare*(.091+falloff*.177)*vec3(1.,.41,.144);
	col+=(noise-.5)*.026;
	COLOR=vec4(mix(col,vec3(.004,.007,.01),blackout),1.);
}
