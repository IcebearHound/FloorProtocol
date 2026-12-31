shader_type spatial;
// All three impressions use the same sheet of glass and the same lamp.
uniform sampler2D paper : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ink : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D afterprint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 crop; // xy: position on press sheet, zw: panel size
uniform int print_id = -1;
uniform float backlight = 0.55;
uniform float cue = -1.0; // negative: unattended; otherwise time on the print's shutter
uniform vec3 contact_crop = vec3(0.0,0.0,1.0);
#include "res://shaders/advert_fault.gdshaderinc"

// The type stays registered while the face pushes through the glass.
vec2 moving_print(vec2 uv, float t) {
	vec2 center = vec2(0.50, 0.46);
	if (print_id == 0) center = vec2(0.51, 0.40); // raincoat
	if (print_id == 3) center = vec2(0.65, 0.30); // lock
	if (print_id == 7) center = vec2(0.54, 0.36); // parcel
	float lunge = 1.0 - 0.65 * smoothstep(1.29, 1.78, t);
	if (cue < 0.0) {
		lunge = smoothstep(0.32, 0.93, t) - 0.65 * smoothstep(1.13, 1.78, t);
		lunge += 0.72 * smoothstep(1.77, 1.96, t);
	}
	if (print_id == 2 || print_id == 5) {
		// Each pupil searches the street, then both snap to the middle.
		bool left = uv.x < 0.5;
		center = vec2(left ? 0.263 : 0.784, 0.443);
		if (print_id == 5) center = left ? vec2(0.204, 0.523) : vec2(0.801, 0.55);
		float glance = -1.0 + 2.0 * smoothstep(0.54, 0.72, t) - smoothstep(1.24, 1.34, t);
		float pupil = 1.0 - smoothstep(0.06, 0.166, length((uv - center) * vec2(1.0, 1.5)));
		return uv - pupil * (vec2(0.045 * glance, 0.0) + (uv - center) * lunge * 0.32);
	}
	vec2 d = uv - center;
	float bulge = 1.0 - smoothstep(0.09, 0.375, length(d * vec2(1.0, 1.32)));
	if (print_id == 6 || print_id == 4) {
		// The clock hands and the hair in the soup wind backwards.
		float a = lunge * bulge * 0.95;
		d = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a))) * d;
	}
	return center + d * (1.0 - 0.35 * bulge * lunge);
}

// These two still photographs have no second sheet. Let the negative
// slip out of register inside the mirror or over the couple, not the type.
vec3 slipped_negative(vec2 uv, vec3 original, float clock) {
	bool mirror = crop.x < 0.25;
	vec2 center = mirror ? vec2(0.49, 0.19) :
		(uv.x < 0.49 ? vec2(0.34, 0.40) : vec2(0.65, 0.36));
	vec2 radius = mirror ? vec2(0.40, 0.116) : vec2(0.154, 0.127);
	vec2 d = (uv - center) / radius;
	float mask = 1.0 - smoothstep(0.62, 1.0, length(d));
	vec2 slip = vec2(0.043 * sin(1.31 * clock + center.x * 7.0), 0.014 * cos(clock));
	vec2 other = clamp(uv + slip * mask, vec2(0.009), vec2(0.991));
	vec3 negative = 1.0 - texture(paper, crop.xy + other * crop.zw).rgb;
	return mix(original, negative * vec3(0.51, 0.67, 0.86), 0.79 * mask);
}

void fragment() {
	vec2 uv = mix(vec2(0.009), vec2(0.991), UV);
	float clock = TIME + float(print_id) * 3.71;
	vec3 color;
	if (blackout && print_id >= 0) {
		float t = cue < 0.0 ? fault_time(clock) : cue;
		vec2 q = moving_print(contact_crop.xy + uv * contact_crop.z, t);
		color = texture(afterprint, crop.xy + clamp(q, vec2(0.009), vec2(0.991)) * crop.zw).rgb;
	} else {
		color = texture(paper, crop.xy + uv * crop.zw).rgb;
		if (blackout) { color = slipped_negative(uv, color, clock); }
	}
	if (!blackout && print_id >= 0 && print_id < 4 && backlight > 0.0) {
		// Plate coordinates in the illustrator's 600 x 900 point grid.
		vec2 p = uv * vec2(600.0, 900.0);
		float opacity = 1.0;
		if (print_id == 0) {
			// At the shelter only the reflection has company. It closes
			// the distance in small steps, then slips behind the first coat.
			float t = mod(TIME, 12.0);
			float walk = smoothstep(1.0, 9.2, t);
			p.x -= 185.0 - 345.0 * walk + 3.0 * sin(0.18 * p.y + TIME * 3.0);
			p.y += 3.2 * sin(walk * 48.0);
			opacity = smoothstep(0.09, 0.26, walk) * (1.0 - smoothstep(0.69, 0.96, walk));
		} else if (print_id == 1) {
			// A print blooms on the inside of the drum and slides down.
			float t = mod(TIME, 9.0);
			float press = smoothstep(1.7, 3.0, t);
			p.y += 24.0 - 86.0 * smoothstep(4.3, 7.9, t);
			p.x += 12.0 * sin(t * 0.9);
			opacity = press * (1.0 - smoothstep(5.7, 7.8, t));
		} else if (print_id == 2) {
			// The visitor steps into the RIGHT window, waits, then ducks.
			float t = mod(TIME, 10.0);
			vec2 window = abs(p - vec2(443.0, 509.0));
			opacity = 1.0 - smoothstep(29.0, 30.0, max(window.x - 5.0, window.y));
			p.x += 64.0 * (1.0 - smoothstep(1.2, 3.6, t)) + 3.0 * sin(2.0 * t);
			p.y -= 69.0 * smoothstep(6.9, 7.55, t);
		} else {
			// The spare shadow swings out from beneath the first one.
			float t = mod(TIME, 11.0);
			float split = smoothstep(1.5, 5.4, t) - smoothstep(7.3, 10.5, t);
			float angle = split * (0.39 + 0.025 * sin(t * 3.8));
			vec2 pivot = vec2(365.0, 349.0);
			p = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle))) *
				(p - pivot - vec2(101.0, 9.0) * split) + pivot;
			opacity = smoothstep(0.0, 0.16, split);
		}
		vec2 sample_uv = clamp(p / vec2(600.0, 900.0), vec2(0.01), vec2(0.99));
		vec4 second = texture(ink, crop.xy + sample_uv * crop.zw);
		color = mix(color, second.rgb, opacity * second.a);
	}
	if (!blackout && print_id >= 0 && backlight > 0.0) {
		// Stagger unattended shutters. A close-up cuts straight to the hit.
		float id = float(print_id);
		float t = cue < 0.0 ? mod(clock, 10.8 + mod(id, 3.0)) : cue;
		if (t > 0.0 && t < 2.22) {
			float shutter = smoothstep(0.0, 0.25, t) - smoothstep(2.02, 2.22, t);
			float line = shutter * 1.16 - 0.08 - uv.y;
			float seam = 1.0 - smoothstep(0.0, 0.075, abs(line));
			vec2 q = moving_print(contact_crop.xy + uv * contact_crop.z, t);
			q.x += seam * 0.06 * sin(floor(uv.y * 94.0) * 18.0);
			vec3 other = texture(afterprint, crop.xy + clamp(q, vec2(0.009), vec2(0.991)) * crop.zw).rgb;
			color = mix(color, other, smoothstep(-0.03, 0.03, line)) * (1.0 - 0.83 * seam);
		}
	}
	// A fine exposed diffuser at the inner lip. Limit reflected sunlight;
	// white stock should still carry ink on the south-facing shops.
	vec2 edge = min(UV, vec2(1.0) - UV) * vec2(1.0, 1.5);
	float rim = min(edge.x, edge.y);
	float leak = 1.0 - smoothstep(0.003, 0.007, rim);
	ALBEDO = color * (blackout ? 0.14 : 0.56);
	ROUGHNESS = 0.46;
	SPECULAR = blackout ? 0.06 : 0.29;
	if (blackout) { leak *= 0.12; }
	EMISSION = (color * 1.26 + vec3(1.65, 1.39, 0.95) * leak) * (blackout ? residual_light(clock) : backlight);
}
