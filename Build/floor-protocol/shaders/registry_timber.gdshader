shader_type spatial;
#include "res://shaders/registry_age.gdshaderinc"

// The closed pose is constant even as the drawer slides. The two wooden
// cabinets share grain and ageing, not the desk's location-specific marks.
uniform sampler2D base_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D pores : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D cavities : hint_default_white, filter_linear_mipmap;
uniform sampler2D varnish : filter_linear_mipmap;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D palm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform mat4 rest_frame;
uniform bool sideboard = false;
uniform vec4 finish_tint : source_color = vec4(1.);
varying vec3 desk;

void vertex() {
	desk = (rest_frame * vec4(VERTEX,1.)).xyz;
}

float tea_ring(vec2 p, float radius, float width, float pit) {
	float rim = length(p) + (pit-.4)*.003;
	float aa = max(.001,fwidth(rim));
	float ring = 1.-smoothstep(width,width+aa,abs(rim-radius));
	float wash = 1.-smoothstep(radius-.014,radius,rim);
	return (ring*.79+wash*.25)*smoothstep(-.15,.41,pit);
}

vec4 file_cabinet(vec3 oak, vec3 exposed, vec3 damp_wood, float roughness) {
	float lid = smoothstep(.99,1.019,desk.y);
	vec2 p = mix(desk.xy+vec2(.31,.73)*desk.z,desk.xz,lid);
	vec3 age = age_fields(p*1.74);
	float wood = texture(grain,p*vec2(1.1,2.4)).r;
	float rim = min(.421-abs(desk.x),.334-abs(desk.z+.016));
	float wear = 1.-smoothstep(.003,.04,rim-age.y*.047);
	// A dark halo around the pull and oxide from the two escutcheons.
	vec2 d = vec2(abs(desk.x)-.07,desk.y-.867);
	float hand = 1.-smoothstep(.016,.094,length(d)+.048*(age.y-.37));
	float rust = (1.-smoothstep(.004,.033,abs(abs(desk.x)-.328))) *
		(1.-smoothstep(.012,.18,abs(desk.y-.86)));
	float runs = smoothstep(.37,.53,texture(damp,p*vec2(6.7,.84)).r);
	float rot = smoothstep(.36,.73,dot(age,vec3(.44,.44,.24))+.21*runs);
	float soot = clamp(.67*rot+(1.-lid)*(.55*hand+.54*rust),0.,.91);
	vec3 stain = mix(oak,exposed,.51*wear);
	stain *= clamp(.86+4.7*(wood-.375)+.22*age.z,.35,1.49);
	stain = mix(stain,damp_wood,soot);
	return vec4(stain,clamp(.23+.53*roughness+.18*soot-.19*hand,.24,.96));
}

vec4 desk_top(vec3 oak, vec3 exposed, vec3 damp_wood, vec3 ink, float roughness) {
	vec2 p = desk.xz;
	vec3 age = age_fields(p);
	float wood = texture(grain,p*vec2(.68,1.64)+vec2(.13,.42)).r;
	float streak = texture(damp,p*vec2(1.13,10.6)).r;
	float bank = min(1.45-abs(p.x),.65-abs(p.y));
	float top = smoothstep(.79,.809,desk.y);
	// Water creeps in from the window. Elbows take the stain back off the
	// near edge and polish two pale, unequal patches into the soft grain.
	float tide = 1.-smoothstep(-.01,.17,p.y+.6-age.x*.21-.07*age.y);
	float left = length((p-vec2(-.49,.58))*vec2(2.4,6.3));
	float right = length((p-vec2(.75,.57))*vec2(1.96,5.8));
	float elbow = 1.-smoothstep(.15,1.16,min(left,right)+.7*(age.x-.4));
	float raw = .11*age.y+.036*age.x+.14*(streak-.32)-bank;
	float chips = smoothstep(.004,.056,raw);
	float wear = clamp(chips+.64*elbow+.33*smoothstep(.57,.84,age.y+.17*age.z),0.,1.);
	float pits = smoothstep(.39,.81,.53*age.x+.36*age.y+.23*age.z);
	vec3 surface = mix(oak,exposed,.64*wear);
	surface *= clamp(.91+4.1*(wood-.38)+1.87*(streak-.31),.36,1.62);
	surface = mix(surface,damp_wood,clamp(.71*pits+.64*tide,0.,.9));
	float rings = tea_ring(p-vec2(-.946,.308),.056,.0048,age.y)
		+tea_ring(p-vec2(-.976,.306),.053,.0032,age.z)
		+tea_ring(p-vec2(-1.15,.163),.055,.0027,age.x);
	surface *= 1.-.67*clamp(rings,0.,1.);
	// The same print that appears OUTSIDE the glass, dragged into the ink
	// beside the register. Its dry heel scatters light; the fingertips don't.
	vec2 hand = p - vec2(.439,.432);
	vec2 uv = vec2(dot(hand,vec2(.971,.239)),dot(hand,vec2(-.239,.971)))/vec2(.243,.367)+.5;
	float mark = texture(palm,uv).r;
	float drag = texture(palm,uv-vec2(-.017,.09)).r;
	float pressure = clamp((mark*1.92+drag*.51)*(.79+.46*age.y),0.,1.);
	surface = mix(surface,ink*(.47+.77*age.z),pressure*.93);
	float wet = max(tide*.49,pressure*(1.-smoothstep(.19,.82,uv.y)));
	float gloss = clamp(mix(roughness,.46,.51)+top*(.27*pits+.2*chips-.25*elbow-.34*wet),.18,.98);
	return vec4(mix(oak,surface,top),gloss);
}

void fragment() {
	vec3 oak = texture(base_map,UV).rgb*finish_tint.rgb;
	vec3 exposed = OUTPUT_IS_SRGB ? vec3(.493,.365,.23) : vec3(.207,.111,.043);
	vec3 ink = OUTPUT_IS_SRGB ? vec3(.185,.037,.026) : vec3(.029,.0029,.002);
	vec3 damp_wood = OUTPUT_IS_SRGB ? vec3(.12,.094,.069) : vec3(.014,.009,.006);
	vec3 finish = texture(varnish,UV).rgb;
	vec4 surface;
	if (sideboard) {
		surface = file_cabinet(oak,exposed,damp_wood,finish.g);
		METALLIC = finish.b;
	} else {
		surface = desk_top(oak,exposed,damp_wood,ink,finish.r);
		AO = texture(cavities,UV).r;
	}
	ALBEDO = surface.rgb;
	NORMAL_MAP = texture(pores,UV).rgb;
	NORMAL_MAP_DEPTH = 1.16;
	ROUGHNESS = surface.a;
}
