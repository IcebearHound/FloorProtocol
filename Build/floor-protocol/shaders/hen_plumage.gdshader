shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// All coordinates stay on the bird, including the original mesh's offset.
// travel is measured on the host's floor, not accumulated render time.
uniform mat4 to_hen;
uniform mat4 to_mesh;
uniform sampler2D source : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 down : source_color = vec4(1.);
uniform bool coloured;
uniform bool quills;
uniform bool shed;
instance uniform vec4 gait;
varying vec3 skin;

float linear_step(float t) {
	float stance=-.064+.128*t/.55;
	float air=.064-.128*smoothstep(.55,1.,t);
	return mix(stance,air,step(.55,t));
}

void vertex() {
	vec3 p=quills ? VERTEX : (to_hen*vec4(VERTEX,1.)).xyz;
	skin=p;
	if (!shed) {
		float side=step(0.,p.x);
		float phase=gait.x/.233;
		float t=fract(phase+.5*side);
		float a=6.2831853*phase;
		float body=smoothstep(.036,.144,p.y);
		float legs=1.-body;
		float stride=gait.y;
		float clock=gait.z;
		float alive=gait.w;
		// The planted toe advances relative to the breast at exactly
		// the speed of the collider. Only the returning foot lifts.
		p.z+=legs*stride*linear_step(t);
		p.y+=legs*stride*.032*sin(3.1415926*clamp((t-.55)/.45,0.,1.));
		p.y+=body*(.007*abs(sin(a))*stride + .0018*sin(clock*8.)*alive);
		p.x+=body*.011*sin(a+.4)*stride;
		float head=smoothstep(.235,.351,p.y)*(1.-smoothstep(-.03,.06,p.z));
		float thrust=.016*sin(2.*a-.9)+.008*cos(4.*a+.3);
		p.z+=head*thrust*stride;
		p.y-=head*(.008*stride+.013*alive*(.5+.5*sin(clock*5.1)));
		p.x+=head*.014*sin(clock*3.8)*alive;
		float tail=smoothstep(.085,.18,p.z);
		p.y+=tail*(.009*stride*sin(a+.1)+.008*alive*sin(clock*8.));
		if (quills) {
			float flare=smoothstep(.12,.20,p.y)*smoothstep(.065,.095,abs(p.x));
			p.x+=sign(p.x)*flare*.008*UV.y*sin(clock*18.)*alive;
		}
		float folded=1.-alive;
		// Head droops to the low side of the wing. Let the feet draw in
		// separately, leaving the supporting breast clear of the floor.
		p.x-=folded*(.055*head+.017*legs);
		p.y+=folded*(-.014*head+legs*mix(.013,.042,side));
		p.z+=folded*(head*.029+legs*mix(-.033,.049,side));
		VERTEX=quills ? p : (to_mesh*vec4(p,1.)).xyz;
	}
}

float mark(vec2 p) {
	vec3 h=fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	h+=dot(h,h.yzx+19.19);
	return fract((h.x+h.y)*h.z);
}

float striation(float q) {
	return sin(q)*(1.-smoothstep(1.,3.,fwidth(q)));
}

void fragment() {
	if (quills) {
		float u=UV.x*2.-1.;
		float v=UV.y;
		float comb=v*191.-abs(u)*13.+1.9*sin(v*17.+u*1.3);
		float barb=.147*striation(comb)+.08*striation(comb*1.48);
		float split=1.-smoothstep(.87,1.,abs(u));
		float pen=(1.-smoothstep(.017,.078,abs(u)))*(1.-v*v);
		float root=smoothstep(.0,.73,v);
		vec3 coat=COLOR.rgb;
		coat*=.43+.55*root;
		coat*=1.+barb+.13*striation(comb*.31);
		coat=mix(coat,coat*.85+vec3(.105,.052,.015),.86*pen+.27*u*u);
		coat*=.87+.13*split;
		float band=smoothstep(.21,.89,v)*smoothstep(.03,.91,abs(u));
		coat*=1.-band*(.18+.12*sin(31.*v-3.*abs(u)));
		ALBEDO=coat*vec3(.94,.845,.798);
		ROUGHNESS=.66+.18*abs(u);
		SPECULAR=.36;
	} else {
		vec3 core=texture(source,UV).rgb*down.rgb;
		if (coloured) { core*=COLOR.rgb; }
		float mantle=smoothstep(.05,.12,skin.y)*(1.-smoothstep(.294,.336,skin.y));
		float neck=smoothstep(.236,.341,skin.y);
		float bill=(1.-smoothstep(-.162,-.144,skin.z))*smoothstep(.321,.346,skin.y);
		float comb=smoothstep(.41,.73,core.r-core.g);
		core*=mix(vec3(1.),vec3(.56,.51,.38),comb*neck);
		core*=mix(vec3(1.),vec3(.74,.47,.37),bill);
		core*=1.-.63*smoothstep(.155,.182,-skin.z)*neck;
		// Scapulars wrap the breast, rather than forming rectangular
		// bands. Break up the ends where rows of down overlap.
		float az=atan(skin.x,-skin.z+.019);
		vec2 p=vec2(az*5.73,skin.y*62.+10.*skin.z);
		p+=vec2(.38*sin(p.y*1.8+az*3.),.16*cos(p.x*2.16+p.y*.52)+.155*sin(4.*az-p.y*.9));
		p.x+=.5*mod(floor(p.y),2.);
		float mixing=mark(floor(p));
		float vane=2.*abs(fract(p.x)-.5);
		float layer=fract(p.y-(.3+.23*mixing)*pow(vane,2.6));
		float hair=striation(p.x*36.+layer*8.);
		float warmth=clamp(2.89*skin.y+.08-.56*skin.z,.05,1.);
		vec3 colour=mix(vec3(.047,.014,.007),vec3(.415,.129,.025),warmth);
		colour*=.63+.34*mixing+.089*hair+.22*smoothstep(.08,.58,layer);
		float fleck=smoothstep(.74,.98,mixing)*(1.-smoothstep(.04,.44,vane))*(1.-smoothstep(.09,.47,layer));
		colour+=vec3(.17,.093,.056)*fleck;
		colour*=1.-.17*smoothstep(.79,.95,vane);
		float feet=1.-smoothstep(.043,.103,skin.y);
		core*=mix(vec3(1.),vec3(.53,.45,.38)*(1.+.17*striation(skin.y*1586.)),feet);
		ALBEDO=mix(core,colour,mantle*.86);
		SPECULAR=.17+.14*(1.-mantle);
		ROUGHNESS=.87-.21*(1.-mantle);
	}
}
