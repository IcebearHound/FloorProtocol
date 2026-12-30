shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx;
#include "res://shaders/check_flow.gdshaderinc"

uniform sampler2D room : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D queue : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D beads : filter_linear_mipmap, repeat_enable;
uniform bool overhead = false;
uniform bool tray = false;
uniform float tide = 0.;
uniform float clock = 0.;
uniform float bleed = 0.;
uniform vec4 impacts[4];
varying vec2 plane;
varying vec3 plane_x;
varying vec3 plane_z;

void vertex() {
	plane = VERTEX.xz;
	// Transform both ripple axes here. MODELVIEW_MATRIX is vertex-only;
	// the tray and the ceiling film need their own view-space orientation.
	plane_x = MODELVIEW_MATRIX[0].xyz;
	plane_z = MODELVIEW_MATRIX[2].xyz;
}

// Signed slope rather than a painted white ring. A dispersing wave train
// bends the scene in opposite directions at its crest and trough.
vec2 ripple(vec2 delta, float age, float speed, float wavelength) {
	float r = length(delta);
	float x = (r - speed*age) / wavelength;
	float window = exp(-.53*x*x) * smoothstep(.0,.042,age) * (1. - smoothstep(.14,.89,age));
	return delta/max(r,.001) * (sin(x*5.6) + .44*sin(x*9.1)) * window;
}

void fragment() {
	float wet = 1.;
	float light = 0.;
	vec2 slope = vec2(0.);
	if (tray) {
		// A fixed contact line below the bars. Only the normals move.
		slope = .15*ripple(plane,clock,.337,.034);
	} else {
		// The damp boundary is tied to the concrete, not to the ripples.
		float pores = texture(beads,UV*1.26).r;
		float grain = texture(beads,UV*3.76).r;
		float edge = length(plane) + .08*sin(5.*plane.x-1.7*plane.y)
			+ .096*cos(4.*plane.y+1.6*plane.x) + .57*(pores-.5) + .19*(grain-.52);
		float depth = tide*2.29 - edge;
		if (depth < -.018 || tide < .002) { discard; }
		wet = smoothstep(-.018,.04,depth)*smoothstep(.002,.19,tide);
		light = .16 * (1.-smoothstep(.006,.037,abs(depth)));
		for (int i=0; i<4; i++) {
			vec4 emitter = impacts[i];
			float cycle = fract((clock-bleed)*emitter.w + emitter.z);
			float age = cycle/emitter.w + bleed;
			slope += ripple(plane-emitter.xy,age,.72,.097)*.083;
			if (!overhead && bleed > 0.) {
				vec2 state = rising_water(cycle,emitter.w);
				float v = residual_speed(state.y);
				float contact = (v + sqrt(v*v + 19.62*(state.x-.024))) / 9.81;
				slope += ripple(plane-emitter.xy,bleed-contact,.83,.112)*.14;
			}
		}
		slope += ripple(plane,bleed*.49,1.98,.19)*.134;
		slope += .012*vec2(sin(dot(plane,vec2(16.,5.))+clock*2.1),
			cos(dot(plane,vec2(7.,-29.))-clock*2.7));
	}
	vec3 up = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 bend = plane_x*slope.x + plane_z*slope.y;
	NORMAL = normalize(up + bend);
	vec3 world_view = mat3(INV_VIEW_MATRIX)*VIEW;
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float grazing = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	vec2 offset = vec2(bend.x,-bend.y)*(.003 + .021/max(1.,-VERTEX.z));
	vec3 image = textureLod(room,SCREEN_UV + offset,0.).rgb;
	// Grazing light picks up the long strip above the aisle, leaving
	// the grit and the dark grating legible through the film.
	float strip = exp(-94.*ray.x*ray.x)*smoothstep(.34,.85,ray.y);
	vec3 sheen = vec3(.75,.88,1.) * (.23*strip + .06*grazing + light);
	if (overhead) {
		vec2 lens = vec2(.5) + vec2(plane.x,-plane.y)*vec2(.12,.211) - .085*world_view.xz
			+ vec2(slope.x,-slope.y)*.174;
		vec3 chairs = texture(queue,lens).rgb*vec3(.34,.52,.81);
		image = mix(image,chairs,.68+.27*grazing);
	} else {
		image *= vec3(.80,.87,.91);
	}
	ALBEDO = vec3(.003);
	EMISSION = image + sheen;
	ROUGHNESS = .085;
	METALLIC = 0.;
	SPECULAR = .25;
	ALPHA = wet * (overhead ? .94 : .58+.34*grazing);
}
