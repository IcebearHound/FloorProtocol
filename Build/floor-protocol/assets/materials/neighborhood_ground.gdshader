shader_type spatial;
render_mode diffuse_burley;
varying vec3 world_position;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
void vertex(){world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){vec2 p=world_position.xz;float coarse=noise2(p*.23);float fine=noise2(p*18.0);ALBEDO=mix(vec3(.095,.14,.09),vec3(.24,.28,.15),coarse)*mix(.78,1.12,fine);ROUGHNESS=1.0;}
