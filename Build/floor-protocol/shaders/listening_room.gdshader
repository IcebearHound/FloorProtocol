shader_type canvas_item;
render_mode unshaded;
uniform vec3 warmth : source_color = vec3(.31,.23,.17);
float grain(vec2 point) {
	vec3 v=fract(vec3(point.xyx)*.1031); v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
void fragment(){
	vec2 p=UV-vec2(.242,.41);
	vec3 colour=mix(vec3(.024,.032,.034),vec3(.076,.097,.105),smoothstep(.8,.0,length(p*vec2(.93,1.15))));
	colour+=warmth*.54*exp(-dot(p*vec2(5.,3.4),p*vec2(5.,3.4)));
	colour*=1.-.8*smoothstep(.23,.70,distance(UV,vec2(.43,.42)));
	colour+=(grain(floor(FRAGCOORD.xy)+floor(TIME*7.))-.5)*.028;
	COLOR=vec4(colour,.90);
}
