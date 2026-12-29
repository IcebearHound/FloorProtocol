shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// A07. The original ORM, relief and warning decals belong to their own
// UV islands. The unwrapped interior filler has no right to that atlas.
uniform vec3 origin;
uniform int finish;
uniform sampler2D sheet : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : repeat_enable, filter_linear_mipmap;
uniform float wetness=0.;
varying vec3 p;
varying vec3 face;

void vertex() {
	p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-origin;
	face=MODEL_NORMAL_MATRIX*NORMAL;
	// The open-platform lip overlaps the old foundation by 11 mm.
	// Rebate its concealed top, not the walking face or either jamb.
	if(finish==0 && p.y<.81 && NORMAL.y>.96) VERTEX.y-=.003;
}

void fragment() {
	float h=p.y;
	float rise=smoothstep(.15,.428,h);
	float eave=smoothstep(3.03,3.313,h);
	float up=clamp(face.y,0.,1.);
	float wet=wetness*(.49+.51*up);
	float shade=1.;
	float rough=.718;
	float metal=.018;
	vec3 c;
	if(finish==0) {
		// Reduced frontage at distance. The stock blank used to project
		// the *black* gaps between the UV islands onto the missing side.
		NORMAL_MAP=vec3(.5,.5,1.);
		NORMAL_MAP_DEPTH=0.;
		bool shutter=(face.z>.85 && abs(p.x)>.10) || (abs(face.x)>.85 && abs(p.z+1.645)<.5);
		c=shutter ? vec3(.097,.179,.184) : vec3(.348,.358,.313);
		shade-=.17*eave;
	} else {
		vec3 packed_maps=texture(orm,UV).rgb;
		c=texture(sheet,UV).rgb;
		if(OUTPUT_IS_SRGB) c*=c;
		shade=clamp(.29+.71*packed_maps.r,.34,1.);
		rough=.339+packed_maps.g*.471;
		metal=.06+.395*packed_maps.b;
		float detail=1.-smoothstep(9.,26.,length(VERTEX));
		NORMAL_MAP=texture(relief,UV).rgb;
		NORMAL_MAP_DEPTH=(finish==1 ? .39 : .66)*detail;
		if(finish==1) {
			// Chalk-coloured folded side sheets with a dark, kicked bottom.
			float shoe=1.-smoothstep(.912,.93,h);
			c*=vec3(.56,.61,.52)*(1.-.61*shoe);
			shade*=1.-.239*eave;
		} else if(finish==2) {
			c*=vec3(1.115,1.126,1.098);
			shade*=1.-.218*eave-.169*(1.-smoothstep(.795,1.03,h));
		} else if(finish==3) {
			c=mix(c,vec3(.133,.164,.155),.285);
			shade*=.699+.301*rise;
			rough=.816;
			metal=0.;
		} else if(finish==4) {
			// Three narrow flights of galvanized rungs. Set the inset
			// back from each actual leading edge, not the bounding box.
			bool front=p.z>0.;
			float station=front ? abs(p.x) : -p.z;
			float across=front ? p.z : -p.x;
			float step_no=clamp(floor((h-.158)/.214+.5),0.,2.);
			float edge=(front ? 2.35961 : 2.51458)-.12321*step_no-station;
			if(h>.79) edge=min((front ? 1.97 : 2.125)-station,front ? 3.075-p.z : 2.775+p.x);
			float px=max(.49*(fwidth(station)+fwidth(across)),.00051);
			float band=(1.-smoothstep(.014-px,.014+px,abs(edge-.03)))*min(1.,.02/px);
			float land=h>.79 ? 1. : 1.-smoothstep(.237,.265,abs(across-(front ? 2.695 : 2.395)));
			float line=band*land*up*smoothstep(.114,.156,h);
			float wear=clamp(.56+1.26*c.r,.61,.923);
			float grit=smoothstep(.35,.43,abs(fract(edge*98.)-.5))*detail*(1.-smoothstep(.001,.004,px));
			c=mix(c*vec3(1.018,1.158,1.183),vec3(.779,.493,.133)*(1.-grit*.39),line*wear);
			metal=mix(.384,.046,line);
			rough=mix(rough,.718,line);
			shade*=.756+.244*rise;
		} else {
			c=mix(c,vec3(.251,.307,.293),.346);
			metal=.28;
		}
	}
	vec3 coat=clamp(c*shade*(1.-.25*wet),vec3(.009),vec3(.849));
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(coat) : coat;
	ROUGHNESS=clamp(rough-.258*wet,.235,.92);
	METALLIC=metal;
	SPECULAR=.343;
	AO=shade;
}
