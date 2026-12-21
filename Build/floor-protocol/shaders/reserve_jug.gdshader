shader_type spatial;
render_mode depth_prepass_alpha, diffuse_burley, specular_schlick_ggx;

// The eight remaining draws sit between the shoulders of the real jug.
// Vertex height is local to its socket; do not rotate the water with the label.
uniform sampler2D dew : filter_linear_mipmap, repeat_enable;
instance uniform float portions : hint_range(0.0, 8.0) = 8.0;
varying vec3 wall;
void vertex() {
	wall=VERTEX;
}

void fragment() {
	vec3 n=normalize(NORMAL);
	vec2 at=vec2(atan(wall.x,wall.z)*.51,wall.y*3.);
	float bead=texture(dew,at).r;
	vec2 relief=vec2(texture(dew,at+vec2(.002,0.)).r,
		texture(dew,at+vec2(0.,.002)).r)-bead;
	n=normalize(n+vec3(relief.x,relief.y,0.)*2.5);
	NORMAL=n;
	float fresnel=pow(clamp(1.-dot(n,VIEW),0.,1.),2.7);
	float height=portions>0.? .085+.043*portions : -.08;
	float delta=wall.y-height;
	float wet=1.-smoothstep(-.001,.001,delta);
	float cap=1.-smoothstep(.0007,.0037,abs(delta));
	float strip=pow(max(0.,1.-abs(n.x+.29*n.y+.31*n.z)),28.);
	float rim=pow(max(0.,1.-abs(n.x+.06*n.y-.52*n.z)),54.);
	float reflection=.65*fresnel+.18*strip+.16*rim+bead*.32+.65*cap;
	float groove=smoothstep(.162,.171,length(wall.xz));
	vec3 water=mix(vec3(.012,.089,.19),vec3(.046,.36,.5),clamp(wall.y*2.6,0.,1.));
	vec3 shade=mix(vec3(.13,.32,.52),water,wet);
	ALBEDO=mix(shade*(1.-.32*groove),vec3(.74,.94,.99),clamp(reflection,0.,1.));
	SPECULAR=.62;
	ROUGHNESS=.21-.09*clamp(reflection,0.,1.);
	ALPHA=clamp(.35+.39*wet+.23*groove+reflection,.33,.998);
}
