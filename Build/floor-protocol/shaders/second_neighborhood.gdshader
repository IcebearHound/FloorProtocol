shader_type canvas_item;
render_mode unshaded;

// Two independent horizons. The upper estate has occupants even where
// its counterpart below has no light. Drive every cue from the story clock.
uniform sampler2D below : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D above : source_color, filter_linear_mipmap, repeat_disable;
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

vec3 falling_city(vec2 p, float t) {
	float drag = smoothstep(0.1, 4.83, t);
	float crush = smoothstep(3.77, 5.22, t);
	// The camera lifts. Near walls slide faster than the vanishing point.
	vec2 ground = (p - 0.5) * (0.958 - 0.079*drag) + vec2(0.5, 0.524 - 0.166*drag);
	ground.x += (ground.x - 0.5) * (ground.y - 0.5) * (0.034 + 0.079*drag);
	vec3 street = texture(below, ground).rgb;
	float near_roof = smoothstep(0.217, 0.47, abs(ground.x - 0.5));
	float roof = smoothstep(0.448 - 0.16*near_roof, 0.506 - 0.132*near_roof, ground.y);
	roof *= 1.0 - smoothstep(0.128, 0.29, street.g);
	roof = max(roof, smoothstep(0.49, 0.541, ground.y));

	float slide = smoothstep(0.05, 4.37, t);
	vec2 sky = vec2(0.485 + (p.x - 0.5)*(0.902 - 0.10*slide), 0.108 + 0.703*slide + 0.046*crush - p.y*0.885);
	// Very slight buckle, not a mirrored copy or a screen-wide glitch.
	sky.y += drag*(0.022*cos((p.x - 0.5)*7.0) + 0.011*p.x);
	sky.x += 0.005*drag*sin(5.2*sky.y + 0.84*t);
	vec3 second = texture(above, sky).rgb;
	float masonry = 1.0 - smoothstep(0.34, 0.685, second.g);
	float veil = max(masonry, smoothstep(0.32, 0.514, sky.y));
	veil *= smoothstep(0.179, 0.374, sky.y) * (1.0 - roof);
	float lamps = smoothstep(0.069, 0.277, second.r - second.g);
	float wave = 2.4 + abs(p.x - 0.5)*2.52 + 0.28*sky.y + 0.153*dust(floor(sky*vec2(46.0, 18.0)));
	float switch_on = smoothstep(wave, wave + 0.18, t);
	second *= mix(vec3(0.60,0.77,0.80), vec3(1.12,1.0,0.90), lamps);
	second *= mix(1.0, 0.105 + 0.895*switch_on, lamps);
	second += vec3(0.036,0.095,0.103) * (1.0 - masonry) * (1.0 - lamps);
	street *= vec3(1.0) - drag * vec3(0.24,0.21,0.18);
	vec3 col = mix(street, second, veil);
	float throat = (1.0 - smoothstep(0.0, 0.185, abs(ground.y - 0.477))) * (1.0 - roof);
	col += vec3(0.24,0.135,0.056) * throat * crush * (1.0 - veil);
	float specks = rain(p,t,1.0) + rain(p,t,1.86)*0.41;
	col += vec3(0.107,0.14,0.15)*specks;
	return col * (1.0 - smoothstep(5.11,5.37,t));
}

void fragment() {
	vec2 p = UV;
	vec2 edge = (p - 0.5) * vec2(1.12, 0.84);
	float shade = smoothstep(0.037, 0.52, dot(edge, edge));
	float grain = dust(floor(FRAGCOORD.xy) + floor(beat*22.0)) - 0.5;
	if (beat < 0.0) {
		// Through the shop glass, leave the live 3D scene visible.
		COLOR = vec4(0.012,0.024,0.032, mix(0.027 + shade*0.43, 1.0, iris));
	} else {
		vec3 col;
		if (beat < 5.59) {
			col = falling_city(p,beat);
		} else {
			// Hard cut on the relay. The occupied window is upright now.
			float k = smoothstep(5.59,7.2,beat);
			vec2 glass = vec2(0.113,0.617) + (p - 0.5)*(0.215 - 0.024*k);
			col = texture(above,glass).rgb * vec3(0.95,0.84,0.75);
			col *= 1.0 - smoothstep(6.66,7.16,beat);
		}
		col = col * (1.0 - 0.48*shade) + grain*0.018;
		COLOR = vec4(max(col,vec3(0.0)),1.0);
	}
}
