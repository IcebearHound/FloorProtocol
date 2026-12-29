shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// One water tower, including the original cut ends, roof UVs and feed
// pipe. Only the sheet carried by the current triangle is sampled.
uniform sampler2D posts : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D joists : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D drum : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D iron : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bracing : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D plinth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wetness=0.;
varying vec3 at;
varying float up;

void vertex() {
	at=VERTEX;
	up=NORMAL.y;
}

void fragment() {
	int stock=int(COLOR.r*8.+.5);
	vec2 dx=dFdx(UV),dy=dFdy(UV);
	vec3 c;
	if(stock==0) c=textureGrad(posts,UV,dx,dy).rgb;
	else if(stock==1) c=textureGrad(joists,UV,dx,dy).rgb;
	else if(stock==2) c=textureGrad(drum,UV,dx,dy).rgb;
	else if(stock==3) c=textureGrad(iron,UV,dx,dy).rgb;
	else if(stock==4) c=textureGrad(bracing,UV,dx,dy).rgb;
	else c=textureGrad(plinth,UV,dx,dy).rgb;
	if(OUTPUT_IS_SRGB) c*=c;
	float relief=dot(c,vec3(.27,.62,.11));
	float h=at.y;
	float px=max(fwidth(h)*.5,.001);
	float top=clamp(up,0.,1.);
	float base=1.-smoothstep(.10,.76,h+relief*.22);
	float wet=wetness*(.46+top*.54);
	float rough=.733;
	float metal=0.;
	float shade=1.;
	if(stock==2) {
		// Two rolled bands belong to the tank itself. An ivory waterline
		// follows each rolled edge; dim it as the stripe drops below a pixel.
		float d=min(abs(h-8.1734)-.0331,abs(h-9.1552)-.0391);
		float hem=(1.-smoothstep(-px,px,d))*(1.-smoothstep(.045,.096,px));
		float trim=(1.-smoothstep(.016-px,.016+px,abs(d-.047)))*min(1.,.019/px);
		c=mix(c*vec3(1.78,1.89,1.73)+vec3(.012,.031,.029),vec3(.088,.139,.135),hem*.74);
		c=mix(c,vec3(.572,.523,.37),trim*clamp(.42+relief*5.,.45,.86));
		rough=.456;
		metal=.154+.28*hem;
		shade-=.296*smoothstep(9.655,10.09,h)+.197*(1.-smoothstep(7.35,7.582,h));
	} else if(stock==3) {
		// The folded roof and the downturned inlet share their rust map.
		float zinc=smoothstep(.067,.248,relief);
		c=mix(c*vec3(1.14,1.18,1.16),vec3(.28,.33,.31),zinc*.502);
		rough=.702-.283*zinc;
		metal=.102+.381*zinc;
	} else if(stock==5) {
		c=vec3(dot(c,vec3(.24,.66,.10)))*vec3(.97,.959,.859);
		rough=.836;
		shade-=.274*base;
	} else {
		c*=stock==1 ? vec3(.699,.728,.744) : vec3(1.24,1.29,1.31);
		float ledge=min(abs(h-3.33),abs(h-7.27));
		shade-=.245*base+.222*(1.-smoothstep(.096,.43,ledge));
		rough-=min(relief,.27)*.36;
	}
	vec3 vx=dFdx(VERTEX),vy=dFdy(VERTEX);
	vec3 slope=vx*dFdx(relief)/max(dot(vx,vx),1e-8)+vy*dFdy(relief)/max(dot(vy,vy),1e-8);
	NORMAL=normalize(NORMAL-clamp(slope,vec3(-144.),vec3(144.))*.00109*(1.-smoothstep(8.,22.,length(VERTEX))));
	vec3 coat=clamp(c*shade*(1.-.28*wet),vec3(.008),vec3(.87));
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(coat) : coat;
	ROUGHNESS=max(.24,rough-.305*wet);
	METALLIC=metal;
	SPECULAR=.334;
	AO=shade;
}
