shader_type spatial;
render_mode unshaded, cull_back;
uniform vec3 map_origin=vec3(0.0);
uniform float daylight=1.0;
uniform vec4 facade_tone:source_color=vec4(0.42,0.44,0.45,1.0);
varying vec3 world_at;
varying vec3 world_normal;
void vertex(){ world_at=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; world_normal=MODEL_NORMAL_MATRIX*NORMAL; }
void fragment(){
    vec3 relative=world_at-map_origin;
    vec2 wall=vec2(abs(world_normal.x)>0.5?relative.z:relative.x,relative.y);
    vec2 window=fract(wall/vec2(2.3,3.1));
    float openings=step(0.23,window.x)*step(window.x,0.72)*step(0.30,window.y)*step(window.y,0.78);
    openings*=1.0-step(0.65,abs(world_normal.y));
    vec3 tone=mix(facade_tone.rgb,vec3(0.13,0.17,0.20),openings*0.8);
    vec3 night=mix(tone*0.14,vec3(0.35,0.28,0.14),openings*0.25);
    vec3 haze=mix(vec3(0.075,0.095,0.14),vec3(0.49,0.55,0.58),daylight);
    float fog=clamp(1.0-exp(-length(relative.xz)*0.0016),0.0,0.88);
    ALBEDO=mix(mix(night,tone,daylight),haze,fog);
}
