shader_type spatial;
render_mode specular_schlick_ggx;

// Metres in the clinic's own frame. The original ward wall and glass
// stay behind the ceramic, including the irregular ground-floor entrance.
uniform sampler2D lime : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D zinc : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wetness;
varying vec3 position_m;
varying vec3 bearing;

void vertex() {
	position_m=VERTEX;
	bearing=NORMAL;
}

float joint(float distance_m,float radius,float aa) {
	return (1.-smoothstep(radius-aa,radius+aa,distance_m))*min(1.,radius*1.36/aa);
}

void fragment() {
	bool side=abs(bearing.x)>.71;
	bool top=abs(bearing.y)>.71;
	vec2 p=top ? position_m.xz : vec2(side ? position_m.z : position_m.x,position_m.y);
	vec2 px=max(.53*fwidth(p),vec2(.00026));
	vec2 dx=dFdx(p),dy=dFdy(p);
	float d=length(VERTEX);
	float broad=1.-smoothstep(44.,94.,d);
	float detail=(1.-smoothstep(15.,43.,d))*(1.-smoothstep(.024,.089,max(px.x,px.y)));
	float bleach=0.;
	float speckle=0.;
	if(broad>0.) {
		vec2 f=vec2(.132,.165);
		vec3 wash=textureGrad(lime,p*f,dx*f,dy*f).rgb;
		if(OUTPUT_IS_SRGB) wash*=wash;
		bleach=(wash.g-.49)*broad;
	}
	if(detail>0.) {
		vec2 f=vec2(1.07,.63);
		vec3 pores=textureGrad(zinc,p*f,dx*f,dy*f).rgb;
		if(OUTPUT_IS_SRGB) pores*=pores;
		speckle=(pores.g-.374)*detail;
	}
	bool wall=COLOR.a<.25;
	bool membrane=!wall && COLOR.a<.75;
	vec3 base=COLOR.rgb*COLOR.rgb;
	float sheen=.642;
	float metal=.13;
	float ao=1.;
	float water=wetness*(.69+.34*bleach);
	float relief=.0014*speckle;
	if(wall) {
		float h=mod(max(p.y,0.),3.2);
		float u=abs(p.x);
		bool downstairs=p.y<2.51;
		bool entrance=!side && position_m.z>10. && u<2.;
		float bay=downstairs ? abs(mod(u,2.)-1.) : abs(mod(u+1.,4.)-2.);
		float frame=0.;
		float runoff=0.;
		if(!downstairs || !(side || entrance)) {
			float gap=max(bay-.693,abs(h-1.749)-.496);
			frame=1.-smoothstep(.013,.128,gap);
			float shadow=(1.-smoothstep(.67,.842,bay))*(1.-smoothstep(.975,1.25,h));
			float lines=1.-smoothstep(.009,.091,abs(bay-.747+.06*bleach));
			runoff=(.22*lines+.21*shadow)*smoothstep(.09,1.102,h-.24*bleach)*(1.-smoothstep(1.185,1.254,h));
		}
		// Cream porcelain, celadon plinth, a cobalt course below the
		// ground-floor glass. Align the returns at every outside corner.
		float low=1.-smoothstep(1.-px.y,1.+px.y,p.y);
		float stripe=joint(abs(p.y-1.094),.031,px.y);
		float skirting=1.-smoothstep(.274-px.y,.274+px.y,p.y);
		float shade=1.-smoothstep(.01,.246,2.5-h+.026*bleach);
		float base_dirt=1.-smoothstep(.035,.54,p.y+.59*bleach+.41*speckle);
		base=mix(vec3(.616,.657,.577),vec3(.128,.279,.268),low);
		base=mix(base,vec3(.043,.109,.169),stripe);
		base=mix(base,vec3(.095,.127,.132),skirting);
		ao-=.183*frame+.123*shade+.088*base_dirt;
		base*=1.-.20*frame-.142*shade-.25*base_dirt-runoff;
		if(detail>0.) {
			vec2 pitch=vec2(side ? .1012 : .101,.0625);
			vec2 near_edge=abs(fract(p/pitch+.5)-.5)*pitch;
			float mortar=detail*max(joint(near_edge.x,.00189,px.x),joint(near_edge.y,.00187,px.y));
			base=mix(base,vec3(.256,.283,.261),.76*mortar);
			relief-=.0027*mortar;
			sheen+=.224*mortar;
		}
		water*=.82+.31*base_dirt-.39*shade;
		if(position_m.z>10. && p.y<2.5) water*=mix(.32,1.,smoothstep(5.84,6.43,u));
		metal=0.;
		sheen-=.131;
	} else if(membrane) {
		// Lapped waterproof rolls, darker at the parapet. This is
		// visible obliquely from the high residential windows.
		float edge=min(11.9-abs(p.x),9.9-abs(p.y));
		float lap=joint(abs(fract(p.x+.5)-.5),.031,px.x);
		base*=1.-.29*(1.-smoothstep(.01,.74,edge+.63*bleach))-.17*lap;
		sheen=.871;
		metal=0.;
	} else {
		water*=smoothstep(-.11,.69,bearing.y)*.49+.37;
	}
	vec3 vx=dFdx(VERTEX),vy=dFdy(VERTEX);
	vec3 slope=vx*dFdx(relief)/max(dot(vx,vx),1e-8)+vy*dFdy(relief)/max(dot(vy,vy),1e-8);
	NORMAL=normalize(NORMAL-clamp(slope,vec3(-.255),vec3(.255)));
	base*=max(.41,.964+.55*bleach+.29*speckle-.19*water);
	base=clamp(base,vec3(.009),vec3(.944));
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(base) : base;
	ROUGHNESS=clamp(sheen-.21*water+.12*bleach+.29*speckle,.214,.93);
	METALLIC=metal;
	AO=ao;
	SPECULAR=.318;
}
