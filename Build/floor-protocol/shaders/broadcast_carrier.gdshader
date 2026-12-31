shader_type canvas_item;
render_mode unshaded;

// Transparent CCTV line carrier. No screen copy or second world render.
uniform float seconds;
uniform float interference;

void fragment() {
	float line = floor(UV.y * 450.0);
	float tick = floor(seconds * 18.0);
	float grain = fract(sin(dot(vec2(line, tick), vec2(17.11, 0.131))) * 4131.78);
	float roll = 1.0 - smoothstep(0.0, 0.085, abs(fract(UV.y + seconds * 0.16) - 0.5));
	float edge = smoothstep(0.27, 0.72, length(UV - vec2(0.5)));
	vec3 ink = mix(vec3(0.035, 0.055, 0.105), vec3(0.58, 0.65, 0.75), grain * roll);
	float amount = 0.035 + mod(line, 2.0) * 0.018 + edge * 0.22 + roll * 0.028;
	ink = mix(ink, vec3(0.36, 0.40, 0.50) * grain, interference);
	COLOR = vec4(ink, mix(amount, 0.26, interference));
}
