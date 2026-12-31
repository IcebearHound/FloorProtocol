shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/ride_finish.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform vec2 lamps = vec2(0.0);
instance uniform vec4 body_coat = vec4(0.0,0.0,0.0,-1.0);
instance uniform vec4 rim_coat = vec4(0.0,0.0,0.0,-1.0);
instance uniform float reverse_lamp = 0.0;
// Only the two responding units supply pulse strengths and the roof line.
instance uniform vec3 patrol_bar = vec3(0.0);
// Set on the steering mesh alone: grip radius, axle Y/Z, sport stripe.
instance uniform vec4 grip_seam = vec4(0.0);
varying vec3 local;
varying flat float surface;

void vertex() {
	local = VERTEX;
	surface = UV2.x;
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	vec3 raw = texture(atlas, UV).rgb;
	vec3 base = OUTPUT_IS_SRGB ? pow(raw,vec3(2.2)) : raw;
	float rough = COLOR.r;
	float metal = COLOR.g;
	vec3 light = vec3(0.0);
	float edge = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	float gloss = 0.0;
	if (surface == 1.0 || (surface == 6.0 && rim_coat.w >= 0.0)) {
		vec4 coat = surface == 1.0 ? body_coat : rim_coat;
		bool factory = coat.w < 0.0;
		vec3 stock = base;
		if (factory) { coat = vec4(pow(base,vec3(1.0/2.2)), 0.0); }
		lacquer(coat, local, mat3(INV_VIEW_MATRIX) * reflect(-VIEW,n), edge, base, metal, rough, light, gloss);
		// Retain factory liveries on unmodified panels. Repainting keeps
		// seams, shadowed edges and the sculpted channels in the alloy.
		base = factory ? stock : base * COLOR.b;
		if (factory) { light *= 0.59; metal = 0.21; }
	} else if (surface == 2.0) {
		light = vec3(1.0,0.025,0.012) * (0.055 + lamps.y) * (0.38 + base.r);
	} else if (surface == 3.0) {
		light = vec3(0.94,0.96,1.0) * (0.04 + lamps.x) * (0.46 + base.r);
	} else if (surface == 4.0) {
		base = vec3(0.032,0.046,0.057);
		light = vec3(0.08,0.102,0.135) * (0.32 + edge);
		metal = 0.28; rough = 0.18;
	} else if (surface == 5.0) {
		light = vec3(0.86,0.97,1.0) * reverse_lamp * 2.3;
	} else {
		light = vec3(0.04,0.057,0.066) * metal * (0.48 + edge);
	}
	if (grip_seam.x > 0.0) {
		// Work in the rotating rim's own plane. Keep the stock colour,
		// centre casting and metal spokes; soften the vinyl on the grip.
		vec2 plane = vec2(local.x, dot(local.yz, vec2(grip_seam.z, -grip_seam.y)));
		float across = length(plane) - grip_seam.x;
		float depth = dot(local.yz, grip_seam.yz);
		float wrap = 1.0 - smoothstep(0.018, 0.024, length(vec2(across,depth)));
		float footprint = length(fwidth(local));
		float detail = 1.0 - smoothstep(0.0018, 0.005, footprint);
		float angle = atan(plane.x, plane.y + 0.000001);
		float row = abs(across + 0.004);
		float channel = 1.0 - smoothstep(0.001, 0.0028, row);
		float stitch = (1.0 - smoothstep(0.0004, 0.0012, row)) * smoothstep(-0.52, 0.18, cos(144.0 * angle));
		float seam = detail * smoothstep(0.0, 0.006, depth);
		vec3 hide = base * (1.0 - 0.55 * seam * channel) + vec3(0.36,0.23,0.115) * seam * stitch;
		float band = grip_seam.w * (1.0 - smoothstep(0.040, 0.049, abs(angle)));
		base = mix(base, mix(hide, vec3(0.83,0.32,0.048), band), wrap);
		rough = mix(rough, 0.57 + channel * 0.14, wrap);
		metal *= 1.0 - wrap;
	}
	if (patrol_bar.z > 0.0 && local.y > patrol_bar.z + 0.012 && abs(local.z) < 1.12 && abs(local.x) < 0.94) {
		vec3 pulse = local.x < 0.0 ? vec3(1.0,0.041,0.014) * patrol_bar.x : vec3(0.052,0.26,1.0) * patrol_bar.y;
		light += pulse * (5.2 * smoothstep(0.08,0.28,abs(local.x)));
	}
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(base) : base;
	CLEARCOAT = 0.7 * gloss;
	CLEARCOAT_ROUGHNESS = 0.195;
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = light;
}
