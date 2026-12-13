shader_type canvas_item;
render_mode unshaded;

// No screen copy: the sightline and the apparent size of clues come from
// the same 3D camera that checks visibility on the host.
uniform float aperture : hint_range(0., 1.) = 1.;
void fragment() {
	vec2 pos=(UV-vec2(.5,.445))*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.);
	float r=length(pos);
	float rim=.472-.041*pow(1.-aperture,2.);
	float d=r-rim;
	float side=clamp(.47-.83*pos.y-.38*pos.x,.0,1.);
	vec3 inside=vec3(.015,.022,.024);
	float haze=.62*smoothstep(.275,rim,r)+.055*smoothstep(.14,.28,r);
	vec3 metal=vec3(.028,.034,.034);
	float edge=1.-smoothstep(.0001,.002,abs(d-.006));
	float lip=1.-smoothstep(.001,.004,abs(d-.013));
	float brass=edge*.51+lip*.14+.09*(1.-smoothstep(0.,.016,abs(d-.006)));
	metal+=vec3(.78,.654,.46)*brass*side;
	float outer=smoothstep(.019,.054,d);
	metal=mix(metal,vec3(.015,.019,.023),outer);
	float mask=smoothstep(-.004,.0,d);
	float foot=smoothstep(.69,.89,UV.y);
	COLOR=vec4(mix(mix(inside,metal,mask),inside,foot),mix(mix(haze,1.,mask),1.,foot));
}
