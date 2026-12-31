shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
uniform vec3 feet; // half track and the two actual axle positions
uniform vec2 footprint;
uniform float penumbra;
uniform vec2 tread;
varying vec2 p;

void vertex() {
	p = VERTEX.xz;
}
void fragment() {
	vec2 tyre = vec2(abs(p.x)-feet.x, min(abs(p.y-feet.y),abs(p.y-feet.z))) / tread;
	float contact = 1.0 - smoothstep(.42,1.92,length(tyre));
	float well = 1.0 - smoothstep(.42,3.15,length(tyre));
	// Rounded distance, rather than a uniformly dark quad or an ellipse
	// that loses its two outer corners just underneath the tyres.
	float radius = min(footprint.x*.68, footprint.y*.39);
	vec2 d = abs(p) - footprint + radius;
	float gap = length(max(d,vec2(0.0))) + min(0.0,max(d.x,d.y)) - radius;
	float blanket = 1.0 - smoothstep(-1.08,1.0,gap / penumbra);
	float blocked = 1.0 - (1.0-.79*blanket)*(1.0-.41*well)*(1.0-.86*contact);
	ALBEDO = vec3(.003,.0035,.004);
	ALPHA = blocked;
}
