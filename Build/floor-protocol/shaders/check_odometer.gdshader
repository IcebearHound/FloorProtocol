shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// The two reels share the bottom strip of the enamel artwork. The mesh has
// the zeroes' UV, including the dark space above and below each numeral.
uniform sampler2D ink : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 stroke = vec3(0.,0.,1.);
varying float units;

void vertex() {
	units=step(.30,VERTEX.x);
}

void fragment() {
	vec2 digits=mix(floor(stroke.xy*.1),mod(stroke.xy,vec2(10.)),units);
	float y=clamp((UV.y*1024.-704.)/312.,.001,.999);
	float turn=sign(stroke.y-stroke.x)*step(.5,abs(digits.x-digits.y));
	float strip=y+turn*stroke.z;
	float digit=mix(digits.x,digits.y,step(1.,strip)+1.-step(0.,strip));
	// Never take a mip derivative across the wrap boundary.
	float offset=152.*digit-2.*step(.5,digit);
	vec2 point=vec2(UV.x+offset/1536.,(704.+fract(strip)*312.)/1024.);
	vec3 paint=textureGrad(ink,point,dFdx(UV),dFdy(UV)).rgb*COLOR.rgb;
	float vignette=1.-.51*smoothstep(.27,.5,abs(y-.5));
	ALBEDO=paint*vignette;
	ROUGHNESS=.395;
	METALLIC=.05;
	EMISSION=paint*(.33*vignette);
}
