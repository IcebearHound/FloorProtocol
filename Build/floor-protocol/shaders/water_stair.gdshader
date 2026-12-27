shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix;

uniform int kind;
uniform float age = -1.;
uniform float beam = 0.;
uniform float wet = 0.;
uniform float footfall = 0.;
uniform float toe = 1.;
uniform float dry : hint_range(0.,1.) = 0.;
uniform bool overhead = false;
uniform vec3 dent;
uniform vec4 clock_digits;
uniform sampler2D fogged : repeat_enable, filter_linear_mipmap;
uniform sampler2D palm : repeat_disable, filter_linear_mipmap;
uniform sampler2D tenant : source_color, repeat_disable, filter_linear_mipmap;
uniform float reflection = 0.;
varying vec3 world;

void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float oval(vec2 sample_at,vec2 center,vec2 span) {
	return length((sample_at-center)/span)-1.;
}
float box(vec2 p, vec2 extent, float bevel) {
	vec2 q=abs(p)-extent+bevel;
	return length(max(q,vec2(0.)))+min(max(q.x,q.y),0.)-bevel;
}
float shape(vec2 p) {
	// The gap at the instep reads in both directions on the stair.
	float heel=oval(p,vec2(.15,.746),vec2(.49,.156));
	float ball=oval(p,vec2(-.012,.348),vec2(.636,.163));
	float sole=min(heel,min(ball,oval(p,vec2(-.318,.521),vec2(.266,.281))));
	sole=min(sole,oval(p,vec2(.507,.131),vec2(.173,.069)));
	sole=min(sole,oval(p,vec2(.206,.129),vec2(.110,.047)));
	sole=min(sole,oval(p,vec2(-.045,.14),vec2(.096,.044)));
	sole=min(sole,oval(p,vec2(-.287,.17),vec2(.089,.038)));
	sole=min(sole,oval(p,vec2(-.481,.203),vec2(.078,.034)));
	return sole;
}

float digit(vec2 p,int value) {
	int pattern=0;
	switch(value) {
		case 0: pattern=119; break;
		case 1: pattern=36; break;
		case 2: pattern=93; break;
		case 3: pattern=109; break;
		case 4: pattern=46; break;
		case 5: pattern=107; break;
		case 6: pattern=123; break;
		case 7: pattern=37; break;
		case 8: pattern=127; break;
		case 9: pattern=111; break;
	}
	vec2 a=abs(p);
	float y=step(0.,p.y);
	int strip=a.y<.43 ? 3 : (p.y>0. ? 6 : 0);
	int leg=(p.x>0. ? 2 : 1)+int(y)*3;
	float xbar=box(vec2(p.x,a.y-(strip==3 ? 0. : .85)),vec2(.405,.093),.07);
	float stem=box(a-vec2(.415,.427),vec2(.093,.355),.067);
	float d=min((pattern & (1<<strip))!=0 ? xbar : 4.,(pattern & (1<<leg))!=0 ? stem : 4.);
	return 1.-smoothstep(-.05,.079,d);
}
float clock_face(vec2 p) {
	float mask=digit(p+vec2(2.159,0.),int(clock_digits.x));
	mask+=digit(p+vec2(.937,0.),int(clock_digits.y));
	mask+=digit(p-vec2(.937,0.),int(clock_digits.z));
	mask+=digit(p-vec2(2.159,0.),int(clock_digits.w));
	mask+=1.-smoothstep(.082,.134,length(abs(p)-vec2(0.,.397)));
	return min(1.,mask);
}

void fragment() {
	vec2 uv=UV;
	if(kind==3) {
		vec3 gap=world-dent;
		if(abs(gap.y)>.072 || abs(gap.x)>.161 || abs(gap.z)>.184) discard;
		uv=vec2(-gap.x,-gap.z)*vec2(3.15,3.15)+.5;
	}
	vec2 p=uv-.5;
	float grain=texture(fogged,uv*.69+vec2(.19*footfall,.187)).r;
	float grit=texture(fogged,uv*2.36+vec2(.197,.573)).r;
	float dust=clamp(.5+(grain-.258)*6.+(grit-.24)*1.43,0.,1.);
	float wave=.5+.5*sin(38.*p.x+22.*p.y+5.*grit+TIME*1.9);
	float bright=.66+.32*wet;
	float source=clamp(.12+.67*beam+.54*wet,0.,1.);
	vec3 silver=mix(vec3(.177,.31,.386),vec3(.693,.798,.68),beam);
	vec3 deep=vec3(.014,.029,.029);
	vec3 ink=deep;
	float opacity=0.;
	if (kind==0) {
		float t=age-footfall;
		float stamp=footfall==0. ? 1. : smoothstep(-.015,.073,t);
		vec2 print_at=vec2(p.x*2.13*toe,uv.y);
		float field=shape(print_at)+.18*(dust-.5)+.043*sin(uv.y*73.);
		float d=field+.071*(1.-stamp);
		float fill=1.-smoothstep(-.048,.097,d);
		float edge=1.-smoothstep(.02,.148,abs(d));
		float vein=pow(abs(sin(61.*p.y+7.*grain+4.*p.x)),17.);
		float gleam=.018+.312*edge+(.081+.33*wave)*vein+.052*dust;
		ink=mix(deep,silver,clamp(gleam*bright,0.,1.));
		opacity=(fill*.683+.181*edge)*stamp*(.54+.423*dust)*(1.-dry);
		if (overhead) {
			// The same bare foot first appeared on the *underside* of the slab.
			// Raking light catches cold water at the rim, not a luminous shoe.
			float pool=smoothstep(.03,.19,age)*(1.-smoothstep(.32,.94,age));
			float stain=field+.21*(grit-.261)+.027*sin(uv.x*51.+uv.y*37.);
			float press=smoothstep(-.014,.066,age-.115*(1.-uv.y));
			float print_rim=exp(-13.*abs(stain-.031*pool));
			float salt=.5+.5*sin(print_at.y*31.+grain*83.+10.*grit);
			float fleck=smoothstep(.28,.73,salt+.42*dust);
			float gel=1.-smoothstep(-.143,.121,stain-.051*pool);
			float bead=oval(print_at,vec2(.397,.657),vec2(.055,.024));
			bead=min(bead,oval(print_at,vec2(.173,.738),vec2(.024,.012)));
			bead=min(bead,oval(print_at,vec2(-.657,.528),vec2(.042,.019)));
			gel=max(gel,1.-smoothstep(-.12,.18,bead));
			ink=mix(vec3(.012,.016,.019),vec3(.061,.092,.114),.254*fleck+.43*pool);
			ink+=silver*(.074+.28*beam+.24*pool)*print_rim*fleck;
			opacity=gel*press*(.45+.42*fleck+.09*pool)*(1.-smoothstep(4.2,6.3,age+.5*dust));
		}
	} else if (kind==1) {
		// A hand on the wrong side of an unpowered screen. The wiping
		// motion reveals a darker edge and the room evaporates again.
		float slide=smoothstep(.06,1.26,age);
		float body=1.-smoothstep(.24,.53,length((p-vec2(.019,.021))*vec2(1.51,1.07))+.094*(dust-.5));
		float wipe=1.-smoothstep(.01,.047,abs(length((p+vec2(.206,.56))*vec2(1.67,1.06))-.554)-.086+.021*dust);
		wipe*=1.-smoothstep(.007,.142,p.x+.31-.68*slide);
		vec2 pane=(p+vec2(.163-.357*slide,.031-.165*slide))*vec2(4.15,1.786)+.5;
		float palm_mask=texture(palm,pane).r;
		float hand=smoothstep(.039,.552,palm_mask)*body;
		float stain=body*(.56+.424*dust)*(.98-.73*wipe);
		float speckle=smoothstep(.325,.58,grain)*1.121;
		float glare=exp(-abs(p.y+.27*p.x+.108-VIEW.x*.23)*13.7);
		ink=mix(deep,vec3(.186,.279,.307),bright*stain*(.76+.33*wave));
		ink+=vec3(.201,.268,.276)*(min(1.,speckle)+glare*.344);
		ink=mix(ink,vec3(.007,.012,.012)+.016*dust,hand);
		opacity=max(body*(.65+.206*source),hand*.981);
		opacity*=1.-.54*smoothstep(2.,5.65,age);
		if (reflection>0.) {
			// The wipe admits a view of someone hanging behind the viewer.
			// Its depth moves against the glass as the player sidesteps.
			vec2 q=p+vec2(.046+.148*VIEW.x,.134-.14*reflection+.088*VIEW.y);
			q.x+=.122*q.y+.016*(grit-.25);
			vec2 at=vec2(.5)+q*vec2(2.85,-1.23);
			vec4 face=texture(tenant,at);
			vec3 wax=OUTPUT_IS_SRGB ? pow(face.rgb,vec3(2.2)) : face.rgb;
			float glint=1.-smoothstep(.007,.02,length(at-vec2(.311,.403)));
			float glaze=.55+.27*dust+.14*wipe;
			vec3 ghost=vec3(.44,.72,.77)*(wax*glaze+glint*smoothstep(1.56,1.74,age));
			float seen=body*reflection*(1.-.61*hand);
			ink=mix(ink,deep*.44+ghost*face.a+.016*glare,seen);
			opacity=max(opacity,seen*.978);
		}
	} else if (kind==2) {
		float flood=smoothstep(.0,1.117,age);
		float rim=length((p+vec2(.045,.22-.097*flood))*vec2(1.2,1.1))-.281-.067*flood+.058*(dust-.52)+.038*sin(p.x*24.+p.y*11.);
		float film=1.-smoothstep(-.012,.012,rim);
		float curl=length((p+vec2(.044,.098))*vec2(1.12,.92));
		float droplets=0.;
		for(int i=0; i<2; i++){
			float t=age-(i==0 ? .043 : .696);
			float ring=curl-.269*t;
			droplets+=exp(-93.*abs(ring))*(1.-smoothstep(.25,.92,t))*step(0.,t);
		}
		float brim=exp(-79.*abs(rim));
		float sheen=sin(p.x*22.+p.y*10.+5.*grit+.24*sin(TIME*3.));
		ink=mix(deep,silver,clamp(.009+pow(max(0.,sheen),6.)*.117+.034*dust+brim*.258+droplets*.61,0.,1.)*bright);
		opacity=max(.702*film,brim*.39)*(1.-smoothstep(.41,.491,max(abs(p.x),abs(p.y))));
	} else {
		// The two pulses are an imprint, not a pickup or a second phone.
		float pulse=smoothstep(.085,.176,age)*(1.-smoothstep(.414,.552,age));
		pulse+=smoothstep(.558,.624,age)*(1.-smoothstep(.953,1.36,age));
		p=mat2(vec2(.812,-.584),vec2(.584,.812))*p;
		p.x+=pulse*.004*sin(116.*age);
		float dent_edge=box(p,vec2(.209,.348),.063)+.013*(dust-.5);
		float edge=1.-smoothstep(.003,.034,abs(dent_edge));
		float pressed=1.-smoothstep(-.006,.035,dent_edge);
		float depth=1.-smoothstep(-.05,-.016,dent_edge);
		float lit=smoothstep(.11,.33,age)*(1.-smoothstep(3.16,4.21,age));
		float dot_mask=1.-smoothstep(.013,.025,abs(length(p-vec2(.009,-.268))-.011));
		float text=clock_face((p+vec2(0.,.063))*vec2(15.2,15.9));
		float stamp=lit*text+dot_mask*.294;
		ink=mix(vec3(.039,.058,.068),deep,.34*dust+depth*.45);
		ink+=silver*edge*(.26+pulse*.617);
		ink+=vec3(.498,.927,.833)*stamp;
		opacity=max(pressed*(.68+depth*.14+lit*.12),max(edge*.72,stamp));
	}
	ALBEDO=OUTPUT_IS_SRGB ? pow(max(vec3(0.),ink),vec3(.455)) : ink;
	ALPHA=clamp(opacity,0.,1.);
}
