shader_type spatial;
render_mode unshaded;

// The aperture and its fine safety wires are fixed to the service wall.
// Project the view through them to a tiled room another two metres back.
uniform sampler2D hall : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec2 pane;
varying vec3 ray;

void vertex() {
	pane = VERTEX.xy;
	ray = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz - CAMERA_POSITION_WORLD;
}

void fragment() {
	vec2 slope = vec2(-ray.x, ray.y) / max(ray.z, .1);
	vec2 wall = pane + 2.1 * slope;
	vec2 uv = vec2(.5, .49) + wall * vec2(.052, -.156);
	vec2 edge = smoothstep(vec2(.39), vec2(.50), abs(uv - .5));
	vec3 old_tiles = texture(hall, uv).rgb;
	if (OUTPUT_IS_SRGB) old_tiles *= old_tiles;
	old_tiles *= .76 * (1. - max(edge.x, edge.y));

	vec2 lattice = vec2(pane.x - pane.y, pane.x + pane.y) / .081;
	vec2 blur = max(fwidth(lattice), vec2(.001));
	vec2 wire = (1. - smoothstep(vec2(.009), .009 + blur, abs(fract(lattice) - .5)))
			* min(vec2(1.), .035 / blur);
	float rim = smoothstep(.72, 1.07, abs(pane.y));
	vec3 col = mix(old_tiles, vec3(.008,.018,.016), .42*max(wire.x,wire.y) + .28*rim);
	col += vec3(.007,.013,.014) * smoothstep(.35, 2., abs(slope.x));
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(col) : col;
}
