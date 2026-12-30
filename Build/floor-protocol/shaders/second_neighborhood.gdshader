shader_type canvas_item;
render_mode unshaded;

// The street, overturned roofs and final room are all live, behind this pane.
// The overlay adds only the pressure front, lens edges and the relay blackout.
uniform float beat = -1.0;
uniform float iris : hint_range(0.0, 1.0) = 0.0;

float dust(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(0.1031, 0.11369, 0.13787));
	h += dot(h, h.yzx + 19.19);
	return fract((h.x + h.y) * h.z);
}

// A few suspended streaks turn upward with the pressure front; no flicker.
float rain(vec2 p, float t, float scale) {
	vec2 grid = vec2(p.x + 0.017*p.y, p.y) * vec2(155.0, 4.5) * scale;
	float lane = dust(vec2(floor(grid.x), scale));
	grid.y += (0.58 + lane) * (t * -2.2 + 5.5 * pow(max(0.0, t - 0.33), 1.15));
	float drop = dust(floor(grid));
	vec2 cell = fract(grid) - vec2(0.17 + lane*0.66, 0.5);
	float width = 1.0 - smoothstep(0.0, 0.086, abs(cell.x));
	return width * (1.0 - smoothstep(0.0, 0.13, abs(cell.y))) * step(0.88, drop);
}

void fragment() {
	vec2 p = UV;
	vec2 edge = (p - 0.5) * vec2(1.12, 0.84);
	float shade = smoothstep(0.037, 0.52, dot(edge, edge));
	vec3 tint = vec3(0.012, 0.024, 0.032);
	float dim = 0.027 + shade*0.43;
	if (beat >= 0.0) {
		float front = smoothstep(0.0, 1.9, beat);
		float specks = rain(p,beat,1.0) + rain(p,beat,1.86)*0.41;
		float cut = smoothstep(5.11,5.37,beat);
		float closeup = step(5.59,beat);
		float blackout = mix(cut,smoothstep(6.66,7.08,beat),closeup);
		float mist = (1.0-closeup)*front;
		dim += 0.108*mist + 0.13*shade*front;
		float drops = specks*mist*0.43;
		tint = mix(tint,vec3(0.48,0.67,0.72),drops);
		dim += drops*0.61;
		tint *= 1.0-blackout;
		dim = mix(dim,1.0,blackout);
	}
	COLOR = vec4(tint*(1.0-iris),mix(dim,1.0,iris));
}
