extends Node3D
## The handset and the recording are one station. Taking a look at a frame
## never submits a report, and leaving returns control without changing facts.
const Tape=preload("res://scripts/campaign/safe07_echo_tape.gd")
const DARK="172827"
const MINT="a3edd4"
const CENTER=Vector3(-.244,.155,.277)
const WIDTH=1.06
var handset: MeshInstance3D
var saw_closeup=false
var glass: MeshInstance3D
var tape
var camera: Camera3D
var controls: Label3D
var idle: Label3D
var lamp: OmniLight3D
var led: MeshInstance3D
var dragging=false
var alerted=false
var started=false
var ready_for_review=false

func install(f,c):
	name="CallBox07"
	position=Vector3(0,1.385,7.196); rotation.y=PI
	var unit=c.map.get_node("haunted_phone")
	# Both the static phone and its collision travel with the handset.
	unit.position=Vector3(-.635,1.173,6.992)
	unit.get_node("phone").hide() # The wall set has its own corded handset.
	var reach=c.targets.alarm.get_child(0)
	reach.shape=reach.shape.duplicate()
	reach.shape.size=Vector3(1.8,1.34,.553)
	# A recessed two-tone case, drop shelf for the receiver, tray and cable risers.
	f.slab(self,Vector3(0,.12,-.385),Vector3(2.12,1.593,.647),"35433e")
	f.slab(self,Vector3(0,.12,-.035),Vector3(2.041,1.531,.124),"675f4f")
	f.slab(self,Vector3(0,.12,.024),Vector3(1.995,1.48,.068),DARK)
	f.slab(self,Vector3(0,.817,.063),Vector3(1.95,.041,.023),"dc9965",true)
	f.ink(self,Vector3(-.244,.68,.094),"07     /     入 口 值 守",.093)
	f.ink(self,Vector3(.636,.68,.094),"直 线",.093,MINT)
	for i in 3: f.slab(self,Vector3(-.91+.069*i,1.292,-.403),Vector3(.037,1.035,.041),"8c887a")
	f.slab(self,CENTER-Vector3(0,0,.122),Vector3(1.239,.8,.22),"45453d")
	f.slab(self,CENTER-Vector3(0,0,.01),Vector3(1.124,.69,.018),"13191a")
	f.slab(self,CENTER,Vector3(WIDTH,.636,.009),"091012",true)
	f.slab(self,Vector3(.632,-.246,.156),Vector3(.522,.058,.351),"a29b83")
	f.slab(self,Vector3(.632,.134,.071),Vector3(.494,.653,.039),"2e3e37")
	for i in 9:
		f.slab(self,Vector3(.634,.37-i*.021,.1),Vector3(.255,.009,.012),"111817")
	# Recessed handgrip with a separate hook switch and a coiled cord.
	f.slab(self,Vector3(.631,.025,.153),Vector3(.236,.394,.089),"171b1b")
	handset=f.slab(self,Vector3(.631,.024,.23),Vector3(.093,.374,.086),"994832")
	for side in [-1,1]:
		var cap=f.group(self,Vector3(.631,.023+side*.164,.233))
		f.slab(cap,Vector3.ZERO,Vector3(.202,.088,.138),"aa573a")
		f.slab(cap,Vector3(0,0,-.076),Vector3(.184,.075,.027),"212522")
		for i in 7:
			f.slab(cap,Vector3(-.061+.02*i,0,.07),Vector3(.008,.043,.006),"432821")
	var cord=CylinderMesh.new()
	cord.height=.557; cord.top_radius=.012; cord.bottom_radius=.012; cord.radial_segments=7
	var wire=MeshInstance3D.new(); wire.mesh=cord
	var rubber=StandardMaterial3D.new(); rubber.albedo_color=Color("101515")
	wire.material_override=rubber; add_child(wire); wire.position=Vector3(.568,-.407,.355)
	var turns=TorusMesh.new(); turns.inner_radius=.019; turns.outer_radius=.032; turns.rings=10; turns.ring_segments=5
	for i in 16:
		var loop=MeshInstance3D.new(); loop.mesh=turns; loop.material_override=rubber; add_child(loop)
		loop.position=Vector3(.568,-.282-i*.023,.355); loop.rotation.z=.32
	f.slab(self,Vector3(.568,-.146,.32),Vector3(.031,.036,.09),"171a19")
	f.slab(self,Vector3(.568,-.666,.179),Vector3(.024,.024,.361),"171a19")
	f.ink(self,Vector3(.792,-.463,.067),"07",.086)
	controls=f.ink(self,Vector3(-.244,-.36,.067),"",.057,MINT)
	idle=f.ink(self,CENTER+Vector3(0,0,.012),"等待连线",.073,MINT)
	led=f.slab(self,Vector3(.634,.476,.102),Vector3(.167,.043,.014),"ff8650",true)
	lamp=OmniLight3D.new(); add_child(lamp); lamp.position=Vector3(.14,.22,.644); lamp.light_energy=.88; lamp.omni_range=1.9
	lamp.light_color=Color("7edcce"); lamp.light_specular=.16
	glass=MeshInstance3D.new(); add_child(glass); glass.position=CENTER+Vector3(0,0,.011)
	var quad=QuadMesh.new(); quad.size=Vector2(WIDTH,.636); glass.mesh=quad
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.hide()
	sync(c)

func sync(c):
	var facts=c.public.evidence
	var can_play=c.public.stage=="morning" and facts.has("morning_list") and facts.has("morning_log")
	if started and ready_for_review==can_play: return
	if started and can_play and not alerted:
		c.game.sound.spatial("bell",global_position,-17)
		alerted=true
	started=true; ready_for_review=can_play
	led.visible=can_play
	controls.text="配餐口    /    通道  03" if can_play else "内线   /   仅限紧急呼叫"
	idle.text="03    /    08:20\n收到录像" if can_play else "待机"
	if can_play and is_instance_valid(camera):
		c.actions.textbox.present("入口值守台",c.State.Voice.greeting("alarm",c.public),"incoming_record")
	lamp.light_energy=.72 if can_play else .48
	update_tape(c)

func open(c,eye: Camera3D):
	camera=eye; camera.fov=57
	camera.global_position=to_global(Vector3(-.016,.112,1.642))
	camera.look_at(to_global(Vector3(-.016,.091,.23)))
	c.game.sound.spatial("switch",global_position,-16)
	update_tape(c)

func update_tape(c):
	if not is_instance_valid(camera) or not ready_for_review or is_instance_valid(tape): return
	tape=Tape.new(); add_child(tape)
	tape.prepare(c,get_parent())
	var material=ShaderMaterial.new(); var fx=Shader.new()
	fx.code="""shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D recording : source_color, filter_linear;
void fragment(){
	vec2 p=UV-.5;
	vec2 at=p*(1.+dot(p,p)*.082)+.5;
	vec3 cam=texture(recording,at).rgb;
	float y=dot(cam,vec3(.299,.587,.114));
	float scan=.93+.07*cos(at.y*1324.);
	float edge=1.-smoothstep(.47,.5,max(abs(p.x),abs(p.y)));
	vec3 phosphor=vec3(.69,1.,.88)*(y*1.17+.024)+cam*.15;
	ALBEDO=mix(vec3(.006,.019,.017),phosphor,edge*scan*(1.-dot(p,p)*.54));
}"""
	material.shader=fx; material.set_shader_parameter("recording",tape.get_texture())
	glass.material_override=material; glass.show(); idle.hide()
	controls.text="拖动定位      ←  →  逐帧      R   重播"

func can_report() -> bool:
	# Reconnecting the call should not demand another full playback. A player
	# can also scrub directly to the first frame where the item faces the lens.
	if not saw_closeup and is_instance_valid(tape) and tape.frame>=Tape.REVEAL:
		saw_closeup=true
	return saw_closeup and is_instance_valid(tape)

func close():
	camera=null; dragging=false
	if not is_instance_valid(tape): return
	glass.hide(); glass.material_override=null
	tape.queue_free(); tape=null
	idle.show(); controls.text="配餐口    /    通道  03"

func input(event: InputEvent) -> bool:
	if not is_instance_valid(tape) or not is_instance_valid(camera): return false
	if event is InputEventKey and event.pressed and not event.alt_pressed and not event.is_command_or_control_pressed():
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_R:
			if not event.echo: tape.restart()
			return true
		if key in [KEY_LEFT,KEY_RIGHT]:
			tape.rolling=false
			tape.seek(tape.frame+(1 if key==KEY_RIGHT else -1))
			return true
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and dragging:
		dragging=false; return true
	if (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventMouseMotion and dragging):
		var pos=to_local(camera.project_ray_origin(event.position))
		var ray=global_basis.inverse()*camera.project_ray_normal(event.position)
		if ray.z>=-.001: return false
		var hit=pos+ray*((glass.position.z-pos.z)/ray.z)-glass.position
		if not dragging and (absf(hit.x)>WIDTH*.5 or absf(hit.y)>.318): return false
		dragging=true
		tape.rolling=false
		tape.seek(roundi((hit.x/(WIDTH*.92)+.5)*Tape.LAST))
		return true
	return false
