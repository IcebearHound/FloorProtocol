shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// A pinprick of reflected window, the inverted lamp and a second meniscus.
// The clear middle transmits the actual room by blending. There is no screen
// copy, depth resolve, light loop or per-view texture for a 2 to 5 pixel bead.
uniform vec4 flow; // scene seconds, presence, rise in metres, petrol
varying vec2 local;
varying vec4 detail;

void vertex() {
	vec4 seed=INSTANCE_CUSTOM;
	float oily=flow.w;
	float phase=fract(seed.x+flow.x*mix(.43+.54*seed.y,.44+.37*seed.y,oily));
	float speed=.28+1.44*phase;
	float rise=phase*(.28+.72*phase);
	float bend=seed.w*mix(.12,.24,oily);
	vec2 curl=vec2(sin(seed.z*17.+phase*3.67),cos(phase*4.13+seed.y*22.));
	vec3 drift=vec3(curl.x,0.,curl.y)*(bend*(1.-rise));
	vec3 at=MODELVIEW_MATRIX[3].xyz+mat3(VIEW_MATRIX)*(drift+vec3(0.,rise*flow.z,0.));
	float z=max(.01,-at.z);
	float pixel=2.*z/max(1.,VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]));
	float physical=mix(.0015,.0066,seed.z*seed.z)*mix(1.,.82,oily);
	float r=max(pixel*.67,physical);
	float present=flow.y*smoothstep(.15,.41,z)*smoothstep(.0,.083,phase)*(1.-smoothstep(.921,1.,phase));
	present*=clamp(.33+physical/r,.38,1.);
	float line=mix(1.5+speed*2.4,6.5+speed*7.2,oily)*(.73+.41*seed.z);
	vec2 vertical=VIEW_MATRIX[1].xy;
	float facing=length(vertical);
	vec2 axis=facing>.001?vertical/facing:vec2(0.,1.);
	vec2 across=vec2(axis.y,-axis.x);
	float tail=mix(1.,line,min(1.,facing));
	// +Y here is the leading edge, even when the camera is pitched up.
	local=vec2((UV.x*2.-1.)*1.26,mix(1.24,-tail-.4,UV.y));
	// The water can pass through a camera. Collapse before the near clip
	// instead of shading a screen-sized transparent card at zero alpha.
	at.xy+=r*smoothstep(.13,.24,z)*(local.x*across+local.y*axis);
	detail=vec4(present,tail,seed.z,clamp(pixel/max(r,.0001),.04,1.4));
	POSITION=PROJECTION_MATRIX*vec4(at,1.);
}

void fragment() {
	float behind=max(0.,-local.y);
	float along=clamp(behind/detail.y,0.,1.);
	float head_y=local.y/(1.+.39*behind);
	float taper=1.+.37*behind;
	vec2 p=vec2(local.x*taper,head_y);
	float d=dot(p,p);
	float aa=detail.w*.67;
	float glass=1.-smoothstep(1.-aa,1.+aa,d);
	float rim=smoothstep(.36,1.,d);
	vec3 n=vec3(p,sqrt(max(0.,1.-d)));
	vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(vec3(0.,0.,-1.),n);
	float sky=smoothstep(.07,.82,ray.y);
	float glint=max(0.,1.-length(p-vec2(-.36,.46))*(3.8-1.34*detail.w));
	float invert=(1.-smoothstep(.0,.20+.1*aa,abs(p.y+.57-.26*p.x*p.x)))*(1.-rim);
	float shine=clamp(glint*1.5+invert*.74+rim*sky*.94,0.,1.);
	vec3 cool=mix(vec3(.72,.86,.89),vec3(1.,.79,.59),flow.w);
	vec3 glint_rgb=mix(cool,vec3(1.,.985,.92),glint);
	vec3 color=mix(vec3(.046,.073,.091),glint_rgb,shine);
	float body=glass*(.104+.34*rim+.59*shine);
	// A hairline connecting the neck to a breaking-off satellite drop.
	float trail=(1.-smoothstep(.014,.23+.32*aa,abs(local.x)))*smoothstep(.24,1.,behind);
	trail*=(1.-smoothstep(.16,1.,along))*(.19+.29*flow.w);
	float fleck=1.-smoothstep(.09,.39+.15*aa,length(vec2(local.x,behind-detail.y*.83)));
	fleck*=smoothstep(2.8,4.1,detail.y)*detail.z*.61;
	float streak=max(trail,fleck);
	color=mix(color,cool,clamp(streak/max(.001,streak+body),0.,1.));
	ALBEDO=OUTPUT_IS_SRGB?color:pow(max(color,vec3(0.)),vec3(2.2));
	ALPHA=clamp(max(body,streak)*detail.x,0.,.94);
}
