shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

// Perspective in the real leaf's frame. Each camera (including the house
// monitors) gets its own vanishing point without another rendered viewport.
uniform sampler2D plaster : source_color, repeat_enable, filter_linear_mipmap;
uniform vec2 extent;
uniform vec4 call; // clock, open, remaining distance to caller, receiver shake
varying vec3 guest_eye;
varying vec2 opening;

void vertex() {
	guest_eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
	guest_eye.y+=extent.y;
	opening=vec2(VERTEX.x,VERTEX.y+extent.y);
}

float hash(vec2 p) {
	vec3 q=fract(p.xyx*vec3(.1031,.11369,.13787));
	q+=dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}

float number(vec2 sign_uv) {
	vec2 uv=sign_uv*12.;
	vec2 p=abs(uv);
	float one=1.-smoothstep(.085,.117,abs(p.x-.67));
	one=max(one,1.-smoothstep(.105,.143,length(vec2(abs(uv.x+.112)-.67,uv.y-.361))));
	float zero=1.-smoothstep(.12,.17,abs(length(vec2(uv.x,max(0.,p.y-.23)))-.238));
	return max(one,zero)*(1.-smoothstep(.51,.56,p.y));
}

float line_distance(vec2 p, vec2 a, vec2 b) {
	vec2 v=b-a;
	return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.,1.));
}

// A person with their head pinned to their shoulder. Hanging straight down
// are wet strips of a form, not a second pair of normal arms.
vec3 tenant(vec2 p,vec3 wall,float z) {
	p.x-=sin(call.x*1.69)*.025;
	float wander=sin(call.x*2.2)*.012+call.w*.018;
	vec2 h=p-vec2(.094+wander,1.657);
	h=mat2(vec2(.878,-.479),vec2(.479,.878))*h;
	float hair=hash(vec2(floor(h.x*270.),5.));
	float head=length(h*vec2(.96,.698))-.133;
	float coat=abs(p.x)-.18-.071*smoothstep(.4,1.44,p.y)+.034*cos(p.y*5.);
	coat=max(coat,max(p.y-1.527+.13*abs(p.x),.27+.19*hair-p.y));
	float shoulder=line_distance(p,vec2(.005,1.39),vec2(.022,1.63))-.076;
	float fore=abs(p.x)+wander*sign(p.x);
	float arm=line_distance(vec2(fore,p.y),vec2(.193,1.402),vec2(.284,.772))-.057;
	arm=min(arm,line_distance(vec2(fore,p.y),vec2(.284,.78),vec2(.332,.26+.14*hair))-.033);
	float leg=line_distance(vec2(abs(p.x),p.y),vec2(.093,.53),vec2(.129,.041))-.051;
	float d=min(min(min(head,shoulder),coat),min(leg,arm));
	vec3 black=vec3(.011,.014,.016)+vec3(.032,.014,.01)*hair;
	black+=vec3(.201,.076,.031)*smoothstep(-.023,.004,d);
	float face=length(h*vec2(1.,.69));
	if (face<.109) {
		vec3 paper=vec3(.62,.57,.475)*(.78+.22*hair);
		float slope=1.-smoothstep(.045,.115,face);
		paper*=slope*(.36+smoothstep(-.041,.11,h.x));
		float hollow=length(vec2(h.x*1.9,h.y+.063));
		paper*=.096+.904*smoothstep(.042,.054,hollow);
		paper*=.14+.86*smoothstep(-.019,.013,abs(h.x)-.012+.011*sin(h.y*28.));
		paper*=.25+.75*smoothstep(.008,.023,abs(h.y-.037)+.32*abs(abs(h.x)-.045));
		black+=paper;
	}
	float slip=max(abs(p.x+.126+.009*sin(p.y*18.+call.x))-.028,abs(p.y-1.323)-.083);
	black=mix(black,vec3(.84,.63,.414)*(.67+.25*sin(p.y*242.)),1.-smoothstep(-.002,.003,slip));
	return mix(wall,black,1.-smoothstep(-.004*z,.004*z,d));
}

void fragment() {
	vec2 p=opening;
	float edge=min(extent.x-abs(p.x),min(p.y,2.*extent.y-p.y));
	float reveal=call.y*1.14-abs(p.y-1.04)*.83-abs(p.x)*.21;
	if (guest_eye.z<.02 || reveal<0.) { discard; }
	vec2 ray=(p-guest_eye.xy)/max(.01,guest_eye.z);
	float zx=(.98-sign(ray.x)*p.x)/max(.0002,abs(ray.x));
	float zy=(ray.y>0.?2.43-p.y:p.y)/max(.0002,abs(ray.y));
	float z=min(13.1,min(zx,zy));
	vec2 at=p+z*ray;
	float walls=step(zx,zy);
	vec2 uv=vec2(mix(at.x,at.y,walls),z);
	vec2 beam=vec2(0.);
	bool post=false;
	for (int i=0;i<6;i++) {
		float depth=.44+2.21*float(i);
		vec2 crossing=p+ray*depth;
		if (depth<z && (abs(crossing.x)>.545 || crossing.y>1.99)) {
			z=depth;
			beam=crossing;
			uv=beam+vec2(2.67,0.);
			post=true;
			break;
		}
	}
	vec3 tex=texture(plaster,uv*.68).rgb;
	if (!OUTPUT_IS_SRGB) { tex=pow(max(tex,vec3(.0001)),vec3(.454545)); }
	float patina=clamp(dot(tex,vec3(.77))+.13,.24,1.44);
	vec3 lamp=vec3(.97,.777,.527);
	float fall=fract((z-.42)/2.21);
	float halo=pow(.5-.5*cos(fall*6.283),2.);
	float grain=hash(floor(uv*267.));
	vec3 paint=mix(vec3(.086,.183,.167),vec3(.475,.423,.32),smoothstep(.864,.918,at.y));
	paint*=1.-.62*step(abs(at.y-.93),.035);
	paint*=.38+.55*halo;
	if (post) {
		float band=max(abs(beam.x)-.545,beam.y-1.99);
		paint=vec3(.121,.069,.038)+.023*sin(uv.y*108.+sin(uv.x*40.));
		paint+=lamp*(.96*exp(-88.*band)+.23*exp(-133.*abs(band-.075)));
		paint*=.42+.58*smoothstep(.03,2.08,beam.y);
		if (abs(beam.x)<.16 && abs(beam.y-2.117)<.072) {
			paint=vec3(.72,.42,.18)*(.85-.12*cos(beam.y*143.));
			paint*=1.-.954*number(beam-vec2(0.,2.117));
		}
	} else if (z>=13.) {
		paint=vec3(1.,.29,.09);
	} else if (walls<.5) {
		float x=abs(at.x);
		if (ray.y<0.) {
			vec2 tile=fract(vec2(uv.x+.19,z)*2.9);
			tile=abs(tile-.5);
			float grout=1.-.8*smoothstep(.462,.498,max(tile.x,tile.y));
			float wet=.06+1.5*halo*exp(-x*4.);
			paint=grout*vec3(.235,.21,.18)*wet;
			paint+=lamp*.68*pow(halo,5.)*exp(-abs(x+.037*sin(z*35.)+.024*grain)*12.);
			paint+=vec3(.8,.17,.032)*exp(-abs(x-.003*cos(z*30.))*7.)*smoothstep(.12,6.,z);
		} else {
			paint=vec3(.163,.156,.129)*(.39+halo);
			paint+=lamp*halo*exp(-x*4.);
			if (x<.322 && abs(fall-.5)<.047) { paint=lamp*1.66; }
		}
	}
	paint*=patina*(.88+.12*grain);
	vec3 mist=vec3(.65,.166,.047);
	paint=mix(paint,mist,smoothstep(.7,14.,z)*.76);
	paint+=lamp*min(.8,.011/max(.002,length(vec2(ray.x*.69,ray.y-.094))));
	if (call.z<z) { paint=tenant(p+ray*call.z,paint,call.z); }
	paint*=.97+.025*sin(call.x*16.)+.032*sin(call.x*25.);
	paint*=smoothstep(0.,.018,edge)*smoothstep(0.,.035,reveal);
	ALBEDO=OUTPUT_IS_SRGB?paint:pow(max(paint,vec3(0.)),vec3(2.2));
}
