shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

#include "res://shaders/apartment_sash.gdshaderinc"

uniform sampler2D zinc : source_color, repeat_enable, filter_linear_mipmap;

// Never close an indoor view. The pane is clear at pedestrian distances;
// from the far pavement it gradually becomes the same muted reflection as
// the solid distance insert, before the small room meshes leave the scene.
void fragment() {
	vec2 at = (UV-.5)*vec2(1.30,-2.04);
	vec2 pixel = max(fwidth(at)*.52,vec2(.0005));
	vec2 streak_uv = at*vec2(1.39,.185)+pane_key;
	vec2 dx = dFdx(streak_uv);
	vec2 dy = dFdy(streak_uv);
	float d = length(VERTEX);
	if (d>68.) discard;
	float far_view = FRONT_FACING ? smoothstep(31.,51.,d) : 0.;
	float sky = smoothstep(-.08,.31,-(mat3(INV_VIEW_MATRIX)*VIEW).y);
	vec4 cloth = FRONT_FACING ? old_curtain(at,pixel) : vec4(0.);
	vec3 tint = distant_glass(at,pixel,sky,cloth);
	float alpha = 1.;
	float rough = .39;
	if (far_view<1.) {
		vec3 oxide = textureGrad(zinc,streak_uv,dx,dy).rgb;
		if (OUTPUT_IS_SRGB) oxide *= oxide;
		float grain = oxide.g-.38;
		float film = smoothstep(-.013,.118,grain)*(1.-smoothstep(8.,24.,d));
		float apron = 1.-smoothstep(.025,.17,min(.65-abs(at.x),1.02-abs(at.y)));
		float seal = 1.-smoothstep(.038,.094,abs(at.y+.47));
		float tide = min(1.,apron+seal*.45);
		float grazing = 1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.);
		float glint = grazing*grazing*grazing;
		// The stair and hall lights remain real lights behind the glass.
		vec3 reflection = mix(vec3(.164,.223,.216),vec3(.31,.444,.515),sky);
		reflection *= .88+.17*pane_key+.12*grain;
		reflection = mix(reflection,vec3(.25,.219,.18),tide*(.19+film*.26));
		float water = wetness*(.09+.55*film+.36*tide);
		float opacity = .226+.35*glint+.075*film+.115*tide+.14*water;
		reflection=mix(reflection,cloth.rgb*(.87-.32*apron),.866*cloth.a);
		opacity=mix(opacity,.948,cloth.a);
		alpha = mix(opacity,1.,far_view);
		tint = mix(reflection,tint,far_view);
		rough = mix(.18+.113*tide+.075*film-.064*water,.39,far_view);
	}
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(tint) : tint;
	ROUGHNESS = rough;
	SPECULAR = mix(.5,.28,far_view);
	ALPHA = alpha*(1.-smoothstep(57.,68.,d));
}
