shader_type canvas_item;
render_mode unshaded;

// Coordinates meet at the binding, even for a very wide photo. Paper and
// fingers sit over the unmodified contact print, not over the captions.
uniform float side = 1.0;
uniform vec2 scale_xy = vec2(520.,264.);
uniform vec4 shot; // exposure time, mouse x/y relative to binding, stock

float cell(vec2 a) {
	vec3 h=fract(a.xyx*vec3(.1031,.103,.0973));
	h+=dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

float stipple(vec2 p) {
	vec2 a=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(cell(a),cell(a+vec2(1.,0.)),f.x),
				mix(cell(a+vec2(0.,1.)),cell(a+1.),f.x),f.y);
}

float smudge(vec2 p,vec2 r) {
	return 1.-smoothstep(.28,1.,length(p/r));
}

float spot(vec2 p,vec2 r) {
	return 1.-smoothstep(.87,1.,length(p/r));
}

float hair(vec2 p,float seed) {
	float v=p.y+seed;
	float x=p.x+sin(v*10.)*.012+.016*sin(17.*v);
	float j=stipple(vec2(112.*x,3.*p.y)+seed);
	return smoothstep(.62,.81,j);
}

// Glass eyes look at the mouse instead of at each other. Each half of the
// face has a different brow and a slightly different blink.
vec3 print_head(vec2 p,float t,float opening,float dust) {
	float jump=smoothstep(2.44,2.71,t);
	float k=.69+.38*jump+.03*sin(6.*t);
	p=(p+vec2(-.019*sin(t*4.),.015+.11*(1.-jump)))/k;
	float d=side;
	p.x=abs(p.x);
	p.y+=d*.052*p.x;
	float n=stipple(p*vec2(36.,104.))*.082+stipple(p*vec2(12.,24.))*.17;
	float oval=length((p-vec2(.0,-.064))/vec2(.33-.11*p.y,.466));
	float bone=(1.-smoothstep(.53,1.1,oval))*(.36+.24*p.x+n+.143*dust);
	vec2 socket=p-vec2(.146,-.096);
	float hollow=smudge(socket,vec2(.175,.15));
	float run=hair(p,3.+d)*smoothstep(-.12,.01,p.y)*smudge(p-vec2(.14,.09),vec2(.097,.24));
	bone*=1.-.96*hollow;
	bone*=1.-.77*run;
	bone+=.22*smudge(p-vec2(.164,-.213),vec2(.151,.081));
	bone+=.28*smudge(p-vec2(.216,.011),vec2(.112,.064));
	bone*=1.-.63*smudge(p-vec2(.205,.125),vec2(.097,.123));
	bone+=.12*smudge(p-vec2(.02,-.054),vec2(.04,.166));
	bone*=1.-.94*smudge(p-vec2(.052,.056),vec2(.032,.017));
	vec3 value=vec3(.014,.012,.015)+vec3(.916,.794,.627)*bone;
	float halo=length(socket/vec2(.142,.089));
	value*=.04+.96*smoothstep(.51,1.29,halo);
	float blink=1.-smoothstep(.01,.079,abs(t-2.94-.017*d));
	float lid=.041*(1.-.95*blink)*(.72+.28*jump);
	float sclera=spot(socket+vec2(0.,socket.x*.10),vec2(.079,lid));
	vec2 pupil=socket-vec2(.026*shot.y*side,.028*shot.z);
	float iris=length(pupil);
	float spokes=sin(26.*atan(pupil.y,pupil.x+.00001)+dust*4.);
	vec3 wet=vec3(.854,.721,.572)*(.83+.19*dust);
	wet=mix(wet,vec3(.196,.157,.113)+spokes*.05,1.-smoothstep(.032,.039,iris));
	wet*=.016+.984*smoothstep(.022,.025,iris);
	wet+=vec3(.99,.93,.83)*spot(pupil-vec2(-.01*side,-.015),vec2(.009,.007));
	value=mix(value,wet,sclera);
	// A smile appears to be scratched away. The staples holding the two
	// lips together separate first at the centre of the fold.
	float x=p.x;
	float spread=clamp(1.-pow(clamp(x/.225,0.,1.),1.76),0.,1.);
	float z=p.y-.201+1.62*x*x+.005*sin(53.*x+1.7*d);
	float slit=(.019+.111*jump)*spread;
	float lip=abs(z)-slit;
	if(x<.228) {
		float scratch=hair(p,-1.81+d);
		value=mix(value,vec3(.247,.064,.032)*(.7+n),smudge(vec2(lip+.008,x),vec2(.039,.307))*.92);
		vec3 mouth=vec3(.029,.008,.006);
		float row=x*34.;
		float tooth=abs(fract(row+.14*sign(z))-.5);
		float gum=clamp(-lip/.061,0.,1.);
		float rim=1.-smoothstep(.38,.5,tooth+.165*gum+.14*(1.-spread));
		float end=.047*spread+.012*cell(vec2(floor(row),sign(z)));
		float ivory=rim*(1.-smoothstep(.82*end,end,-lip))*smoothstep(.0,.012,-lip);
		mouth+=vec3(.753,.619,.434)*ivory*(.76+.25*dust);
		value=mix(value,mouth,1.-smoothstep(-.006,.004,lip));
		value*=1.-scratch*.9*(1.-smoothstep(.014,.032,lip));
	}
	float curtain=hair(p,4.)*smoothstep(.151,.36,p.x+.19*max(.0,-p.y));
	value*=1.-.93*curtain;
	return value*(.18+.84*opening);
}

void fragment() {
	float t=shot.x;
	float width=max(1.,scale_xy.x);
	float h=max(1.,scale_xy.y);
	vec2 p=vec2((side<0.?1.-UV.x:UV.x)*width/h,UV.y-.5);
	float edges=smoothstep(.28,1.41,t)*(1.-smoothstep(3.69,3.87,t));
	float open=smoothstep(1.31,2.47,t)*(1.-smoothstep(3.48,3.81,t));
	float f=.22+.78*(1.-smoothstep(.3,.61,abs(p.y)));
	float rim=(.033*edges+.49*open)*f;
	float grain=cell(floor(p*h)+side+shot.w);
	float rough=stipple(vec2(8.+shot.w+side,p.y*110.));
	rim+=(.012*rough+.004*grain)*edges;
	float inside=rim-p.x;
	vec3 color=vec3(.017,.013,.015);
	float alpha=0.;
	if(inside>0. && t<3.84) {
		color=print_head(vec2(side*(p.x+.024),p.y),t,open,grain);
		color*=.37+.74*smoothstep(.0,.12,inside);
		color+=vec3(.03,.026,.019)*grain;
		alpha=1.;
	}
	float curl=1.-smoothstep(.001,.024,abs(inside));
	color+=vec3(.806,.692,.521)*curl*edges*(.37+.65*grain);
	alpha=max(alpha,edges*curl);
	// Knuckles interrupt the grain. Index and middle fingers grip before
	// the little finger, whose last joint is bending the wrong way.
	float grip=smoothstep(.71,1.35,t)*(1.-smoothstep(3.37,3.79,t));
	if(t>.62 && t<3.83 && p.x<rim+.28) {
		for(int j=0;j<4;j++) {
			float i=float(j);
			float offset=.163*side+.087*(i-1.5)+.014*sin(t*4.1+i*2.);
			vec2 tip=vec2(-inside,p.y-offset);
			float length_x=(.163+.041*sin(i*1.6+1.1)-.015*i)*grip;
			tip.y+=side*tip.x*(.071+.125*i)-tip.x*tip.x*.77;
			tip.y+=.004*sin(tip.x*34.+i);
			float joint=clamp(tip.x,.0,length_x);
			float rad=.036-.035*joint-.006*i/3.+.004*cos(56.*tip.x);
			float dist=length(tip-vec2(joint,0.))/rad;
			float shade=(.24+.64*grain+.42*rough)*(.44-.39*tip.y/rad);
			float fold=abs(fract((tip.x-length_x+.058)*19.)-.5);
			shade*=.59+.52*smoothstep(.09,.29,fold);
			vec3 knuckle=vec3(.96,.69,.511)*shade;
			float nail=spot(tip-vec2(length_x-.014,-.007),vec2(.038,.021));
			knuckle=mix(knuckle,vec3(.33,.29,.208)*(.58+.46*grain),nail);
			knuckle+=vec3(.45,.39,.31)*smudge(tip-vec2(length_x-.023,-.018),vec2(.025,.005));
			float finger=(1.-smoothstep(.88,1.03,dist))*grip;
			float shadow=(1.-smoothstep(.91,1.42,dist))*grip;
			color*=1.-shadow*.87;
			color=mix(color,knuckle,finger);
			alpha=max(alpha,max(.83*shadow,finger));
		}
	}
	COLOR=vec4(color,alpha);
}
