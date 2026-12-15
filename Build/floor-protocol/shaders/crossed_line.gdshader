shader_type canvas_item;
render_mode unshaded;

// A sound association, not another live camera. Four cells on the same
// negative; keep the moving crop clear of every neighbouring image.
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float age = 0.0;
uniform int shot = 0;
uniform int previous_shot = 0;
uniform float transition = 1.0;

vec2 cell_uv(vec2 at, int i){
	vec2 side = vec2(float(i % 2),float(i / 2));
	return (side + clamp(at,vec2(.012),vec2(.988))) * .5;
}
void fragment() {
	vec2 p = UV-.5;
	float vertical = -.012 * sin(age*.38);
	float seam = sin(4.7*age+UV.y*7.)*.001;
	float jitter = sin(170.*UV.y + 12.*age)*.001*exp(-pow(abs(UV.y-fract(.34*age))*6.,2.));
	vec2 at = p*(.969-.042*smoothstep(0.,5.,age))+vec2(.5+seam+jitter,.5+vertical);
	vec3 now = texture(TEXTURE,cell_uv(at,shot)).rgb;
	vec3 last = texture(TEXTURE,cell_uv(at,previous_shot)).rgb;
	float dissolve = smoothstep(.0,1.,transition);
	vec3 color = mix(last,now,dissolve);
	float signal = .97+.03*sin(age*4.6) + .012*sin(UV.y*810.);
	float edge = 1.-smoothstep(.245,.53,length(p*vec2(.94,1.02)));
	edge *= smoothstep(0.,.12,UV.x)*smoothstep(0.,.12,1.-UV.x);
	edge *= smoothstep(0.,.10,UV.y)*smoothstep(0.,.22,1.-UV.y);
	COLOR = vec4(color*signal,edge*amount);
}
