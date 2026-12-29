shader_type spatial;
render_mode specular_schlick_ggx;

// Metres in the clinic's own frame. Vertex alpha selects full ceramic
// fields, pale pressed returns, floor belts, roof and metalwork.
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
	bool wall=COLOR.a<.12;
	bool stone=!wall && COLOR.a<.29;
	bool belt=COLOR.a>.29 && COLOR.a<.42;
	bool membrane=COLOR.a>.42 && COLOR.a<.75;
	vec3 base=COLOR.rgb*COLOR.rgb;
	float sheen=.642;
	float metal=.13;
	float ao=1.;
	float water=wetness*(.69+.34*bleach);
	float relief=.0014*speckle;
	float h=mod(max(p.y,0.),3.2);
	float u=abs(p.x);
	bool front=!side && position_m.z>10.;
	bool spine=front && p.y>3.19 && u<2.068;
	if(wall) {
		bool downstairs=p.y<2.51;
		bool entrance=front && u<2.;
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
		// Warm stone at pavement level, celadon glazed blocks below
		// the sills, buff porcelain above. The cobalt ties the central
		// pair of lights to the blue folds on the ambulance canopy.
		float low=1.-smoothstep(1.122-px.y,1.122+px.y,p.y);
		float stripe=joint(abs(p.y-1.09),.028,px.y);
		float skirting=1.-smoothstep(.373-px.y,.373+px.y,p.y);
		float shade=1.-smoothstep(.01,.246,2.5-h+.026*bleach);
		float base_dirt=1.-smoothstep(.035,.54,p.y+.59*bleach+.41*speckle);
		base=mix(vec3(.68,.677,.56),vec3(.117,.309,.281),low);
		base=mix(base,vec3(.043,.109,.164),stripe);
		base=mix(base,vec3(.274,.269,.223),skirting);
		if(spine) base=vec3(.041,.145,.203);
		float pier=0.;
		if(!downstairs || side) {
			float off=abs(mod(u-1.,4.)-2.);
			pier=(1.-smoothstep(.24,.421,off)) * step(1.5,u);
		}
		if(front && !downstairs) pier=max(pier,1.-smoothstep(.064,.246,abs(u-2.067)));
		ao-=.183*frame+.123*shade+.088*base_dirt+.153*pier;
		base*=1.-.20*frame-.142*shade-.25*base_dirt-runoff-.168*pier;
		if(detail>0.) {
			vec2 pitch=spine ? vec2(.083333,.25) : vec2(.25,.125);
			if(skirting>.5) pitch=vec2(.5,.375);
			vec2 grid=vec2(p.x,h)/pitch;
			vec2 near_edge=abs(fract(grid+.5)-.5)*pitch;
			float mortar=detail*max(joint(near_edge.x,.0021,px.x),joint(near_edge.y,.0021,px.y));
			vec2 id=fract(floor(grid)*vec2(.4562,.7339));
			float variance=fract((id.x+.39)*(id.y+.61)*37.14)-.5;
			base*=1.+detail*variance*.063;
			base=mix(base,spine ? vec3(.165,.29,.329) : vec3(.287,.312,.276),.76*mortar);
			relief+=.00067*variance*detail-.0027*mortar;
			sheen+=.213*mortar;
		}
		water*=.82+.31*base_dirt-.39*shade;
		if(front && p.y<2.5) water*=mix(.32,1.,smoothstep(5.84,6.43,u));
		metal=0.;
		sheen+=.173*skirting-(spine ? .172 : .081);
	} else if(stone || belt) {
		// Rounded aggregate and broad cast joints on the pylons;
		// pressed horizontal modules between the coping and the drip.
		float line=0.;
		if(belt) {
			// Stop long joints at the actual end returns.
			float splice=abs(fract(p.x*.5+.5)-.5)*2.;
			float reveal=joint(abs(h-2.673),.016,px.y);
			float wash=1.-smoothstep(.01,.183,3.2-h+.052*bleach);
			line=joint(splice,.004,px.x)*detail;
			base=spine ? vec3(.035,.119,.161) : vec3(.199,.353,.34);
			base*=1.-.33*reveal-.186*wash-.302*line;
			ao-=.12*wash+.16*reveal;
			relief-=.0038*reveal;
			sheen=.459+.17*line;
			metal=.068;
		} else {
			bool coping=p.y>9.68;
			float split=coping ? abs(fract(p.x*.5+.5)-.5)*2. : abs(fract(h*.8+.5)-.5)*1.25;
			line=joint(split,.0037,coping ? px.x : px.y)*detail;
			float cap_shadow=1.-smoothstep(.012,.191,(coping ? 10.16-p.y : 2.5-h)+bleach*.07);
			base*=1.-.222*cap_shadow-.33*line-.249*(1.-smoothstep(.11,.51,p.y+.39*bleach));
			ao-=.141*cap_shadow;
			sheen=.761;
			metal=0.;
		}
		relief-=.003*line;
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
