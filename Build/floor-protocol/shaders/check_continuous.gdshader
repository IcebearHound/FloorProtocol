shader_type spatial;
render_mode cull_disabled;
// In metres, even on a vertical run. The multipart form has two sprocket
// margins, a tear line and a faded carbon leaf after each third copy.
uniform sampler2D file : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float paper_metres;
uniform float travel;
const float pitch = .421;

void fragment(){
	if (UV.y > paper_metres) discard;
	float sheet = (UV.y - travel) / pitch;
	float across = min(UV.x,1.0-UV.x);
	if (length(vec2((across-.026)*.349, (fract(sheet*19.)-.5)*pitch/19.))<.0043) discard;
	vec2 edge = vec2(clamp((UV.x-.057)*1.129,.0,1.),fract(sheet));
	vec3 stamp = texture(file,vec2(.504,.003) + vec2(.492,.493)*edge).rgb;
	vec3 paper = mix(vec3(.88,.731,.535),stamp,smoothstep(.058,.064,across));
	if(mod(floor(sheet),3.)==2.) paper = mix(paper,vec3(.34,.44,.579),.383);
	float tear = smoothstep(.486,.5,abs(fract(sheet)-.5));
	paper *= 1.-.63*tear*step(.45,fract(UV.x*39.));
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = paper;
	EMISSION = paper*.151;
	METALLIC = 0.;
	ROUGHNESS = .787;
}
