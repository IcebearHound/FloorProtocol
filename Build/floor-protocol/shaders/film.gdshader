shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float danger = 0.0;
uniform float grain_amount = 0.004;
void fragment(){
 vec2 uv = SCREEN_UV;
 vec3 col = textureLod(screen_texture, uv, 0.0).rgb;
 float luma = dot(col, vec3(0.2126,0.7152,0.0722));
 float vignette = smoothstep(0.25,0.78,length((uv-0.5)*vec2(1.0,0.86)));
 // Preserve low-contrast silhouettes at the rim without lifting black.
 col *= 1.0-vignette*mix(0.14,0.30,smoothstep(0.035,0.32,luma));
 // A fixed, one-code-value dither. Moving noise belongs to the threat pass.
 float grain = fract(52.982 * fract(dot(FRAGCOORD.xy,vec2(0.06711056,0.00583715))))-0.5;
 col += grain*grain_amount*smoothstep(0.0,0.035,luma);
 col = mix(col,col*vec3(1.20,0.72,0.65),danger*vignette*0.6);
 COLOR=vec4(col,1.0);
}
