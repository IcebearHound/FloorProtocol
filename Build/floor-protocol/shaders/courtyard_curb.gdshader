shader_type spatial;
uniform sampler2D lime : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D marks : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 pos;
varying vec3 direction;
void vertex() {
	pos=VERTEX;
	direction=abs(NORMAL);
}
void fragment() {
	// Use measured stone, never stretch the source 40 cm cut over a 30 m run.
	vec3 weights=pow(direction,vec3(4.));
	weights/=max(dot(weights,vec3(1.)),.001);
	vec3 base=texture(lime,pos.zy*.73).rgb*weights.x+texture(lime,pos.xz*.73).rgb*weights.y+texture(lime,pos.xy*.73).rgb*weights.z;
	vec3 tooth=texture(marks,pos.xz*.41+vec2(0.,pos.y*.62)).rgb;
	float along=(direction.x>direction.z ? pos.z : pos.x)*.92;
	float seam=abs(fract(along+.137)-.5);
	float split=(1.-smoothstep(.001,.004+fwidth(along),seam))*(1.-smoothstep(.01,.05,fwidth(along)));
	if (OUTPUT_IS_SRGB) { base*=base; tooth*=tooth; }
	float stain=1.-smoothstep(.132,.26+tooth.g*.34,pos.y);
	vec3 stone=base*(.68+tooth*1.39)*vec3(1.02,.916,.884)*(1.-split*.44);
	stone*=mix(vec3(1.),vec3(.34,.39,.31),stain);
	ALBEDO=OUTPUT_IS_SRGB ? .92*sqrt(stone) : stone;
	ROUGHNESS=.88;
}
