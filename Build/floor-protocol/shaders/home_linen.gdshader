shader_type spatial;
render_mode cull_disabled;
// One flat colour scan across the unpleated cloth, before gathering it.
uniform sampler2D sprigs : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 linen : source_color = vec4(.87,.76,.57,1.);
uniform vec4 trim : source_color = vec4(.53,.135,.088,1.);
uniform bool night=false;
uniform float daylight = 0.0;
uniform float lengths=3.0;

void fragment() {
	if (dot(NORMAL,VIEW)<0.) { NORMAL = -NORMAL; }
	float crease = COLOR.r;
	// The two curtain drops start on adjacent cuts of the same bolt.
	vec2 st=vec2(.83*UV.x+.05,UV.y*lengths+.33*COLOR.g);
	vec3 cotton=texture(sprigs,st).rgb;
	float selvedge=smoothstep(0.,.032,abs(fract(st.y+.5)-.5));
	cotton=mix(linen.rgb,cotton,.97*selvedge);
	float u=UV.x;
	float t=UV.y;
	float side=max(1.-smoothstep(.029,.042,u),smoothstep(.949,.957,u));
	float hem=max(smoothstep(.963,.970,t),1.-smoothstep(.045,.051,t));
	float heading=1.-smoothstep(.048,.051,t);
	// The irregular brick-red repair thread is legible on the reverse too.
	float drift=.0035*sin(t*52.)+.0024*sin(t*139.)+.007*sin(t*17.);
	float seam=min(abs(u-.924-drift),abs(u-.065+drift*.36));
	float thread=1.-smoothstep(.003,.006+fwidth(u)*.3,seam);
	float dash=.42+.58*smoothstep(-.88,-.04,sin(t*lengths*271.));
	float cross_seam=abs(t-.948-.0026*cos(u*16.+1.)-.0018*sin(u*55.));
	float footer=1.-smoothstep(.001,.002+fwidth(t)*.28,cross_seam);
	float line=clamp(thread*dash+footer*(.75+.25*sin(u*204.)),0.,1.);
	float stitch_fade=1.-smoothstep(.023,.074,fwidth(u));
	cotton=mix(cotton,trim.rgb,line*(.33+.67*stitch_fade));
	float edge=1.-max(hem,side)*.24;
	edge*=1.-.2*heading*pow(abs(sin(u*25.+.3)),6.);
	ALBEDO=cotton*edge*(.51+.49*crease);
	ROUGHNESS=.92;
	SPECULAR=.14;
	// Backlight in open rooms, no leak through closed slats.
	EMISSION = ALBEDO*(.065+.38*crease)*daylight;
	if(night) EMISSION=vec3(.012,.028,.044)*(.1+.9*crease)*edge*daylight;
}
