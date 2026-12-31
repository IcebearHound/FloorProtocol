shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;

// A thin, patchy second skin above the real street-weather material and
// under the paint. Reproject only the surveyed battens, not a screen grab.
uniform sampler2D grit : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D oil : repeat_enable, filter_linear_mipmap;
uniform vec2 islands;
// Dairy, loaded saloon, shared 02 east lane and southern filler.
uniform vec4 stops_x;
uniform vec4 stops_z;
varying vec3 slab;

void vertex() {
	slab=VERTEX;
}

void fragment() {
	vec2 p=slab.xz;
	vec2 run=abs(p);
	vec2 grain=texture(grit,p*.56).rg;
	vec2 stain=texture(oil,p*.103+grain*.028).rb;
	float tooth=grain.r+stain.g*.52;
	float retreat=1.-smoothstep(10.6,13.14,max(run.x*.91,run.y));
	float catchpit=1.-smoothstep(.09,.82,abs(run.y-10.94)+max(0.,abs(run.x-6.77)-1.99));
	float drip=1.-smoothstep(.035,1.62,abs(max(run.x-10.83,run.y-8.36))+.59*(tooth-.7));
	// The island axes are NOT symmetric about the centre of the roof.
	// Follow the stops, keeping the trolley aisle west of 02 untracked.
	bool first=p.x<0.;
	float across=p.x-(first ? islands.x : islands.y);
	bool near_pump=first ? across<0. : p.y<-.5;
	vec2 west=near_pump ? vec2(stops_x.x,stops_z.x) : vec2(stops_x.y,stops_z.y);
	vec2 east=near_pump ? vec2(stops_x.z,stops_z.z) : vec2(stops_x.w,stops_z.w);
	vec2 tyre=p-(first ? west : east);
	float track=abs(abs(tyre.x)-.69);
	float wipe=(1.-smoothstep(.031,.21,track+.094*(grain.g-.43)))*(1.-smoothstep(1.62,2.24,abs(tyre.y)));
	float pumps=smoothstep(-10.84,-9.61,p.y);
	float approach=1.-smoothstep(.031,.21,abs(abs(abs(run.x-6.99)-3.)-.72)+.094*(grain.g-.43));
	wipe=mix(approach,wipe,pumps);
	float damp=smoothstep(.41,.94,tooth+.23*drip+.41*catchpit-.14*wipe);
	vec2 joint=abs(fract((p+vec2(.23,.0))/vec2(3.51,4.14))-.5)*vec2(3.51,4.14);
	float pixel=max(fwidth(p.x),fwidth(p.y));
	float seam=(1.-smoothstep(.004,.017+pixel,min(joint.x,joint.y)))*(1.-smoothstep(.02,.119,pixel));
	vec3 ray=reflect(-VIEW,normalize(NORMAL+vec3(grain-.5,0.)*.023));
	vec3 up=mat3(INV_VIEW_MATRIX)*ray;
	vec2 hit=abs(p+up.xz*6.16/max(.11,up.y)+(stain-.5)*.52);
	float x=min(abs(hit.x-8.12),abs(hit.x-3.61));
	float z=min(abs(hit.y-5.),hit.y);
	float strip=(1.-smoothstep(.08,.31,x))*(1.-smoothstep(.88,1.4,z));
	float glow=1./(1.+x*x*1.7+z*z*.53);
	// Short standing wear, not a second set of WheelScuffs. A much
	// broader, lighter sweep crosses the repaired street-side joint.
	float dust=clamp(.51+3.1*(grain.r-.6)+2.7*(stain.g-.63),.09,.93);
	float brake=1.-smoothstep(.096,.73,abs(abs(tyre.y+.098)-1.22)+.19*(dust-.5));
	float scrub=wipe*brake*(.47+.53*dust);
	vec2 corner=vec2(abs(across)-1.002,run.y-7.714);
	vec2 facet=corner*.382683+corner.yx*.92388;
	float kerb=max(max(corner.x,corner.y),max(facet.x,facet.y)+.27255);
	float seat=1.-smoothstep(.012,.19+.13*dust,kerb);
	// The foot of the upstand traps grit and interrupts the reflected
	// strip. Follow all twelve edges in the existing wet-slab pass.
	float toe=1.-smoothstep(.006,.067+.04*dust,kerb);
	float mouth=1.-smoothstep(.31,1.57,abs(across));
	float foot=mouth*(1.-smoothstep(.19,1.13,abs(p.y+8.57)));
	float entry=smoothstep(7.3,12.,p.y)*(1.-smoothstep(14.92,15.11,p.y));
	vec2 bend=first ? vec2(-2.97,-.77) : vec2(2.36,3.66);
	vec2 arcs=abs(across+vec2(3.,-3.)-bend*smoothstep(4.,12.7,p.y));
	float sweep=min(arcs.x,arcs.y);
	float buff=entry*(1.-smoothstep(.54,2.16,sweep+.21*dust));
	float reach=1.-smoothstep(12.79,14.53,run.x);
	float lip=(1.-smoothstep(.015,.126,abs(p.y-14.72)+.027*(dust-.5)))*reach;
	float feather=(1.-smoothstep(.036,.24,min(joint.x,joint.y)))*dust;
	float chalk=retreat*pumps*(.18*foot+.095*feather+.076*wipe)+reach*buff*(.15+.13*dust);
	float rubber=retreat*mix(.085*approach,.38*scrub+.57*seat,pumps)+lip*(.13+.29*dust);
	float base=retreat*(.21*seam+.37*catchpit+.22*drip+.19*damp+.27*strip*damp);
	float weight=1.-smoothstep(24.,42.,length(VERTEX));
	vec3 stone=vec3(.024,.03,.036)*(.61+grain.r);
	ALBEDO=mix(stone,vec3(.252,.221,.18)*(.78+.42*dust),chalk/max(.001,base+chalk+rubber))*(1.-.73*toe);
	float shelter=mix(1.,retreat,pumps);
	EMISSION=vec3(1.,.862,.662)*(.55*strip+.16*glow)*damp*shelter*(1.-toe);
	ROUGHNESS=mix(.73+.05*pumps-.13*buff,.215,damp*shelter*(1.-toe));
	SPECULAR=.37;
	ALPHA=weight*max(.91*toe,clamp(base+rubber+chalk,.0,.68));
}
