// Both sheets use the same 4 x 4 metre-bay layout, including the sash
// positions. The index is a household, never a chunk or a camera ID.
#include "res://shaders/residential_atlas.gdshaderinc"

uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool brick = false;
uniform float lit_fraction = 0.;
uniform float wetness = 0.;
varying vec3 plot;

vec3 tenants(vec3 p) {
	vec3 r=fract(p*vec3(.1031,.11369,.13787));
	r+=dot(r,r.yxz+19.19);
	return fract((r.xxy+r.yzz)*r.zyx);
}

vec3 dwelling(vec2 origin) {
	return tenants(vec3(floor(origin*2.+.5),51.3));
}

vec3 household(float column,float row) {
	return tenants(vec3(column+plot.x*87.,row+plot.y*67.,plot.z*123.));
}

float occupied(float chance) {
	// A short shoulder avoids a simultaneous hard switch as dusk advances.
	return smoothstep(chance,chance+.014,lit_fraction);
}

vec3 bulb(vec3 randoms,bool stair) {
	// Cool stair tubes, occasional blue televisions, warmer tungsten rooms.
	vec3 light=stair ? vec3(.62,.865,.793) : (randoms.z<.198 ? vec3(.411,.638,.91) : vec3(1.,.578,.244));
	return light*(.36+.438*randoms.y);
}

float pane_rect(vec2 p,vec2 half_size,vec2 aa) {
	vec2 sides=1.-smoothstep(half_size-aa,half_size+aa,abs(p));
	return sides.x*sides.y;
}

float blind_bar(float x,float half_size,float aa) {
	return (1.-smoothstep(half_size-aa,half_size+aa,abs(x)))*min(1.,half_size/aa);
}

float light_mask(float tile,vec2 uv,vec2 px) {
	// Measured in each photograph, from the upper left. Don't illuminate
	// the lintel, the kitchen compressor, the laundry or a balcony apron.
	if (tile==12.) {
		float cover=pane_rect(uv-vec2(.515,.437),vec2(.123,.363),px);
		return cover*(1.-blind_bar(mod(uv.y+.016,.154)-.077,.016,px.y))*.684;
	}
	if (tile==13.) return pane_rect(uv-vec2(.385,.31),vec2(.152,.097),px)*.57;
	if (tile==14.) return pane_rect(uv-vec2(.5,.317),vec2(.257,.143),px)*.341;
	if (tile>=8.) {
		float cover=pane_rect(uv-vec2(.5,.373),vec2(.393,.148),px);
		float frame=blind_bar(mod(uv.x+.108,.217)-.108,.014,px.x);
		return cover*(1.-frame)*(tile==9. ? .54 : .87);
	}
	if (tile==1.) return pane_rect(uv-vec2(.49,.527),vec2(.088,.177),px);
	float bottom=tile<4. ? .743 : .681;
	vec2 span=vec2(.313,(bottom-.356)*.5);
	float cover=pane_rect(uv-vec2(.5,.356+span.y),span,px);
	float bar=blind_bar(uv.x-.5,.019,px.x);
	if (tile==3. || tile==5.) bar=max(bar,blind_bar(mod(uv.x,.057)-.029,.006,px.x));
	return cover*(1.-bar);
}

vec3 wash(vec3 pigment,float weather) {
	// A block is repainted as a whole. A single flat can only change
	// hardware and curtains, not the colour of its neighbour's masonry.
	vec3 tint=mix(vec3(.902,.987,1.023),vec3(1.094,.958,.797),plot.y);
	if (brick) {
		vec3 ash=vec3(dot(pigment,vec3(.31,.526,.164)));
		pigment=mix(pigment,ash,.075+.396*plot.z);
	} else {
		tint*=mix(vec3(.919,1.,.885),vec3(1.08,.96,.951),plot.z);
	}
	return pigment*tint*(.866+.271*plot.x)*(1.-weather*.233);
}

vec3 suite(float kind,float column,vec2 grid,vec2 dx,vec2 dy,out vec3 light) {
	float level=floor(grid.y);
	vec3 people=household(column,level);
	vec2 p=vec2(fract(grid.x),1.-fract(grid.y));
	float tile=floor(people.y*8.);
	if (kind==1.) tile=8.+floor(people.y*4.);
	else if (kind==2.) tile=level<.5 ? 14. : 12.;
	else if (kind==3.) tile=13.;
	else if (kind==4.) tile=15.;
	else if (kind==5.) tile=12.;
	// Keep rainwater stacks continuous floor to floor and the address
	// right-reading. Ordinary casements can open either way.
	vec2 orientation=vec2(1.,-1.);
	if (tile<12. && people.z>.5) {
		p.x=1.-p.x;
		orientation.x=-1.;
	}
	vec2 footprint=max(abs(dx)+abs(dy),vec2(.0001));
	vec3 address=atlas_guard(p,footprint,.012);
	vec2 uv=vec2(mod(tile,4.),floor(tile*.25))+address.xy;
	vec2 rate=orientation*(.25*address.z);
	vec3 pigment=textureGrad(sheet,uv*.25,dx*rate,dy*rate).rgb;
	if (OUTPUT_IS_SRGB) pigment*=pigment;
	float width=max(footprint.x,footprint.y);
	light=vec3(0.);
	if (tile<15. && lit_fraction>people.x) {
		float visible=1.-smoothstep(.166,.539,width);
		float mask=light_mask(tile,p,footprint*.519);
		float curtains=clamp(.32+pigment.g*2.45,.31,1.);
		light=bulb(people,tile>=12.)*(occupied(people.x)*mask*visible*curtains);
	}
	float reveal=mix(.913,1.05,people.z);
	float shaded=kind==2. || kind==5. ? .75 : 1.;
	float tint=mix(1.,reveal,1.-smoothstep(.12,.37,width));
	return pigment*(shaded*tint);
}
