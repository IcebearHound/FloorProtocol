shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 local;
void vertex() { local = VERTEX; }
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 r = reflect(-VIEW,n);
	float fresnel = pow(1. - clamp(dot(n,VIEW),0.,1.), 3.);
	float grain = fract(sin(dot(floor(local.xy * 182.),vec2(19.29,71.83))) * 3912.7);
	vec3 dye = pow(COLOR.rgb,vec3(1.78));
	if (local.z < -.118 && local.z > -.134) {
		float wash = .5 + .5*sin(local.x*.85+local.y*.72 + VIEW.x*.95);
		dye *= mix(vec3(.45,.56,.79),vec3(1.19,1.13,1.07),wash);
	}
	float glass = step(.224,local.z) + step(local.z,-.175);
	float bevel = 1. - abs(n.z);
	float strip = pow(max(.0,dot(r,normalize(vec3(-.86,.62,.91)))),10.);
	float side = pow(max(.0,dot(r,normalize(vec3(.86,-.23,.29)))),9.);
	float shine = .16 + .62 * strip + .52 * side;
	// A narrow highlight travels along the actual bevel even in unlit halls.
	ALBEDO = dye * (.92+.08*grain);
	METALLIC = .64 - .35*glass;
	ROUGHNESS = mix(.37,.115,glass) + .023*grain;
	EMISSION = dye * (.22 + shine * (.38 + bevel)) +
		vec3(.73,.84,1.) * (strip*.11 + fresnel*.11) +
		vec3(1.,.84,.62) * side*.068;
}
