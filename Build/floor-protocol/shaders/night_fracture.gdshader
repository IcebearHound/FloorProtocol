shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The closed plates use the same painted cloth and porcelain as the
// passenger in the aisle. UV2: left/right hinge and surface group.
uniform sampler2D face : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform bool china=false;
instance uniform vec4 gesture=vec4(0.);
varying float layer;
varying vec3 rest_mm;

void vertex() {
	layer=round(UV2.y*32.);
	rest_mm=VERTEX*1000.;
	float side=sign(UV2.x-.5);
	float lift=side<0. ? gesture.x : gesture.y;
	float turn=side*lift*(china ? 1.29 : 1.51);
	float c=cos(turn);
	float s=sin(turn);
	mat2 pivot=mat2(vec2(c,-s),vec2(s,c));
	vec2 hinge=vec2(.091*side,.037);
	VERTEX.xz=pivot*(VERTEX.xz-hinge)+hinge;
	NORMAL.xz=pivot*NORMAL.xz;
	VERTEX+=lift*vec3(.024*side,.013*side-.003,.01);
	if (!china) {
		float torn=1.-smoothstep(0.,92.,abs(rest_mm.x));
		VERTEX.z+=torn*lift*.006*sin(rest_mm.y*.087+gesture.w*23.);
	}
}

void fragment() {
	vec3 paper=texture(face,UV).rgb;
	vec3 ink=COLOR.rgb;
	float grain=dot(paper,vec3(.215,.686,.099));
	vec2 ridge=vec2(dFdx(grain),dFdy(grain));
	float detail=1.-smoothstep(.51,2.2,max(length(dFdx(rest_mm)),length(dFdy(rest_mm))));
	bool painted=layer<16.5;
	if (painted) {
		ink*=paper*(FRONT_FACING ? 1. : .58);
		NORMAL=normalize(NORMAL+vec3(ridge*detail*(china ? .27 : .72),0.));
	}
	ALBEDO=ink;
	ROUGHNESS=painted ? (china ? .411 : .753)-.107*grain : .61;
	SPECULAR=china ? .33 : .19;
	METALLIC=layer==19. ? .71 : 0.;
	EMISSION=ink*(.095+gesture.z);
}
