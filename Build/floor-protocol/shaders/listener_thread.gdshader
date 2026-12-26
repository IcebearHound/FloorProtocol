shader_type spatial;
render_mode cull_disabled;
uniform float clock;
uniform float catch_up;
void vertex() {
	// The knotted end lags as the head snaps back upstairs.
	float t=clamp(.5-VERTEX.y/.46,0.,1.);
	float knot=1.-smoothstep(.006,.028,abs(t-.86));
	VERTEX.xz*=1.+knot*1.88;
	VERTEX.x+=t*t*(.047*sin(clock*3.83)+.064*catch_up)+.004*t*sin(t*18.+clock*7.);
	VERTEX.z+=.052*smoothstep(.0,.144,t)+t*(.023+.016*sin(clock*2.91+t*3.))+.009*t*sin(clock*13.+t*17.);
}
void fragment() {
	float ridge=.7+.29*sin(UV.y*421.+UV.x*12.56);
	vec3 red=vec3(.48,.023,.009)*ridge;
	ALBEDO=OUTPUT_IS_SRGB ? pow(red,vec3(.455)) : red;
	EMISSION=OUTPUT_IS_SRGB ? pow(red*.22,vec3(.455)) : red*.22;
	ROUGHNESS=.48;
}
