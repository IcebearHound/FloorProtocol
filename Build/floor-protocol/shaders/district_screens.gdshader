shader_type spatial;
// The normal campaign and the late-night cut are registered photographs.
// Each spot has its own choreography, even while no one is watching.
uniform sampler2D paper : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D afterprint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int spot = 0;
uniform float offset = 0.0;
uniform float cue = -1.0;
uniform float backlight = 0.62;
#include "res://shaders/advert_fault.gdshaderinc"

float patch(vec2 p, vec2 r) {
	return 1.0 - smoothstep(0.48, 1.0, length(p / r));
}

void fragment() {
	float clock = TIME + offset;
	float period = 8.9 + mod(float(spot) * 1.7, 3.5);
	float t = cue < 0.0 ? mod(clock, period) * 0.69 : cue;
	if (blackout) {
		if (cue < 0.0) { t = fault_time(clock); }
	} else if (backlight <= 0.0) { t = 0.0; clock = 0.0; }
	float fade = 1.0 - smoothstep(1.96, 2.22, t);
	float amount = smoothstep(0.0, 0.32, t) * fade;
	vec2 p = mix(vec2(0.006), vec2(0.994), UV);
	vec2 a = p;
	vec2 b = p;
	vec3 glow = vec3(0.0);
	if (spot == 0) {
		// Whitening: the smile keeps growing after the enamel glint.
		vec2 d = p - vec2(0.457, 0.56);
		float lips = patch(d, vec2(0.342, 0.169));
		float stretch = smoothstep(0.0, 0.87, t) * fade;
		amount = mix(smoothstep(0.1, 0.22, t), smoothstep(0.32, 0.68, t), lips) * fade;
		if (cue < 0.0) {
			a.x -= lips * d.x * stretch * 0.52;
			b += d * lips * (0.42 - 0.48 * stretch + 0.04 * sin(t * 9.0));
		}
		float glint = 1.0 - smoothstep(0.0, 0.054, abs(p.x + d.y * 0.55 - fract(clock * 0.53)));
		glow = vec3(0.55, 0.74, 0.83) * glint * patch(d, vec2(0.18, 0.039));
	} else if (spot == 1) {
		// Real estate: floors switch on in sequence, then go dark together.
		float floor_id = floor((0.673 - p.y) * 26.0);
		float start = clamp(floor_id * 0.074, 0.03, 0.95);
		float windows = smoothstep(0.18,0.245,p.y) * (1.0-smoothstep(0.656,0.69,p.y));
		windows *= smoothstep(0.12,0.17,p.x)*(1.0-smoothstep(0.84,0.9,p.x));
		amount = mix(smoothstep(0.0,0.37,t),smoothstep(start,start+0.08,t),windows) * fade;
		float lit = max(0.0, sin(clock * 3.0 + floor_id * 1.25));
		glow = vec3(0.31,0.16,0.035) * lit * windows;
		b.y += patch(p-vec2(0.50,0.76),vec2(0.092,0.103)) * 0.017 * smoothstep(1.1,1.94,t);
	} else if (spot == 2) {
		// A sea breeze, a glance over the shoulder, then another row of bathers.
		vec2 head = p - vec2(0.448,0.291);
		float hat = patch(head,vec2(0.19,0.124));
		float turn = smoothstep(0.04,0.33,t);
		float sea = smoothstep(0.42,0.65,p.y) * (1.0-smoothstep(0.78,0.89,p.y));
		sea *= 1.0-smoothstep(0.04,0.17,p.x)*(1.0-smoothstep(0.74,0.84,p.x));
		float swell = 0.007 * sin(p.y*65.0 + clock*3.7) * sea;
		a.x += hat*turn*0.046 + swell;
		b.x -= hat*(1.0-turn)*0.045 - swell;
		float row = 0.45 + clamp((p.y-0.4)*2.96,0.0,0.84);
		amount = mix(smoothstep(row,row+0.12,t),turn,hat) * fade;
		b.y += 0.023 * smoothstep(1.19,1.87,t) * sea;
	} else if (spot == 3) {
		// Cat's eyes follow the food. The second blink opens on someone else.
		float x = p.x < 0.415 ? 0.293 : 0.538;
		vec2 d = p - vec2(x,0.408);
		float eye = patch(d,vec2(0.099,0.068));
		float blink = 1.0 - smoothstep(0.0,0.135,abs(t-0.32));
		amount = smoothstep(0.285,0.355,t) * fade;
		a.x += 0.015 * sin(clock*3.3) * eye;
		b.x += (0.024 - 0.048*smoothstep(0.56,0.82,t) + 0.024*smoothstep(1.3,1.42,t))*eye;
		a.y += d.y*eye*blink*2.6;
		b.y += (d.y-0.014)*eye*blink*2.6;
	} else if (spot == 4) {
		// High beams: passengers appear in the gap between two passes of light.
		float beam = patch(p-vec2(0.288,0.607),vec2(0.111,0.072)) + patch(p-vec2(0.612,0.602),vec2(0.17,0.075));
		float surge = smoothstep(0.0,0.28,t) - smoothstep(0.29,0.64,t);
		glow = vec3(0.61,0.82,1.0) * beam * (surge * 2.7 + 0.35 + 0.19*sin(clock*5.0));
		amount = smoothstep(0.22,0.34,t)*fade;
		if (cue < 0.0) {
			a += (p-vec2(0.52,0.34)) * 0.025 * (sin(clock*1.8)-1.0);
			b -= (p-vec2(0.56,0.465)) * 0.125 * smoothstep(0.32,1.93,t) * smoothstep(0.15,0.46,p.y);
		}
	} else if (spot == 5) {
		// Bedding: rise from the pillows, then alternating hand strikes.
		float rise = smoothstep(0.07,0.99,t);
		float cloth = patch(p-vec2(0.57,0.555),vec2(0.53,0.409));
		a.y += 0.017 * sin(clock*3.0) * cloth;
		b.y -= (1.0-rise)*0.286*cloth;
		float hand = p.x<0.55 ? 0.41 : 0.698;
		vec2 d = p-vec2(hand,0.55);
		float slap = 1.0-smoothstep(0.0,0.19,abs(t-(p.x<0.55 ? 1.17 : 1.64)));
		// On contact the cloth jolts under each palm without enlarging it.
		vec2 impact = cue < 0.0 ? d * 0.48 : vec2(0.0,0.018);
		b -= impact * patch(d,vec2(0.185,0.26)) * slap;
		amount = mix(smoothstep(0.0,0.33,t),smoothstep(0.21,0.48,t),cloth)*fade;
	} else if (spot == 6) {
		// ECG: the last moving pulse reaches the bezel, then the readout dies.
		vec2 d = p - vec2(0.656,0.353);
		float beat = pow(max(0.0,cos(clock*7.54)),6.0);
		a -= d * patch(d,vec2(0.092,0.148)) * 0.27 * beat;
		if (blackout) { b -= d * patch(d,vec2(0.092,0.148)) * 0.27 * beat; }
		float sweep = 0.54 + 0.31*fract(clock*1.2);
		float bar = patch(p-vec2(sweep,0.55),vec2(0.032,0.117));
		amount = smoothstep(0.26,0.36,t)*fade;
		glow = vec3(0.1,0.82,0.2) * bar * (1.0-amount);
		amount *= 1.0-0.48*(1.0-smoothstep(0.0,0.08,abs(t-1.43)));
	} else {
		// The bottle fills with ink from the bottom as hands break the surface.
		float lake = 1.0-smoothstep(0.5,0.65,p.x);
		float flood = 1.05 - 1.03*smoothstep(0.0,1.15,t);
		amount = mix(smoothstep(flood-0.04,flood+0.02,p.y),smoothstep(0.54,0.91,t),lake)*fade;
		float ripple = lake * smoothstep(0.62,0.83,p.y);
		a.y += ripple * 0.009*sin(109.0*p.y+clock*4.0);
		b.y -= ripple * ((1.0-smoothstep(0.39,1.29,t))*0.205 + 0.027*sin(23.0*p.x+9.0*t));
	}
	vec2 origin = vec2(float(spot % 2),float((spot / 2) % 2)) * 0.5;
	// During a blackout none of the eight spots can fade back to the
	// daytime print, even on the last frame of a sighting.
	vec3 color = vec3(0.0);
	if (!blackout) {
		color = texture(paper,origin+0.5*clamp(a,vec2(0.005),vec2(0.995))).rgb;
	}
	if (blackout || amount > 0.0) {
		vec3 next = texture(afterprint,origin+0.5*clamp(b,vec2(0.005),vec2(0.995))).rgb;
		color = blackout ? next : mix(color,next,amount);
	}
	if (blackout) { glow *= 0.18; }
	ALBEDO = color * (blackout ? 0.12 : 0.36);
	ROUGHNESS = 0.51;
	SPECULAR = blackout ? 0.06 : 0.21;
	EMISSION = (color * (1.39+glow) + glow * 0.11) * (blackout ? residual_light(clock) : backlight);
}
