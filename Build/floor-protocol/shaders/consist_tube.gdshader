shader_type spatial;
render_mode unshaded, cull_back;
uniform bool confirmed = false;
void fragment() {
	vec2 q=UV-.5;
	vec2 edge=abs(q)-vec2(.464,.449);
	float d=min(max(edge.x,edge.y),0.)+length(max(edge,vec2(0.)))-.036;
	if(d>0.)discard;
	float inset=1.-smoothstep(-.028,.0,d);
	vec3 backlight=vec3(.013,.091,.085);
	vec3 line=confirmed?vec3(.219,.702,.477):vec3(.984,.545,.085);
	vec3 col=backlight*(1.12-dot(q,q)*1.32);
	// The carriage tab repeats the shape, but never the data, of the door plate.
	float tab=step(.671,UV.x)*step(UV.y,.775);
	col=mix(col,vec3(.378,.216,.045),tab*.46);
	float border=1.-smoothstep(.002,.006,abs(UV.x-.669));
	col+=line*.47*border*step(UV.y,.774);
	float trace=1.-smoothstep(.003,.009,abs(UV.y-.777));
	col+=trace*line*.29;
	// Slow beam return and faint internal raster, no full-screen flashes.
	float band=fract(UV.y-.102*TIME);
	col+=backlight*.29*smoothstep(.73,1.,band);
	float fade=1.-smoothstep(.002,.011,fwidth(UV.y));
	float raster=.941+.059*cos(UV.y*967.61)*fade;
	vec2 rail=vec2((UV.x-.5)*1.43,(UV.y-.892));
	float path=1.-smoothstep(.0045,.009,abs(rail.y));
	float stations=1.-smoothstep(.019,.026,length(vec2(mod(rail.x+.14,.28)-.14,rail.y)));
	col+=line*max(stations,path*.67)*(1.-step(.602,abs(rail.x)))*.56;
	float head=confirmed?.56:mix(-.56,.56,smoothstep(0.,.87,fract(.324*TIME)));
	col+=line*(1.-smoothstep(.021,.051,length(vec2(rail.x-head,rail.y))))*.77;
	float strip=abs(UV.y+.171*q.x-.074+.068*VIEW.x-.19*VIEW.y);
	col+=vec3(.056,.067,.079)*exp(-strip*42.)+.041*pow(clamp(1.-VIEW.z,.0,1.),2.);
	col*=raster*mix(.36,1.,inset);
	ALBEDO=OUTPUT_IS_SRGB?sqrt(col):col;
}
