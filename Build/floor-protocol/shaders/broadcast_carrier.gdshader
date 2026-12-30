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
	vec3 ink = mix(vec3(0.03, 0.11, 0.14), vec3(0.67, 0.88, 0.79), grain * roll);
	float amount = 0.045 + mod(line, 2.0) * 0.036 + edge * 0.29 + roll * 0.06;
	ink = mix(ink, vec3(0.09, 0.14, 0.14) * grain, interference);
	COLOR = vec4(ink, mix(amount, 1.0, interference));
}
