shader_type spatial;
render_mode unshaded, cull_back;

// In metres, behind the flood mark on the flank of the footbridge.
// Three depths for passengers, an additional one for the opposite windows.
// Only drawn on the two faces of the old conduit.
uniform vec4 carriage; // time since emergence, sideways translation, opening, facing
uniform vec3 aperture; // attitude, local centre of door, rail temperature
varying vec3 camera;

float salt(vec2 s) {
	vec3 p=fract(s.xyx*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float enamel(vec2 p,vec2 h,float r) {
	vec2 d=abs(p)-h+r;
	float dist=length(max(d,vec2(0.)))+min(max(d.x,d.y),0.)-r;
	return 1.-smoothstep(-.003,.003,dist);
}
float stroke(float p,float width) {
	return 1.-smoothstep(width-.002,width+.002,abs(p));
}
float oval(vec2 p,vec2 axes) {
	return 1.-smoothstep(.974,1.03,length(p/axes));
}
float soft(vec2 p,vec2 axes) {
	return 1.-smoothstep(.13,1.,length(p/axes));
}
vec3 passenger(vec2 p,float id,float press,float t) {
	float d=salt(floor(p*vec2(620.,718.))+id)*.15;
	float fall=length((p+vec2(.0,.012))/vec2(.095-.147*max(.0,-p.y),.14));
	float x=abs(p.x);
	float v=sin(310.*p.x+2.3*sin(133.*p.y)+id*33.);
	float hair=smoothstep(.62,1.,v)*smoothstep(.036,.092,x);
	float skin=(1.-smoothstep(.54,1.01,fall))*(.58+d+.086*v);
	// The hollowest faces have been pressed against the window longest.
	vec2 orbit=vec2(x-.037,p.y-.018-p.x*(id-.5)*.45);
	float socket=soft(orbit,vec2(.044,.033));
	skin*=1.-.94*socket;
	skin+=.24*soft(orbit-vec2(.0,.034),vec2(.04,.018));
	skin+=.22*soft(p+vec2(0.,.025),vec2(.018,.042));
	skin*=1.-.79*soft(vec2(x-.012,p.y+.029),vec2(.009,.005));
	skin+=.18*soft(vec2(x-.052,p.y+.018),vec2(.027,.019));
	skin*=1.-.6*soft(vec2(x-.053,p.y+.059),vec2(.022,.051));
	skin*=1.-.54*hair;
	vec3 value=vec3(.27,.186,.11)*skin;
	// Narrow tear ducts and moving reflected lights, not painted disks.
	float slit=abs(orbit.y+.001*sin(orbit.x*112.))-(.007+.003*id)*(1.-smoothstep(.007,.026,abs(orbit.x)));
	float blink=smoothstep(.96,.999,sin(4.61*t+id*36.));
	float iris=length(orbit-vec2(.003*sin(id*87.+t),.0));
	vec3 wet=mix(vec3(.003,.004,.004),vec3(.48,.368,.22),smoothstep(.005,.009,iris));
	wet+=vec3(1.,.73,.31)*oval(orbit+vec2(.003,.0),vec2(.002,.0027));
	value=mix(value,wet,(1.-smoothstep(-.002,.0,slit))*(1.-blink)*press);
	float streak=soft(orbit+vec2(0.,.037),vec2(.009,.071));
	value*=1.-streak*(.83+.16*v);
	float jaw=press*(.36+.27*sin(id*8.+t*2.3)+.27*id);
	float spread=1.-smoothstep(.0,.038+.01*id,x);
	float lip=abs(p.y+.071+.024*jaw-5.*p.x*p.x+.002*v)-(.004+.043*jaw)*spread;
	float gap=1.-smoothstep(-.003,.0,lip);
	if(gap>.0) {
		float teeth=stroke(fract(x*138.)-.5,.37)*smoothstep(-.012,-.002,lip);
		value=mix(value,vec3(.212,.148,.079)*teeth,gap);
	}
	return value*(.14+.86*press);
}
vec3 press(vec2 p,float size,float variation,float t,vec3 light,float held,float foreground) {
	vec2 q=p/size;
	q.x+=.041*sin(t*1.7+variation*54.);
	q.y+=.095*variation+.017*sin(t*2.3+variation*11.);
	float width=.31+.064*variation;
	float place=floor(q.x/width+.5);
	float id=salt(vec2(place,variation));
	q.x-=place*width;
	q.y-=1.54-.31*id+variation*.193;
	q.y+=.013*sin(t*1.7+id*16.);
	float incline=(id-.5)*.67+.123*sin(id*22.+t);
	float near_face=smoothstep(.3,.96,held);
	q.x+=incline*max(q.y,-.01)*.54;
	float chin=oval(q+vec2(.003,.044),vec2(.082,.107));
	float neck=stroke(q.x,.054)*stroke(q.y+.168,.117);
	float head=oval(q,vec2(.104+id*.016,.139));
	float dome=max(head,chin);
	float shoulder=oval(q+vec2(0.,.44),vec2(.206,.245));
	float shade=max(max(neck,dome),max(shoulder,step(q.y,-.39)));
	light=mix(light,vec3(.007,.014,.016)+vec3(.031,.055,.053)*variation,shade);
	if(foreground>.5 && dome>.0) {
		vec2 at=q;
		at.x-=mix(.061*sign(id-.54),.009,near_face);
		at*=vec2(1.+(1.-near_face)*.48,1.);
		// The cheek is a thin membrane touching the inside of the glass.
		light+=passenger(at,id,near_face,t)*dome;
	}
	return light;
}
void vertex() {
	camera=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
}
void fragment() {
	vec2 p=vec2((UV.x-.5)*6.02,(1.-UV.y)*2.31);
	float t=carriage.x;
	float edge=sin(p.x*10.6+t*2.1)*.015+cos(p.x*16.7-t*.76)*.014;
	if(p.y>2.35*aperture.x+edge) discard;
	float travel=carriage.y;
	float open=carriage.z;
	float watching=carriage.w;
	vec2 d=vec2(p.x,p.y-1.155)-camera.xy;
	vec2 slant=clamp(d/max(.35,abs(camera.z)),vec2(-3.),vec2(3.));
	float jitter=sin(t*14.71+travel*3.)*.004;
	vec2 q=p-vec2(travel,jitter);
	vec2 tex=q*vec2(198.,147.);
	float sand=salt(floor(tex));
	float bars=fract(q.x/7.+.5);
	float joint=abs(bars-.5)*7.;
	// The pair of closing leaves at the stop, not a hole in the level.
	float gap=abs(p.x-aperture.y);
	float seam=gap-open*.476;
	float leaf=1.-smoothstep(.68,.696,seam);
	float still=smoothstep(.61,.97,watching);
	float hole=(1.-smoothstep(-.003,.003,seam))*still;
	q.x+=sign(aperture.y-p.x)*open*.476*leaf;
	float cell=mod(q.x+.001,1.75)-.875;
	float strip=abs(cell);
	vec2 glass=vec2(cell,p.y-1.417);
	float seal=enamel(glass,vec2(.721,.544),.081);
	float window=enamel(glass,vec2(.669,.495),.063);
	float rubber=stroke(strip-.825,.013);
	float border=stroke(p.y-1.98,.01);
	float trim=stroke(p.y-.74,.008);
	float roof=smoothstep(2.02,2.16,p.y);
	float sheen=sin(q.y*73.)*.012+.01*cos(q.x*23.);
	float light=.81+.19*cos(p.x*2.+travel*.31);
	vec3 midnight=vec3(.009,.014,.017);
	vec3 paint=mix(vec3(.017,.083,.085),vec3(.45,.39,.254),smoothstep(.712,.72,q.y));
	paint=mix(paint,vec3(.58,.091,.021),stroke(q.y-.623,.056));
	paint+=vec3(.48,.34,.12)*stroke(q.y-.521,.011);
	paint=mix(paint,vec3(.063,.09,.083),roof*.91);
	paint*=light*(.963+sheen+.086*sand);
	paint=mix(paint,vec3(.047,.032,.021),max(rubber,stroke(strip-.842,.013)));
	paint+=.082*(border+trim);
	paint=mix(paint,vec3(.018,.018,.015),stroke(q.x-3.5,.063));
	paint=mix(paint,midnight,seal);
	paint+=vec3(.14,.106,.058)*max(0.,enamel(glass,vec2(.688,.513),.066)-window);
	float rivets=oval(vec2(mod(q.x,.175)-.088,abs(p.y-.259)-.053),vec2(.009,.009));
	paint*=1.-rivets*.73;
	if(window>.0 || hole>0.) {
		float flow=sin(p.y*61.+sin(p.x*21.)+t*1.91);
		// The leaves slide to the sides, but the people behind the
		// opening must not split in half and travel with them.
		vec2 along=p-vec2(travel,jitter)+vec2(.0027*flow,.002*sin(p.x*77.+p.y*t));
		vec2 far_wall=along+slant*1.72;
		float light_box=enamel(vec2(mod(far_wall.x,1.4)-.7,far_wall.y-1.44),vec2(.602,.64),.04);
		vec3 car=mix(vec3(.036,.082,.094),vec3(.68,.37,.109),.47+.39*sin(t*1.13+floor(q.x)*.424));
		car*=.55+light_box*.49;
		car+=vec3(.64,.47,.26)*stroke(p.y-1.824,.022);
		car=press(along+.69*slant,.92,.84,t,car,watching,0.);
		car=press(along+.27*slant,1.0,.59,t+.77,car,watching,0.);
		float bar=mod(along.x+slant.x*.136,.85)-.425;
		car=mix(car,vec3(.17,.15,.087),stroke(bar,.017));
		car+=vec3(.38,.26,.12)*stroke(bar-.011,.002);
		car=press(along+.082*slant,1.034,.16,t+.328,car,watching,1.);
		float streak=stroke(mod(p.x+slant.x*.08-.05*flow,1.69)-.14,.02);
		float after=pow(abs(sin(q.x*86.+.11*sin(q.y*5.))),53.)*smoothstep(.56,1.,salt(vec2(floor(q.x*27.),1.)));
		car+=(vec3(.057,.111,.11)*(.28+.69*sand+streak)+.166*after)*(1.-hole);
		car=mix(car,midnight,stroke(p.y-1.73,.011)*(1.-hole));
		paint=mix(paint,car,max(hole,window));
	}
	float dot_x=mod(q.x+.15,3.5)-1.75;
	float sign_light=enamel(vec2(dot_x,q.y-2.061),vec2(.23,.043),.018);
	paint+=vec3(1.47,.41,.071)*sign_light*(.7+.27*cos(q.x*327.));
	paint=mix(paint,midnight,stroke(seam,.017)*still);
	paint*=smoothstep(.0,.42,p.y)*(.86+aperture.z*.137);
	paint*=.94+.06*sin(t*5.1+floor(p.x*2.));
	paint=mix(paint,vec3(.003,.007,.009),smoothstep(2.149,2.31,p.y));
	paint+=vec3(.223,.323,.31)*stroke(2.34*aperture.x+edge-p.y,.012);
	ALBEDO=OUTPUT_IS_SRGB?pow(max(paint,vec3(0.)),vec3(.52)):paint;
}
