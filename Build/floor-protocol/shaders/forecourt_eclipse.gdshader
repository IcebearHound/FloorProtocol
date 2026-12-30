shader_type spatial;
render_mode unshaded, blend_mix, fog_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, cull_disabled;

// The road and its upside-down echo occupy opposite sides of a dry physics
// plane. Refract only submerged geometry using the existing opaque pass.
// A separate optical camera down on the street sees none of this layer.
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D opaque : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D concrete : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D ash : repeat_enable, filter_linear_mipmap;
uniform vec3 bay;
uniform vec3 surge; // event seconds, pressure, lamp
uniform vec4 wave;  // time since footfall, leading edge, return, second return
uniform float presence;
uniform vec4 head_0;
uniform vec4 head_1;
uniform vec4 head_2;
uniform vec3 prints[6];
varying vec3 from_bay;

void vertex() {
	from_bay=CAMERA_POSITION_WORLD-bay;
	POSITION=abs(from_bay.y)<8.?vec4(VERTEX.xy,1.,1.):vec4(2.,2.,1.,1.);
}

float band(float r,float reach,float width) {
	if (reach<0.) { return 0.; }
	float error=(r-reach)/(width+reach*.021);
	return 1./(1.+error*error);
}

// Project each pair of lamps into the puddle. A broken, elongated return
// follows the car's yaw and the viewer rather than scrolling across the HUD.
vec2 reflection(vec2 p, vec4 car, float blur) {
	vec2 d=car.zw;
	vec2 local=p-car.xy;
	float along=dot(local,d);
	float side=abs(dot(local,vec2(-d.y,d.x)));
	vec2 gap=vec2(abs(side-.46),abs(abs(along)-2.12));
	gap*=vec2(3.6,1.2)/blur;
	float beam=dot(d,d)/(1.+dot(gap,gap)*3.);
	float facing=smoothstep(-.65,1.29,along);
	return vec2(facing,1.-facing)*beam;
}

// Beyond the final resolvable body the road keeps folding up into the
// soot. Resolve only paired filaments, then merge them into the cloud.
float vanishing_lights(vec3 dir,float fog) {
	float height=abs(dir.y)-.33+.016*(fog-.5);
	if (wave.x<8.24 || wave.x>9.42 || height<0. || height>.31) { return 0.; }
	float f=height/.31;
	float rows=14.*f/(1.-.71*f);
	float row=floor(rows);
	float age=wave.x-8.3-row*.021;
	float spark=smoothstep(-.06,.086,age)*(1.-smoothstep(.14,.46,age));
	float arc=atan(dir.z,dir.x)/6.2831853;
	float lamps=arc*(200.+row*8.)+row*.381966;
	float pair=abs(fract(lamps)-.5)-.067;
	float gap=fract(rows)-.5;
	float filament=1./(1.+pair*pair*386.+gap*gap*117.);
	float bloom=1./(1.+pair*pair*34.+gap*gap*24.);
	float ink=(filament+.33*bloom)*spark*(1.-smoothstep(.11,.8,f));
	return ink*presence*(.52+fog);
}

// Folded banks of soot, wrapped around the horizon without a UV seam.
vec3 cloud(vec3 dir,float t,float pressure) {
	float s=abs(dir.y);
	vec2 point=dir.xz/(.28+s)*.22;
	vec2 drift=vec2(.012,-.016)*t;
	float fog=textureLod(ash,point+drift,1.).r;
	float fold=textureLod(ash,point*2.18-drift+fog*.214,1.).r;
	float cinder=textureLod(ash,point*4.9+fold*.43+drift,1.6).r;
	float shadow=smoothstep(.2,.788,fog*.5+fold*.39+cinder*.27);
	float gap=abs(s-.052*fold);
	float line=1./(1.+gap*gap*260.);
	vec3 dusk=mix(vec3(.011,.019,.033),vec3(.159,.246,.284),shadow);
	vec3 ember=mix(vec3(.16,.119,.071),vec3(.61,.227,.083),pressure);
	dusk+=line*ember*(.21+.85*fold);
	dusk+=vec3(1.,.687,.354)*vanishing_lights(dir,fold);
	dusk*=.48+.52*(1.-s);
	return dusk;
}

void fragment() {
	float d=textureLod(depth,SCREEN_UV,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc=vec3(SCREEN_UV,d)*2.-1.;
	#else
		vec3 ndc=vec3(SCREEN_UV*2.-1.,d);
	#endif
	vec4 eye=INV_PROJECTION_MATRIX*vec4(ndc,1.);
	vec3 rel=mat3(INV_VIEW_MATRIX)*(eye.xyz/max(eye.w,.00001));
	float dist=length(rel);
	vec3 dir=rel/max(dist,.0001);
	vec3 there=from_bay+rel;
	float t=surge.x;
	vec3 sky=cloud(dir,t,surge.y);
	bool ground=dir.y<-.0001 && (there.y<.012 || d<=.000001);
	bool geometry=d>.000001 && dist<445.;
	vec3 paint=sky;
	if (ground) {
		float range=from_bay.y/max(.001,-dir.y);
		vec2 p=from_bay.xz+dir.xz*range;
		float r=length(p);
		float arclen=min(1.,r*.0038);
		float grazing=1.-clamp(-dir.y,0.,1.);
		float lod=clamp(range*.19,0.,4.);
		vec2 grit=textureLod(concrete,p*.37,lod).rg;
		if (!OUTPUT_IS_SRGB) { grit=sqrt(max(grit,vec2(.0))); }
		float film=textureLod(ash,p*.063+vec2(t*.014,0.),lod).r;
		float edge=r+.25*(film-.5)+.097*(grit.g-.3);
		float bow=band(edge,wave.y,.21);
		float trail=band(edge,wave.z,.14)+.62*band(edge,wave.w,.23);
		float dent=bow+.61*trail;
		// A single, unhurried drip before the first approach. Behind
		// the moving crest the second ring breaks into capillary waves.
		float pulse=mod(t*.84,2.76);
		float drip=band(edge,pulse,.031)*(1.-smoothstep(.71,2.7,pulse));
		if (range<16.) {
			for (int i=0; i<6; i++) {
				float age=t-prints[i].z;
				if (age>=0. && age<1.28) {
					float foot_dist=length(p-prints[i].xy);
					float ring=band(foot_dist,age*1.4,.033)+.52*band(foot_dist,age*1.4-.19,.024);
					drip+=ring*(1.-smoothstep(.0,1.28,age));
				}
			}
		}
		float drag=sin(edge*10.-10.*wave.x)*band(edge,wave.y-1.63,1.36);
		vec2 slope=vec2(sin(p.x*13.+p.y*8.-t*1.62),cos(p.y*12.+t+p.x*2.3));
		vec2 broken=(grit-.36)*.45+slope*.064+(p/max(r,.02))*(dent+drag*.39);
		vec2 offset=broken*vec2(.014,.038)/(1.+range*.063);
		vec2 uv=clamp(SCREEN_UV+offset,vec2(.001),vec2(.999));
		vec3 reflected=sky;
		if (geometry) {
			reflected=textureLod(opaque,uv,0.).rgb;
			if (!OUTPUT_IS_SRGB) { reflected=sqrt(max(reflected,vec3(0.))); }
		}
		vec2 in_pane=p+dir.xz*3.22/max(-dir.y,.015)+broken;
		float blur=.93+.83*grazing+abs(broken.x)*1.63;
		vec2 lamps=reflection(in_pane,head_0,blur)+reflection(in_pane,head_1,blur)+reflection(in_pane,head_2,blur);
		float sheen=clamp(film*.64+grazing*.58,.19,.94);
		vec3 light=vec3(1.,.684,.341)*lamps.x*(1.+.76*surge.z)+vec3(.82,.083,.013)*lamps.y;
		vec3 water=mix(vec3(.009,.016,.021),reflected*vec3(.64,.78,.87),sheen);
		water+=light*(.38+.93*sheen)*(.58+grit.r);
		water+=vec3(.19,.37,.431)*(dent*.83+drip*.68+drag*.12)*(.54+film);
		water+=vec3(1.,.557,.21)*band(edge,wave.y,.042)*(.23+.56*grit.r);
		water+=vec3(.12,.203,.22)*(.26*film+.07*grit.r)*grazing;
		paint=mix(water,sky,.58*smoothstep(.38,1.,arclen));
	} else if (geometry) {
		vec3 car=textureLod(opaque,SCREEN_UV,0.).rgb;
		if (!OUTPUT_IS_SRGB) { car=sqrt(max(car,vec3(.0))); }
		float mist=.1+.58*smoothstep(12.,378.,dist);
		float glow=max(max(car.r,car.g),car.b);
		float rim=band(length(there.xz),wave.y,.62);
		vec3 steel=car*vec3(.82,.88,.932)+car*car*.101;
		steel+=vec3(.097,.162,.181)*rim*(.4+glow);
		paint=mix(steel,sky,mist*(1.-.8*smoothstep(.39,.93,glow)));
	}
	// The black banks move in by distance to the edge of the walkable
	// lake, not time. The same skyline follows anyone who strays from 03.
	float edge=smoothstep(18.,29.6,max(abs(from_bay.x),abs(from_bay.z)));
	float away=smoothstep(-.4,.6,dot(dir.xz,from_bay.xz/max(.001,length(from_bay.xz))));
	paint*=1.-.93*edge*away;
	vec2 lens=SCREEN_UV-.5;
	paint*=1.-.4*dot(lens,lens);
	ALBEDO=OUTPUT_IS_SRGB?paint:paint*paint;
	ALPHA=1.;
}
