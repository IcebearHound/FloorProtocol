shader_type spatial;
varying vec3 frame_position;
float hash(vec3 p) { return fract(sin(dot(p,vec3(12.9898,78.233,36.71)))*43758.5453); }
void vertex() { frame_position=VERTEX; }
void fragment() {
	vec3 p=frame_position;
	float chips=step(.86,hash(floor(p*135.0)))*step(.64,hash(floor(p*35.0)));
	float dirt=hash(floor(p*47.0));
	vec3 color=mix(vec3(.11,.145,.112)*(0.85+0.15*dirt),vec3(.075,.052,.029),chips*.7);
	ALBEDO=OUTPUT_IS_SRGB ? 1.055*pow(color,vec3(1.0/2.4))-.055 : color;
	ROUGHNESS=.88;
	SPECULAR=.28;
}
