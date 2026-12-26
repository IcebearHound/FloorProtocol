shader_type canvas_item;
render_mode unshaded;

// No screen copy: the sightline and the apparent size of clues come from
// the same 3D camera that checks visibility on the host.
uniform float aperture : hint_range(0., 1.) = 1.;
uniform sampler2D inner_face : source_color, repeat_disable, filter_linear_mipmap;
uniform float inside_glass = 0.;
uniform float reverse_blink = 0.;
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
	if (inside_glass>0. && r>.26 && d<0.) {
		// A second, inverted image on the room side of the convex glass.
		// The central aperture and the lower third always belong to the clue.
		vec2 q=pos-vec2(.319,-.226-.096*(1.-inside_glass));
		q.x+=.16*q.y+.54*q.y*q.y;
		vec2 uv=vec2(.5)-q*vec2(4.1,3.);
		// On an inverted face, the lid next to the brow travels UP the
		// glass. Pull the actual fold over the eye, leaving its corners fixed.
		vec2 px=uv*vec2(1086.,1448.);
		float x=(px.x-332.)/115.;
		float span=max(0.,1.-x*x);
		float lift=reverse_blink*104.*span;
		float fold=594.+12.*clamp(x,-1.,1.)-63.*span+lift;
		float shut=1.-smoothstep(fold-2.,fold+3.,px.y);
		float stretch=lift*smoothstep(454.,fold,px.y)*shut;
		vec4 skin=texture(inner_face,uv-vec2(0.,stretch/1448.));
		float cover=smoothstep(.26,.38,r)*(1.-smoothstep(-.035,.0,d));
		float glint=(1.-shut)*(1.-smoothstep(.008,.016,length(uv-vec2(.311,.403))));
		vec3 wax=skin.rgb*vec3(.59,.74,.82)+vec3(.54,.64,.61)*glint;
		float ghost=inside_glass*skin.a*cover;
		COLOR=mix(COLOR,vec4(wax,.88),ghost);
	}
}
