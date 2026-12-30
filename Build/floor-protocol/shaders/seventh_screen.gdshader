shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D puppet : filter_linear_mipmap,repeat_disable;
uniform sampler2D hand : source_color,filter_linear_mipmap,repeat_disable;
uniform float pull = 0.;
uniform float shadow_x = 0.;
uniform float mark = 1.;
uniform float bow = 0.;
uniform float seconds = 0.;
uniform float match_light = 0.;
uniform bool locked = false;
uniform float freed = 0.;
uniform bool preview = false;

void vertex() {
	if (!preview) {
		// The silk gives in under the fingers, but stays sewn to the rail.
		vec2 p = UV-.5;
		float seam = 1.-smoothstep(.326,.494,max(abs(p.x),abs(p.y)));
		float finger = length(vec2((abs(p.x)-.315)*2.,p.y+.14));
		float fold = .021*sin(p.x*44.+seconds*2.65+p.y*5.);
		VERTEX.z += seam*pull*(1.-freed)*(.041+.166*exp(-14.*finger*finger)+fold);
	}
}

float ink(vec2 p) {
	return texture(puppet,p).a;
}
float hash(vec2 p) {
	return fract(52.982 * fract(dot(p,vec2(.0671,.00584))));
}
vec3 paper(vec2 uv) {
	vec2 at=uv-.5;
	float glow=1.-.84*dot(at,at*vec2(2.45,1.11));
	float fibre=hash(floor(uv*vec2(1933.,1204.)))*.083;
	float light=.025*sin(seconds*3.26)+.013*sin(seconds*9.3);
	vec3 wash=mix(vec3(.562,.149,.063),vec3(1.08,.883,.513),glow+light-fibre);
	// Distant ridges recede behind the screen, under a full paper moon.
	float moon=length((uv-vec2(.71,.31))*vec2(1.96,1.));
	wash+=vec3(.18,.144,.12)*(1.-smoothstep(.142,.146,moon));
	float bank=.642+.083*sin(uv.x*8.+.72)+.048*sin(uv.x*25.)+.012*sin(uv.x*97.)+.005*sin(uv.x*218.);
	wash*=1.-.12*smoothstep(bank,bank+.011,uv.y);
	wash*=1.-.19*smoothstep(.84+.083*sin(uv.x*13.)+.024*cos(uv.x*36.)+.015*sin(uv.x*136.),.895+.083*sin(uv.x*13.)+.024*cos(uv.x*36.)+.015*sin(uv.x*136.),uv.y);
	wash*=.98+.012*sin(uv.x*2240.)+.008*sin(uv.y*2048.);
	return wash;
}

// A strip of dyed hide starts at each nail. Bowing pulls the lines taut;
// on the cut the loose ends spring back to the hands, not the other way.
float line_ink(vec2 p,vec2 root,vec2 end,float slack) {
	vec2 span=end-root;
	float u=clamp(dot(p-root,span)/max(.001,dot(span,span)),0.,1.);
	vec2 at=root+span*u;
	at.y+=slack*u*(1.-u);
	float d=length(p-at);
	float edge=clamp(fwidth(d),.001,.015);
	return 1.-smoothstep(.004,.009+edge,d);
}

vec2 cuffs(float side,float raise) {
	float sway=.022*sin(seconds*1.74+side*1.73);
	return vec2(side*(.929-.146*raise)+sway+shadow_x*.055,-.67+.632*raise+sway);
}
float flex(float side) {
	return sin(seconds*3.13+side*.62)*.032;
}
vec3 puppeteers(vec3 sheet,vec2 uv) {
	float side = uv.x<.5 ? -1. : 1.;
	float raise=pull*(1.-smoothstep(.0,.8,freed));
	// Coordinates are in screen heights, with the centreline at x=0.
	vec2 point=vec2((uv.x-.5)*2.,uv.y);
	vec2 p=(point-cuffs(side,raise))/vec2(.57*side,.72)+vec2(.5,0.);
	p.x+=flex(side)*smoothstep(.34,.96,p.y);
	vec4 dye=texture(hand,p);
	float border=step(.0,p.x)*step(p.x,1.)*step(.0,p.y)*step(p.y,1.);
	vec3 leather=mix(vec3(.049,.014,.022),dye.rgb,.73);
	// A string can cross the centreline as the actor steps sideways.
	float drawn=smoothstep(.06,.77,raise);
	float thread=0.;
	for (int i=0;i<2;i++) {
		float s=float(i)*2.-1.;
		vec2 palm=cuffs(s,raise);
		vec2 size=vec2(.57*s,.72);
		vec2 first=palm+size*vec2(-.35-flex(s)*.54,.677);
		vec2 last=palm+size*vec2(-flex(s),.927);
		vec2 wrist=vec2(shadow_x/2.52+s*.065,.393+.062*bow);
		vec2 elbow=vec2(shadow_x/2.52+s*.043,.485+.035*bow);
		float slack=.24*(1.-raise)+.057*sin(seconds*4.1+s);
		thread=max(thread,line_ink(point,first,mix(first,wrist,drawn),slack));
		thread=max(thread,line_ink(point,last,mix(last,elbow,drawn),slack*.72));
	}
	sheet=mix(sheet,vec3(.52,.021,.009),thread*drawn);
	return mix(sheet,leather,border*dye.a*.967);
}

void fragment(){
	vec3 lit=paper(UV);
	// The knot is fastened below the middle of the silk. Its cut opens
	// both ways from there, through the actual aperture, not a black decal.
	if (!preview && freed>.0) {
		float split=.5+.014*sin(UV.y*31.)+.0047*sin(UV.y*173.);
		float tear=abs(UV.x-split)+.38*abs(UV.y-.627);
		float rip=tear-.735*freed+.016*hash(floor(UV*vec2(19.,986.)));
		if (rip<0.) { discard; }
		lit+=vec3(.55,.19,.06)*(1.-smoothstep(.0,.035,rip));
	}
	if (pull>.001) { lit=puppeteers(lit,UV); }
	vec2 pos=vec2((UV.x-.5)*5.04,UV.y);
	// Gold stencil stays put while the resident walks sideways.
	vec2 gold=vec2((pos.x-mark)/1.67+.5,(pos.y-.016)*1.033);
	if (!preview && !locked) {
		vec2 d=vec2(.019,.0125);
		float mask=ink(gold);
		float edge=max(max(ink(gold+vec2(d.x,0.)),ink(gold-vec2(d.x,0.))),max(ink(gold+vec2(0.,d.y)),ink(gold-vec2(0.,d.y))));
		lit=mix(lit,vec3(.732,.322,.029),mask*.37);
		lit=mix(lit,vec3(.87,.403,.014),edge*(1.-mask));
		float bevel=max(ink(gold+vec2(d.x*.53,0.)),ink(gold-vec2(d.x*.53,0.)));
		lit+=vec3(.61,.52,.094)*(bevel-mask)*(.8+.4*match_light);
	}
	vec2 body=vec2((pos.x-shadow_x)/1.67+.5,(pos.y-.016)*1.033);
	if (preview) { body=vec2((UV.x-.5-shadow_x/5.04)*1.34+.5,UV.y); }
	// Hinge the upper body about the waist; the feet never leave the rail.
	float angle=-bow*.68*(1.-smoothstep(.44,.59,body.y));
	vec2 arm=(body-vec2(.51,.51))*vec2(.667,1.);
	arm=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*arm;
	body=arm/vec2(.667,1.)+vec2(.51,.51);
	vec4 cut=texture(puppet,body);
	vec3 leather=mix(vec3(.064,.027,.035),cut.rgb,vec3(.69,.57,.43));
	if (!preview) {
		lit*=1.-.28*ink(body-vec2(.016,.004))*(1.-freed);
	}
	lit=mix(lit,leather,.97*cut.a*(1.-freed));
	lit*=mix(vec3(1.),vec3(.28,.24,.32),freed);
	ALBEDO=OUTPUT_IS_SRGB ? lit : pow(max(lit,vec3(0.)),vec3(2.2));
}
