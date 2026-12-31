shader_type spatial;
render_mode blend_mix,depth_draw_never,diffuse_burley,specular_schlick_ggx;

uniform sampler2D grit : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D zinc : repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 station;

void vertex() {
	station=VERTEX;
}

// Distance from the outside of a fitted shoe to a point on the crown.
float beyond(vec2 p,vec2 size) {
	return length(max(abs(p)-size,vec2(0.)));
}

void fragment() {
	vec2 p=UV;
	bool deck=UV2.y>.5;
	vec2 run=deck ? p : vec2(UV2.x,station.y);
	vec2 pixel=fwidth(run);
	float fine=1.-smoothstep(.009,.052,max(pixel.x,pixel.y));
	vec2 uv=deck ? station.xz : vec2(station.x+station.z,-station.y);
	float chip=clamp((texture(grit,uv*.84).r-.59)*4.7,-.79,.83);
	float grain=clamp((texture(zinc,uv*vec2(.37,.62)).r-.624)*6.,-.85,.85);
	float dust=clamp(.56+chip*.49+grain*.38,.02,.98);
	vec3 stone=vec3(.21,.196,.168)*(1.+chip*.36+grain*.15);
	vec3 coal=vec3(.023,.024,.024)*(1.+chip*.32);
	float gap;
	float wear;
	float shade;
	if (deck) {
		// Octagonal shoulder cut twice at each end of the 14 m straight.
		vec2 edge=vec2(1.00182,7.71357)-abs(p);
		vec2 fold=edge*.382683+edge.yx*.92388;
		float lip=min(min(edge.x,edge.y),min(fold.x,fold.y)-.27255);
		float trim=1.-smoothstep(.015,.102+.034*grain,lip);
		float split=abs(lip-.12);
		float course=abs(fract((p.y+7.00136)/1.16689+.5)-.5)*1.16689;
		gap=min(split,course);
		float pump=beyond(vec2(p.x+.209,abs(p.y-.0486)-2.71423),vec2(.383,.668));
		float column=beyond(vec2(p.x,abs(p.y)-5.),vec2(.418,.609));
		float foot=beyond(p+vec2(0.,7.40031),vec2(.644,.217));
		float stud=length(vec2(abs(p.x)-.749,abs(p.y+.0103)-2.296))-.128;
		float reach=min(min(column,foot),min(stud,pump));
		shade=.82*(1.-smoothstep(.0,.23+.055*grain,reach));
		shade+=.21*(1.-smoothstep(.094,.128,abs(lip-.071)))*dust;
		// The housings are offset. The exposed east tread wears pale;
		// fines linger on the narrower side behind the pumps.
		float heel=1.-smoothstep(.025,.36,abs(p.x-.529)+.032*chip);
		wear=trim*(.49+.41*dust)+heel*.31;
	} else {
		float h=station.y;
		float joint=abs(fract(UV2.x/1.16689+.5)-.5)*1.16689;
		gap=joint;
		float rub=1.-smoothstep(.006,.049,abs(h-.071)+.011*chip);
		float feather=1.-smoothstep(.011,.11,h);
		shade=.82*feather+.15*dust;
		wear=rub*dust*.77+smoothstep(.1,.12,h)*.55;
	}
	float sawcut=(1.-smoothstep(.001,.011+.003*grain,gap))*fine;
	float relief=.0008*chip-.0024*sawcut-.0018*shade;
	vec3 a=dFdx(VERTEX),b=dFdy(VERTEX);
	vec3 u=cross(b,NORMAL),v=cross(NORMAL,a);
	float det=dot(a,u);
	vec3 gradient=(u*dFdx(relief)+v*dFdy(relief))/max(.000001,abs(det));
	NORMAL=normalize(NORMAL-sign(det)*fine*gradient);
	vec3 finish=mix(stone*(.71+.47*wear),coal,clamp(shade+.43*sawcut,0.,1.));
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(finish) : finish;
	ROUGHNESS=.89-.16*wear;
	SPECULAR=.21;
	float cover=deck ? .38+.33*shade+.24*wear+.22*sawcut : .74;
	ALPHA=min(.89,cover)*(1.-smoothstep(21.,32.,length(VERTEX)));
}
