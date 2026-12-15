shader_type spatial;
render_mode cull_disabled;
uniform vec4 linen : source_color = vec4(.87,.76,.57,1.);
uniform vec4 trim : source_color = vec4(.45,.125,.078,1.);
uniform bool night=false;
uniform float daylight = 0.0;

void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float crease = COLOR.r;
	float side = max(step(.963,UV.x),step(UV.x,.027));
	float hem = max(step(.97,UV.y),step(UV.y,.057));
	float seam = step(abs(UV.y-.952),.003)+step(abs(UV.x-.922),.008);
	float band = step(abs(UV.y-.622),.014);
	vec3 yarn = mix(linen.rgb,trim.rgb,clamp(band+.74*seam,0.,1.));
	float weave = 1.-max(hem,side)*.25;
	float fiber = sin(UV.x*323.)*max(0.,1.-fwidth(UV.x)*75.);
	ALBEDO = yarn * weave * (.48+.52*crease+.05*fiber);
	ROUGHNESS=.91;
	SPECULAR=.13;
	// Fabric transmits weak sky light after dark, even in a power cut.
	EMISSION = ALBEDO * (.08+.42*crease) * daylight;
	if (night) { EMISSION = vec3(.012,.028,.044)*(.10+.9*crease)*weave*daylight; }
}
