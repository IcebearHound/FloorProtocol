shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D programme : source_color, filter_linear;
uniform sampler2D wear : repeat_disable, filter_linear_mipmap;
uniform vec2 origin;
uniform vec2 extent;
uniform bool powered=false;
uniform mat4 house;
uniform vec4 frame_a; // centre and half width, in HouseA metres
uniform vec4 weave_a; // half height, gathered cloth width and rod's XZ tangent
uniform vec4 frame_b;
uniform vec4 weave_b;
uniform vec2 apertures;
uniform vec3 shade;
uniform bool lamplit=false;
uniform vec3 sky;
varying vec2 screen_uv;
varying vec3 pane;

void vertex() {
	screen_uv=vec2(1.0)-(VERTEX.xz-origin)/extent;
	pane=(house*MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

// Intersect a reflected ray with the rod plane, not with a copy of the
// scene. The mullions have depth in a sidestep; fingerprints never slide.
vec3 sash(vec3 ray, vec4 frame, vec4 weave) {
	vec3 edge=vec3(weave.z,0.,weave.w);
	vec3 normal=vec3(-weave.w,0.,weave.z);
	float facing=-dot(normal,ray);
	if (facing<.036) { return vec3(0.); }
	vec3 d=pane-frame.xyz;
	vec3 hit=d+ray*(dot(d,normal)/facing);
	vec2 p=vec2(dot(hit,edge),hit.y);
	vec2 half_span=vec2(frame.w,weave.x);
	vec2 margin=half_span-abs(p);
	float local_blur=.04+.019*length(d);
	float halo=1.-smoothstep(0.,.52,length(min(margin,vec2(0.))));
	float mask=smoothstep(-local_blur,local_blur,min(margin.x,margin.y));
	float drop=clamp(.5-p.y/(weave.x*2.),0.,1.);
	float knot=smoothstep(0.,.62,drop)*(1.-smoothstep(.62,1.,drop));
	float silk=weave.y*(1.-.69*knot);
	float open=smoothstep(-local_blur,local_blur,margin.x-.78*silk);
	float fold=.55+.10*cos(72.*(margin.x-silk));
	float stile=smoothstep(0.,local_blur,abs(p.x));
	float rail=smoothstep(0.,local_blur,abs(p.y-weave.x*.62));
	float outside=mix(.67,1.,smoothstep(-.34,.42,p.y));
	vec3 window=mix(vec3(.97,.74,.54)*fold,vec3(outside*(.76+.24*stile*rail)),open);
	return .092*vec3(halo)+.91*mask*window;
}

void fragment() {
	if (powered) {
		// Neither the room nor the anti-glare coating obscures captions.
		vec2 image=screen_uv;
		image.x=(image.x-.5)*1.75/(4./3.)+.5;
		vec3 bar=vec3(.013,.017,.02);
		ALBEDO=(image.x<0. || image.x>1.)?(OUTPUT_IS_SRGB?bar:bar*bar):texture(programme,image).rgb;
	} else {
		vec3 ray=normalize(mat3(house)*mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL));
		float graze=1.-clamp(abs(dot(VIEW,NORMAL)),0.,1.);
		float dust=texture(wear,screen_uv).r;
		vec3 bounce=sash(ray,frame_a,weave_a)*apertures.x;
		if (apertures.y>0.) { bounce+=sash(ray,frame_b,weave_b)*apertures.y; }
		float veil=.075+.081*smoothstep(-.49,.54,ray.y)+.25*graze*graze;
		float exposure=max(apertures.x,apertures.y);
		vec3 reflected=sky*(bounce+vec3(exposure*veil));
		if (lamplit) {
			float alignment=dot(ray,normalize(shade-pane));
			float bulb=smoothstep(.9981,.9996,alignment);
			reflected+=vec3(1.,.787,.561)*(.047+.152*max(0.,ray.y)+.13*smoothstep(.94,1.,alignment)+.46*bulb);
		}
		// The anti-glare coating keeps the panel dark head-on, with a little more sheen at grazing angles.
		vec3 glass=vec3(.021,.026,.032)+reflected*(.26+.12*graze*graze);
		glass+=vec3(.88,.959,1.)*min(.2,dust*.86)*(.08+.94*glass.g+.16*graze);
		ALBEDO=OUTPUT_IS_SRGB?glass:glass*glass;
	}
}
