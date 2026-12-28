shader_type spatial;
render_mode diffuse_burley;
// Bands of condensation, crazed enamel and the old high-water mark.
// Surface coordinates stay nailed to the moving iron door.
uniform float metal = .0;
varying vec3 site;
varying vec3 tint;
void vertex() {
	site=VERTEX;
	tint=OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
}
float grain(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1011,.0973));
	q += dot(q,q.yzx+31.49);
	return fract((q.x+q.y)*q.z);
}
float damp(vec2 uv) {
	vec2 f=fract(uv); vec2 i=floor(uv);
	f=f*f*(3.-2.*f);
	return mix(mix(grain(i),grain(i+vec2(1.,0.)),f.x),mix(grain(i+vec2(0.,1.)),grain(i+vec2(1.,1.)),f.x),f.y);
}
void fragment(){
	vec2 p=vec2(site.x+site.z*.69,site.y+site.z*.28);
	float a=damp(p*vec2(13.,5.));
	float b=damp(p*vec2(172.,14.)+a*.79);
	float scuff=damp(p*93.)+damp(p*340.)*.34;
	float bleed=(a*.44+b*.51+.24*scuff);
	float lime=smoothstep(.49,.52,site.y+.069*b-.056*a);
	float stain=clamp(smoothstep(.73,.99,bleed)+.41*(1.-lime),0.,1.);
	vec3 rust=OUTPUT_IS_SRGB ? vec3(.25,.078,.028) : vec3(.049,.007,.002);
	ALBEDO=mix(tint,rust,stain*.86)*(.7+.28*scuff);
	ROUGHNESS=mix(.39,.17,metal)+.18*a+.22*stain-.1*b;
	METALLIC=metal*.64*(1.-stain);
	SPECULAR=.46;
}
