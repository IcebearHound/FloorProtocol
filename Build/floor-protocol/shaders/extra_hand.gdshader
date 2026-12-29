shader_type spatial;

// Curl, splay, point with the index, time. Each finger has a different
// tremor, but all three joints stay bonded to the same metacarpal.
uniform vec4 flex = vec4(0.0, 1.0, 0.0, 0.0);
uniform vec4 stain : source_color = vec4(1.0);
uniform float ambient = 0.08;
uniform float cuff = -0.30;
varying vec3 skin;

mat2 swing(float a) {
	float c=cos(a), s=sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex() {
	skin=VERTEX;
	if (UV2.x>.05) {
		float s=UV2.y;
		float t=(VERTEX.y-UV.y)/UV2.x;
		float wrist=smoothstep(-.11,.035,t);
		float point=(s<-.19 && s>-.4)?flex.z:0.;
		float curl=(flex.x+(.065*sin(flex.w*3.7+s*16.)+.033*sin(flex.w*12.+s*21.)))*wrist;
		curl*=1.-point;
		vec2 tip=VERTEX.yz-vec2(UV.y,0.);
		vec2 end=vec2(UV2.x*.693,0.);
		vec2 mid=vec2(UV2.x*.413,0.);
		mat2 bend=swing(-curl*.79*smoothstep(.63,.76,t));
		mat2 fold=swing(-curl*1.40*smoothstep(.37,.478,t));
		mat2 claw=swing(-curl*1.18);
		tip=bend*(tip-end)+end;
		tip=fold*(tip-mid)+mid;
		VERTEX.yz=claw*tip+vec2(UV.y,0.);
		NORMAL.yz=claw*fold*bend*NORMAL.yz;
		float spread=mix(flex.y,.38,point);
		mat2 fan=swing(-s*wrist*(s<-.4?max(.52,spread):spread));
		VERTEX.xy=fan*(VERTEX.xy-UV)+UV;
		NORMAL.xy=fan*NORMAL.xy;
	}
}

void fragment() {
	if (skin.y<cuff) { discard; }
	float grain=fract(52.982*fract(dot(floor(skin*1700.),vec3(.0671,.0058,.0432))));
	float veins=sin(430.*skin.x+3.*sin(119.*skin.z+64.*skin.y)+sin(skin.y*118.));
	vec3 flesh=COLOR.rgb;
	if (!OUTPUT_IS_SRGB) { flesh=pow(flesh,vec3(2.2)); }
	flesh*=stain.rgb*(.905+.19*grain)*mix(vec3(1.),vec3(.56,.62,.69),smoothstep(.89,1.,veins)*.72);
	ALBEDO=flesh;
	ROUGHNESS=.44+.19*grain;
	SPECULAR=.37;
	EMISSION=flesh*ambient;
}
