shader_type canvas_item;
render_mode unshaded;

// Two registered exposures. The lens is not a post-process capture: the
// archive stays the same on another machine, in GL or in a late joiner's bag.
uniform sampler2D second : source_color, filter_linear, repeat_disable;
uniform vec2 center=vec2(.5,.5);
uniform vec2 plate_size=vec2(864.,540.);
uniform bool comparing=false;
uniform bool revealed=false;

vec3 paper(vec3 rgb, bool late) {
	float gray=dot(rgb,vec3(.26,.62,.12));
	vec3 print_tone=late?vec3(.90,.985,.97):vec3(1.035,.969,.82);
	vec3 dye=mix(vec3(gray),rgb,late?.31:.18);
	return (dye*1.075-.041)*print_tone+(late?vec3(.015,.021,.018):vec3(.06,.037,.022));
}

float grain(vec2 at) {
	return fract(52.982 * fract(dot(floor(at), vec2(.06711056,.00583715))));
}

void fragment() {
	vec2 p=UV*plate_size;
	vec2 delta=(UV-center)*plate_size;
	float radius=length(delta);
	vec2 offset=UV-.5;
	float wear=dot(offset,offset);
	vec3 first=texture(TEXTURE,UV).rgb;
	vec3 next=texture(second,UV).rgb;
	bool late=revealed&&!comparing;
	vec3 photo=paper(late?next:first,late)*(1.04-wear*.9);
	float falloff=smoothstep(91.,135.,length(delta-vec2(9.,12.)));
	photo*=.56+.44*falloff;
	vec2 lens=center+(UV-center)*(.488+.047*pow(clamp(radius/94.,0.,1.),3.));
	vec3 earlier=texture(TEXTURE,lens).rgb;
	vec3 later=texture(second,lens).rgb;
	vec3 glass=paper(comparing?earlier:later,!comparing);
	glass*=1.075-.34*smoothstep(74.,94.,radius);
	glass+=vec3(.10,.131,.139)*(1.-smoothstep(2.,10.,abs(length(delta+vec2(21.,23.))-58.)))*smoothstep(12.,69.,-delta.y);
	glass+=vec3(.023,.029,.031)*clamp((-delta.y-delta.x)*.009,0.,1.);
	photo=mix(photo,glass,1.-smoothstep(92.,93.,radius));
	float line=step(.996,grain(vec2(p.x,0.)))*.07;
	float dust=step(.9995,grain(p*1.45+vec2(28.,13.)));
	photo+=.040*(grain(p*2.)-.5)+line+dust*.21;
	COLOR=vec4(photo,1.);
}
