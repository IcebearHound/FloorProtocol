shader_type canvas_item;
render_mode unshaded;

// These are short-lived patches deposited on the periphery, not a full-screen
// pass. Sample one height field for the bead, its trailing film and the lip.
uniform sampler2D dew : filter_linear_mipmap, repeat_enable;
uniform float age : hint_range(0, 1);
uniform vec2 offset;
uniform float scale_factor;
uniform float fall;
uniform vec2 centre;
uniform vec2 radius;
uniform float handed;
uniform float opacity;

void fragment() {
	vec2 q=UV * 2.0 - 1.0;
	vec2 canvas=centre + q * radius;
	float since=smoothstep(0.0,0.09,age);
	float mask=(1.0-smoothstep(0.28,1.0,length(q))) * smoothstep(0.18,0.35,length(canvas));
	vec2 st=vec2(q.x * handed,q.y)*vec2(0.93,1.11);
	st.x += q.y*0.16;
	vec2 drift=vec2(0.0,fall*age*age);
	vec2 v=offset+(st + q*0.062*(1.0-since))*scale_factor;
	float film=texture(dew,v).r;
	vec2 at=v - drift * (0.38 + 0.62*smoothstep(0.03,0.35,film));
	float bead=texture(dew,at).r;
	float trace=texture(dew,v-drift*0.28).r;
	float cover=smoothstep(0.025,0.23,bead)*0.94;
	float remnant=(film+trace)*0.54;
	float lip=smoothstep(0.07,0.30,bead)*smoothstep(0.015,0.48,bead-texture(dew,at-vec2(0.0012,0.0017)).r);
	vec3 pigment=mix(vec3(0.46,0.041,0.021),vec3(0.132,0.007,0.009),smoothstep(0.04,0.51,bead));
	pigment+=vec3(0.48,0.225,0.118)*lip;
	float fade=1.0-smoothstep(0.33,1.0,age);
	COLOR=vec4(pigment,max(cover,remnant)*mask*opacity*fade);
}
