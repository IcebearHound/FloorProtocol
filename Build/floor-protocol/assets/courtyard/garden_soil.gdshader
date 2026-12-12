shader_type spatial;
uniform sampler2D grass_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 ground_uv;
varying vec4 shade;
void vertex(){ground_uv=UV;shade=COLOR;}
void fragment(){
	vec3 g=texture(grass_texture,ground_uv*.55).rgb;
	float grain=dot(g,vec3(.2126,.7152,.0722));
	vec3 lawn=mix(vec3(.13,.22,.065),vec3(.35,.43,.16),grain);
	ALBEDO=lawn*shade.rgb; ROUGHNESS=.98;
}
