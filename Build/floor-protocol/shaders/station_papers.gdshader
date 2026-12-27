shader_type spatial;
render_mode cull_disabled, specular_disabled;

// The original sheet carries the unprinted back. UVs for these indexed
// triangles occupy little scraps of an atlas, unlike the full-size print.
uniform vec3 stock_size;
uniform vec3 stock_centre;
uniform bool plan;
uniform float close_exposure;
uniform sampler2D blue : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D paper : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D print_ink : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	if (stock_size.x > 0.) {
		UV = (VERTEX.xz - stock_centre.xz) / stock_size.xz + .5;
	}
}

// Scale the existing three hospital illustrations as one block. The
// horizontal rules still divide the heading, instructions and two entries.
float hospital_row(float y) {
	if (y < .15) return y;
	if (y < .535) return mix(.15, .556, (y - .15) / .385);
	if (y < .624) return mix(.556, .683, (y - .535) / .089);
	return mix(.683, 1., (y - .624) / .376);
}

vec3 srgb(vec3 c) {
	return OUTPUT_IS_SRGB ? c : pow(max(c, vec3(0.)), vec3(.45455));
}

void fragment() {
	vec3 fibres = srgb(texture(paper, UV).rgb);
	float tooth = clamp(.98 + 1.55 * (fibres.g - .78), .70, 1.10);
	vec3 shade = fibres * .91;
	if (stock_size.x == 0. && FRONT_FACING && UV.x >= 0.) {
		if (plan) {
			vec3 cyanotype = srgb(texture(blue, UV).rgb);
			vec4 ink = texture(print_ink, UV);
			shade = mix(cyanotype * 1.12, srgb(ink.rgb) * tooth, ink.a);
			// Shadow of the turned corner, on the print below it.
			vec2 mm = UV * vec2(216.4, 275.4);
			float corner = max(mm.x, mm.y);
			shade *= .69 + .31 * smoothstep(18., 24., corner);
		} else {
			vec2 at = vec2(UV.x, hospital_row(UV.y));
			shade = srgb(texture(print_ink, at).rgb) * tooth * 1.07;
		}
	}
	// Only ViewArms' own two-layer close-up lens needs a contrast floor.
	// Retain the live key, hand shadow and edge lighting. In the district
	// and inspection bench both faces receive normal incident light.
	vec3 colour = OUTPUT_IS_SRGB ? shade : pow(shade, vec3(2.2));
	float lift = (CAMERA_VISIBLE_LAYERS & 0xfffffu) == 3u ? close_exposure : 0.;
	if (!OUTPUT_IS_SRGB) lift = pow(lift, 2.2);
	EMISSION = colour * lift;
	ALBEDO = colour * (1. - lift);
	ROUGHNESS = .97;
}
