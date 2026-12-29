shader_type spatial;
#include "res://shaders/registry_age.gdshaderinc"

// Each moving object has one surface. Wear is fixed in its own coordinates,
// even when the drawer slides, the chair moves or the 709 tag swings.
uniform sampler2D wood : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float knock_age = 1.0;
varying vec3 prop_position;
varying flat float finish_id;

void vertex() {
	prop_position = VERTEX;
	finish_id = round(COLOR.a * 15.0);
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), step(vec3(.04045), COLOR.rgb));
	}
}

void fragment() {
	vec3 tint = COLOR.rgb;
	vec3 p = prop_position;
	vec2 surface = p.xy+vec2(.37,.87)*p.z;
	vec3 field = age_fields(surface * 1.55);
	float scale = field.x*.44 + field.y*.31 + field.z*.25;
	float pits = smoothstep(.43,.68,scale);
	float burnish = smoothstep(.47,.89,field.z+.22*field.y);
	vec3 oxide = OUTPUT_IS_SRGB ? vec3(.32,.16,.087) : vec3(.083,.022,.008);
	vec3 verdigris = OUTPUT_IS_SRGB ? vec3(.17,.234,.192) : vec3(.024,.045,.031);
	float gloss = .6;
	float metal = 0.;
	int kind = int(finish_id);
	if (kind == 0) {
		bool leg = abs(p.x)>1.20 && p.y<.624;
		float grain = texture(wood, (leg ? surface.yx : surface)*vec2(.91,2.4)).r;
		float wick = leg ? 1.-smoothstep(.066,.19,p.y-.16*field.x) : 0.;
		tint *= clamp(.72+4.5*(grain-.366)+.42*field.z-.43*pits,.26,1.54);
		tint = mix(tint,verdigris*.41,wick*.67);
		gloss = .72-.23*burnish-.28*wick;
	} else if (kind == 1) {
		// Foxing on cloth, facing paper and exposed page edges.
		tint *= vec3(.98,.93,.84)*(.66+.43*field.z);
		tint *= mix(vec3(1.),vec3(.49,.33,.24),pits);
		gloss = .92;
	} else if (kind == 2) {
		tint *= .67+.57*burnish;
		tint += oxide*(.23*field.y*field.y);
		gloss = .54-.29*burnish+.16*pits;
	} else if (kind == 3) {
		// The greasy brass survives in islands between almost black oxides.
		float bloom = smoothstep(.32,.59,scale);
		tint = mix(tint*(.62+.67*burnish),verdigris*(.46+field.y),bloom);
		tint *= .7+.32*field.z;
		metal = .89*(1.-bloom);
		gloss = .39+.37*bloom-.12*burnish;
	} else if (kind == 4) {
		// Keep the ivory keys legible even under the telephone close-up.
		float chip = smoothstep(.67,.88,field.y*.46+field.x*.28+field.z*.26);
		tint = mix(tint*(.76+.27*burnish),oxide*.8,chip*.54);
		gloss = .34+.39*chip+.19*pits;
	} else if (kind == 5) {
		// Only the tea catches the impulse. Keep the cup and its shadow planted.
		float r = length(prop_position.xz - vec2(-.025, 0.0)) / .043;
		float wave = (r - knock_age * 2.1) * 8.0;
		float echo = (r + knock_age * 2.1 - 2.0) * 8.0;
		float crest = (exp(-wave * wave) + .52 * exp(-echo * echo)) * (1.0 - knock_age);
		tint += vec3(.8, .49, .19) * crest;
		gloss = .14 + crest * .28;
	} else if (kind == 6) {
		float rust = smoothstep(.29,.56,scale);
		tint = mix(tint*(.47+.68*field.z),oxide*(.28+field.y),rust);
		metal = .85*(1.-rust);
		gloss = .42+.47*rust;
	} else if (kind == 7) {
		float crack = smoothstep(.60,.72,field.z+.18*field.y);
		tint *= .76+.29*field.z-.48*pits;
		tint = mix(tint,oxide*1.42,crack*.46);
		gloss = .67-.23*burnish+.18*crack;
	} else {
		tint *= .35+.73*field.z;
		gloss = .92;
	}
	ROUGHNESS = gloss;
	METALLIC = metal;
	ALBEDO = tint;
	EMISSION = tint * (OUTPUT_IS_SRGB ? .077 : .009);
}
