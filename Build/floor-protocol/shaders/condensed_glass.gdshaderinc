// Photographic frost in the glass, then a few heavier beads moving along
// gravity. XY are surface metres. Z is the white catch and W the lensing
// displacement. A cleared channel remains *above* each travelling bead.
uniform sampler2D moisture : source_color, filter_linear_mipmap, repeat_enable;

vec4 condensate(vec2 p, float seconds) {
	float grain=texture(moisture,p*vec2(.83,.71)).g;
	if (OUTPUT_IS_SRGB) { grain*=grain; }
	float frost=smoothstep(.016,.19,grain);
	float x=p.x*16.;
	float column=floor(x);
	vec3 seed=fract(vec3(column)*vec3(.1031,.1073,.1319));
	seed+=dot(seed,seed.yzx+31.32);
	seed=fract((seed.xxy+seed.yzz)*seed.zyx);
	float travel=seconds*(.08+seed.y*.26)+seed.x;
	float track=fract(p.y*2.37+travel)-.32;
	float run=fract(x)-.29-.42*seed.z+.062*sin(26.*p.y+seed.y*64.)+.033*(frost-.41);
	float width=clamp(fwidth(p.x)*6.2,.005,.132);
	float wet=smoothstep(.14,.39,seed.y);
	float trail=(1.-smoothstep(.019,.063+width,abs(run)))*smoothstep(-.028,.03,track)
		*(1.-smoothstep(.12,.54,track))*wet;
	vec2 lens=vec2(run,track*4.7);
	float radius=.036+.05*seed.x;
	float d=length(lens);
	float bead=(1.-smoothstep(radius-width,radius+width,d))*wet;
	float glint=1.-smoothstep(.005,.024+width,length(lens+radius*vec2(.35,-.48)));
	frost*=1.-.77*trail;
	return vec4(frost,bead,bead*glint+.16*trail,bead*run/radius);
}
