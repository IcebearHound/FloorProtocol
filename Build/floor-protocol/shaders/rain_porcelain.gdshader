shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// The lid and lip coordinates are in millimetres in the original scan.
// The two lids have a real gap with a dark wet surface behind it.
uniform sampler2D wax : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float beam;
uniform float exhale;

void vertex(){
	float lip=(1.-smoothstep(13.,29.,abs(UV2.x)))*(1.-smoothstep(3.,18.,abs(UV2.y+68.)));
	float lower=1.-smoothstep(-69.,-67.,UV2.y);
	VERTEX.y-=.0049*exhale*lip*lower*COLOR.r;
}

void fragment(){
	vec3 ink=texture(wax,UV).rgb;
	if (OUTPUT_IS_SRGB) { ink=pow(ink,vec3(2.2)); }
	vec2 q=UV2;
	vec3 paper=texture(grain,q*.005).rgb;
	float droplet=smoothstep(.23,.61,paper.r);
	float value=dot(ink,vec3(.24,.63,.13));
	float wet=1.-smoothstep(.3,.66,value);
	float bone=COLOR.r;
	float occlusion=COLOR.g;
	float hollow=COLOR.b;
	float orbit=length(vec2((abs(q.x)-32.)*.046,q.y*.075));
	float cut=1.-smoothstep(.47,1.11,orbit);
	float tear=1.-smoothstep(.016,.077,value);
	float crack=bone*wet*(1.-smoothstep(11.,28.,abs(q.x)))*(1.-smoothstep(4.,12.,abs(q.y+68.)));
	vec3 skin=mix(vec3(.101,.088,.067)*(.49+paper.g),mix(ink,vec3(value),.46),bone);
	skin*=vec3(.93,1.,.98)*occlusion*(.89+.43*paper.g);
	skin*=1.-.48*cut*bone;
	skin*=1.-.43*crack;
	skin=mix(skin,vec3(.0012,.0016,.0019),hollow);
	float h=.00041*paper.r+.00026*sqrt(value)+.00035*droplet;
	vec3 x=dFdx(VERTEX),y=dFdy(VERTEX);
	vec3 u=cross(y,NORMAL),v=cross(NORMAL,x);
	float area=dot(x,u);
	NORMAL=normalize(NORMAL-sign(area)*(u*dFdx(h)+v*dFdy(h))/max(1.e-10,abs(area)));
	float front=max(.0,dot(NORMAL,VIEW));
	float fall=max(.0,dot(NORMAL,normalize(vec3(-.59,.54,.67))));
	float edge=pow(1.-front,3.);
	vec3 lit=skin*vec3(.65,.81,.93)*(.12+.38*fall+.19*edge);
	lit+=beam*skin*vec3(1.,.95,.84)*(.1+.62*front);
	lit+=vec3(.015,.021,.024)*(droplet+.09*tear)*pow(front,9.)*(1.-hollow);
	ALBEDO=OUTPUT_IS_SRGB ? pow(skin*.61,vec3(.455)) : skin*.61;
	EMISSION=OUTPUT_IS_SRGB ? pow(lit,vec3(.455)) : lit;
	SPECULAR=.136+.21*droplet+.091*tear;
	ROUGHNESS=.68-.16*wet-.15*droplet-.21*hollow;
}
