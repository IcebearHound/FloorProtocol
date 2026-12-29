shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

// Perspective in the real leaf's frame. Each camera (including the house
// monitors) gets its own vanishing point without another rendered viewport.
uniform sampler2D plaster : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D timber : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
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

float stripe(float d, float half_width, float aa) {
	return 1.-smoothstep(half_width,half_width+aa,abs(d));
}

float plaque(vec2 p, vec2 span, float radius, float aa) {
	vec2 q=abs(p)-span+radius;
	float d=length(max(q,vec2(0.)))+min(max(q.x,q.y),0.)-radius;
	return 1.-smoothstep(-aa,aa,d);
}

// One ray per pixel of the real door. Hit a jamb front, its 14 cm dark
// return, or the room beyond. There are no extra halls or camera renders.
void fragment() {
	vec2 p=opening;
	float edge=min(extent.x-abs(p.x),min(p.y,2.*extent.y-p.y));
	vec2 face_uv=vec2(p.x,p.y-extent.y)/extent;
	float reveal=call.y*1.061-max(abs(face_uv.x),abs(face_uv.y));
	if (guest_eye.z<.02 || reveal<0.) { discard; }
	vec2 ray=(p-guest_eye.xy)/max(.01,guest_eye.z);
	float zx=(.98-sign(ray.x)*p.x)/max(.0002,abs(ray.x));
	float zy=(ray.y>0.?2.43-p.y:p.y)/max(.0002,abs(ray.y));
	float z=min(13.1,min(zx,zy));
	float walls=step(zx,zy);
	float inside_x=(.545-sign(ray.x)*p.x)/max(.0002,abs(ray.x));
	float inside_y=ray.y>0.?(2.05-p.y)/max(.0002,ray.y):50.;
	float fold=min(inside_x,inside_y);
	float trim_depth=0.;
	bool post=false;
	for (int i=0;i<6;i++) {
		float distance_to_door=.44+2.21*float(i);
		if (distance_to_door>z) { break; }
		vec2 crossing=p+ray*distance_to_door;
		if (abs(crossing.x)>.545 || crossing.y>2.05) {
			z=distance_to_door;
			post=true;
			break;
		}
		if (fold>=distance_to_door && fold<distance_to_door+.147 && fold<z) {
			z=fold;
			trim_depth=fold-distance_to_door;
			post=true;
			break;
		}
	}
	vec2 at=p+z*ray;
	vec2 uv=post?at:vec2(mix(at.x,at.y,walls),z);
	float aa=clamp(length(fwidth(uv))*.44,.001,.013);
	vec3 tex=texture(plaster,uv*.68).rgb;
	if (!OUTPUT_IS_SRGB) { tex=sqrt(max(tex,vec3(.0001))); }
	float patina=clamp(tex.g*2.17+.29,.66,1.27);
	vec3 lamp=vec3(.926,.774,.526);
	float fall=fract((z-.44)/2.21);
	float halo=.5-.5*cos(fall*6.28318);
	vec3 paint;
	if (post) {
		float band=max(abs(at.x)-.545,at.y-2.05);
		vec2 board=at.y>2.05?at.yx:at;
		vec3 oak=texture(timber,board*vec2(2.4,.69)+vec2(trim_depth*2.1,z*.161)).rgb;
		if (!OUTPUT_IS_SRGB) { oak=sqrt(max(oak,vec3(.0))); }
		float panel=smoothstep(.117,.137,band);
		paint=mix(oak*vec3(.96,.69,.47),vec3(.311,.279,.219),panel);
		paint*=.53+.42*smoothstep(.13,2.13,at.y);
		// Raised walnut mouldings with a thin worn brass fillet.
		paint*=1.-.47*stripe(band-.072,.006,aa);
		paint+=lamp*(.386*stripe(band-.009,.003,aa)+.202*stripe(band-.081,.003,aa));
		paint+=lamp*.193*(1.-smoothstep(.012,.051,band));
		if (trim_depth>.0) {
			paint=oak*vec3(.51,.402,.327);
			paint+=lamp*(.18*stripe(trim_depth-.028,.004,aa)+.22*stripe(trim_depth-.137,.003,aa));
			float hinge=stripe(abs(at.y-1.04)-.671,.069,aa)*stripe(trim_depth-.064,.019,aa);
			paint=mix(paint,vec3(.49,.367,.22),hinge);
		}
		vec2 id=at-vec2(.0,2.184);
		float rim=plaque(id,vec2(.171,.071),.018,aa);
		float enamel=plaque(id,vec2(.161,.061),.012,aa);
		float screw=1.-smoothstep(.005,.008+aa,length(vec2(abs(id.x)-.137,id.y)));
		vec3 badge=mix(vec3(.71,.491,.276),vec3(.114,.145,.116),enamel);
		badge=mix(badge,vec3(.947,.819,.574),max(screw,number(id)));
		paint=mix(paint,badge,rim);
		paint+=lamp*.173/(1.+dot(id,id)*19.);
	} else if (z>=13.) {
		paint=vec3(.865,.266,.113);
	} else if (walls>.5) {
		float height=at.y;
		float panel=1.-smoothstep(.856,.904,height);
		paint=mix(vec3(.439,.384,.314),vec3(.096,.182,.156),panel);
		paint*=.42+.47*halo;
		paint*=1.-.27*panel*stripe(abs(fract(z*2.1)-.5)-.48,.012,aa);
		paint=mix(paint,vec3(.091,.057,.032),stripe(height-.909,.039,aa));
		paint+=lamp*(.23*stripe(height-.95,.004,aa)+.11*stripe(height-.092,.005,aa));
		paint*=1.-.61*(1.-smoothstep(.041,.132,height));
		float wire=height-2.274+.19*halo;
		paint*=1.-.76*stripe(wire,.008,aa);
	} else if (ray.y<0.) {
		// Tile, grout, the lamp return and the caller's contact shadow.
		vec2 tile=abs(fract((uv+vec2(.184,.0))*2.72)-.5);
		float grout=1.-.62*smoothstep(.462,.49,max(tile.x,tile.y));
		float x=abs(at.x);
		float gloss=clamp(.84-abs(patina-.89),.0,.974);
		float shine=abs(at.x+.176*(patina-.92)+.005*sin(z*23.));
		float bloom=1./(1.+39.*shine*shine);
		paint=vec3(.194,.203,.183)*(.29+.63*halo)*grout;
		paint+=gloss*lamp*halo*halo*bloom*(.39+.28*grout);
		paint+=vec3(.411,.118,.064)*bloom*smoothstep(.05,6.,z);
		vec2 foot=vec2((x-.093)*7.4,(z-call.z)*2.6);
		paint*=1.-.86/(1.+dot(foot,foot));
	} else {
		vec2 xy=vec2(at.x,(fall-.5)*2.21);
		float housing=plaque(xy,vec2(.363,.119),.034,aa);
		float tube=plaque(xy,vec2(.319,.079),.025,aa);
		float cage=stripe(abs(xy.x)-.19,.009,aa);
		paint=vec3(.128,.133,.104)*(.42+halo);
		paint+=lamp*.38/(1.+dot(xy,xy)*9.);
		paint=mix(paint,vec3(.112,.102,.077),housing);
		paint=mix(paint,lamp*(1.25-.83*cage),tube);
	}
	paint*=patina;
	vec3 mist=vec3(.424,.163,.081);
	paint=mix(paint,mist,smoothstep(.7,14.,z)*.68);
	if (call.z<z) { paint=tenant(p+ray*call.z,paint,call.z); }
	paint*=.982+.014*sin(call.x*16.)+.046*call.w;
	paint*=smoothstep(0.,.018,edge)*smoothstep(0.,.035,reveal);
	ALBEDO=OUTPUT_IS_SRGB?paint:pow(max(paint,vec3(0.)),vec3(2.2));
}
