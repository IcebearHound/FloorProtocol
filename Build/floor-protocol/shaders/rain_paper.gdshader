shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_opaque;
// A waxed paper umbrella, including the inside surface. Sector-local folds
// deepen as the runner slips. The ferrule at the crown never moves.
uniform sampler2D fibre : repeat_enable, filter_linear_mipmap;
uniform float spread : hint_range(0.,1.) = 1.;
uniform float call : hint_range(0.,1.) = 0.;
uniform bool pale = false;
uniform float clock = 0.;

void vertex(){
	float t=UV.y;
	float a=UV.x*0.261799388;
	vec2 spoke=vec2(cos(a),sin(a));
	float fold=sin(3.14159*fract(UV.x));
	float open=smoothstep(0.,1.,spread);
	vec3 closed=vec3(spoke.x,-.744*t,spoke.y);
	closed.xz*=(.016+t*(.05+.026*fold));
	vec3 p=mix(closed,VERTEX,open);
	p.y+=.0045*t*t*sin(clock*2.71+a*3.);
	VERTEX=p;
	NORMAL=normalize(mix(vec3(spoke.x,.06,spoke.y),NORMAL,open));
}

void fragment(){
	float d=UV.y;
	float a=UV.x*.261799388;
	float u=fract(UV.x);
	vec2 pos=vec2(cos(a),sin(a))*d;
	float line=min(u,1.-u);
	float rib=1.-smoothstep(.008,.034+max(0.,.12-d)*.91,line);
	float fold=sin(u*3.14159);
	vec3 weave=texture(fibre,pos*.83).rgb;
	float wet=texture(fibre,pos*2.41+weave.gb*.017).g;
	float under=FRONT_FACING?1.:.67;
	float worn=.62+.39*weave.g+.11*sin(a*7.)+.083*wet;
	float stain=smoothstep(.74,.98,d+.08*weave.r+.03*wet);
	float seal=smoothstep(.46,.48,d)*(1.-smoothstep(.52,.54,d));
	float edge=(1.-smoothstep(.0,.006,abs(d-.899)))+(1.-smoothstep(.009,.018,abs(d-.086)));
	vec3 cloth=pale?vec3(.029,.05,.047):vec3(.366,.014,.008);
	vec3 shade=mix(cloth,vec3(.064,.027,.017),stain*.56);
	shade=mix(shade,vec3(.68,.367,.158),edge*.86+seal*.22);
	shade=mix(shade,vec3(.11,.046,.02),rib*.88);
	if(d>.957||d<.058){shade*=.31;}
	float scar=1.-smoothstep(.015,.395,length(vec2((u-.5)*.27,(d-.834)*4.)));
	float print_mask=step(.57,fract(floor(UV.x)*.673))*scar;
	shade*=1.-print_mask*.71;
	ALBEDO=shade*under*worn*(1.-fold*.16);
	ROUGHNESS=.31+.18*weave.g+.064*fold;
	SPECULAR=.64;
	// Very little spill through the canopy when shut. A lamp burning under
	// the open red paper is visible through its ribs from down the road.
	float lamp=spread*(.47+.53*(1.-d*d))*(1.-rib*.82);
	EMISSION=shade*(.074+lamp*(.42+call*.64))+vec3(.45,.093,.016)*edge*.13;
	BACKLIGHT=shade*.51;
}
