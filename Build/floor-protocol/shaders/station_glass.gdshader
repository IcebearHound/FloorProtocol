shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;

// Single sheets, not double-skinned transparent boxes. Real lights supply
// the highlights. The frosted safety band is printed on the glass itself.
uniform vec3 berth;
varying vec3 site;
varying vec2 metres;
void vertex() {
	metres = VERTEX.xy;
	site = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

// The two rows of practicals as seen in the pane. Project the reflected
// sightline onto their planes so the light runs *across* the sliding leaf.
float tube(vec2 plane, float y, float half_width) {
	float span = abs(mod(plane.x+1.97,4.)-2.);
	float distance_to_lamp = abs(plane.y-y);
	float blur = clamp(fwidth(plane.y),.021,.28);
	float core = 1.-smoothstep(half_width-blur,half_width+blur,distance_to_lamp);
	float bloom = 1.-smoothstep(.01,.43,distance_to_lamp);
	return (1.-smoothstep(1.45,1.91,span))*(core+.19*bloom);
}

void fragment() {
	vec3 local = site-berth;
	vec3 line = site-CAMERA_POSITION_WORLD;
	vec2 slope = line.xy/max(abs(line.z),.12);
	float gleam = tube(local.xy+slope*(6.67-local.z),4.22,.063);
	gleam += .53*tube(local.xy+slope*(7.99-local.z),3.19,.038);
	gleam *= smoothstep(1.56,1.81,metres.y)*smoothstep(.08,.47,-line.z);
	vec2 px = max(fwidth(metres),vec2(.0001));
	float height = metres.y;
	float rim = pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
	float edge = max(1.-smoothstep(.2,.51,height), smoothstep(1.96,2.3,height));
	float gold = 1.-smoothstep(.010-px.y,.010+px.y,abs(height-.936));
	float stripe = 1.-smoothstep(.022-px.y,.022+px.y,abs(height-1.04));
	float dots = length(vec2(fract(metres.x/.062)*.062-.031,height-1.116));
	float etch = (1.-smoothstep(.008-px.x,.008+px.x,dots))*min(1.,.009/px.x);
	float ink = max(.64*stripe,.91*etch);
	vec3 glass = mix(vec3(.048,.137,.157),vec3(.176,.318,.302),rim);
	ALBEDO = mix(mix(glass,vec3(.71,.79,.744),ink),vec3(.89,.484,.069),gold);
	EMISSION = vec3(.241,.336,.327)*gleam;
	ROUGHNESS = .126+.18*ink;
	SPECULAR = .56;
	ALPHA = min(1.,.136+.31*rim+.148*edge+ink+.78*gold);
}
