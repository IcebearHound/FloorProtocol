shader_type spatial;

// The two ends remain seated in the jack and the set. Uncoil near the
// mouthpiece first, then let the middle lift clear of the table.
uniform vec3 takeup = vec3(0.0);
uniform float raised : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	float t = UV.x;
	float w = t*t*(3.0-2.0*t);
	w = mix(w, t, 0.51);
	VERTEX += takeup * w;
	VERTEX += vec3(-0.076, 0.014, 0.051) * (t - t*t) * (4.0 * raised);
}

void fragment() {
	ALBEDO = vec3(0.012, 0.009, 0.007);
	ROUGHNESS = 0.4;
	SPECULAR = 0.36;
}
