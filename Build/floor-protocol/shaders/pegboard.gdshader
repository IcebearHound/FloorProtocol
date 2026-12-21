shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D coat: source_color, filter_linear_mipmap_anisotropic;

void fragment() {
	vec2 m=UV*vec2(1.56,.986);
	vec2 stamp=m*26.;
	vec2 p=fract(stamp)-.5;
	float d=length(p);
	float aa=clamp(.56*length(fwidth(stamp)),.009,.23);
	float hole=1.-smoothstep(.112-aa,.112+aa,d);
	float rim=1.-smoothstep(.154-aa,.154+aa,d);
	vec3 color=texture(coat,m*1.9).rgb;
	float light=clamp(.3+4.*p.y,0.,1.);
	ALBEDO=mix(color,color*.46+vec3(.31,.27,.215)*light,rim)*(1.-hole*.95);
	ROUGHNESS=mix(.48,.79,hole);
	METALLIC=.11;
}
