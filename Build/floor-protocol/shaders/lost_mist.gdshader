shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color=vec4(1.);
uniform float intensity=.35;
varying float haze;
void vertex() {
	vec3 centre=(MODELVIEW_MATRIX*vec4(0.,0.,0.,1.)).xyz;
	float dist=length(centre);
	haze=smoothstep(.41,1.53,dist)*(1.-smoothstep(12.,29.,dist));
	centre.z+=min(.23,dist*.055);
	POSITION=PROJECTION_MATRIX*vec4(centre+VERTEX,1.);
}
void fragment() {
	vec2 p=UV*2.-1.;
	float r=dot(p,p);
	float rim=max(0.,1.-r);
	float scatter=rim*rim/(1.+r*12.)+.46*exp(-r*85.);
	ALBEDO=tint.rgb;
	ALPHA=scatter*haze*intensity*(OUTPUT_IS_SRGB ? 1.42 : 1.);
}
