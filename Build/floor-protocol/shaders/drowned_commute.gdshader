shader_type spatial;
render_mode unshaded, cull_back;
#include "res://shaders/condensed_glass.gdshaderinc"
uniform sampler2D oxidation : source_color, repeat_enable, filter_linear_mipmap;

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
	// The two .69 m sliding leaves have their own narrower windows.
	// Fixed panels stay put when they slide. The four physical seals use
	// this same travel distance, so they never shear across a passenger.
	float gap=abs(p.x-aperture.y);
	float seam=gap-open*.476;
	float still=smoothstep(.61,.97,watching);
	float hole=(1.-smoothstep(-.003,.003,seam))*still;
	float from_door=abs(mod(q.x+3.5,7.)-3.5);
	float leaf=1.-smoothstep(.681,.692,from_door-open*.476);
	q.x+=sign(aperture.y-p.x)*open*.476*leaf;
	float fixed_cell=mod(from_door-.69,1.405)-.7025;
	float cell=mix(fixed_cell,from_door-open*.476-.345,leaf);
	float half_panel=mix(.7025,.345,leaf);
	vec2 glass=vec2(cell,p.y-1.417);
	vec2 pane_size=vec2(half_panel-.099,.495);
	float seal=enamel(glass,pane_size+vec2(.042),.094);
	float window=enamel(glass,pane_size,.066);
	float side=abs(cell);
	float joint=stroke(side-half_panel,.009);
	float step_lip=stroke(side-half_panel+.012,.003);
	float border=stroke(p.y-1.98,.007);
	float trim=stroke(p.y-.74,.009);
	float roof=smoothstep(2.018,2.179,p.y);
	float age=texture(oxidation,q*vec2(.487,.625)).g;
	if (!OUTPUT_IS_SRGB) { age=sqrt(max(age,.0)); }
	float light=.68+.17*cos(p.x*1.93+travel*.31)+.15*clamp(age*1.57,0.,1.);
	vec3 midnight=vec3(.008,.014,.016);
	vec3 paint=mix(vec3(.011,.057,.06),vec3(.31,.285,.204),smoothstep(.71,.72,q.y));
	paint=mix(paint,vec3(.34,.077,.024),stroke(q.y-.63,.036));
	paint+=vec3(.33,.205,.081)*stroke(q.y-.568,.008);
	paint=mix(paint,vec3(.063,.09,.083),roof*.91);
	paint*=light*(.72+.433*age);
	paint*=1.-.29*smoothstep(.42,.78,1.-age)*(1.-smoothstep(.29,.89,p.y));
	// Corrugated lower kick plates, their bevels and flat steel screws.
	float kick=smoothstep(.247,.28,p.y)*(1.-smoothstep(.455,.481,p.y));
	float flute=fract((p.y-.253)*14.);
	paint*=1.-.45*kick*stroke(flute-.391,.17);
	paint+=vec3(.069,.072,.057)*kick*stroke(flute-.672,.051);
	paint=mix(paint,midnight,joint);
	paint+=vec3(.072,.085,.074)*(border+trim+step_lip);
	paint=mix(paint,midnight,seal);
	float edging=enamel(glass,pane_size+vec2(.028),.082)-enamel(glass,pane_size+vec2(.017),.073);
	paint+=vec3(.179,.142,.091)*max(.0,edging)*(.68-.59*glass.y);
	float rivets=oval(vec2(mod(q.x,.175)-.0875,p.y-.512),vec2(.008,.008));
	paint*=1.-rivets*.73;
	if(window>.0 || hole>0.) {
		vec4 dew=condensate(q,t);
		float flow=(1.-hole)*(dew.w+.41*(dew.x-.4));
		// The leaves slide to the sides, but the people behind the
		// opening must not split in half and travel with them.
		vec2 along=p-vec2(travel,jitter)+vec2(.006*flow,.002*(dew.x-.42)*(1.-hole));
		vec2 far_wall=along+slant*1.72;
		float light_box=enamel(vec2(mod(far_wall.x,1.4)-.7,far_wall.y-1.44),vec2(.602,.64),.04);
		vec3 car=mix(vec3(.018,.067,.068),vec3(.381,.211,.092),.52+.21*sin(t*1.13+floor(q.x)*.424));
		car*=.55+light_box*.49;
		float strip_y=along.y+slant.y*.46-1.934;
		float tube=stroke(strip_y,.017)*(1.-stroke(mod(along.x+slant.x*.46,1.952)-.976,.067));
		car+=vec3(.67,.573,.382)*tube+vec3(.129,.096,.071)/(1.+strip_y*strip_y*54.);
		car=press(along+.69*slant,.92,.84,t,car,watching,0.);
		car=press(along+.27*slant,1.0,.59,t+.77,car,watching,0.);
		float bar=mod(along.x+slant.x*.136,.85)-.425;
		car=mix(car,vec3(.17,.15,.087),stroke(bar,.017));
		car+=vec3(.38,.26,.12)*stroke(bar-.011,.002);
		car=press(along+.082*slant,1.034,.16,t+.328,car,watching,1.);
		// Film and reflected lamps cling to the sliding glass; there
		// is clean air between the open leaves. No full-frame noise.
		float rim=1.-smoothstep(.0,.099,min(pane_size.x-side,pane_size.y-abs(glass.y)));
		float wipe=1.-smoothstep(.039,.33,length((glass+vec2(.054,.076))*vec2(1.57,.81)));
		float haze=clamp((.14+.34*dew.x+.31*rim)*(1.-wipe*.59),.0,.73);
		float grazing=1.-inversesqrt(1.+dot(slant,slant));
		float rail=p.y+slant.y*.69+.004*flow;
		float glow=1.-smoothstep(.008,.04,abs(rail-1.871));
		vec3 reflection=vec3(.037,.069,.079)+vec3(.13,.167,.155)*(grazing+dew.z);
		reflection+=vec3(.159,.137,.112)*glow;
		vec3 chilled=mix(car,reflection,haze+grazing*.21);
		chilled*=1.-dew.y*.19;
		chilled+=vec3(.21,.291,.286)*dew.z;
		chilled=mix(chilled,midnight,stroke(p.y-1.741,.009));
		car=mix(chilled,car,hole);
		paint=mix(paint,car,max(hole,window));
	}
	float dot_x=mod(q.x+.15,3.5)-1.75;
	float sign_light=enamel(vec2(dot_x,q.y-2.061),vec2(.23,.043),.018);
	paint+=vec3(.985,.32,.056)*sign_light*(.64+.24*cos(q.x*314.));
	paint=mix(paint,midnight,stroke(seam,.017)*still);
	paint*=smoothstep(.0,.42,p.y)*(.86+aperture.z*.137);
	paint*=.94+.06*sin(t*5.1+floor(p.x*2.));
	paint=mix(paint,vec3(.003,.007,.009),smoothstep(2.149,2.31,p.y));
	paint+=vec3(.223,.323,.31)*stroke(2.34*aperture.x+edge-p.y,.012);
	ALBEDO=OUTPUT_IS_SRGB?pow(max(paint,vec3(0.)),vec3(.52)):paint;
}
