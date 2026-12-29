shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;

uniform vec3 course; // most recent slot, footprint lifetime in the shot, time
varying vec2 sole;
varying vec3 print_data;

void vertex() {
	vec4 imprint=INSTANCE_CUSTOM;
	sole=VERTEX.xz;
	sole.x*=imprint.x*2.-1.;
	float steps=mod(course.x-float(INSTANCE_ID)+9.,9.);
	print_data=vec3(imprint.y,course.z-imprint.z,imprint.w*(1.-steps*.078)*course.y);
}

float noise(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.1337,.1644,.1733));
	v+=dot(v,v.yzx+31.32);
	return fract((v.x+v.y)*v.z);
}

float ellipse(vec2 p, vec2 radius) {
	return (length(p/radius)-1.)*min(radius.x,radius.y);
}

void fragment() {
	vec2 p=sole;
	float seed=print_data.x;
	float aa=clamp(fwidth(p.y)*.63+fwidth(p.x)*.26,.00068,.018);
	float grit=noise(floor(p*319.)+seed*23.);
	float fresh=1.-smoothstep(.11,2.81,print_data.y);
	// The inside arches of left and right feet face one another. Pressure
	// loads the outside of the heel first, then rolls towards the big toe.
	float toe=ellipse(p+vec2(.003,.059),vec2(.056,.086));
	float ball=ellipse(p-vec2(.014,.006),vec2(.037,.054));
	float heel=ellipse(p-vec2(.007,.087),vec2(.044,.052));
	float distance_to_edge=min(min(toe,ball),heel)+(.0027+.0021*fresh)*(grit-.5);
	float edge=1.-smoothstep(-aa,aa,distance_to_edge);
	float inside=abs(p.x-.009);
	float rows=abs(fract((p.y-.33*inside)*57.+.09)-.5);
	float detail=1.-smoothstep(.0016,.0052,aa);
	float lug=1.-smoothstep(.27,.421,rows);
	float channel=1.-smoothstep(.002,.004,abs(inside-.028));
	float tread=mix(.54,lug*(1.-channel*.74),detail);
	float rim=1.-smoothstep(.001,.0037+aa,abs(distance_to_edge+.004));
	float pressure=clamp(.51+.38*grit+.23*fresh+.21*p.x/.05,0.,1.);
	float ink=edge*max(rim*.67,.18+.82*tread)*pressure;
	float bleed=1.-smoothstep(.001,.007+fresh*.004+aa,distance_to_edge);
	// Broken squeeze-out on the outside edge, never a solid floating sole.
	vec2 spatter=p-vec2(.065,-.061+.023*seed);
	float beads=1.-smoothstep(.001,.0044+aa,length(spatter));
	beads+=1.-smoothstep(.001,.0032+aa,length(spatter-vec2(-.004,.021)));
	float film=max(.16*bleed,ink)+.57*beads;
	float grazing=1.-clamp(dot(NORMAL,VIEW),0.,1.);
	float shine=(beads+rim*edge)*(.16+.29*fresh)+.33*grazing*grazing;
	vec3 wet=mix(vec3(.052,.043,.037),vec3(.068,.106,.119),fresh);
	wet+=vec3(.58,.715,.737)*shine*(.43+grit);
	ALBEDO=OUTPUT_IS_SRGB?wet:wet*wet;
	ALPHA=clamp(film*print_data.z*smoothstep(-.11,.065,print_data.y+.34*p.y),0.,.88);
}
