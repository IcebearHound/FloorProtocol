// Millimetres in the undeformed mesh. No projected noise sliding across
// the brow on a head turn or swimming up the sleeve when a finger bends.
float salt_hash(vec3 p) {
	p=fract(p*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yxz+33.33);
	return fract((p.x+p.y)*p.z);
}

float salt_cloud(vec3 p) {
	vec3 i=floor(p);
	vec3 f=fract(p);
	f=f*f*(3.-2.*f);
	const vec3 x=vec3(1.,0.,0.);
	const vec3 y=vec3(0.,1.,0.);
	const vec3 z=vec3(0.,0.,1.);
	return mix(mix(mix(salt_hash(i),salt_hash(i+x),f.x),
		mix(salt_hash(i+y),salt_hash(i+x+y),f.x),f.y),
		mix(mix(salt_hash(i+z),salt_hash(i+x+z),f.x),
		mix(salt_hash(i+y+z),salt_hash(i+x+y+z),f.x),f.y),f.z)-.5;
}

vec3 salt_tone(vec3 pigment,vec3 p,float stain,float pores,float edge) {
	float groove=p.x*.43+p.z*.27+1.83*sin(p.y*.119+p.z*.21+stain*3.)+.28*sin(p.y*.94);
	float veins=smoothstep(.953,1.,cos(groove))*edge*smoothstep(-.11,.39,stain);
	vec3 base=pigment*(vec3(.94)+vec3(.33,.49,.52)*stain+.28*pores);
	base*=mix(vec3(1.),vec3(.53,.56,.65),veins);
	float spots=smoothstep(.26,.44,pores)*edge;
	return base*mix(vec3(1.),vec3(.58,.41,.34),spots);
}
