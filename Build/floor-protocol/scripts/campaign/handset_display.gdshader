shader_type spatial;
render_mode unshaded, fog_disabled;
// 0 sleep, 1 standby, 2 registration code, 3 charging, 4 work order, 5 call, 6 native home, 7 power bank.
uniform int mode = 0;
uniform sampler2D work_order : source_color, filter_linear, repeat_disable;
uniform float charge : hint_range(0.,1.) = .0;
uniform sampler2D courtyard : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D upstairs : source_color, filter_linear_mipmap, repeat_disable;
uniform int dark_floors = 0;
uniform int wireless = 0;
uniform int power_stage = 0;
uniform vec2 slip = vec2(0.);
uniform sampler2D receiver_mark : filter_linear, repeat_disable;
float line(vec2 p, vec2 size, float r) {
	vec2 d=abs(p)-size+r;
	return 1.-smoothstep(-.001,.001,length(max(d,vec2(.0)))+min(max(d.x,d.y),.0)-r);
}
// The locked screen, the bag inspector and the home screen use the same print.
// On the last day the umbrella is gone, but its reflection is still there.
vec3 print_ink(vec2 p) {
	vec3 art=texture(courtyard,p).rgb;
	if(dark_floors>0) {
		vec3 night=texture(upstairs,p).rgb;
		// Select the unlit strip of stair windows between the concrete landings.
		float ledge=dark_floors==1 ? .654 : (dark_floors==2 ? .570 : .488);
		float jamb=1.-smoothstep(.058,.078,abs(p.x-.232));
		float stairs=smoothstep(ledge-.004,ledge+.004,p.y)*(1.-smoothstep(.721,.735,p.y));
		art=mix(art,night,dark_floors>=4 ? 1. : jamb*stairs);
	}
	if(OUTPUT_IS_SRGB) art*=art;
	return art;
}
vec3 signal_mark(vec2 p,vec3 white) {
	// Draw at lock-screen scale. A local router alone is not internet access.
	vec2 v=vec2(p.x-.151,(p.y-.071)*1.632);
	if(wireless==2 || wireless==1) {
		float r=length(v);
		float arcs=1.-smoothstep(.006,.011,min(abs(r-.058),abs(r-.033)));
		float fan=1.-smoothstep(-.006,.003,v.y+abs(v.x)*.87);
		float dot_ink=1.-smoothstep(.008,.015,r);
		vec3 ink=white*max(arcs*fan,dot_ink);
		if(wireless==1) {
			vec2 alert=v-vec2(.071,-.019);
			ink+=vec3(1.,.56,.106)*(line(alert+vec2(.0,.014),vec2(.009,.021),.007)+line(alert-vec2(.0,.019),vec2(.009),.008));
		}
		return ink;
	}
	float bars=0.;
	for(int i=0;i<4;i++) {
		float n=float(i);
		float h=.011+n*.009;
		bars+=line(v-vec2((n-1.5)*.031,.01-h),vec2(.010,h),.006);
	}
	if(wireless==3) return white*bars;
	vec2 cut=mat2(vec2(.8,.6),vec2(-.6,.8))*(v+vec2(.0,.024));
	return white*(.15*bars+line(cut,vec2(.076,.008),.007));
}
vec3 battery_mark(vec2 p,vec3 white) {
	vec2 cell=(p-vec2(.839,.055))*vec2(1.,1.632);
	float edge=line(cell,vec2(.068,.035),.012)-line(cell,vec2(.058,.025),.005);
	float pin=line(cell-vec2(.079,0.),vec2(.005,.015),.005);
	vec3 fill=power_stage==2 ? vec3(.40,.78,1.) : (power_stage==1 ? vec3(1.,.66,.03) : (charge<=.2 ? vec3(1.,.085,.067) : white));
	return white*(edge+pin)+fill*line(cell,vec2(.051,.019),.004)*step(cell.x,.102*max(charge,.11)-.051);
}
// This is the lock screen's one-line widget in the first person's hand.
// The native panel, QR code and the phone seen by other players never use it.
vec3 field_note(vec3 wallpaper,vec2 p) {
	vec2 u=(p-vec2(.5,.37))*vec2(1.,1.632);
	float plate=line(u,vec2(.451,.112),.069);
	if(plate==0.) return wallpaper;
	vec2 q=u+vec2(.319,0.);
	float aa=clamp(fwidth(p.x),.003,.027);
	vec3 mint=vec3(.309,.803,.623);
	vec3 accent=mint;
	float ink;
	if(slip.x<1.5) {
		float a=cos(slip.y);
		float b=sin(slip.y);
		vec2 r=vec2(a*q.x+b*q.y,-b*q.x+a*q.y);
		float arrow=max(abs(r.x)*1.91-r.y-.094,r.y-.031-abs(r.x)*.56);
		ink=1.-smoothstep(-aa,aa,arrow);
	} else if(slip.x<2.5) {
		float glyph=texture(receiver_mark,clamp(q*7.+.5,vec2(0.),vec2(1.))).a;
		ink=(1.-glyph)*(1.-smoothstep(.081-aa,.081+aa,length(q)));
	} else if(slip.x<3.5) {
		accent=vec3(.985,.576,.224);
		float edge=abs(abs(q.x+.21*q.y)-.032);
		float bar=abs(abs(q.y)-.027);
		ink=(1.-smoothstep(.008,.008+aa,min(edge,bar)))*line(q,vec2(.069),.011);
	} else {
		accent=vec3(.459,.791,.973);
		float fold=abs(q.y+.56*abs(q.x)-.012);
		ink=smoothstep(.005,.005+aa,fold)*line(q,vec2(.079,.053),.013);
	}
	vec3 well=mix(vec3(.004,.009,.014),accent,.069*(1.-p.x));
	return mix(wallpaper,mix(well,accent,ink),plate*.97);
}

void fragment() {
	vec2 p=UV;
	vec2 ratio=vec2(1.,1.632);
	if(line((p-.5)*ratio,.5*ratio,.085)<.5) { discard; }
	vec3 c=vec3(.003,.005,.009);
	vec3 white=vec3(.85,.87,.91);
	if(mode==1 || mode==5 || mode==6) c=print_ink(p);
	if(mode==6) {
		c*=.20+.46*smoothstep(.64,.95,p.y);
		c+=vec3(.004,.004,.009);
	}
	if(mode==5) c=c*.46 + vec3(.014,.017,.023);
	if(mode==4){
		c=texture(work_order,p).rgb;
		if(OUTPUT_IS_SRGB) c*=c;
	}
	if(mode==3 || mode==7){
		vec2 d=(p-.5)*ratio;
		float band=1.-smoothstep(.016,.021,abs(length(d)-.326));
		float a=atan(d.x,-d.y)/6.283185;
		vec3 mint=vec3(.24,.886,.625);
		c+=mix(vec3(.028,.046,.057),mint,step(fract(a+1.),charge))*band;
		if(mode==7) {
			// The pad has a numeric readout, the pocket charger a pulsing bolt.
			vec2 q=d*sign(-d.y);
			float x=q.x+.35*q.y;
			float edge=max(max(x-.025,-.109-q.y*.48-x),-q.y-.182);
			c+=mint*(1.-smoothstep(-.007,.006,edge))*(.84+.16*sin(TIME*4.));
			c+=mint*.049*(1.-smoothstep(.1,.44,length(d)));
		}
	}
	if(mode!=0 && mode!=6){
		c+=white*line((p-vec2(.5,.971))*ratio,vec2(.134,.008),.007);
	}
	if(mode==1) {
		if(slip.x>.5) c=field_note(c,p);
		c+=signal_mark(p,white)+battery_mark(p,white);
	}
	// A moving reflection on black glass, separate from the emissive pixels.
	float sweep=p.x*.77+p.y*.67 + VIEW.x*.36 - VIEW.y*.4;
	float glare=smoothstep(.2,.48,sweep)*(1.-smoothstep(.48,.49,sweep));
	c+=vec3(.74,.82,1.)*((mode==6 ? .009 : .036)*glare + .096*pow(1.-abs(VIEW.z),3.));
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(c) : c;
}
