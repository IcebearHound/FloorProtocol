shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D window_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D visitor_texture : filter_linear, repeat_disable;
uniform sampler2D courtyard_texture : filter_linear, repeat_disable;
uniform float reveal = 0.0;
uniform float weather_time = 0.0;
uniform float transmission = .80;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
    vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void fragment() {
    vec2 uv=UV;
    float edge=1.0-smoothstep(0.0,.16,min(min(uv.x,1.0-uv.x),min(uv.y,1.0-uv.y)));
    float grime=noise(uv*vec2(19,9))*.6+noise(uv*vec2(57,31))*.4;
    float condensation=smoothstep(.38,.88,grime)*(.22+.68*edge);
    float column=floor(uv.x*93.0), seed=hash(vec2(column,4.7));
    float rivulet=pow(max(0.0,1.0-abs(fract(uv.x*93.0)-.5)*2.0),16.0);
    float rain=step(.81,seed)*rivulet*pow(fract(uv.y*2.7-weather_time*(.025+seed*.035)+seed),8.0);
    vec2 distortion=vec2(noise(uv*63.0)-.5,noise(uv*47.0+8.2)-.5)*(.0007+.0018*condensation);
    vec2 view_uv=SCREEN_UV+distortion+vec2(rain*.001,0);
    vec3 outside=mix(texture(courtyard_texture,view_uv).rgb,texture(visitor_texture,view_uv).rgb,step(.5,reveal));
    outside=mix(outside/12.92,pow((outside+.055)/1.055,vec3(2.4)),step(vec3(.04045),outside));
    vec3 color=outside*vec3(.65,.72,.70)*transmission*(1.0-condensation*.65);
    vec3 asset=texture(window_texture,vec2(.14,.10)+uv*vec2(.74,.78)).rgb;
    float dirt=dot(asset,vec3(.2126,.7152,.0722));
    color+=vec3(.0016,.0025,.0022)*(grime*.7+dirt*.12+edge*.65);
    float strip=exp(-pow((uv.y-.13-uv.x*.055)/.023,2.0))*(.35+.65*noise(uv*29.0));
    color+=vec3(.004,.0056,.0048)*strip;
    color+=vec3(.003,.0044,.0038)*rain;
    color*=1.0-edge*.36;
    vec3 srgb=mix(color*12.92,1.055*pow(max(color,vec3(0)),vec3(1.0/2.4))-.055,step(vec3(.0031308),color));
    ALBEDO=OUTPUT_IS_SRGB ? srgb : color;
}
