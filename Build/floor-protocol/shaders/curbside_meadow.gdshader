shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;

uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D straw : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D windfall : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform bool tree_edge=false;
varying vec2 ground;

void vertex() {
	ground=VERTEX.xz;
}

vec3 spliced(vec2 p,vec3 first,vec3 alternate) {
	vec2 edge=.5-abs(fract(p)-.5);
	vec3 c=mix(alternate,first,smoothstep(.012,.093,min(edge.x,edge.y)));
	return OUTPUT_IS_SRGB ? c*c : c;
}

// Independent runs of recovered grass on the two sides, fixed in metres.
float regrowth(float p) {
	vec2 n=fract((floor(p)+vec2(0.,1.))*.1031);
	n*=n+33.33;
	n=fract(n*(n+n));
	return mix(n.x,n.y,smoothstep(0.,1.,fract(p)));
}

void fragment() {
	vec2 p=ground+vec2(3.32,7.07)*COLOR.a;
	vec2 turn=mat2(vec2(.8,.6),vec2(-.6,.8))*p;
	vec3 grit=spliced(turn*.91,texture(earth,turn*.91).rgb,texture(earth,p*1.17+.41).rgb);
	vec3 grass=spliced(p*.89,texture(straw,p*.89).rgb,texture(straw,turn*.81+.29).rgb);
	float grain=clamp((grit.r-.070)*15.,-.72,.82);
	float stem=clamp((grass.g-.135)*12.,-.7,.8);
	vec3 loam=grit*vec3(1.45,1.55,1.66)+vec3(.063,.045,.031);
	vec3 nap=grass*vec3(1.02,.99,.91)+vec3(.045,.035,.033);
	float fade=1.-smoothstep(23.,34.,length(VERTEX));
	vec3 paint;
	float cover;
	float polish=0.;
	float relief=0.;
	if (tree_edge) {
		// Sparse blown leaves over a broken outward fringe of the root bed.
		vec4 leaf=texture(windfall,UV);
		if (OUTPUT_IS_SRGB) { leaf.rgb*=leaf.rgb; }
		float rim=1.-smoothstep(.11,.43,length(UV-.5)+.09*stem);
		float earth_mix=clamp(.55+grain*.42-stem*.31,.06,1.);
		paint=mix(mix(nap,loam,earth_mix),leaf.rgb*.72,leaf.a);
		cover=max(.34*rim*earth_mix,.87*leaf.a);
	} else {
		// Both fitted treads measure 204-205 mm. Only the pale tips of
		// flattened blades fan out beyond the actual rubber. X<0 is the
		// inside of both bends; scrub there, comb the outer edge instead.
		float side=UV.x<0. ? -1. : 1.;
		float scrub=-side*COLOR.b;
		float run=UV.y+side*19.+COLOR.a*78.;
		float age=regrowth(run*.89);
		float scatter=regrowth(run*3.19);
		float track=abs(UV.x)-UV2.x;
		float radius=abs(track);
		float sweep=abs(track+.034*(scatter-.5)+.012*stem);
		float rub=clamp(.72*age+.28*scatter+.10*scrub+.11*grain-.13*stem,0.,1.);
		float turf=smoothstep(.06,.78,COLOR.g);
		float weight=smoothstep(.03,.89,COLOR.r);
		float pressed_tips=1.-smoothstep(.034,.113+.034*scatter-.011*scrub+.008*stem,sweep);
		float tread=1.-smoothstep(.035+.023*rub,.102,radius);
		float bare=tread*smoothstep(.33,.76,rub)*turf;
		float scar=tread*smoothstep(.63,.96,rub+.18*grain)*smoothstep(.38,.70,scatter);
		// A rubbed patch loses green before exposing ochre earth. Old
		// compacted marks are local changes of roughness, not dark rails.
		vec3 pressed=nap*mix(vec3(.92,1.,.95),vec3(1.11,1.02,.92),rub);
		paint=mix(pressed,loam,bare);
		paint*=1.-.14*scar;
		float straw_cover=pressed_tips*(.09+.44*rub+.11*stem);
		cover=mix(.19*tread*scatter,max(straw_cover,.74*bare),turf)*weight;
		polish=scar*turf;
		relief=turf*(pressed_tips*(.0007*stem-.0011)+bare*(.0006*grain-.0008));
	}
	vec3 a=dFdx(VERTEX),b=dFdy(VERTEX);
	vec3 u=cross(b,NORMAL),v=cross(NORMAL,a);
	float det=dot(a,u);
	vec3 gradient=(u*dFdx(relief)+v*dFdy(relief))/max(abs(det),.000001);
	vec2 pixel=fwidth(UV);
	float detail=1.-smoothstep(.017,.062,max(pixel.x,pixel.y));
	NORMAL=normalize(NORMAL-sign(det)*detail*gradient);
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(paint) : paint;
	ROUGHNESS=.91-.19*polish;
	SPECULAR=.16+.06*polish;
	ALPHA=cover*fade;
}
