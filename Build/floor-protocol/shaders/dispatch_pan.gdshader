shader_type spatial;
// Local metres. The contact patch follows the seal as it turns;
// the stamped zinc and spring pistons travel with the platen.
uniform sampler2D zinc: source_color, filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec2 waybill = vec2(0.0);
instance uniform vec3 delivery = vec3(0.0);
varying vec3 p;
varying float up;

void vertex() {
	p = VERTEX;
	up = NORMAL.y;
}

void fragment() {
	vec3 metal = texture(zinc, p.xz*2.14+p.y*vec2(.13,1.7)).rgb;
	vec2 seat = p.xz-vec2(.052,.093)*waybill.y;
	float angle = -.083*waybill.y;
	if (delivery.y > 0. && waybill.x == 1.) {
		seat = p.xz - delivery.xy;
		angle = delivery.z;
	}
	vec2 q = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*seat;
	vec2 side = abs(q)-(waybill.x>1.5 ? vec2(.133,.083) : vec2(.242,.174));
	float radius = length(max(side,vec2(0.0)))+min(max(side.x,side.y),0.0);
	float contact = min(1.0,waybill.x)*(1.-smoothstep(-.008,.025,radius));
	float rim = smoothstep(.207,.23,max(abs(p.x)-.049,abs(p.z)));
	ALBEDO = mix(vec3(.119,.112,.103),metal,.83)*(.78+.16*up+.28*rim)*(1.-.8*contact);
	ROUGHNESS = .44-.13*rim+.09*metal.r;
	METALLIC = .49;
}
