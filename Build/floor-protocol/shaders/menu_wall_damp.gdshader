shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// Baked dressing vertices are in room coordinates, shared with the ceiling.
varying vec3 room_position;
varying vec3 wall_normal;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex() { room_position=VERTEX; wall_normal=NORMAL; }
void fragment() {
	vec2 p=room_position.xz;
	float wet=noise(p*1.42+4.0)*.65+noise(p*3.17+17.0)*.35;
	float mould=smoothstep(.40,.67,wet);
	float along=abs(wall_normal.x)>.5 ? room_position.z : room_position.x;
	float drip=noise(vec2(along*15.0,room_position.y*.75)+11.7);
	float depth=3.285-room_position.y;
	float reach=.26+.62*mould+.17*drip;
	float fade=1.0-smoothstep(reach*.35,reach,depth);
	float speckle=smoothstep(.57,.75,noise(vec2(along*34.0,room_position.y*31.0)));
	vec3 color=vec3(.020,.028,.019);
	ALBEDO=OUTPUT_IS_SRGB ? 1.055*pow(color,vec3(1.0/2.4))-.055 : color;
	ALPHA=fade*(.13+.47*mould+.16*mould*speckle);
	ROUGHNESS=.96; SPECULAR=.08;
}
