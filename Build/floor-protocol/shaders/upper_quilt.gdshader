shader_type spatial;
render_mode cull_disabled;
uniform sampler2D cotton : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec3 fabric : source_color;
uniform vec3 slumber; // shared clock, depth, head count
varying float tightly;
varying float ridge;
varying vec2 loom;

float rise(vec2 p, vec2 span) {
	vec2 q=p/span;
	return exp(-dot(q,q));
}

// A body turning under a heavy sheet. The heel drags slowly; the forearm
// catches it and the knee suddenly breaks through a different fold.
float beneath(vec2 p, float t, float turn) {
	float x=p.x;
	float z=p.y;
	float breath=sin(t*3.49+.34*sin(4.1*t));
	float cheek=length((p+vec2(.731,.006))/vec2(.172,.126));
	float hill=.246*exp(-cheek*cheek);
	hill+=.083*rise(p+vec2(.69,.023),vec2(.064,.043));
	hill+=.188*rise(p+vec2(.424,-.02),vec2(.28,.236));
	hill+=(.165+breath*.051)*rise(p+vec2(.241,.024),vec2(.342,.176));
	hill+=.147*rise(p-vec2(.115,.026),vec2(.29,.167));
	float move=smoothstep(.22,.86,sin(.91*t+turn*1.8));
	float knee=smoothstep(.22,.6,sin(.91*t+turn*1.8));
	hill+=(.093+.255*knee)*rise(p-vec2(.527-.19*move,.11),vec2(.178,.117));
	hill+=.108*rise(p-vec2(.554,-.094),vec2(.28,.079));
	hill+=.152*rise(p-vec2(.865,-.091),vec2(.101,.083));
	hill+=.157*rise(p-vec2(.862-.231*move,.095),vec2(.118,.068));
	hill+=.121*rise(vec2(x+.183,z-.198+.116*cos(5.3*x)),vec2(.2,.078));
	return hill;
}

vec3 duvet(vec2 p) {
	float t=slumber.x;
	float flip=sin(t*1.2+sin(t*.81));
	float kick=smoothstep(.875,1.,sin(t*2.24));
	float wave=sin(t*1.7);
	float lift=slumber.y;
	float roll=(1.-smoothstep(1.6,2.2,slumber.z))*.186;
	float mid=roll*sin(t*.94+.6*sin(t*2.17));
	float heap=beneath(vec2(p.x,p.y-mid+.147*(slumber.z-1.)),t,1.);
	if (slumber.z>=2.) {
		heap=max(heap,beneath(vec2(p.x+.072,p.y-.29),t+1.7,-.37));
	}
	if (slumber.z>2.) {
		heap=max(heap,beneath(vec2(p.x-.057,p.y+.448),t+2.8,.6));
	}
	float pinned=smoothstep(.0,.218, min(1.097-abs(p.x),.719-abs(p.y)));
	float pull=sin(29.*p.x+.77*flip+8.*sin(2.*p.y+p.x*.66)+heap*6.);
	float folds=sin(39.*p.x+14.*p.y+.71*pull+sin(15.*p.y)+.33*wave);
	float threads=.009*pull+.006*folds-.0018*cos(p.x*89.+p.y*17.+.51*flip);
	float base=.028+.014*sin(t*2.3+p.x*2.)+.034*wave*wave;
	float height=base+threads+mix(.051,1.06,lift)*heap;
	height+=.006*kick*pull;
	return vec3(pinned*height+.048-.151*(1.-pinned),heap,threads);
}

void vertex() {
	vec2 p=VERTEX.xy;
	loom=p;
	vec3 cloth=duvet(p);
	tightly=cloth.y;
	ridge=cloth.z;
	VERTEX.z+=cloth.x;
	vec2 d=vec2(.014,0.);
	float x=duvet(p-d.xy).x-duvet(p+d.xy).x;
	float y=duvet(p-d.yx).x-duvet(p+d.yx).x;
	NORMAL=normalize(vec3(x,y,.028));
}

void fragment() {
	vec3 tint=texture(cotton,vec2(.12)+loom*vec2(.645,.619)).rgb;
	float warp=sin(1660.*loom.y+sin(loom.x*656.));
	float seam=1.-smoothstep(.001,.0037,abs(abs(loom.y)-.586));
	float hem=smoothstep(.58,.59,abs(loom.y));
	float ring=.08+.062*warp;
	tint=mix(tint,fabric,.147+.58*hem);
	tint*=.87+ring+ridge*4.;
	tint=mix(tint,vec3(.15,.09,.057),seam);
	vec3 n=normalize(NORMAL);
	ALBEDO=tint;
	ROUGHNESS=.93;
	EMISSION=tint*(.151+.14*max(0.,dot(vec3(-.59,.77,.23),n))+.12*tightly);
}
