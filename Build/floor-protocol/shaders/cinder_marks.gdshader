shader_type spatial;
render_mode cull_back,depth_draw_never;
// On the actual boards. Soft occlusion while the arm is down; a polished
// smear left below each nail points back into the dark, not towards the door.
uniform vec4 print_state;
float smudge(vec2 v,vec2 radius){
	vec2 d=v/radius;
	return 1.-smoothstep(.06,1.,dot(d,d));
}
float drag(vec2 at,float z,float ridge,float extent,float width){
	vec2 p=at-vec2(.213,z);
	float distortion=sin(at.x*23.+ridge);
	p.y+=.009*distortion+.002*sin(at.x*158.+ridge);
	float step_length=abs(p.y)/width;
	float scrape=1.-smoothstep(.09,1.,step_length);
	float broken=.78+.16*cos(ridge*4.+p.y*810.)-.18*sin(at.x*75.+ridge);
	float streak=1.-smoothstep(extent*.48,extent,abs(p.x));
	return scrape*streak*broken;
}
void fragment(){
	vec2 p=vec2(UV.x*.91-.208,(UV.y-.5)*.48);
	float tips=print_state.x;
	float residue=print_state.y;
	float ink=print_state.z;
	float arm=smudge(p-vec2(tips-.146,0.),vec2(.263,.133));
	float wrist=smudge(p-vec2(tips-.365,.0),vec2(.289,.094));
	float grip=smudge(p-vec2(tips+.025,.0),vec2(.076,.169));
	float rubber=smudge(p-vec2(tips,.0),vec2(.031,.144));
	float wet=drag(p,-.074,.94,.255,.012)+drag(p,-.029,1.11,.277,.017)+drag(p,.036,1.69,.258,.017)+drag(p,.114,1.35,.213,.012);
	float shade=max(max(.72*arm,.71*wrist),max(.63*grip,.86*rubber))*ink;
	float trace=min(wet,1.)*residue;
	ALBEDO=mix(vec3(.006,.004,.004),vec3(.024,.014,.011),trace);
	ROUGHNESS=mix(1.,.16,trace);
	SPECULAR=.69*trace;
	ALPHA=max(shade,.88*trace);
}
