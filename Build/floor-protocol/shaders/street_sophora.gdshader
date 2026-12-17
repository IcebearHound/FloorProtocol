shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

varying vec3 face;
varying vec3 leaf;
varying float live;

void vertex() {
	vec3 center=MODEL_MATRIX[3].xyz;
	float drift=dot(center.xz,vec2(.62,-.34));
	float gust=sin(drift+TIME*1.3)*.68+sin(2.9*drift+TIME*3.31)*.32;
	float phase=dot(VERTEX,vec3(2.03,.72,1.7))+drift;
	// The stem roots have zero flex; only the last leaf tips can flutter.
	vec3 lean=vec3(.075,0.,-.029)*gust;
	lean+=vec3(.014,.021,.01)*sin(phase*2.3+TIME*4.2)*COLOR.b;
	VERTEX+=lean*COLOR.b;
	float season=.5+.5*sin(dot(center.xz,vec2(.791,3.127)));
	float age=smoothstep(.34,1.15,.6*COLOR.g+.53*season);
	vec3 spring=mix(vec3(.024,.053,.028),vec3(.157,.244,.067),COLOR.r*COLOR.r);
	vec3 autumn=mix(vec3(.060,.058,.020),vec3(.314,.216,.054),COLOR.r*COLOR.r);
	leaf=mix(spring,autumn,age);
	live=COLOR.a;
	face=MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment() {
	float near_lens=1.-smoothstep(.08,.63,fwidth(UV.x));
	float vein=1.-smoothstep(.015,.092,abs(UV.x));
	float capillary=sin(UV.y*42.-abs(UV.x)*6.2);
	vec3 paint=mix(vec3(.068,.047,.024),leaf*(1.+(.38*vein+.083*capillary)*near_lens),live);
	NORMAL=normalize(mat3(VIEW_MATRIX)*face);
	ALBEDO=OUTPUT_IS_SRGB ? .86*sqrt(paint) : paint;
	ROUGHNESS=mix(.85,.60,live);
	SPECULAR=.25;
}
