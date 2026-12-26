shader_type spatial;
render_mode specular_schlick_ggx;

// Repaired terrazzo in the closed bay. The lamp pools stay where the
// original fluorescent troughs are; only the real inspection beam moves
// from standby to full power. Local metres keep the joints off the camera.
varying vec2 bay;
void vertex() {
	bay = VERTEX.xz + vec2(20.8, 3.65);
}
float grain(vec2 at) {
	vec3 v = fract(at.xyx * vec3(.1031, .113, .0973));
	v += dot(v, v.yzx + 19.19);
	return fract((v.x + v.y) * v.z);
}
float joints(vec2 at, float width, vec2 aa) {
	vec2 edge = abs(fract(at) - .5);
	vec2 line = smoothstep(vec2(.5-width)-aa, vec2(.5-width)+aa, edge);
	return max(line.x, line.y);
}
void fragment() {
	vec2 tile = bay / .60;
	vec2 aa = clamp(.5*fwidth(tile), vec2(.0005), vec2(.15));
	float grout = joints(tile, .006, aa);
	float relief = joints(tile*6., .019, aa*6.) * (1.-smoothstep(.022,.08,max(aa.x,aa.y)));
	float pits = grain(floor(bay*87.))-.5;
	float wear = .82 + .26*grain(floor(tile)) + .22*pits*(1.-smoothstep(.003,.015,max(aa.x,aa.y)));
	vec3 stone = vec3(.139,.166,.182)*wear*(1.-.56*grout-.14*relief);
	float margin = min(bay.y,7.3-bay.y);
	stone *= .53+.47*smoothstep(.0,.74,margin);
	float strip = abs(abs(bay.y-3.65)-1.44);
	float lamp = (.53+.47*cos(bay.x*1.57-.67))*exp(-strip*strip*.87);
	vec3 bounce = stone*(.044+.091*lamp)*(1.-.64*smoothstep(9.,25.,bay.x));
	ALBEDO = OUTPUT_IS_SRGB ? .93*sqrt(stone) : stone;
	EMISSION = OUTPUT_IS_SRGB ? .79*sqrt(bounce) : bounce;
	ROUGHNESS = clamp(.62+.22*grout+.07*relief-.087*wear,.46,.92);
	SPECULAR = .29;
}
