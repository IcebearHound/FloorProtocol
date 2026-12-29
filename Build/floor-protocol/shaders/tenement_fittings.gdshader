shader_type spatial;
render_mode specular_disabled;

uniform sampler2D zinc : source_color, repeat_enable, filter_linear_mipmap;
varying float part;
varying vec2 surface;
varying vec2 panel;
varying float casing;
varying float exposure;
varying float detail;

void vertex() {
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 side=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	surface=abs(side.y)>.6 ? p.xz : (abs(side.x)>.6 ? p.zy : p.xy);
	vec2 extent=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[2].xyz));
	bool along=extent.x>extent.y;
	casing=abs(along ? NORMAL.z : NORMAL.x)-abs(NORMAL.y);
	panel=along ? VERTEX.xy : VERTEX.zy;
	part=round(INSTANCE_CUSTOM.r*4.);
	vec2 axis=round(INSTANCE_CUSTOM.gb*2.-1.);
	float depth=INSTANCE_CUSTOM.a*1.2;
	vec3 offset=CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz;
	float d2=dot(offset,offset);
	detail=1.-smoothstep(729.,3364.,d2);
	exposure=.87+.13*max(0.,dot(axis,NORMAL.xz))+.1*NORMAL.y;
	// Fold the thin stools and leaders into their matching painted
	// projections first. Keep the deeper balconies and hoods for another
	// street. Roof cappings, chimney pots and lift huts never retract.
	if (d2>4225. && dot(axis,axis)>.5) {
		float fold=depth<.19 ? smoothstep(4225.,13225.,d2) : smoothstep(12544.,38416.,d2);
		float scale=dot(extent,abs(axis));
		float z=dot(VERTEX.xz,axis)+(depth+.012)/scale;
		VERTEX.xz-=axis*(z*fold);
		if(fold>=1.) VERTEX=vec3(0.);
	}
	if(part>3.5) VERTEX.z*=1.-smoothstep(3721.,11025.,d2);
}

float strip(float distance_m,float radius,float px) {
	return (1.-smoothstep(radius-px,radius+px,abs(distance_m)))*min(1.,1.3*radius/px);
}

void fragment() {
	vec2 px=max(fwidth(panel)*.55,vec2(.001));
	vec2 dx=dFdx(surface);
	vec2 dy=dFdy(surface);
	vec3 enamel=COLOR.rgb;
	if(!OUTPUT_IS_SRGB) enamel=pow(enamel,vec3(2.2));
	float wear=1.;
	if(detail>0.) {
		vec3 tooth=textureGrad(zinc,surface*.58,dx*.58,dy*.58).rgb;
		if(OUTPUT_IS_SRGB) tooth*=tooth;
		wear+=detail*(tooth.g-.383)*1.17;
	}
	vec3 paint=enamel*wear*exposure;
	if(part==3. && casing>.5) {
		// Compressor fan, stamped grille, service lid and enamel badge.
		vec2 point=(panel+vec2(.095,0.))*vec2(1.66,1.);
		float r=length(point);
		float rim=1.-smoothstep(.35,.397,r);
		float grille=.74-.37*smoothstep(.28,.358,r)-.31*(1.-smoothstep(.036,.089,r));
		float slots=sin(panel.y*121.)*(1.-smoothstep(.006,.022,px.y));
		float ring=strip(r-.326,.012,max(px.x*1.66,px.y));
		float seam=strip(panel.x-.21,.008,px.x);
		paint*=1.-rim*(grille+.138*slots)-seam*.54;
		paint+=enamel*ring*.24;
		float label=1.-smoothstep(.08,.11,max(abs(panel.x-.35),abs(panel.y-.26)*2.6));
		paint=mix(paint,vec3(.057,.162,.204),label*detail);
	} else if(part==2. && casing>.5) {
		// Four folded panels over an opaque parapet. No alpha grille or
		// actual bars at sub-pixel spacing.
		float ridge=abs(fract(panel.x*4.+.5)-.5)*.25;
		float bead=strip(ridge,.009,px.x);
		float edge=strip(abs(panel.y)-.424,.023,px.y);
		float fold=sin(panel.x*119.)*(1.-smoothstep(.004,.019,px.x));
		paint*=.83+.135*panel.y+detail*(.094*fold-.31*bead+.27*edge);
	} else if(part==1. && casing>.5) {
		float hem=strip(panel.y+.405,.024,px.y);
		float cloth=.94+.14*sin(panel.x*28.+panel.y*1.6)+.08*cos(panel.x*48.);
		paint*=mix(1.,mix(cloth,.57,hem),detail);
	}
	ALBEDO=paint;
	ROUGHNESS=.74;
}
