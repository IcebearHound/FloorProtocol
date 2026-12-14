shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

// The gallery, the visitor and the glass have different depths. Keep the
// water in pane space: it shouldn't follow the corridor's vanishing point.
uniform sampler2D passage : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D visitor : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D palm : filter_linear_mipmap, repeat_disable;
uniform float seconds;
uniform vec2 parallax;
uniform vec2 fingertip = vec2(-1.0);
uniform vec3 trail[8];
uniform int trail_count = 0;
uniform vec4 knock = vec4(0.5,0.5,5.0,0.0); // position, age, strength
uniform vec3 hand = vec3(0.36,0.45,0.0);
uniform float tube = 1.0;
uniform float safety = 1.0;
uniform float approach = 0.0;
uniform float presence = 1.0;
uniform float weather = 1.0;

float hash(vec2 id) {
	vec3 p = fract(id.xyx * vec3(.1031,.1030,.0973));
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

float haze(vec2 p) {
	vec2 corner = floor(p);
	vec2 f = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(hash(corner),hash(corner+vec2(1,0)),f.x),
		mix(hash(corner+vec2(0,1)),hash(corner+vec2(1)),f.x),f.y);
}

vec3 linear_light(vec3 rgb) {
	return OUTPUT_IS_SRGB ? pow(rgb,vec3(2.2)) : rgb;
}

// Stagger direction, speed and length between the foreground and the back
// of the stairwell. Short streaks are visible in the light outside.
float downpour(vec2 p, float rate) {
	p.x -= .026*p.y;
	p *= vec2(192.0,6.0);
	float phase = hash(vec2(floor(p.x),2.0));
	p.y -= seconds*rate*(.7+phase*.6)+phase*30.0;
	vec2 cell = fract(p);
	float line = max(0.0,1.0-abs(cell.x-.5)*3.0);
	return line*line*max(0.0,.16-abs(cell.y-.5))*step(.58,hash(floor(p)));
}

// Each column carries a slow bead with a thin, irregular trail of water.
vec3 beads(vec2 uv, float rate) {
	vec2 grid = uv*vec2(32.0,3.0);
	float seed = hash(vec2(floor(grid.x),9));
	grid.y += seed*11.0-seconds*rate*(.4+seed);
	vec2 id = floor(grid);
	vec2 f = fract(grid)-.5;
	f.x += (hash(id)-.5)*.62 + .05*sin(uv.y*32.0+seed*41.0);
	float head = length(f*vec2(1.0,4.2));
	float bead = (1.0-smoothstep(.016,.061,head))*step(.23,seed);
	float tail = (1.0-smoothstep(.001,.015,abs(f.x))) *
		smoothstep(-.49,-.04,f.y)*(1.0-smoothstep(-.01,.0,f.y))*step(.45,seed);
	return vec3(f*vec2(1.0,5.0)*bead,bead*(.4+9.0*f.y)+tail*.17);
}

float wiped(vec2 p, vec2 aspect) {
	vec2 a = fingertip*aspect;
	float result = 1.-smoothstep(.013,.046,length(p-a));
	for (int i=0; i<trail_count; i++) {
		float age = seconds-trail[i].z;
		vec2 b = trail[i].xy*aspect + vec2(0.,age*.012);
		vec2 v = a-b;
		float along = clamp(dot(p-b,v)/max(.000001,dot(v,v)),0.,1.);
		// Don't draw a line across the post after a jump between panes.
		float distance_to_mark = length(p-b-v*along*(1.-step(.048,dot(v,v))));
		float opacity = 1.-smoothstep(.12,1.35,age);
		result = max(result,(1.-smoothstep(.009,.042,distance_to_mark))*opacity);
		a = b;
	}
	return result;
}

void fragment() {
	vec2 aspect = vec2(1.78,1.0);
	float edge = min(min(UV.x,1.0-UV.x)*aspect.x,min(UV.y,1.0-UV.y));
	float rim = 1.0-smoothstep(.0,.20,edge);
	vec3 rain = beads(UV,.18)+beads(UV*1.58+.25,.09)*.7;
	vec2 d = (UV-knock.xy)*aspect;
	float ring = (length(d)-knock.z*.65)*36.0;
	float impact = exp(-ring*ring-knock.z*5.0)*knock.w;
	vec2 refract_uv = weather*(rain.xy*.12 + d*impact*.049);
	vec2 uv = UV+refract_uv;
	float depth = 1.0-smoothstep(.0,.91,length((uv-vec2(.52,.51))*aspect));
	vec2 hall = (uv-.5)*.954+.5-parallax*(.16+.84*depth);

	// The water mirrors the feet even during the moment the visitor is gone.
	float floor_mask = smoothstep(.565,.93,hall.y) * (1.0-smoothstep(.08,.32,abs(hall.x-.515)));
	float ripples = haze(hall*vec2(23.0,163.0)+seconds*.95)-.5;
	hall += floor_mask*ripples*vec2(.004,.009);
	vec3 color = linear_light(texture(passage,hall).rgb);
	float bulb = smoothstep(.04,.31,color.r-max(color.g,color.b));
	float wet = smoothstep(.74,.87,hall.x);
	float mist = haze(hall*vec2(6,13)-vec2(seconds*.087,seconds*.03));
	float key = mix(tube,safety,bulb);
	color *= key*(.72+.32*mist);
	color += vec3(.042,.100,.091)*mist*tube*depth*depth;
	color += vec3(.28,.51,.55)*downpour(hall,19.0)*wet;

	float height = mix(.45,1.65,approach);
	vec2 feet = vec2(.521,.51+.66*height)+parallax*mix(.62,.21,approach);
	vec2 contact = (uv-feet)/height;
	color *= 1.0-.86*exp(-dot(contact*vec2(18.,46.),contact*vec2(18.,46.)));
	vec2 figure = (uv-feet)/vec2(height*.375,height);
	float reflection = step(.0,figure.y);
	figure.y = .979-abs(figure.y);
	figure.x += .5 + reflection*ripples*.053;
	figure.x += (.007*sin(seconds*1.35)+.003*sin(seconds*2.1))*(1.0-figure.y);
	figure.y += .0035*cos(seconds*1.67)*(1.0-figure.y);
	vec4 person = texture(visitor,figure);
	person.rgb = linear_light(person.rgb);
	person.a *= step(.0,figure.x)*step(figure.x,1.0)*step(.0,figure.y);
	vec3 coat = person.rgb*vec3(1.1,.84,.86) * (.26+.74*tube);
	coat += vec3(.002,.008,.009)*tube*(1.0-approach);
	float puddle = clamp(.81+ripples*.47,0.0,1.0);
	color = mix(color,coat,person.a*mix(presence,puddle,reflection));
	color += vec3(.11,.2,.19)*downpour(uv*1.35,11.0)*(.20+wet*.58)*tube;

	// Mist clears under the pointer; the other side leaves a different trace.
	float touch = wiped(UV*aspect,aspect);
	float dirt = haze(UV*vec2(97,31))*.52 + haze(UV*vec2(44,12))*.48;
	float dew = (.094+.50*rim*rim)*dirt*(1.0-touch);
	color = mix(color,vec3(.05,.078,.079)*(.47+.53*tube),dew);
	color += vec3(.125,.20,.21)*rain.z*(.36+color.g)*weather*(1.-touch);
	color += vec3(.061,.086,.086)*impact + vec3(.056,.077,.079)*touch*(1.-touch)*dirt;
	color *= 1.+touch*.13;
	vec2 palm_uv = (UV-hand.xy)*vec2(7.4,2.78)+.5;
	float print_mask = texture(palm,palm_uv).r * hand.z;
	color = mix(color,vec3(.32,.40,.38),print_mask*.78);
	color *= smoothstep(-.027,.036,edge);
	ALBEDO = OUTPUT_IS_SRGB ? pow(max(color,vec3(0.0)),vec3(1.0/2.2)) : color;
}
