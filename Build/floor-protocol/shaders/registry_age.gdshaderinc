// Scalar channels, not colour. In metres: tide marks, local pitting and
// abrasion. The two scales of damp run across one another, not in register.
uniform sampler2D damp : filter_linear_mipmap, repeat_enable;
uniform sampler2D bronze : filter_linear_mipmap, repeat_enable;

vec3 age_fields(vec2 p) {
	float tide = texture(damp, p * vec2(.82,1.34) + vec2(.32,.17)).r;
	float pit = texture(damp, p.yx * vec2(4.1,6.7) + vec2(.08,.65)).r;
	float rub = texture(bronze, p * vec2(3.6,3.1)).g;
	return clamp((vec3(tide,pit,rub)-vec3(.221,.23,.352))*vec3(4.6,4.65,4.3),0.,1.);
}
