shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_always, shadows_disabled, specular_schlick_ggx;

uniform sampler2D room : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D bed : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D eddies : repeat_enable, filter_linear_mipmap;
uniform float course_m;
uniform float drop_m;
uniform float advance_m;
uniform float front_m;
uniform float channel_m;
uniform float bore_m;
uniform float volume;
uniform float turbulence;

varying vec3 cross_view;
varying float station;
varying float column;
varying float breaker;
varying float wash;

// Short uphill face and a long, aerated wake. s increases DOWN the
// stairs, so a positive advance carries both fronts and froth uphill.
float pulse(float s,float spacing,float face,float wake) {
	float d=mod(s+face,spacing)-face;
	return smoothstep(-face,0.,d)*(1.-smoothstep(0.,wake,d));
}

void vertex() {
	// The span origin changes by whole storeys. Use one continuous
	// station for the wave train, including across recycled geometry.
	station=UV.y-MODEL_MATRIX[3].y*course_m/drop_m;
	vec2 side=normalize(COLOR.gb*2.-1.);
	cross_view=mat3(MODELVIEW_MATRIX)*vec3(side.x,0.,side.y);
	float x=UV.x;
	float bend=abs(side.y);
	float outside=bend*smoothstep(.0,.73,x);
	float edge=smoothstep(.78,1.05,abs(x));
	float s=station+advance_m;
	// Only broad eddies displace geometry. Finer scales break the
	// reflection in the fragment stage instead of making spiky vertices.
	float boil=textureLod(eddies,vec2(x*.68,s*.33),3.5).r-.5;
	// Banks lag the centre. The outside of the switchback piles up;
	// its inside corner stays lower and is swept by the shorter waves.
	float skew=.15*sin(4.7*x+1.21*s)+.29*boil-.32*x*x-.13*outside;
	float lead=station-front_m+skew;
	float filled=smoothstep(-.31,.24,lead);
	float arriving=1.-smoothstep(.26,2.06,lead);
	float run=s+skew+.34*sin(.73*s+1.7*x);
	float surge=pulse(run,6.47,.55,2.51);
	float rebound=pulse(.83*s+.27*sin(5.2*x-.71*s)-.21*x,3.79,.42,1.31);
	float head=mix(surge*(.83+.13*sin(.37*s+2.6*x)),1.,arriving);
	float chop=.027*sin(6.19*s+4.*boil+3.3*x)+.098*boil;
	float rise=bore_m*head+.111*rebound*turbulence;
	rise+=turbulence*(chop+.112*outside-.037*bend*max(-x,0.));
	float wet=volume*filled*COLOR.a;
	// Let the highest crests roll off below the handwheels, without
	// chopping the top of the wave into a flat shelf.
	float level=channel_m+rise;
	float excess=max(level-.63,0.);
	column=wet*(min(level,.63)+.17*(1.-exp(-excess/.17)));
	// The shallow rim wraps the tread. Deeper water bridges submerged
	// nosings, instead of ballooning along each face of the staircase.
	float deep=smoothstep(.018,.19,column);
	VERTEX+=mix(NORMAL*(.016*wet),vec3(0.,UV2.y,UV2.x),deep);
	VERTEX.y+=column-.004*(1.-wet);
	breaker=max(head*(.78+.22*arriving),.49*rebound);
	wash=.16*COLOR.r*(1.-deep)+.38*outside+.31*edge+.16*rebound;
}

void fragment() {
	vec3 face=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if (dot(face,VIEW)<0.) { face=-face; }
	if (column<.002) { discard; }

	// Opaque depth includes rail posts and exposed steps. Using the ray
	// through the water keeps the tread legible at the toe, dark under a bore.
	float z=textureLod(bed,SCREEN_UV,0.).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc=vec3(SCREEN_UV,z)*2.-1.;
	#else
		vec3 ndc=vec3(SCREEN_UV*2.-1.,z);
	#endif
	vec4 hit=INV_PROJECTION_MATRIX*vec4(ndc,1.);
	float path=clamp((-hit.z/max(.00001,hit.w)+VERTEX.z)/max(.15,VIEW.z),0.,2.8);

	// Long entrained threads overtake the slower, cross-cutting ripples.
	// Break up the whitewater on the actual raised lip, not above it.
	vec2 flow=vec2(UV.x,station+advance_m);
	float curl=texture(eddies,vec2(UV.x*1.31,(station+.67*advance_m)*.52)).r-.5;
	flow.x+=.16*curl;
	float ripple=texture(eddies,flow*vec2(3.1,.82)).r-.5;
	float lace=texture(eddies,flow*vec2(5.74,2.1)+vec2(.17*ripple,.14*curl)).r;
	float bubbles=texture(eddies,flow*vec2(12.6,6.4)+.17*lace).r;
	float broken=turbulence*smoothstep(.34,.83,breaker+.54*curl+.34*ripple);
	float aeration=.07+.74*broken+wash+.24*(1.-smoothstep(.0,.085,path));
	float foam=turbulence*clamp(aeration*smoothstep(.33,.77,lace+.46*ripple+.29*curl+.29*(bubbles-.5)),0.,.94);
	vec3 across=normalize(cross_view);
	vec3 down=normalize(cross(mat3(VIEW_MATRIX)*vec3(0.,1.,0.),across));
	float chop=.21+.55*turbulence+.31*broken;
	vec3 slopes=across*(ripple+.41*curl)+down*(lace-.5+.28*(bubbles-.5));
	vec3 n=normalize(face+slopes*chop);
	if (dot(n,VIEW)<0.) { n=-n; }
	NORMAL=n;
	float fresnel=pow(1.-clamp(dot(n,VIEW),0.,1.),4.);
	vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
	float strip=exp(-73.*r.x*r.x)*smoothstep(.52,.97,r.y);
	float wall=exp(-91.*r.y*r.y)*smoothstep(.53,.95,abs(r.z));
	vec2 offset=(slopes.xy*chop+.23*n.xy)*vec2(.049,-.049)*smoothstep(.0,.46,path)/max(1.,-VERTEX.z);
	vec3 stone=textureLod(room,SCREEN_UV+offset,0.).rgb;
	vec3 transmission=exp(-vec3(3.7,1.94,1.61)*path);
	vec3 body=mix(vec3(.013,.083,.107)+vec3(.031,.081,.087)*broken,stone,transmission);
	vec3 reflection=vec3(.054,.124,.171)+vec3(.77,.88,.96)*(.94*strip+.41*wall);
	vec3 water=mix(body,reflection,.061+.79*fresnel)+vec3(.12,.17,.19)*strip;
	EMISSION=mix(water,vec3(.67,.80,.84)*(.67+.52*bubbles),foam);
	ALBEDO=vec3(.009,.035,.042)+vec3(.24)*foam;
	METALLIC=0.;
	ROUGHNESS=.084+.29*foam;
	SPECULAR=.33;
	ALPHA=smoothstep(.002,.043,column)*smoothstep(.0,.027,path);
}
