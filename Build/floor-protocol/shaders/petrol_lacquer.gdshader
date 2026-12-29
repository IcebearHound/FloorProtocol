shader_type spatial;

// The B02 coating is local to the petrol station. Read uncorrected scans:
// the folded panels use only value, rust and chips from the weathering;
// on pump casings preserve the steel, switches, nozzles and original meter.
uniform sampler2D stock : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float pitch = 0.;
uniform vec3 pigment;

void fragment() {
	vec2 uv = UV;
	if (pitch > 0.) {
		uv.x = (uv.x - .5) * pitch;
	}
	vec3 scan = texture(stock, uv).rgb;
	vec3 paint;
	if (pitch > 0.) {
		float grain = dot(scan - vec3(.129,.33,.274), vec3(.38,.52,.1));
		float oxide = smoothstep(.005,.135,scan.r - scan.b);
		float nick = smoothstep(.49,.72,scan.g);
		paint = pigment + grain * vec3(.88,.72,.62);
		paint = mix(paint,vec3(.42,.235,.106),oxide);
		paint = mix(paint,vec3(.81,.76,.64),nick);
		METALLIC = .12 + .48 * nick;
		ROUGHNESS = .56 + .26 * oxide - .18 * nick;
	} else {
		float casing = smoothstep(.025,.16,min(scan.g,scan.b) - scan.r);
		float value = clamp(max(scan.g,scan.b) / .43,.12,1.38);
		paint = mix(scan,pigment * value,casing);
		METALLIC = .28 - .15 * casing;
		ROUGHNESS = .66 - .12 * casing;
	}
	paint = clamp(paint,vec3(.005),vec3(1.));
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(paint,vec3(2.2));
}
