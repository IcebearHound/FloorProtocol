// A real sculpt on the other side of a solid door. Trace each vertex
// back to this camera through the pane. Preserve a little monotonic Z
// between the rear painting and the physical door seals, so the nose can
// occlude the cheek but cannot poke out through the real handle.
varying vec3 pane_observer;
varying vec2 crossing;
varying vec3 modelling_normal;
varying vec3 millimetres;
varying vec3 glance;
varying float finish_id;

vec2 intercept(vec3 form,vec3 eye) {
	float k=eye.z/max(.026,eye.z-form.z);
	return eye.xy+(form.xy-eye.xy)*k;
}

vec3 through_pane(vec2 on_pane,vec3 eye,float relief) {
	// This camera is outside the apparition. Don't rasterise a reversed
	// projection across the whole screen while walking past the back.
	if (eye.z<.02) { return vec3(0.); }
	float z=min(relief,max(0.,eye.z*.31));
	return vec3(mix(on_pane,eye.xy,z/max(.026,eye.z)),z);
}

// A narrow wet highlight moves across a cornea or a brass fastening.
// Lights are in the virtual space, not at the flattened depth.
vec3 wax_light(vec3 pigment,vec3 lamp,vec3 bounce,float grain) {
	vec3 view_dir=normalize(glance);
	vec3 n=normalize(modelling_normal);
	float warp=dot(vec3(1.63,.24,1.344),millimetres);
	float fibre=sin(warp)*(1.-smoothstep(.67,2.76,fwidth(warp)));
	if (dot(n,view_dir)<0.) { n=-n; }
	float layer=round(finish_id);
	float light=max(.0,dot(n,lamp));
	float grazing=1.-max(.0,dot(n,view_dir));
	float gloss=.013;
	float exponent=24.;
	float lift=.11;
	if (layer==6. || layer==7.) {
		gloss=.38;
		exponent=79.;
		lift=layer==6. ? .45 : 1.4;
	} else if (layer==9. || layer==11.) {
		gloss=.157;
		exponent=54.;
	} else if (layer==2. || layer==1.) {
		gloss=.058;
	} else if (layer==0.) {
		gloss=.031;
		exponent=37.;
	} else if (layer==5.) {
		pigment*=.97+.27*fibre;
	}
	vec3 spec=vec3(gloss*pow(max(.0,dot(n,normalize(lamp+view_dir))),exponent));
	vec3 key=pigment*(.16+lift+.74*light+.31*grain);
	vec3 rim=bounce*(.029+.86*pigment)*grazing*grazing;
	return key+spec+rim;
}
