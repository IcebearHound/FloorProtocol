shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

#include "res://shaders/rain_runoff.gdshaderinc"

// UV.x counts spokes; UV.y measures distance along one. A folding umbrella
// rotates about its crown. Its ribs keep their length and the runner slides
// down the shaft as the stretchers close. Only the paper between them pleats.
uniform sampler2D paper : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float spread : hint_range(0.,1.) = 1.;
uniform float call : hint_range(0.,1.) = 0.;
uniform bool pale = false;
uniform float clock = 0.;
varying vec2 polar;
varying float bone;

vec2 rib(float t,float k) {
	float theta = mix(1.529, .088 + .223*t, k);
	return vec2(.017,0.) + .752*t*vec2(cos(theta),-sin(theta));
}

void vertex() {
	float t = UV.y;
	float a = UV.x*.261799388;
	float k = smoothstep(0.,1.,spread);
	float u = fract(UV.x);
	float fold = sin(3.141593*u);
	float gust = .0054*sin(clock*2.18+a*3.) + .002*sin(a*7.);
	vec3 out_dir = vec3(sin(a),0.,cos(a));
	vec3 across = vec3(cos(a),0.,-sin(a));
	vec3 up = vec3(0.,1.,0.);
	vec2 edge = rib(t,k);
	vec2 slope = normalize(rib(t+.01,k)-edge);
	float slack = (1.-k)*t;
	float pleat = .038*slack - .0082*t*k;
	float rag = slack*sin(7.*a+.61) + .56*slack*cos(11.*a);
	float buckle = .009*sin(5.*a+6.*t+clock*2.)*slack;
	float arc = .017*k*sin(2.81*t);
	edge.y += gust*t*t + .019*rag;
	edge.x += buckle;
	vec3 lift = up*slope.x - out_dir*slope.y;
	vec3 p = out_dir*edge.x + up*edge.y;
	polar = vec2(sin(a),cos(a))*t;
	bone = COLOR.r;
	if (bone<.5) {
		p += fold*(out_dir*pleat-up*arc);
		vec3 dx = across*edge.x*.261799388 + 3.141593*cos(u*3.141593)*(out_dir*pleat-up*arc);
		vec3 dy = out_dir*slope.x + up*slope.y;
		NORMAL = normalize(cross(dy,dx));
	} else {
		p -= .005*lift;
		if (COLOR.g>.5) {
			vec2 end = rib(.516,k);
			float slide = end.y - sqrt(max(.0001,.414*.414-(end.x-.013)*(end.x-.013)));
			vec3 lower = .013*out_dir + slide*up;
			vec3 upper = (end.x+.516*buckle)*out_dir+(end.y+.266*gust-.007+.0098*rag)*up;
			p = mix(lower,upper,t);
			lift = normalize(cross(upper-lower,across));
		}
		p += VERTEX.x*across + VERTEX.y*lift;
		NORMAL = normalize(NORMAL.x*across+NORMAL.y*lift);
	}
	VERTEX = p;
	drip_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec3 dye = texture(paper, vec2(.499,.502)+.484*polar).rgb;
	float d = UV.y;
	if (pale) {
		float value = dot(dye,vec3(.54,.35,.11));
		dye = mix(value*vec3(.53,.74,.79),dye,smoothstep(.89,.92,d)*.46);
	}
	float seam = smoothstep(.012,.106,abs(fract(UV.x)-.5));
	float back = FRONT_FACING ? 1.0 : .68;
	ALBEDO = dye * back * (.88+.12*seam);
	ROUGHNESS = .47 + .15*seam;
	SPECULAR = .36;
	float glow = spread*(.56+.44*(1.-d*d));
	EMISSION = dye*(.053+glow*(.33+call*.65));
	BACKLIGHT = dye*.49;
	if (bone>.5) {
		vec3 wood = vec3(.195,.088,.039)*(.82+.18*cos(UV.y*29.));
		ALBEDO = OUTPUT_IS_SRGB ? pow(wood, vec3(.455)) : wood;
		EMISSION = ALBEDO*.056;
		BACKLIGHT = vec3(0.);
		ROUGHNESS = .63;
	}
	if (runoff.w>0.) { wash(ALBEDO,EMISSION,pale); }
}
