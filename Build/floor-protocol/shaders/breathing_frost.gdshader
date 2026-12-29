shader_type spatial;
render_mode blend_mix, depth_draw_never, specular_schlick_ggx;
#include "res://shaders/condensed_glass.gdshaderinc"

// The sheet is the real width of the patio pane, in metres. No depth
// override: the latch, the player's hands and the original frame win.
uniform vec4 pressure; // time, condensation, mouth, stitch tension
uniform vec2 extent;   // half-width / half-height
uniform vec2 centre;
uniform sampler2D stamp : filter_linear_mipmap,repeat_disable;
varying vec2 paper;
varying vec2 head;
varying float depth;

float bell(vec2 v, vec2 r) {
	vec2 d=v/r;
	return exp(-dot(d,d));
}

float relief(vec2 p, float opening) {
	float y=p.y;
	float x=abs(p.x);
	// Pressed forehead, jaw and the arch of both temples.
	float bulge=.186*bell(p-vec2(0.,.076),vec2(.201,.269));
	bulge+=.039*bell(vec2(x-.152,y+.012),vec2(.072,.167));
	bulge+=.131*bell(p+vec2(0.,.18+opening*.03),vec2(.139,.118));
	// The bony ridges hold; the soft areas in between sink back.
	float brow=y-.086+x*.235;
	bulge+=.035*bell(vec2(x-.086,brow),vec2(.076,.029));
	bulge-=.054*bell(vec2(x-.077,y-.026),vec2(.058,.043));
	bulge+=.022*bell(vec2(x-.073,y-.032),vec2(.038,.019));
	bulge+=.031*bell(vec2(x-.125,y+.039),vec2(.057,.04));
	bulge+=.048*bell(vec2(x,y+.018),vec2(.026,.09));
	bulge+=.085*bell(vec2(x,y+.054),vec2(.034,.032));
	bulge+=.038*bell(vec2(x-.031,y+.064),vec2(.019,.019));
	bulge-=.018*bell(vec2(x-.022,y+.071),vec2(.011,.009));
	// Fabric stretches between the lips as the last wire goes tight.
	vec2 lip=vec2(x,y+.148+opening*.024-.004*sin(p.x*57.));
	float gape=length(lip/vec2(.086-.022*opening,.013+.063*opening));
	bulge+=.031*exp(-pow(abs(gape-1.06)*2.5,2.));
	bulge-=.108*exp(-gape*gape*1.8);
	bulge+=.013*bell(vec2(x-.051-.42*abs(y+.07),y+.132),vec2(.013,.062));
	return bulge;
}

float grit(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float fog(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(grit(i),grit(i+vec2(1.,0.)),f.x),
	           mix(grit(i+vec2(0.,1.)),grit(i+vec2(1.)),f.x),f.y);
}

void vertex() {
	vec2 unit=VERTEX.xy/extent;
	VERTEX.xy*=.69+.31*unit*unit;
	paper=VERTEX.xy;
	float t=pressure.x;
	float tilt=.21+.047*sin(3.1*t);
	vec2 v=paper-centre;
	head=vec2(v.x*cos(tilt)+v.y*sin(tilt),v.y*cos(tilt)-v.x*sin(tilt));
	float rim=smoothstep(0.,.092,min(extent.x-abs(paper.x),extent.y-abs(paper.y)));
	float mask=relief(head,pressure.z);
	// The pane is rigid away from the pressure point. Stretch marks
	// radiate a few centimetres, rather than animating the entire door.
	float x=abs(head.x);
	float radial=length(head*vec2(1.,.79));
	float tension=smoothstep(.109,.195,radial)*(1.-smoothstep(.198,.356,radial));
	float ridges=sin(57.*head.y+17.*sin(2.9*x+head.y)+3.*cos(26.*x)+pressure.z);
	float wrinkles=.0028*tension*ridges;
	float face=(mask+wrinkles+.018*bell(v,vec2(.43,.7)))*rim*pressure.y;
	depth=max(0.,face);
	VERTEX.z+=depth;
}

void fragment() {
	float grow=pressure.y;
	vec2 v=paper-centre;
	vec4 dew=condensate(paper,pressure.x);
	float closeup=1.-smoothstep(.0005,.0031,fwidth(paper.y));
	float grain=mix(.5,grit(floor(paper*746.)),closeup);
	float cloudy=fog(paper*9.2)*.38+dew.x*.29+fog(paper*3.3)*.33;
	float edge=length(v/vec2(.56,.93))+.26*(cloudy-.45)+.031*grain;
	if (edge>grow*1.27) {discard;}
	float bloom=smoothstep(grow*1.27-.36,grow*1.27,edge);
	float soot=smoothstep(.056,.199,depth);
	vec2 pt=vec2(abs(head.x),head.y);
	float occlusion=bell(pt-vec2(.076,.031),vec2(.047,.012));
	occlusion+=bell(pt-vec2(.022,-.072),vec2(.012,.01));
	vec2 mouth=vec2(head.x,head.y+.148+pressure.z*.024-.004*sin(head.x*57.));
	float gap=length(mouth/vec2(.086-.022*pressure.z,.014+.063*pressure.z));
	occlusion+=1.16*(1.-smoothstep(.44,1.17,gap));
	float stretch=sin(103.*head.y+33.*head.x+4.*sin(46.*head.x)+cloudy*3.);
	float fibre=smoothstep(.977,1.,stretch)*(.48+.43*grain);
	// Sideways handprints slide down the wet glass on the last ratchet.
	vec2 stain=vec2(pt.x-.286,pt.y+.071+sign(head.x)*.147+.26*pressure.w);
	vec2 uv=vec2(stain.x-.23*stain.y,-stain.y-.23*stain.x)/vec2(.28,.416)+.5;
	float smear=texture(stamp,clamp(uv,vec2(0.),vec2(1.))).r;
	// Count the dark surgical knots in order, not all on the same frame.
	float bite=mouth.y/(.041+pressure.z*.062);
	float spike=(mouth.x-.004*sin(199.*mouth.y))/.033+3.;
	float bridge=abs(fract(spike-.16*bite)-.5);
	float seam=(1.-smoothstep(.046,.093,bridge))*(1.-smoothstep(.87,1.,abs(bite)));
	seam+=bell(vec2(bridge,abs(bite)-.85),vec2(.18,.19));
	seam*=smoothstep(.0,.08,pressure.w-.9*spike/6.)*(1.-step(.099,abs(mouth.x)));
	vec3 rime=mix(vec3(.165,.218,.238),vec3(.557,.671,.652),cloudy);
	vec3 wax=mix(vec3(.28,.198,.164),vec3(.73,.64,.497),cloudy);
	vec3 tint=mix(rime,wax,soot);
	tint*=mix(vec3(1.),vec3(.47,.17,.13),fibre*.58*soot);
	tint*=1.-clamp(occlusion*.89,0.,.91);
	tint=mix(tint,vec3(.179,.026,.021),smear);
	tint=mix(tint,vec3(.057,.033,.018),clamp(seam,0.,1.));
	tint*=.853+.13*grain+.04*bloom;
	tint*=1.-dew.y*.19*(1.-soot);
	tint+=vec3(.39,.481,.482)*dew.z*(1.-soot);
	if (!OUTPUT_IS_SRGB) { tint=pow(tint,vec3(1.95)); }
	// Derivatives preserve the changing high relief, including each seam.
	vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if (dot(n,NORMAL)<0.) { n=-n; }
	NORMAL=n;
	float side=max(0.,dot(n,normalize(vec3(-.48,.75,.41))));
	ALBEDO=tint;
	ROUGHNESS=mix(.21+.29*dew.x-.108*dew.y,.38+.18*grain,soot);
	SPECULAR=.49-.19*soot;
	EMISSION=tint*(.235+soot*.14+side*.34);
	float wet=max(smear*.86,.26+.36*cloudy+.12*dew.y);
	float contact=smoothstep(.018,.088,depth);
	float inside=max(contact,clamp(occlusion+seam,0.,1.));
	ALPHA=mix(wet,.99,inside)*(1.-bloom)*smoothstep(.02,.29,grow);
}
