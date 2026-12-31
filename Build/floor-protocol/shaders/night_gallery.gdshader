shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// The last visible course lies beyond the three ranks of modelled steel.
// Fold alternate courses; no wrap or mip bleed between neighbouring bays.
uniform sampler2D plate : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec2 corner = vec2(0.);
uniform vec4 air : source_color = vec4(.24,.31,.47,1.);
uniform float flare = 0.;
uniform float clock_sec = 0.;
uniform float light_level = .55;

void fragment() {
	vec2 course = vec2(UV.x*8., (UV.y-.5)*4.12+.5);
	vec2 paper = 1.-abs(fract(course*.5)*2.-1.);
	vec2 uv = corner + .012 + .476*paper;
	vec3 archive = texture(plate,uv).rgb;
	float level = 1.-smoothstep(.172,.419,abs(UV.y-.5));
	float pulse = .94 + .06*sin(clock_sec*.673+course.x*3.14159);
	float slits = smoothstep(.001,.117,min(paper.x,1.-paper.x));
	float haze = .74 + .26*cos(course.y*2.41+sin(course.x*3.14159));
	vec3 reflected = archive*(.78+.22*slits)*light_level*(pulse+.71*flare);
	vec3 mist = air.rgb*(.026+.076*haze+.071*flare);
	ALBEDO = (reflected+mist)*level + air.rgb*.012;
}
