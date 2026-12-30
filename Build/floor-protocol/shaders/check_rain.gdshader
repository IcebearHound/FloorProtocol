shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, shadows_disabled, specular_schlick_ggx;
#include "res://shaders/check_flow.gdshaderinc"

// These lenses distort the opaque room behind them, not the HUD or an
// extra camera. kind: free drop, pump spray, sight glass, air in water.
uniform sampler2D room : hint_screen_texture, repeat_disable, filter_linear;
uniform int kind = 0;
uniform float clock = 0.;
uniform float discharge = 0.;
uniform float flow = 0.;
varying vec3 lens_normal;
varying float radius;
varying float coverage;
varying float waterline;

void vertex() {
	vec3 axes = vec3(1.);
	coverage = 1.;
	waterline = (.5 - VERTEX.y) * length(MODEL_MATRIX[1].xyz);
	if (kind == 1) {
		float k = INSTANCE_CUSTOM.x;
		float pace = INSTANCE_CUSTOM.y;
		float seed = INSTANCE_CUSTOM.z;
		float cycle = fract(clock * pace + k);
		float flight = cycle * (.19 + .81 * cycle);
		vec2 state = rising_water(cycle,pace);
		float speed = state.y;
		float height = state.x;
		if (discharge > 0.) {
			height += discharge * (residual_speed(speed) - 4.905 * discharge);
			speed = abs(residual_speed(speed) - 9.81 * discharge);
		}
		float diameter = .0034 + .0106 * seed * seed;
		float trail = diameter + speed * (.002 + .004 * seed);
		float width = diameter * sqrt(diameter / trail);
		axes = vec3(width, trail, width);
		VERTEX *= axes;
		VERTEX.y += height;
		VERTEX.xz += (1. - INSTANCE_CUSTOM.w) * sin(3.14159 * flight) * .032 * vec2(sin(seed*35. + flight*7.),cos(k*28. + flight*5.));
		coverage = smoothstep(.025,.092,height) * (1. - smoothstep(3.56,3.644,height))
			* smoothstep(.0,.27,flow - .6 * seed);
	}
	// For a stretched droplet the normal needs the inverse of each axis
	// scale, including the per-instance basis and the spray deformation.
	mat3 frame = mat3(MODELVIEW_MATRIX);
	vec3 squared = vec3(dot(frame[0],frame[0]),dot(frame[1],frame[1]),dot(frame[2],frame[2]));
	lens_normal = frame * (NORMAL / (axes * max(squared,vec3(.000000001))));
	radius = (kind == 2 ? .051 : .5 * sqrt(squared.x) * axes.x);
}

void fragment() {
	if (coverage < .005) { discard; }
	vec3 n = normalize(lens_normal);
	NORMAL = n;
	float front = clamp(dot(n,VIEW),0.,1.);
	float edge = pow(1. - front,3.);
	vec2 projection = vec2(PROJECTION_MATRIX[0][0],-PROJECTION_MATRIX[1][1]);
	// A bubble is a diverging lens. Limit displacement close to the
	// camera, especially where the glass is next to the inspection card.
	vec2 bend = (n - VIEW*front).xy * projection * min(.013,radius/max(.04,-VERTEX.z));
	float gain = kind == 3 ? .84 : (kind == 2 ? -.39 : -.81);
	vec3 through = textureLod(room,SCREEN_UV + gain*bend,0.).rgb;
	vec3 reflected = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
	float strip = pow(max(0.,reflected.y),7.) * exp(-65. * reflected.x*reflected.x);
	float kick = pow(max(0.,dot(reflected,normalize(vec3(-.54,-.63,.56)))),19.);
	float line = kind == 2 ? 1.-smoothstep(.001,.006,abs(waterline-.003)) : 0.;
	vec3 filter_color = kind == 2 ? vec3(.30,.63,.77) : vec3(.95,.984,1.);
	vec3 transmitted = through * filter_color * (.98 - .38*edge);
	vec3 glint = vec3(1.,.977,.91)*strip + vec3(.51,.77,1.)*kick*.54;
	if (kind == 3) {
		// Total internal reflection at the rim, clear in the middle.
		float ring = 1.-smoothstep(.035,.21,abs(front-.61));
		transmitted *= .42+.55*front;
		glint += vec3(.79,.94,1.)*ring*.83;
	}
	ALBEDO = vec3(0.);
	METALLIC = 0.;
	ROUGHNESS = .074;
	SPECULAR = .25;
	EMISSION = transmitted + glint + vec3(.48,.71,.81)*(.22*edge+.58*line);
	ALPHA = coverage * clamp(.64 + .30*edge + .24*line + .22*strip,0.,.98);
}
