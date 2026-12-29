shader_type spatial;
render_mode cull_disabled, unshaded;

// An unlit patch of asphalt fills from the edges of the canopy. Two
// streams of oncoming headlights where there should have been sky.
uniform vec3 flood; // time, aperture, speed
uniform sampler2D road : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 tile;

void vertex() {
	tile=VERTEX.xz;
	float radius=length(tile);
	VERTEX.y+=.105*sin(radius*3.1-flood.x*2.4)+.047*sin(tile.x*1.8+flood.x*2.);
}

float hash(vec2 p) {
	vec3 q=fract(p.xyx*.1031);
	q+=dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}

void fragment() {
	vec2 p=tile;
	float r=length(p);
	float a=atan(p.y,p.x);
	float wave=flood.x*2.41;
	float drift=.22*sin(a*9.+wave)+.13*sin(a*21.-wave)+.044*sin(a*51.+wave);
	float edge=6.88*flood.y-r+drift;
	if(edge<0.) { discard; }
	p+=vec2(cos(a),sin(a))*(.064*sin(8.*r-wave)+.031*sin(15.*r-2.*wave));
	float lane=abs(p.y);
	float slide=p.x+flood.x*flood.z;
	vec3 grain=texture(road,vec2(slide,p.y)*.27).rgb;
	if (!OUTPUT_IS_SRGB) { grain=pow(max(grain,vec3(0.)),vec3(.4545)); }
	vec3 col=vec3(.038,.051,.063)+grain*vec3(.104,.163,.167);
	float band=min(abs(lane-1.47),abs(lane-4.58));
	if ((band<.069 && fract((slide+.6)/2.25)>.31) || abs(lane-4.87)<.051) {
		col+=vec3(.38,.292,.139)+grain*.61;
	}
	vec2 rays=vec2(fract((slide+p.y*.11)/4.3),fract((lane+.06)/3.12)-.5);
	float source=exp(-abs(abs(rays.y)-.283)*33.);
	col+=vec3(.925,.192,.071)*source*smoothstep(.14,1.,rays.x)*1.06;
	float oil=sin(r*9.-wave+sin(3.*a)+sin(p.y*5.+wave));
	vec3 slick=.5+.5*sin(vec3(0.,1.1,2.7)+r*2.+a*5.+wave);
	col+=slick*(.025+.04*oil);
	col+=vec3(.62,.092,.021)*exp(-abs(edge-.051)*10.);
	col*=.79+.21*hash(floor(p*69.));
	ALBEDO=OUTPUT_IS_SRGB?col:pow(max(col,vec3(0.)),vec3(2.2));
}
