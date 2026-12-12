shader_type spatial;
render_mode cull_back;
varying vec3 skin_position;
void vertex() { skin_position=VERTEX; }
float oval(vec2 p,vec2 centre,vec2 radius) { return exp(-dot((p-centre)/radius,(p-centre)/radius)*1.6); }
void fragment() {
    vec3 p=skin_position;
    float mottling=sin(p.x*137.0+p.y*41.0)*sin(p.z*107.0+p.y*95.0);
    float veins=pow(.5+.5*sin(p.y*154.0+sin(p.x*70.0)*2.0+p.z*32.0),18.0);
    float front=smoothstep(.025,.075,p.z);
    float sockets=max(oval(p.xy,vec2(-.050,1.874),vec2(.038,.025)),oval(p.xy,vec2(.051,1.867),vec2(.036,.023)))*front;
    float mouth=oval(p.xy,vec2(.012,1.733),vec2(.037,.013))*front;
    float cheek=max(oval(p.xy,vec2(-.079,1.795),vec2(.029,.043)),oval(p.xy,vec2(.077,1.791),vec2(.025,.041)))*front;
    vec3 skin=vec3(.42,.405,.37)*(.91+.065*mottling-.065*veins);
    skin=mix(skin,vec3(.024,.029,.026),min(.97,sockets*.96+mouth*.96));
    skin*=1.0-cheek*.22;
    skin*=mix(.055,1.0,smoothstep(1.62,1.77,p.y));
    ALBEDO=skin;
    ROUGHNESS=.93;
    SPECULAR=.18;
}
