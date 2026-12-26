shader_type spatial;
// All draws use the same four field finishes. UV.x is the casting, UV.y
// encodes engraved divisions (+channel / -progress), not a texture atlas.
uniform sampler2D zinc : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bronze : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ebonite : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 hover=vec2(0.);
uniform vec2 selected=vec2(0.);
varying vec3 mm;

void vertex() {
	mm=VERTEX*1000.;
}

void fragment() {
	int part=int(UV.x+.5);
	vec2 grain=mm.xy+vec2(.43,.26)*mm.z;
	vec3 metal=texture(zinc,grain*.009).rgb;
	vec3 body=texture(ebonite,grain*.0068).rgb;
	vec3 c=body*.15;
	float rough=.59;
	float polish=.04;
	if (part==1 || part==9) { // rubbed nickel; concentric tool marks on the jog wheel
		c=metal*vec3(1.25,1.14,.93);
		rough=.36-.13*metal.r;
		polish=.53;
		if (part==9) {
			float r=length(mm.xy);
			float rose=sin(r*5.3)*.08+.7+.21*sin(2.*atan(mm.x,mm.y)+.63);
			c*=rose;
			rough+=.11*rose;
		}
	} else if (part==2) { // bakelite
		c=body*vec3(.81,.92,.91);
		rough=.30+.84*body.g;
	} else if (part==3) { // stove enamel, worn through at screws and rolled edges
		vec3 coat=texture(paint,grain*.004).rgb;
		float wall=max(abs(mm.x-246.)-50.,abs(mm.y-230.)-170.);
		float wear=smoothstep(-3.,4.,wall+12.*(metal.r-.38));
		float shadow=smoothstep(50.,60.,length(vec2(mm.x-246.,min(abs(mm.y-316.),abs(mm.y-193.)))));
		c=mix(coat*.57,metal*.54,.76*wear)*(.27+.73*shadow);
		c+=vec3(.23,.053,.006)*(1.-smoothstep(6.,18.,length(mm.xy-vec2(277.,391.))));
		rough=.38+.21*metal.b;
		polish=.18;
	} else if (part==4) {
		c=texture(bronze,grain*.0085).rgb*vec3(1.17,1.34,1.83);
		rough=.33+.22*body.b;
		polish=.51;
	} else if (part==5) { // rolled perforations, filtered down to one value at desk distance
		vec2 grid=mm.xy/vec2(2.6,2.24);
		float pixel=max(fwidth(grid.x),fwidth(grid.y));
		grid.x+=.5*mod(floor(grid.y),2.);
		vec2 hole=fract(grid)-.5;
		float edge=smoothstep(.20,.39,length(hole));
		float rim=edge*(1.-smoothstep(.35,.51,length(hole)));
		float punched=.034+.32*edge+rim*(.33-hole.y*.61);
		c=metal*mix(punched,.235,smoothstep(.23,.62,pixel));
		polish=.23;
	} else if (part==6) {
		vec2 lens=(mm.xy-vec2(277.,391.))/7.3;
		float r=length(lens);
		float facets=.86+.14*sin(22.*atan(lens.x,lens.y));
		float glow=(1.-smoothstep(.18,1.,r))*facets;
		float glass=1.-smoothstep(.07,.22,length(lens-vec2(-.28,.44)));
		EMISSION=vec3(1.5,.22,.014)*(.32+glow)+vec3(1.75,.93,.19)*pow(glow,3.)+glass*vec3(2.8,2.1,.72);
		c=vec3(.69,.033,.002);
		rough=.22;
	} else if (part==7 || part==8) {
		c=vec3(.94,.81,.62);
		float power=.45;
		if (abs(UV.y)>.9) {
			float at=abs(UV.y)-1.;
			bool channel=UV.y>0.;
			float hot=channel ? hover.x : hover.y;
			float marked=channel ? float(abs(selected.x-at)<.02) : float(at<selected.y+.012);
			c=vec3(.22,.19,.14);
			power=.24-.14*hot;
			EMISSION=vec3(2.6,.54,.035)*marked*(.77+hot)+vec3(.03,.89,.71)*hot*(1.-marked);
		}
		EMISSION+=vec3(.92,.74,.44)*power;
	} else if (part==10) { // inset light pipe around the shaft under the pointer
		float hot=mm.y>257. ? hover.x : hover.y;
		c=texture(bronze,grain*.0085).rgb*.86;
		EMISSION=vec3(.096,.98,.69)*hot;
		polish=.31;
		rough=.29;
	} else if (part==11) { // scuffed charcoal case under the pressed rim
		float edge=smoothstep(219.,229.,max(abs(mm.x)-91.,abs(mm.y-230.)));
		c=body*vec3(1.18,.97,.82)*(.61+.22*metal.r);
		c+=metal*.14*edge*smoothstep(.25,.45,metal.g);
		rough=.51+.18*body.g;
	}
	ALBEDO=c;
	METALLIC=polish;
	ROUGHNESS=rough;
}
