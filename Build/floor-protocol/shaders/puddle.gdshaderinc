// Short, expanding crowns stop moving as the front passes. Vary the
// centre and interval, so a single patch of water never pulses in sync.
float drop_rings(vec2 position) {
	vec2 tile = position * 2.35;
	vec3 grain = fract(floor(tile).xyx * vec3(.1031, .1030, .0973));
	grain += dot(grain, grain.yxz + 33.33);
	vec3 seed = fract((grain.xxy + grain.yzz) * grain.zyx);
	float time = TIME * (.86 + .72 * seed.z) + seed.x;
	float t = fract(time) * 2.88;
	vec2 centre = .31 + .38 * fract(seed.xy + floor(time) * vec2(.618, .41));
	// Catch the raised lip and its smaller wake on one side of the
	// drop, not a uniform white outline stamped on the stone.
	vec2 ray = fract(tile) - centre;
	float radius = length(ray);
	float crest = radius - t * (.165 + .097 * seed.y);
	float lip = 1. - smoothstep(.003, .024, abs(crest));
	float wake = (1. - smoothstep(.003, .017, abs(crest + .052))) * smoothstep(.29, .51, t);
	float side = dot(ray, vec2(.42,.885)) / max(.005, radius);
	float arc = .23 + .77 * side * side;
	return (lip + wake * .42) * arc * max(0., 1. - t);
}
