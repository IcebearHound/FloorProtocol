shader_type spatial;
render_mode depth_draw_never, specular_schlick_ggx, cull_disabled;
// One thin pane over each *open* window. The heads and hand loops are
// inside the coach, behind the condensation, never printed on the pane.
uniform sampler2D mist : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 metres;
varying vec3 ray;

void vertex() {
	metres=VERTEX.xy;
	ray=VERTEX-transpose(mat3(MODELVIEW_MATRIX))*(-MODELVIEW_MATRIX[3].xyz);
}
void fragment() {
	vec3 dew=texture(mist,metres*vec2(.91,.769)).rgb;
	float streak=texture(mist,metres*vec2(3.22,.29)).b;
	if (OUTPUT_IS_SRGB) { dew*=dew; streak*=streak; }
	float beads=smoothstep(.021,.231,dew.g);
	float rivulet=smoothstep(.061,.238,streak)*.45;
	float trim=smoothstep(.33,.51,max(abs(UV.x-.5),abs(UV.y-.5)));
	float drop=clamp(beads+.29*rivulet+trim*.83,0.,1.);
	float fresnel=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),2.);
	vec3 dark=mix(vec3(.006,.021,.027),vec3(.024,.054,.062),smoothstep(-.33,.46,metres.y));
	dark+=drop*vec3(.067,.088,.078);
	// A strip of platform light, above the eyes rather than over them.
	float h=metres.y+.73*ray.y/max(abs(ray.z),.2)+.053*rivulet;
	float blur=.012+fwidth(h)+.026*drop;
	float strip=1.-smoothstep(.02-blur,.02+blur,abs(h-.649));
	float haze=1.-smoothstep(.04,.34,abs(h-.649));
	vec3 shine=vec3(.263,.507,.451)*(strip+.162*haze);
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(dark) : dark;
	EMISSION=OUTPUT_IS_SRGB ? sqrt(shine) : shine;
	ROUGHNESS=.168+.247*drop;
	METALLIC=.051;
	SPECULAR=.176;
	ALPHA=min(.921,.203+.339*fresnel+.264*drop+.173*strip);
}
