shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/die_finish.gdshaderinc"

// Satin enamel, paper, plaster and worktops. Relief is in metres in view
// space, independent of projection, atlas size and basement elevation.
uniform sampler2D stock : source_color, hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float grain = .5;
uniform float metal = 0.;
uniform float light_output = 0.;
uniform float relief_mm = 0.;
uniform vec2 panel_origin = vec2(-1.);
uniform vec2 frame_offset = vec2(0.);
uniform vec3 exposure = vec3(1.);

void vertex() {
	COLOR.rgb = die_tint(COLOR.rgb);
}

void fragment() {
	vec2 uv = UV + frame_offset;
	vec2 gx = dFdx(uv);
	vec2 gy = dFdy(uv);
	// Four seamless swatches on one sheet. Derive the LOD *before* wrapping
	// so a bright neighbouring quadrant cannot draw a seam at grazing angles.
	if (panel_origin.x >= 0.) {
		uv = panel_origin + vec2(.0065) + fract(uv) * .487;
		gx *= .487;
		gy *= .487;
	}
	vec3 ink = textureGrad(stock, uv, gx, gy).rgb;
	vec3 coat = ink * COLOR.rgb;
	float tooth = dot(OUTPUT_IS_SRGB ? ink*ink : ink, vec3(.22,.64,.14));
	NORMAL = die_normal(normalize(NORMAL), VERTEX, tooth, relief_mm);
	ALBEDO = coat;
	ROUGHNESS = clamp(die_roughness(grain, metal, tooth, relief_mm), .13, .97);
	SPECULAR = .41;
	METALLIC = metal;
	EMISSION = coat * light_output * exposure;
}
