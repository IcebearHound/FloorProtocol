shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;

// A thin, patchy second skin above the real street-weather material and
// under the paint. Reproject only the surveyed battens, not a screen grab.
uniform sampler2D grit : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D oil : repeat_enable, filter_linear_mipmap;
varying vec3 slab;

void vertex() {
	slab=VERTEX;
}

void fragment() {
	vec2 p=slab.xz;
	vec2 run=abs(p);
	vec2 grain=texture(grit,p*.56).rg;
	vec2 stain=texture(oil,p*.103+grain*.028).rb;
	float tooth=grain.r+stain.g*.52;
	float retreat=1.-smoothstep(10.6,13.14,max(run.x*.91,run.y));
	float catchpit=1.-smoothstep(.09,.82,abs(run.y-10.94)+max(0.,abs(run.x-6.77)-1.99));
	float drip=1.-smoothstep(.035,1.62,abs(max(run.x-10.83,run.y-8.36))+.59*(tooth-.7));
	float wipe=1.-smoothstep(.031,.21,abs(abs(abs(run.x-6.99)-3.)-.72)+.094*(grain.g-.43));
	float damp=smoothstep(.41,.94,tooth+.23*drip+.41*catchpit-.14*wipe);
	vec2 joint=abs(fract((p+vec2(.23,.0))/vec2(3.51,4.14))-.5)*vec2(3.51,4.14);
	float pixel=max(fwidth(p.x),fwidth(p.y));
	float seam=(1.-smoothstep(.004,.017+pixel,min(joint.x,joint.y)))*(1.-smoothstep(.02,.119,pixel));
	vec3 ray=reflect(-VIEW,normalize(NORMAL+vec3(grain-.5,0.)*.023));
	vec3 up=mat3(INV_VIEW_MATRIX)*ray;
	vec2 hit=abs(p+up.xz*6.16/max(.11,up.y)+(stain-.5)*.52);
	float x=min(abs(hit.x-8.12),abs(hit.x-3.61));
	float z=min(abs(hit.y-5.),hit.y);
	float strip=(1.-smoothstep(.08,.31,x))*(1.-smoothstep(.88,1.4,z));
	float glow=1./(1.+x*x*1.7+z*z*.53);
	float weight=retreat*(1.-smoothstep(24.,42.,length(VERTEX)));
	ALBEDO=vec3(.024,.03,.036)*(.61+grain.r);
	EMISSION=vec3(1.,.862,.662)*(.55*strip+.16*glow)*damp;
	ROUGHNESS=mix(.73,.215,damp);
	SPECULAR=.37;
	ALPHA=weight*clamp(.21*seam+.37*catchpit+.22*drip+.19*damp+.085*wipe+.27*strip*damp,.0,.68);
}
