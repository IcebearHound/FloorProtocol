shader_type canvas_item;
// Cut the canvas just outside its sewn zipper. This material affects
// only the case's nine-patch, never the icons, text or 3D inspection.
void fragment() {
	vec2 q=abs(UV-0.5)*vec2(1114.0,664.0)-vec2(487.0,262.0);
	float d=length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-70.0;
	COLOR.a*=1.0-smoothstep(-0.85,0.85,d);
}
