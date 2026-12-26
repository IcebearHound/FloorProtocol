shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// The moving jaw is geometry, not a second expression painted over the face.
// The two pupils have separate shutters: one stops imitating the other.
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float stare : hint_range(0.,1.) = 0.;
uniform float recoil : hint_range(0.,1.) = 0.;
uniform float mouth : hint_range(0.,1.) = 0.;
uniform float beam : hint_range(0.,1.) = 0.;
uniform float clock = 0.;
uniform vec2 glance;
varying float coverage;

void vertex() {
	vec2 p=UV*vec2(1086.,1448.);
	float jaw=smoothstep(1057.,1134.,p.y+.00065*(p.x-543.)*(p.x-543.));
	VERTEX.y-=.039*mouth*jaw;
	VERTEX.z+=.011*mouth*jaw;
	VERTEX.x+=.004*jaw*mouth*sin(44.*clock);
	coverage=COLOR.a;
}

void fragment() {
	vec4 raw=texture(skin,UV);
	// Work in the same space on Compatibility and Forward+.
	vec3 face=OUTPUT_IS_SRGB ? pow(raw.rgb,vec3(2.2)) : raw.rgb;
	face=mix(vec3(.038,.031,.029),face,coverage*raw.a);
	vec2 p=UV*vec2(1086.,1448.);
	float side=step(543.,p.x);
	float iris=smoothstep(.03+side*.34,.49+side*.36,stare);
	vec2 q=(p-mix(vec2(335.,583.),vec2(765.,588.),side)-glance)/vec2(24.,26.);
	float lid=1.-smoothstep(.25,.62,recoil);
	float r=length(q);
	float lens=(1.-smoothstep(.74,.96,r))*smoothstep(.29,.39,r);
	float light=1.-smoothstep(.03,.17,length(q-vec2(.21,.31)));
	float spark=1.-smoothstep(.04,.34,length(q-vec2(.29,-.18)));
	float eye=(lens*(.40+.19*sin(q.x*12.+q.y*3.))+1.37*light+.32*spark)
		*iris*lid*coverage*(1.-smoothstep(.71,1.07,abs(q.y)));
	// The aperture opens along the actual lower lip; the stitch stays put.
	float width=(p.x-548.)/240.;
	float seam=p.y-1101.+64.*width*width;
	float hollow=(1.-smoothstep(10.,29.,abs(seam)))*(1.-smoothstep(.43,.94,abs(width)));
	face*=1.-mouth*hollow*.98;
	face=mix(face,vec3(dot(face,vec3(.245,.7,.055))),.44);
	vec3 cold=vec3(.66,.87,.97);
	float graze=max(.0,dot(NORMAL,normalize(vec3(-.79,-.31,.45))));
	float rim=pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
	float centre=1.-smoothstep(.78,1.,abs(width)*.56);
	vec3 fill=cold*face*(.058+.45*graze+rim*.11)*(.57+.43*centre);
	fill+=vec3(.76,.96,.77)*eye*(.3+beam*.46);
	// A little waxy specular survives on the cheek, never in the holes.
	float clean=smoothstep(.004,.16,face.g);
	vec3 surface=face*vec3(.64,.75,.76);
	fill+=face*beam*.41;
	ALBEDO=OUTPUT_IS_SRGB ? pow(surface,vec3(.455)) : surface;
	EMISSION=OUTPUT_IS_SRGB ? pow(fill,vec3(.455)) : fill;
	ROUGHNESS=mix(.95,.47,clean);
	SPECULAR=.32*clean;
}
