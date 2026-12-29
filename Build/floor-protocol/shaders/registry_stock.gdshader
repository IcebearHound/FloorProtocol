shader_type spatial;
#include "res://shaders/registry_age.gdshaderinc"

// The print itself stays sharp. Water collects along the lower edge and
// the unfastened corners curl away from the wall or writing pad.
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 stock : source_color = vec4(1.);
uniform int kind = 0;
uniform vec2 size_m = vec2(.3,.3);

void vertex() {
	if (kind==1) {
		float toe = smoothstep(.76,1.,UV.y);
		float lift = toe*(.009+.027*pow(1.-UV.x,5.)+.004*sin(22.*UV.x));
		VERTEX.z += lift;
		VERTEX.y += toe*(.006+.004*sin(UV.x*60.))+.14*lift;
		NORMAL = normalize(vec3(.13*toe, lift*6.,1.));
	} else if (kind==2) {
		float curl = smoothstep(.77,1.,UV.y)*pow(UV.x,5.);
		VERTEX.z += .012*curl;
		NORMAL = normalize(vec3(-.21,.18,1.)*vec3(curl,curl,1.));
	}
}

void fragment() {
	vec4 print_ink = texture(albedo_texture,UV);
	if (kind>=3 && print_ink.a<.5) { discard; }
	vec2 p = UV*size_m;
	vec3 age = age_fields(p*1.92+size_m.yx);
	float edge = min(min(p.x,p.y),min(size_m.x-p.x,size_m.y-p.y));
	float border = 1.-smoothstep(.001,.011+.017*age.x,edge);
	float absorb = .43*age.x+.35*age.y+.22*age.z;
	vec3 color = print_ink.rgb * stock.rgb;
	float bounce = .036;
	if (kind<3) {
		// Soft brown tidemark with a darker, broken leading edge. Rust
		// wicks down from the two real tacks in the notice's tape.
		float line = (size_m.y-p.y) - .062*age.x-.016*age.y;
		float dampness = 1.-smoothstep(-.024,.014,line);
		float stain = 1.-smoothstep(.0007,.004,abs(line));
		float corners = 0.;
		if (kind==1) {
			float drip = abs(abs(p.x-.245)-.18);
			corners = (1.-smoothstep(.002,.011+.014*age.y,drip))*(1.-smoothstep(.018,.18,p.y));
			bounce = .26;
		}
		float foxing = smoothstep(.50,.74,absorb);
		float dirt = clamp(.42*border+.37*dampness+.38*stain+.72*corners+.69*foxing,0.,1.);
		color *= mix(vec3(.98,.945,.853),vec3(.32,.155,.064),dirt);
		color *= .89+age.z*.19;
		ROUGHNESS = .95-.18*dampness;
	} else {
		// Yellowed contact print and scratches on the 3D reel machine only.
		float bloom = smoothstep(.42,.71,absorb+.11*border);
		float abrasion = smoothstep(.59,.89,age.z+.36*border);
		vec3 metal = OUTPUT_IS_SRGB ? vec3(.41,.32,.21) : vec3(.14,.083,.036);
		color *= mix(vec3(.88,.84,.76),vec3(.31,.24,.14),bloom);
		color = mix(color,metal,abrasion*(.18+.42*border));
		ROUGHNESS = .49+.32*bloom-.14*abrasion;
		METALLIC = .15+.52*abrasion;
		bounce = .13;
	}
	ALBEDO = color;
	EMISSION = color*bounce;
}
