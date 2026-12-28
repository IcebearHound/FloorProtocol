shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The planting terrain carries metre coordinates, not normalised UVs.
uniform sampler2D turf : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cover : repeat_disable, filter_linear_mipmap;
uniform vec4 region;
uniform sampler2D tilth : hint_default_black, repeat_disable, filter_linear_mipmap;
uniform sampler2D loam : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D leaves : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wetness;
varying float undulation;
void vertex() { undulation=COLOR.r; }
void fragment() {
	vec2 r=mat2(vec2(.8,.6),vec2(-.6,.8))*UV;
	vec3 blade=texture(turf,UV*.67).rgb;
	vec3 dry=texture(litter,vec2(.19,.24)*r).rgb;
	float variation=texture(turf,r*.065).g;
	if (OUTPUT_IS_SRGB) {
		blade*=blade;
		dry*=dry;
		variation*=variation;
	}
	float shade=texture(cover,(UV-region.xy)/region.zw).r;
	float hot=smoothstep(.11,.25,variation);
	vec3 straw=blade*vec3(.489,.636,.72);
	vec3 grass=mix(straw*vec3(.57,.71,.76),straw*vec3(1.11,1.02,.8),hot);
	vec3 compost=dry*vec3(.68,.89,.95)+vec3(.022,.026,.019);
	float roots=clamp(.10+.73*shade+.32*(1.-hot),0.,.82);
	vec3 turf_albedo=mix(grass,compost,roots)*undulation*(1.-shade*.49);
	vec2 bed=texture(tilth,(UV-region.xy)/region.zw).rg;
	// Keep the scan's cut edge out of the close lens. A second, off-grid
	// rotation shows through in the narrow overlap.
	vec2 p=r*1.18;
	vec2 seam=.5-abs(fract(p)-.5);
	float splice=smoothstep(.012,.092,min(seam.x,seam.y));
	vec3 turn=texture(loam,UV*1.264+.475).rgb;
	vec3 earth=mix(turn,texture(loam,p).rgb,splice);
	vec3 fine=texture(turf,p*3.14).rgb;
	if (OUTPUT_IS_SRGB) { earth*=earth; fine*=fine; }
	float crumb=dot(earth,vec3(.417,.49,.093));
	float depth=bed.r+(turn.r-.14)*.71+(.296-fine.g)*.623;
	float rim=smoothstep(.036,.409,bed.r);
	float dig=smoothstep(.0,.237,depth)*rim;
	float frost=1.-smoothstep(.242,.425,fine.g);
	earth*=vec3(1.15,1.26,1.13)*(1.-.687*bed.g)*(1.-.22*shade);
	turf_albedo*=vec3(.803,.844,.814)*(.694+1.18*fine.g);
	turf_albedo=mix(turf_albedo,earth*.718,.13*frost);
	vec2 lawn=r*.964;
	vec2 edge=.5-abs(fract(lawn)-.5);
	float join=smoothstep(.014,.129,min(edge.x,edge.y));
	vec3 patch=texture(leaves,UV*1.103+vec2(.14,.54)).rgb;
	vec3 couch=mix(patch,texture(leaves,lawn).rgb,join);
	if (OUTPUT_IS_SRGB) couch*=couch;
	float energy=clamp(1.+(hot-.5)*.28,.817,1.13);
	couch*=energy*vec3(.687,.807,.717)*undulation*(1.-.51*shade);
	float spring=smoothstep(.062,.176,variation);
	couch*=mix(vec3(.875,.917,.96),vec3(.996,1.116,1.),spring);
	float grown=1.-smoothstep(.15,.69,max(fwidth(r.x),fwidth(r.y)));
	turf_albedo=mix(turf_albedo*.796,couch,.782*grown+.079);
	vec3 bottom=mix(turf_albedo,earth,dig);
	bottom*=1.-wetness*(.17+.227*dig);
	// Screen-space gradient in metres; the bed has surveyed UVs but no
	// tangent stream. Remove relief when a grain falls below one pixel.
	float height=mix(fine.g*.0037+couch.g*.008,crumb*.013,dig);
	vec3 a=dFdx(VERTEX); vec3 b=dFdy(VERTEX);
	vec3 u=cross(b,NORMAL); vec3 v=cross(NORMAL,a);
	float det=dot(a,u);
	float near=1.-smoothstep(.003,.018,max(length(a),length(b)));
	vec3 grad=(u*dFdx(height)+v*dFdy(height))/max(abs(det),.00000086);
	NORMAL=normalize(NORMAL-sign(det)*near*grad);
	ALBEDO=OUTPUT_IS_SRGB ? .824*sqrt(max(bottom,vec3(0.))) : bottom;
	ROUGHNESS=clamp(.946-.105*dig-wetness*(.14+.352*dig)+.13*crumb,.392,.981);
	SPECULAR=.163+wetness*(.107+.149*dig);
}
