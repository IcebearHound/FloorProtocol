shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;

// UV: lateral metres and distance along the worn route. UV2: real half
// track and front axle. The road mesh and every collision stay untouched.
uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D straw : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 ground;

void vertex() {
	ground=VERTEX.xz;
}

// Break the edges of the garden scans with a second, rotated sample.
vec3 spliced(vec2 p,vec3 first,vec3 alternate) {
	vec2 edge=.5-abs(fract(p)-.5);
	float splice=smoothstep(.012,.093,min(edge.x,edge.y));
	vec3 c=mix(alternate,first,splice);
	return OUTPUT_IS_SRGB ? c*c : c;
}

void fragment() {
	float force=COLOR.r;
	float verge=COLOR.g;
	float seed=COLOR.a;
	vec2 p=ground+vec2(3.32,7.07)*seed;
	vec2 turned=mat2(vec2(.8,.6),vec2(-.6,.8))*p;
	vec3 grit=spliced(turned*.91,texture(earth,turned*.91).rgb,texture(earth,p*1.17+.41).rgb);
	vec3 grass=spliced(p*.89,texture(straw,p*.89).rgb,texture(straw,turned*.81+.29).rgb);
	float clod=texture(earth,p*.183).r;
	if (OUTPUT_IS_SRGB) { clod*=clod; }
	float lump=clamp((clod-.131)*4.8,-.49,.8);
	float crumb=clamp((grit.r-.127)*3.7,-.4,.8);
	float rag=lump+.59*crumb;
	float x=abs(UV.x);
	float shoulder=1.-smoothstep(.96,1.38,x-.19*rag);
	shoulder*=1.-smoothstep(1.22,1.435,x);
	float fade=1.-smoothstep(23.,34.,length(VERTEX));
	float weight=smoothstep(.04,.92,force+rag*.15)*smoothstep(0.,.24,force);

	// Previous passes wandered; the last narrow tread settles on the
	// surveyed contact centres. Soften its broken blocks below a pixel.
	float approach=smoothstep(1.6,5.4,abs(UV.y));
	float offset=UV.x-sign(UV.x)*UV2.x;
	float drift=sin(UV.y*1.39+seed*11.)*(.016+.086*approach);
	float distance_to_rut=abs(offset-drift)+rag*.05;
	float rolled=1.-smoothstep(.115,.36+.07*approach,distance_to_rut);
	float groove=1.-smoothstep(.061,.151,abs(offset)+crumb*.042);
	vec2 pixel=fwidth(UV);
	float near=1.-smoothstep(.014,.055,max(pixel.x,pixel.y));
	float block=abs(fract(UV.y*8.43+abs(offset)*3.2+seed)-.5);
	float cut=(1.-smoothstep(.23,.42,block))*near*groove;
	float drag=groove*(.39+.61*rolled)*clamp(.62+rag,.12,1.);
	float toe=UV.y-UV2.y;
	vec2 stain=vec2(UV.x+.39-seed,toe-.28);
	float oil=1.-smoothstep(.15,.62,length(stain*vec2(1.35,.96))+.17*rag);
	float spill=1.-smoothstep(.036,.128,length(stain-vec2(.32,-.49))+.055*rag);
	oil=max(oil,.76*spill);

	// The banks keep a thin yellow-green nap; only repeated traffic
	// removes it. A dark compacted seam sits between the two raised lips.
	float bare=smoothstep(.18,.84,.17+rolled*.82+drag*.31+oil*.53-.36*rag);
	vec3 thatch=grass*vec3(.84,.78,.57)+vec3(.021,.015,.006);
	vec3 gravel=grit*vec3(1.06,1.13,1.19)+vec3(.024,.021,.014);
	vec3 clay=mix(thatch,gravel,bare);
	clay*=1.-.29*rolled-.22*drag-.21*oil+.11*cut;
	float crushed=clamp(.41+.45*rolled+.28*bare+.12*crumb,.12,.97);
	float rubber=clamp(.05+.21*rolled+.31*drag+.44*oil-.13*cut+.06*rag,0.,.79);
	vec3 dust=mix(vec3(.036,.031,.024),grit*.65,.48);
	vec3 base=mix(dust,clay,verge);
	float cover=mix(rubber,crushed,verge);

	// Remnants of a single service guide beside the switch house, not
	// a fresh parking rectangle on every verge. Keep the slab joints.
	if (COLOR.b>.5) {
		float side=abs(UV.x+1.092);
		float tail=abs(UV.y+2.316);
		float end=max(abs(UV.x+.812)-.31,tail);
		float mark=min(max(side,abs(UV.y+.422)-1.896),end);
		float width=.038;
		float line=1.-smoothstep(width*.54,width+min(.064,pixel.x+pixel.y),mark+.023*crumb);
		float ochre=line*smoothstep(-.41,.26,rag+.082);
		cover=max(cover,.64*ochre);
		base=mix(base,vec3(.56,.363,.11)*(.82+.42*crumb),ochre);
	}

	// The wheel depressions are normal relief only, never a step under
	// the tyres. Let the paving and original shadow show through.
	float height=verge*(grit.r*.009+grass.g*.007-.014*rolled-.004*drag);
	vec3 a=dFdx(VERTEX),b=dFdy(VERTEX);
	vec3 u=cross(b,NORMAL),v=cross(NORMAL,a);
	float det=dot(a,u);
	vec3 gradient=(u*dFdx(height)+v*dFdy(height))/max(abs(det),.000001);
	NORMAL=normalize(NORMAL-sign(det)*near*gradient);
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(max(base,vec3(0.))) : base;
	ROUGHNESS=clamp(.92-.18*drag-.38*oil,.43,.96);
	SPECULAR=.19+.18*oil;
	ALPHA=cover*weight*shoulder*fade;
}
