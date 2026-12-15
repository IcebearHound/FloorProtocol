shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

uniform sampler2D palm : filter_linear_mipmap, repeat_disable;
uniform bool mirror;
uniform bool inverted;
uniform bool thermal;
uniform float centre_y;
uniform float pitch;
varying float offset_y;

void vertex() {
	offset_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - centre_y;
}

void fragment() {
	// Break the print at the cracks between the slats, not across the gap.
	float joint = pitch * (.5 - abs(fract(offset_y / pitch + .5) - .5));
	vec2 uv = vec2(mirror ? 1.0 - UV.x : UV.x, UV.y);
	float ridges = texture(palm, uv).r;
	float body = textureLod(palm, uv, 4.25).r;
	float wet = smoothstep(.003, .007, joint);
	if ((!thermal && inverted) || wet < .01 || max(body, ridges) < .022) {
		discard;
	}
	vec3 color;
	if (thermal) {
		float pressure = smoothstep(.025, .54, .74*body + .26*ridges);
		vec3 edges = inverted ? vec3(1., .43, .13) : vec3(.86, .16, .31);
		vec3 core = inverted ? vec3(1., 1., .84) : vec3(1., .75, .28);
		color = mix(edges, core, pressure);
		ALPHA = wet * smoothstep(.02, .28, body + .36*ridges);
	} else {
		float water = smoothstep(.05, .63, ridges);
		color = mix(vec3(.14,.19,.19),vec3(.85,.88,.79),water);
		ALPHA = wet * min(.92,body*.64 + ridges*.91);
	}
	ALBEDO = OUTPUT_IS_SRGB ? color : pow((color + .055) / 1.055, vec3(2.4));
}
