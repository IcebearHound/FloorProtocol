// Short, expanding crowns stop moving as the front passes. Vary the
// centre and interval, so a single patch of water never pulses in sync.
float drop_rings(vec2 position, vec2 footprint) {
	float cells_per_metre = 2.35;
	vec2 tile = position * cells_per_metre;
	vec3 grain = fract(floor(tile).xyx * vec3(.1031, .1030, .0973));
	grain += dot(grain, grain.yxz + 33.33);
	vec3 seed = fract((grain.xxy + grain.yzz) * grain.zyx);
	float time = TIME * (.86 + .72 * seed.z) + seed.x;
	float t = fract(time) * 2.88;
	if (t >= 1.) return 0.;
	vec2 centre = .31 + .38 * fract(seed.xy + floor(time) * vec2(.618, .41));
	// Catch the raised lip and its smaller wake on one side of the
	// drop, not a uniform white outline stamped on the stone.
	vec2 ray = fract(tile) - centre;
	float radius = length(ray);
	float crest = radius - t * (.165 + .097 * seed.y);
	// Filter across the ring, not along it. Preserve the integrated
	// highlight when a pixel covers more than the original narrow crest.
	vec2 radial = ray / max(.005, radius);
	float half_pixel = min(.10, .5 * cells_per_metre * dot(abs(radial), footprint));
	float lip_width = max(.024, half_pixel);
	float wake_width = max(.017, half_pixel);
	float lip = (1. - smoothstep(.003, lip_width, abs(crest))) * (.027 / (.003 + lip_width));
	float wake = (1. - smoothstep(.003, wake_width, abs(crest + .052))) * (.020 / (.003 + wake_width)) * smoothstep(.29, .51, t);
	float side = dot(radial, vec2(.42,.885));
	float arc = .23 + .77 * side * side;
	return (lip + wake * .42) * arc * (1. - t);
}
