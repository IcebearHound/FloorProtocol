// X: momentary lift, Y: effort of asking. Keep that effort separate from
// the vowel opening; the speaker can be tense between two syllables.
uniform vec2 call_tension = vec2(0.);

vec3 call_startle(vec2 chart, vec4 motion, float region) {
	if (region > .6 || call_tension == vec2(0.)) {
		return vec3(0.);
	}
	float x = abs(chart.x);
	// Follow the sculpt's upper lid and its lash loop together, by at most
	// two millimetres. Leave the lower rim, globe and teeth seated.
	float lid = clamp(-.25 * motion.x, 0., 2.05) * call_tension.x;
	float inner = 1. - smoothstep(15., 46., x);
	float arch = 1. - smoothstep(.22, 1.26, length((vec2(x,chart.y)-vec2(28.,22.))/vec2(24.,13.)));
	float lift = arch * inner * (4.5 * call_tension.x + 1.45 * call_tension.y);
	float pinch = arch * inner * 1.85 * call_tension.y;
	// Draw the ends of the moustache down with the lip corners. No change
	// at the centre seam, even on the rounded second half of the question.
	float corner = motion.w * smoothstep(9.,26.,x) * (1. - smoothstep(12.,33.,abs(chart.y+71.)));
	float depress = corner * (1.32 * call_tension.x + 2.91 * call_tension.y);
	return vec3(-sign(chart.x) * (pinch + .17 * depress), lid + lift - depress, -.12 * lid + .26 * pinch);
}
