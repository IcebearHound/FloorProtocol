shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Rain clings to the physical faces. Register adjacent clipped pieces in
// metres, including the replacement. No depth or screen texture is needed.
// x: driven rain, y: remaining water, z: district lights.
uniform vec3 storm = vec3(0.);
uniform vec3 map_origin = vec3(0.);
uniform vec4 window_horizon : source_color = vec4(0.);
varying vec2 pane;
varying vec3 along_pane;
varying vec3 to_top;

void vertex() {
	vec3 p = mat3(MODEL_MATRIX)*VERTEX + (MODEL_MATRIX[3].xyz-map_origin);
	vec3 face = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	vec3 across = abs(face.x)>abs(face.z) ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
	pane = vec2(dot(p,across),p.y);
	along_pane = mat3(VIEW_MATRIX)*across;
	to_top = VIEW_MATRIX[1].xyz;
}

vec2 dither2(vec2 p) {
	vec3 n = fract(p.xyx*vec3(.1624,.1262,.1948));
	n += dot(n,n.yzx+32.92);
	return fract((n.xy+n.yz)*n.zx);
}

// The first two channels carry the local surface gradient. The last
// two are the lobe and pin-light, for the dark side of the meniscus.
vec4 lens(vec2 p,float blur) {
	float radius=length(p);
	float edge=1.-smoothstep(1.-blur,1.+blur,radius);
	vec2 normal=p*edge;
	float under=smoothstep(.07,.93,-p.y-.34*p.x);
	float rim=1.-smoothstep(.08,.43+blur,length(p-vec2(.26,.59)));
	return vec4(normal,edge,(under*.54+rim*.86)*edge);
}

vec4 seeds(vec2 metres,float pixel,float scale) {
	vec2 uv=metres*vec2(26.,34.)*scale;
	vec2 cell=floor(uv);
	vec2 r=dither2(cell+56.);
	vec2 shift=dither2(cell.yx+5.);
	float height=(.00135+.00292*r.x*r.x)/scale;
	vec2 p=(fract(uv)-.5-.64*(shift-.5))/(vec2(26.,29.)*scale*height);
	float size=pixel/height;
	float density=smoothstep(.12,.26,storm.y-.67*r.y);
	return lens(p,min(.84,size*.61))*density*(1.-smoothstep(1.13,3.5,size));
}

// Gravity advances a bead down one meandering track, sweeping away
// stationary pin drops. The bead hangs momentarily before slipping.
vec4 stream(vec2 metres,float pixel,float seconds,out float stripe) {
	vec2 uv=metres*vec2(13.2,2.8);
	float lane=floor(uv.x);
	vec2 rng=dither2(vec2(lane,13.));
	float t=seconds*(.32+.76*rng.y)+rng.x*17.;
	float speed=t-.051*sin(t*11.+lane)-.032*sin(t*7.);
	float height=.75+.58*dither2(vec2(9.,lane)).y;
	float course=uv.y*height+speed;
	float dy=(fract(course)-.18)/height;
	float slip=dither2(vec2(lane,floor(course))).x;
	float curl=sin(uv.y*12.+lane)*.042+.018*sin(uv.y*37.+lane);
	float dx=(fract(uv.x)-.5-.42*(rng.x-.5)-curl)/13.2;
	float strength=storm.x*smoothstep(.07,.42,storm.x+.13-rng.y*.64) * smoothstep(.1,.53,slip);
	float width=.004+.002*rng.x;
	float tail=smoothstep(-.011,.043,dy)*(1.-smoothstep(.27,.775,dy*height));
	float streak=1.-smoothstep(.001,.0026+pixel,abs(dx));
	stripe=tail*strength*streak;
	vec2 p=vec2(dx/width,dy*31.3);
	vec4 bead=lens(p,clamp(pixel*.6/width,.075,.89));
	bead.xy+=vec2(dx*134.,.0)*streak*tail;
	bead.w+=tail*streak*(.085+.057*sin(uv.y*30.));
	bead.z+=tail*streak*.24;
	return bead*strength*(1.-smoothstep(.006,.014,pixel));
}
float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float smudge(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(cell), grain(cell + vec2(1.0, 0.0)), f.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	float grazing = pow(clamp(1.0 - dot(normalize(NORMAL), normalize(VIEW)), 0., 1.), 5.0);
	float pixel=max(fwidth(pane.x),fwidth(pane.y));
	float fine=1.-smoothstep(.018,.052,pixel);
	float dust=.263;
	if(fine>0.) dust=mix(dust,smoothstep(.45,.9,smudge(UV*vec2(13.,9.))),fine);
	ALBEDO = mix(vec3(0.66, 0.79, 0.80), vec3(0.79, 0.77, 0.68), dust * 0.06);
	// Soften near-lamp highlights without whitening the transparent pane.
	ROUGHNESS = 0.28 + dust * 0.035;
	SPECULAR = 0.45;
	METALLIC = 0.0;
	ALPHA = 0.11 + grazing * 0.25 + dust * 0.006;
	// Only the installed sheets follow the district sky, not carried glass.
	float d=length(VERTEX);
	float reach=smoothstep(6.,38.,d)*window_horizon.a;
	EMISSION=window_horizon.rgb*reach*(OUTPUT_IS_SRGB ? .42 : .16);
	ALPHA+=.07*reach;
	if (storm.y>0.) {
		float mist=storm.y*smoothstep(.44,.96,dust)*.042;
		vec4 bead=vec4(0.);
		// The widest droplet is 4.27 mm and its kernel is already zero
		// at 3.5 radii. A zoom lens uses its own pixel footprint.
		if(pixel<.015) {
			float path=0.;
			vec4 flow=stream(pane,pixel,TIME,path);
			vec4 pool=seeds(pane,pixel,1.) + seeds(pane+vec2(1.714,0.351),pixel,1.9)*.75;
			bead=pool*(1.-path)+flow;
		}
		// When the eye presses up to the slat and focuses on someone
		// several metres away, a 3 mm bead should not eclipse their face.
		float near_pane=1.-smoothstep(.16,.43,abs(VERTEX.z));
		float far_focus=smoothstep(1.74,4.25,abs(PROJECTION_MATRIX[1][1]));
		bead*=1.-near_pane*mix(.45,.936,far_focus);
		float mask=min(1.,bead.z);
		vec3 key=mix(vec3(.71,.92,1.),vec3(.27,.478,.82),storm.z);
		NORMAL=normalize(NORMAL+(.97*along_pane*bead.x+to_top*bead.y));
		SPECULAR+=.22*mask;
		ROUGHNESS=mix(ROUGHNESS+mist,.085,mask);
		ALBEDO=mix(ALBEDO,vec3(.15,.204,.223),.67*mask);
		EMISSION+=key*bead.w*(.84+.21*storm.z);
		ALPHA+=mist+mask*.46+bead.w*.085;
	}
	ALPHA*=1.-smoothstep(86.,172.,d)*window_horizon.a;
}
