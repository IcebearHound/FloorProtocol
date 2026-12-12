shader_type canvas_item;
render_mode unshaded;

// x stamina, y hydration, z satiety, w health. No screen copy or textures needed.
uniform vec4 strengths = vec4(0.0);
uniform float effect_time = 0.0;
uniform vec4 stamina_color : source_color = vec4(0.035, 0.065, 0.045, 1.0);
uniform vec4 stamina_rim_color : source_color = vec4(0.48, 0.60, 0.36, 1.0);
uniform vec4 hydration_color : source_color = vec4(0.12, 0.42, 0.64, 1.0);
uniform vec4 hunger_color : source_color = vec4(0.52, 0.30, 0.08, 1.0);
uniform vec4 health_color : source_color = vec4(0.56, 0.025, 0.035, 1.0);

void fragment() {
	vec2 uv = UV;
	vec2 nearest = min(uv, vec2(1.0) - uv);
	float edge_distance = min(nearest.x, nearest.y);
	// Exactly transparent across the middle 56% in each dimension, at any severity.
	float edge = 1.0 - smoothstep(0.0, 0.22, edge_distance);
	float narrow_edge = 1.0 - smoothstep(0.0, 0.10, edge_distance);
	float corner = (1.0 - smoothstep(0.0, 0.30, nearest.x))
		* (1.0 - smoothstep(0.0, 0.30, nearest.y));
	float t = effect_time;

	// Slow breathing tunnel, wavering waterline, warm irregular hunger, double heartbeat.
	float breath_cycle = 0.5 + 0.5 * sin(t * 2.6);
	float breath = 0.44 + 0.56 * breath_cycle;
	float water_wave = 0.5 + 0.5 * sin(edge_distance * 100.0
		+ sin(uv.x * 22.0 + t * 0.7) * 2.0 + sin(uv.y * 18.0) - t * 1.8);
	float hunger_mottle = 0.5 + 0.5 * sin(uv.x * 47.0 + sin(uv.y * 33.0) * 2.0 + t * 0.45)
		* sin(uv.y * 39.0 + sin(uv.x * 28.0) + t * 0.3);
	float beat_phase = fract(t * 1.15);
	float beat_a = exp(-pow((beat_phase - 0.16) * 16.0, 2.0));
	float beat_b = 0.55 * exp(-pow((beat_phase - 0.38) * 20.0, 2.0));
	float heartbeat = 0.72 + 0.28 * max(beat_a, beat_b);

	// Boost moderate fatigue, too: the original smooth severity curve alone
	// made 15-25% stamina almost invisible against the dim world.
	float fatigue = sqrt(max(strengths.x, 0.0));
	float breathing_edge = 1.0 - smoothstep(0.0, 0.19 + 0.03 * breath_cycle, edge_distance);
	float stamina_dark = fatigue * breathing_edge * (0.50 + corner * 0.12) * breath;
	// A soft sage rim is visible even when a dark scene masks the tunnel effect.
	float stamina_rim = fatigue * (1.0 - smoothstep(0.005, 0.055, edge_distance))
		* (0.03 + 0.15 * breath);
	float stamina = stamina_dark + stamina_rim;
	float hydration = strengths.y * (edge * (0.19 + water_wave * 0.16) + narrow_edge * 0.10);
	float hunger = strengths.z * edge * (0.21 + hunger_mottle * 0.16 + corner * 0.08);
	float health = strengths.w * edge * (0.48 + corner * 0.18) * heartbeat;
	float total = stamina + hydration + hunger + health;
	vec3 tint = (stamina_color.rgb * stamina_dark + stamina_rim_color.rgb * stamina_rim
		+ hydration_color.rgb * hydration
		+ hunger_color.rgb * hunger + health_color.rgb * health) / max(total, 0.0001);
	// Multiple warnings remain readable and never compound to an opaque border.
	float alpha = min(0.68, 1.0 - (1.0 - stamina) * (1.0 - hydration)
		* (1.0 - hunger) * (1.0 - health));
	COLOR = vec4(tint, alpha);
}
