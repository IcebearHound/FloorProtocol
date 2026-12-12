shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
uniform float reveal = 0.0;

float ellipse(vec2 p,vec2 center,vec2 radius) {
	return 1.0-smoothstep(0.78,1.0,length((p-center)/radius));
}
float hash(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*0.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void fragment() {
	// Six separated, overlong toes, a pinched arch and an off-axis split heel.
	float shape=ellipse(UV,vec2(.50,.44),vec2(.36,.12));
	shape=max(shape,ellipse(UV,vec2(.61,.64),vec2(.095,.22)));
	shape=max(shape,ellipse(UV,vec2(.57,.89),vec2(.16,.09)));
	shape=max(shape,ellipse(UV,vec2(.32,.91),vec2(.055,.08)));
	for (int i=0;i<6;i++) {
		float toe=float(i);
		float length=.17-abs(toe-2.0)*.018;
		shape=max(shape,ellipse(UV,vec2(.15+toe*.14,.23+abs(toe-2.0)*.014),vec2(.036,length)));
	}
	float grain=hash(floor(UV*vec2(40.0,95.0)));
	ALBEDO=vec3(.052,.041,.030);
	ROUGHNESS=.49;
	ALPHA=shape*(.80+.18*grain)*reveal;
}
