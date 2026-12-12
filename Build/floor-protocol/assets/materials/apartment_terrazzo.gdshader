shader_type spatial;
uniform sampler2D detail_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
varying vec3 face_normal;
void vertex() { world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; face_normal=MODEL_NORMAL_MATRIX*NORMAL; }
void fragment() {
	vec2 p=world.xz;
	vec2 edge=min(fract(p/.6),1.-fract(p/.6))*.6;
	vec2 aa=max(fwidth(p),vec2(.0005));
	vec2 lines=1.0-smoothstep(vec2(.002)-aa,vec2(.002)+aa,edge);
	float joint=1.0-max(lines.x,lines.y);
	float grain=texture(detail_map,p*.8).r;
	vec3 stone=mix(vec3(.43,.44,.41),vec3(.55,.56,.52),grain);
	ALBEDO=mix(vec3(.27,.29,.27),stone,joint);
	if (face_normal.y<0.5) ALBEDO=vec3(.62,.63,.60);
	ROUGHNESS=.82;
}
