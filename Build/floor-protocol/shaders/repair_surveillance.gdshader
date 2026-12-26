shader_type canvas_item;
uniform float clock = 0.0;
uniform float dropout = 0.0;
// Identity by default: the menu recorder uses the uncropped feed.
uniform vec3 framing = vec3(0.5,0.5,1.0);
varying vec4 tint;
void vertex() {
	tint=COLOR;
}
void fragment() {
	vec2 lens=UV-0.5;
	vec2 uv=framing.xy+lens*(0.925+0.148*dot(lens,lens))*framing.z;
	uv.x+=sin(uv.y*230.0+clock*31.0)*0.00045;
	vec3 source=texture(TEXTURE,uv).rgb;
	float grey=dot(source,vec3(0.299,0.587,0.114));
	float noise=fract(sin(dot(floor(uv*vec2(960.0,540.0))+floor(clock*16.0),vec2(12.9898,78.233)))*43758.5453);
	float scan=0.96+0.04*sin(uv.y*540.0*3.14159);
	float vignette=1.0-0.52*smoothstep(0.23,0.70,length(lens));
	float roll=abs(fract(uv.y+clock*0.24)-0.5);
	scan*=1.0-0.06*(1.0-smoothstep(0.0,0.072,roll));
	vec3 color=vec3(max(0.0,grey*1.18-0.035))*vec3(0.88,1.0,0.95)*scan*vignette+(noise-0.5)*0.075;
	if (framing.z<1.0) {
		color+=vec3(0.04,0.045,0.043)*(1.0-grey)-(noise-0.5)*0.027;
		color*=0.45+0.55*smoothstep(0.0,0.18,UV.y);
	}
	COLOR=vec4(mix(color,vec3(noise*0.55),dropout),1.0)*tint;
}
