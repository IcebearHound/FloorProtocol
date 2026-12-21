shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform float bars : hint_range(0.0, 2.0) = 2.0;
varying vec3 point;
void vertex() { point = VERTEX; }
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 r = reflect(-VIEW, n);
	vec2 uv = (point.xy + point.z * vec2(1.3, .55)) * vec2(.054, .084);
	float grain = texture(brush,uv).r;
	float hairline = texture(brush,uv * vec2(.36, 2.5)).r;
	float metal = clamp((grain-.61)*2.3 + (hairline-.61)*1.15,-.27,.25);
	float bright = smoothstep(.42,.68,COLOR.r);
	float lamp = step(.27,COLOR.g-COLOR.r);
	float led = lamp * step(0.5+step(0.0,point.x),bars);
	vec3 dye = pow(COLOR.rgb,vec3(1.84));
	float bevel = 1. - clamp(dot(VIEW,n),0.,1.);
	float line = pow(max(0.,dot(r,normalize(vec3(.8,.18,.64)))),9.);
	float broad = pow(max(0.,dot(r,normalize(vec3(-.64,.16,.71)))),5.);
	float sweep = sin(point.x*.95 + point.y*.28 + 2. * VIEW.x + r.x)*.062;
	dye *= 1.+metal*bright;
	dye *= 1.0-(lamp-led)*.92;
	ALBEDO = dye * (.61+.47*grain);
	METALLIC = bright*.76;
	ROUGHNESS = .55 - bright*.12 - grain*.13 - metal*.35;
	EMISSION = dye*(.28 + sweep + .42*line + .57*broad + .51*pow(bevel,2.))
		+ vec3(.018,.023,.028)*bright + vec3(.1,.94,.57)*led;
}
