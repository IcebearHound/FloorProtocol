shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D load_map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D dew : filter_linear_mipmap, repeat_enable;
uniform float spin;
uniform float torque;
uniform bool dryer;
uniform bool bank;
uniform bool full;

varying vec2 pane;
varying vec2 tub;
varying flat float rack;

void vertex() {
	pane=UV;
	rack=bank ? fract((float(INSTANCE_ID)+.5)*.618034) : 0.;
	float angle=spin+sin(spin*1.25)*.21+6.283*rack;
	tub=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*pane;
}

void fragment() {
	vec2 ripple=pane*vec2(.64,-.64)+vec2(.23+rack,.43-rack);
	float bead=texture(dew,ripple).r;
	vec2 slope=vec2(dFdx(bead),dFdy(bead));
	float tilt=dot(normalize(VIEW),NORMAL);
	vec2 spot=tub*vec2(.414,-.414)+vec2(.47,.528);
	spot+=.034*slope+.024*VIEW.xy;
	vec3 load=texture(load_map,spot).rgb;
	if (OUTPUT_IS_SRGB) load*=load;
	// Backlit laundry is behind the porthole. Condensation and ceiling
	// reflections stay on the glass, even during the fastest spin.
	vec3 linen=load*(dryer ? vec3(5.4,3.5,2.75) : vec3(3.6,4.2,4.8));
	// Empty barrels show a punched steel rear wall, not a second copy of
	// the folded ticket. The other machines use stable per-instance phases.
	float r=length(spot-vec2(.47,.528));
	vec2 grid=spot*22.;
	grid.x+=.5*mod(floor(grid.y),2.);
	float punch=1.-smoothstep(.17,.3,length(fract(grid)-.5));
	float hoop=1.-smoothstep(.005,.023,abs(r-.28));
	float holes=punch*(1.-smoothstep(.21,.77,length(fwidth(grid))));
	vec3 barrel=vec3(.083,.112,.12)*(.63+spot.y*.36+.36*hoop-.56*holes);
	linen=bank ? mix(barrel,linen*.76,step(.63,rack)) : (full ? linen : barrel);
	vec2 p=pane+vec2(.31,-.16)*VIEW.xy;
	float rim=smoothstep(.61,1.05,length(pane));
	float rung=1.-smoothstep(.047,.063,abs(p.y-.55+.2*p.x+.16*p.x*p.x));
	rung*=1.-smoothstep(.54,.67,abs(p.x+.18));
	float strip=(1.-smoothstep(.075,.092,abs(p.x-.54+.11*p.y*p.y)))*(1.-smoothstep(.32,.62,abs(p.y+.04)));
	vec3 tint=dryer ? vec3(.021,.017,.015) : vec3(.013,.026,.03);
	vec3 enamel=tint+linen*(1.-rim*.87)+vec3(.055,.079,.09)*rim;
	enamel+=vec3(.186,.222,.231)*(.46*rung+.25*strip+pow(1.-clamp(tilt,0.,1.),2.4));
	enamel+=bead*vec3(.072,.1,.121);
	enamel+=torque*vec3(.011,.026,.025);
	NORMAL=normalize(NORMAL+vec3(slope*1.9,0.));
	ALBEDO=OUTPUT_IS_SRGB ? .96*sqrt(enamel) : enamel;
	ROUGHNESS=.29-.18*bead;
	SPECULAR=.41;
}
