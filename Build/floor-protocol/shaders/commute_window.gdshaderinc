// Window gaskets and drops are attached to the two sliding leaves.
// Reuse the very same cut for the interior painting and the 3D occupants.
#include "res://shaders/condensed_glass.gdshaderinc"
uniform vec4 carriage; // time since emergence, sideways translation, opening, facing
uniform vec3 aperture; // attitude, local centre of door, rail temperature
uniform vec2 tile_origin; // wall X/Y at the centre of the crossing
uniform float inward=1.;

// Station_enamel uses a staggered 399.05 mm bond. The wall stands still
// while the passengers and their windows slide behind these same joints.
float grout(vec2 p) {
	vec2 size=vec2(.39905,4.19002/21.);
	vec2 grid=(p*vec2(inward,1.)+tile_origin)/size;
	float aa=clamp(.37*length(fwidth(p)),.00045,.025);
	grid.x+=.5*mod(floor(grid.y),2.);
	vec2 edge=(.5-abs(fract(grid)-.5))*size;
	return (1.-smoothstep(.00165-aa,.00165+aa,min(edge.x,edge.y)))*min(1.,.005/aa);
}

float enamel(vec2 p,vec2 h,float r) {
	vec2 d=abs(p)-h+r;
	float dist=length(max(d,vec2(0.)))+min(max(d.x,d.y),0.)-r;
	return 1.-smoothstep(-.003,.003,dist);
}
float stroke(float p,float width) {
	return 1.-smoothstep(width-.002,width+.002,abs(p));
}
float oval(vec2 p,vec2 axes) {
	return 1.-smoothstep(.974,1.03,length(p/axes));
}

float tide_line(vec2 p) {
	float t=carriage.x;
	return 2.35*aperture.x+sin(p.x*10.6+t*2.1)*.015+cos(p.x*16.7-t*.76)*.014;
}

float vibration() {
	return sin(carriage.x*14.71+carriage.y*3.)*.004;
}

void parting(vec2 p,out vec2 q,out vec2 glass,out vec2 pane_size,out float hole,out float seam) {
	float open=carriage.z;
	float watching=carriage.w;
	q=p-vec2(carriage.y,vibration());
	// The two .69 m sliding leaves have their own narrower windows.
	// Fixed panels stay put when they slide. The water reflects this travel.
	float gap=abs(p.x-aperture.y);
	seam=gap-open*.476;
	float still=smoothstep(.61,.97,watching);
	hole=(1.-smoothstep(-.003,.003,seam))*still;
	float from_door=abs(mod(q.x+3.5,7.)-3.5);
	float leaf=1.-smoothstep(.681,.692,from_door-open*.476);
	q.x+=sign(aperture.y-p.x)*open*.476*leaf;
	float fixed_cell=mod(from_door-.69,1.405)-.7025;
	float cell=mix(fixed_cell,from_door-open*.476-.345,leaf);
	float half_panel=mix(.7025,.345,leaf);
	glass=vec2(cell,p.y-1.417);
	pane_size=vec2(half_panel-.099,.495);
}

vec3 condensation(vec3 car,vec2 p,vec2 glass,vec2 pane_size,vec2 slant,float hole,vec4 dew,float flow) {
	float side=abs(glass.x);
	vec3 midnight=vec3(.008,.014,.016);
	// Film and reflected lamps cling to the sliding glass; there
	// is clean air between the open leaves. No full-frame noise.
	float rim=1.-smoothstep(.0,.099,min(pane_size.x-side,pane_size.y-abs(glass.y)));
	float wipe=1.-smoothstep(.039,.33,length((glass+vec2(.054,.076))*vec2(1.57,.81)));
	float haze=clamp((.14+.34*dew.x+.31*rim)*(1.-wipe*.59),.0,.73);
	float grazing=1.-inversesqrt(1.+dot(slant,slant));
	float rail=p.y+slant.y*.69+.004*flow;
	float glow=1.-smoothstep(.008,.04,abs(rail-1.871));
	vec3 reflection=vec3(.037,.069,.079)+vec3(.13,.167,.155)*(grazing+dew.z);
	reflection+=vec3(.159,.137,.112)*glow;
	vec3 chilled=mix(car,reflection,haze+grazing*.21);
	chilled*=1.-dew.y*.19;
	chilled+=vec3(.21,.291,.286)*dew.z;
	chilled=mix(chilled,midnight,stroke(p.y-1.741,.009));
	return mix(chilled,car,hole);
}
