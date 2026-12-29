shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float danger = 0.0;
uniform float blink = 0.0;
uniform float grain_amount = 0.006;
float hash(vec2 p) { return fract(sin(dot(p,vec2(12.9898,78.233))) * 43758.5453); }
void fragment(){
 vec2 uv = SCREEN_UV;
 vec3 col = texture(screen_texture, uv).rgb;
 float vignette = smoothstep(0.25,0.78,length((uv-0.5)*vec2(1.0,0.86)));
 col *= 1.0-vignette*0.30;
 col += (hash(FRAGCOORD.xy+floor(TIME*24.0))-0.5)*grain_amount;
 col = mix(col,col*vec3(1.20,0.72,0.65),danger*vignette*0.6);
 if (blink > 0.0) {
    float edge = abs(2.0*uv.y-1.0+0.04*(uv.x-0.5)) + 0.29*pow(abs(uv.x-0.5),2.0);
    col *= 1.0-smoothstep(1.10,1.28,edge+blink*1.30);
 }
 COLOR=vec4(col,1.0);
}
