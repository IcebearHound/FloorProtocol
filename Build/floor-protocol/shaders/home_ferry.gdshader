shader_type spatial;
// 槐荫渡. The four ink plates register differently in the water.
// No clock or wall-time animation: a checkpoint must reconstruct the same print.
uniform vec4 stock : source_color = vec4(.93,.85,.7,1.);
uniform vec4 pine : source_color = vec4(.055,.152,.17,1.);
uniform vec4 tide : source_color = vec4(.22,.407,.41,1.);
uniform vec4 oxide : source_color = vec4(.89,.244,.106,1.);
uniform int day = 1;
uniform bool canvas = false;
uniform bool answered = false;
uniform float beam = 0.0;

float grain(vec2 p) {
	vec3 q = fract(p.xyx*vec3(.1031,.11369,.13787));
	q += dot(q, q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float ridge(float x) {
	return .078*sin(4.1*x)+.039*sin(10.3*x+1.4)+.019*sin(x*23.)+.008*sin(x*48.3);
}
float stroke(float d, float radius, float aa) {
	return 1.-smoothstep(radius-aa,radius+aa,abs(d));
}
float figure(vec2 at, float scale, float aa) {
	vec2 p = at / scale;
	float a = aa/scale;
	float head = stroke(length(p-vec2(.002,.147)),.018,a);
	float coat = stroke(p.x-.002,.034-.124*p.y,a)*stroke(p.y-.079,.05,a);
	float legs = stroke(abs(p.x)-.012,.007,a)*stroke(p.y-.02,.022,a);
	return max(head,max(coat,legs));
}
void fragment() {
	vec2 p = UV*vec2(2.2,1.);
	float aa = clamp(fwidth(p.y)*.8,.0009,.014);
	float fleck = grain(floor(p*vec2(890.,620.)));
	float line = grain(vec2(floor(p.y*244.),2.));
	p += vec2(fleck-.5,line-.5)*.003;
	float h = .602;
	bool river = p.y>h;
	float x = p.x;
	float y = p.y;
	if (river) {
		x += (line-.48)*(.02+.11*(p.y-h));
		y = h-(p.y-h)*1.38;
	}
	vec3 ink = pine.rgb;
	vec3 red = oxide.rgb;
	vec3 paper = stock.rgb;
	vec3 green = tide.rgb;
	vec3 color = mix(paper,green,.15*(1.-y));
	// Sun and mist, hills, the far city and sparse windows of the night shift.
	float sun = stroke(length(vec2(x-1.38,y-.335)),.204,aa);
	color = mix(color,red,sun);
	float cloud = stroke(y-.249,.006,aa)*stroke(x-1.62,.177,aa)+stroke(y-.272,.003,aa)*stroke(x-1.552,.086,aa);
	color = mix(color,paper,.75*cloud);
	if (y>.405+ridge(x*1.63)-.17*abs(x-1.25)) {
		color = mix(green,paper,.61);
	}
	if (y>.463+ridge(x*1.23+2.)-.22*abs(x-1.36)) {
		color = mix(green,paper,.31);
	}
	float block = floor(x*26.);
	float roof = .537-.103*grain(vec2(block,4.))-.05*abs(x-1.38);
	if (x>.73 && x<1.88 && y>roof && fract(x*26.)>.025) {
		color = mix(green,paper,.11);
		if (fract(y*94.)<.38 && fract(x*104.)<.46 && grain(floor(vec2(x*104.,y*94.)))>.88) {
			color = paper;
		}
	}
	// Evergreen skyline carved into the darkest plate.
	float bank = .593-.176*pow(min(1.,abs(x-1.28)*1.1),2.)+.4*ridge(x+1.34);
	float tree = grain(vec2(floor(x*36.),6.));
	float teeth = 1.-abs(fract(x*36.)-.5)*2.;
	if (y>bank-.11*tree*teeth && (x<.89 || x>1.72)) {
		color = mix(ink,green,.28);
	}
	if (river) {
		color = mix(color,green,.28+.23*line);
		if (line>.84 && fract(x*3.+line*17.2)<.56) { color=mix(color,paper,.51); }
		if (line<.12 && y>.475) { color=green; }
	}
	// Two sagging wires. Their reflection vanishes behind the piles.
	if (!river && x<.99) {
		float u = fract((x-.27)/.72);
		float wire = .128+.317*x+.166*u*(1.-u);
		float cuts = max(stroke(wire-y,.002,aa),stroke(wire+.031-y,.002,aa));
		if (y>.11 && y<.69 && abs(x-.27)<.013) { cuts=1.; }
		if (abs(x-.27)<.093 && abs(y-.193)<.011) { cuts=1.; }
		if (abs(x-.99)<.006 && y>.391 && y<.59) { cuts=1.; }
		color=mix(color,ink,cuts);
	}
	if ((x<.84 && p.y>.557+.32*x+ridge(x)*.3) || p.y>1.01-.07*abs(x-.96)+.32*ridge(x*1.5)) { color=ink; }
	// Landing. On the second morning someone is waiting *only* in the river.
	float foot = .715;
	float span = p.y-foot;
	float height = abs(span);
	float sx = p.x;
	if (span>0.) {
		sx += (line-.5)*(.006+.06*height);
		height *= .81;
	}
	float visitor = day==2 ? 1.61 : (day==3 ? 1.35 : 1.13);
	if (answered) { visitor=.982; }
	float body = figure(vec2(sx-.838,height),1.,aa);
	bool double_print = answered || (day>=2 && span>0.) || day>=4;
	if (double_print) {
		float size = answered ? .96 : .87+.22*float(day-2);
		float ghost = figure(vec2(sx-visitor,height),size,aa);
		// The lamp lifts the upper plate; the reflection stays put.
		if (!answered && span<0.) { ghost *= 1.-beam; }
		body = max(body,ghost);
	}
	if (p.x<1.22 && (abs(span)<.014 || (span>0. && fract(x*5.2)<.15))) { body=1.; }
	if (span>0. && line>.84) { body*=.47; }
	color=mix(color,ink,body);
	if (canvas && abs(sx-.811)<.029 && height>.021 && height<.088) { color=red; }
	if (p.x<.28 && p.y>.618+ridge(x)) { color=ink; }
	ALBEDO = color*(.955+.088*fleck);
	ROUGHNESS = .93;
	SPECULAR = .12;
}
