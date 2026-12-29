extends Node3D
## Tape and receiver share one camera. The deck controls only transport;
## the evidence picker remains the authority for a confirmed report.
const Tape=preload("res://scripts/campaign/safe07_echo_tape.gd")
const Parts=preload("res://scripts/campaign/safe07_watchset.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Print=preload("res://scripts/campaign/safe07_reception_print.gd")
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const CLICK=preload("res://assets/five-day/authored/forecourt-contact.wav")
const CENTER=Vector3(-.244,.155,.277)
const WIDTH=1.06
const SPAN=WIDTH*.92
const BONE=Color("f2e2c0")
const AMBER=Color("ffb055")
const MINT=Color("a3edd4")
var handset: MeshInstance3D
var hook: MeshInstance3D
var cord: MeshInstance3D
var saw_closeup=false
var glass: MeshInstance3D
var tape
var camera: Camera3D
var actions
var idle: Label3D
var line: Label3D
var lamp: OmniLight3D
var jewel: StandardMaterial3D
var snap: AudioStreamPlayer3D
var dragging=false
var alerted=false
var started=false
var ready_for_review=false
var caps={}
var legends={}
var shuttle: MeshInstance3D
var rail_hint: MeshInstance3D
var lift=0.
var hover=""
var pressed=""
var dwell=0.
var shown=-1

func lettering(host: Node3D,at: Vector3,copy: String,h: float,color:=BONE) -> Label3D:
	var label=Label3D.new()
	label.font=FONT; label.font_size=56; label.pixel_size=h/56.
	label.outline_size=2; label.outline_modulate=Color("101818")
	label.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.modulate=color; label.text=copy
	host.add_child(label); label.position=at
	return label

func install(_f,c):
	name="CallBox07"
	position=Vector3(0,1.385,7.196); rotation.y=PI
	var unit=c.map.get_node("haunted_phone")
	# Both the static phone and its collision travel with the handset.
	unit.position=Vector3(-.635,1.173,6.992)
	unit.get_node("phone").hide()
	var reach=c.targets.alarm.get_child(0)
	reach.shape=reach.shape.duplicate()
	reach.shape.size=Vector3(1.8,1.34,.553)
	var body=Parts.new()
	body.cabinet(CENTER); body.ticks(SPAN,Tape.LAST,Tape.RATE)
	body.attach(self,"EnamelHousing")
	Press.face(self,Vector3(-.779,.674,.116),Vector2(.117,.107),Print.TOKENS,Print.NUMBER,Basis.IDENTITY,.5)
	Press.face(self,Vector3(-.415,.674,.071),Vector2(.462,.118),Print.PLATES,Print.CALL,Basis.IDENTITY,.52)
	body=Parts.new(); body.phone()
	handset=body.attach(self,"OxbloodReceiver"); handset.position=Parts.SET
	body=Parts.new(); body.hook()
	hook=body.attach(self,"Fork"); hook.position=Vector3(.626,.165,.222)
	body=Parts.new(); body.flex()
	cord=body.attach(self,"ReturnFlex"); cord.position=Parts.POST
	body=Parts.new(); body.jewel()
	var led=body.attach(self,"Pilot"); led.position=Parts.JEWEL
	jewel=led.mesh.surface_get_material(0)
	jewel.emission_enabled=true; jewel.roughness=.19
	Print.display(self,Vector3(.684,.443,.178),Vector2(.171,.082))
	line=lettering(self,Vector3(.684,.443,.18),"",.043)
	body=Parts.new(); body.shuttle()
	shuttle=body.attach(self,"Jog"); shuttle.position=Parts.RACK-Vector3.RIGHT*SPAN*.5
	rail_hint=Press.face(self,Vector3(-.795,-.255,.269),Vector2(.078,.044),Print.TOKENS,Print.SCRUB,Basis.IDENTITY,.5)
	for id in Parts.KEYS:
		body=Parts.new(); body.button(id)
		var cap=body.attach(self,"Transport_"+id)
		caps[id]=cap; cap.position=Parts.KEYS[id][0]+Vector3.BACK*.033
		var span=Vector2(minf(Parts.KEYS[id][1]-.038,.239),.074)
		legends[id]=Press.face(cap,Vector3(0,.003,.018),span,Print.TOKENS,Print.keycap(Parts.KEYS[id][2]),Basis.IDENTITY,.53)
	lamp=OmniLight3D.new(); add_child(lamp)
	lamp.position=Vector3(.17,.434,.90); lamp.omni_range=1.9
	lamp.light_color=Color("ffe3bc"); lamp.light_specular=.55
	snap=AudioStreamPlayer3D.new(); add_child(snap)
	snap.bus="SFX"; snap.stream=CLICK; snap.max_distance=9.; snap.unit_size=1.55
	# The live tape temporarily overrides the idle glass on this same plane.
	glass=Print.display(self,CENTER+Vector3(0,0,.011),Vector2(WIDTH,.636))
	(glass.mesh as QuadMesh).material=glass.material_override
	glass.material_override=null
	idle=lettering(self,glass.position+Vector3.BACK*.002,"",.072,MINT)
	# Update after the 8 Hz viewport advances; never drift a second clock.
	process_priority=2; set_process(false)
	sync(c)

func sync(c):
	var facts=c.public.evidence
	var running=c.public.has("safe07_dispatch")
	var can_play=not running and c.public.stage=="morning" and facts.has("morning_list") and facts.has("morning_log")
	if started and ready_for_review==can_play: return
	if started and can_play and not alerted:
		c.game.sound.spatial("bell",global_position,-17)
		alerted=true
	started=true; ready_for_review=can_play
	idle.text="七号梯    /    已放行\nS-"+str(c.public.code) if running else "配餐口    /    通道 03\n08:20   收到录像" if can_play else "待机\n仅限紧急呼叫"
	if can_play and is_instance_valid(camera):
		c.actions.textbox.present("入口值守台",c.State.Voice.greeting("alarm",c.public),"incoming_record")
	lamp.light_energy=1.03 if can_play else .58
	update_tape(c)
	indicate()

func tint(insert: MeshInstance3D,color: Color):
	var enamel=insert.material_override as StandardMaterial3D
	if enamel.albedo_color==color: return
	enamel.albedo_color=color
	enamel.emission=color

func indicate():
	var active=is_instance_valid(camera)
	line.text="通话" if active else "来电" if ready_for_review else "内线"
	var enamel=MINT if active else AMBER if ready_for_review else Color("443934")
	jewel.albedo_color=enamel
	jewel.emission=enamel if active or ready_for_review else Color.BLACK
	for id in legends:
		tint(legends[id],BONE if active and (id=="end" or is_instance_valid(tape)) else Color("b7ad97"))
	tint(rail_hint,BONE if is_instance_valid(tape) else Color("b7ad97"))

func open(c,eye: Camera3D):
	actions=c.actions
	camera=eye; camera.fov=57
	camera.global_position=to_global(Vector3(-.016,.112,1.642))
	camera.look_at(to_global(Vector3(-.016,.091,.23)))
	c.game.sound.spatial("switch",global_position,-16)
	update_tape(c)
	indicate()
	set_process(true)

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
	vec2 at=p*(1.+dot(p,p)*.047)+.5;
	vec3 cam=texture(recording,at).rgb;
	float y=dot(cam,vec3(.299,.587,.114));
	float scan=.95+.05*cos(at.y*1324.);
	vec2 bezel=abs(p)-vec2(.463,.452);
	float dome=length(max(bezel*vec2(1.66,1.),vec2(0.)));
	float edge=1.-smoothstep(.031,.048,dome);
	vec3 phosphor=vec3(.72,1.,.89)*(y*1.16+.017)+cam*.17;
	float pane=.054*pow(max(0.,1.-UV.y*2.7),4.)+.024*smoothstep(.33,.49,p.x-p.y*.21);
	ALBEDO=mix(vec3(.006,.019,.017),phosphor,edge*scan*(1.-dot(p,p)*.49))+pane*vec3(.63,.91,1.);
}"""
	material.shader=fx; material.set_shader_parameter("recording",tape.get_texture())
	glass.material_override=material; idle.hide()
	align_shuttle()

func can_report() -> bool:
	# Reconnecting the call should not demand another full playback. A player
	# can also scrub directly to the first frame where the item faces the lens.
	if not saw_closeup and is_instance_valid(tape) and tape.frame>=Tape.REVEAL:
		saw_closeup=true
	return saw_closeup and is_instance_valid(tape)

func close():
	camera=null; actions=null; dragging=false; hover=""; pressed=""; dwell=0.
	if is_instance_valid(tape):
		glass.material_override=null
		tape.queue_free(); tape=null
	idle.show(); align_shuttle(); indicate()
	tick(Parts.SET,.78,-17.)
	# Keep processing just long enough to seat the set on its fork.

func align_shuttle():
	var frame=tape.frame if is_instance_valid(tape) else 0
	if shown==frame: return
	shown=frame
	shuttle.position.x=Parts.RACK.x+(float(frame)/Tape.LAST-.5)*SPAN

func _process(delta: float):
	var active=is_instance_valid(camera)
	if active:
		if not actions.c.game.pointer.focused:
			dragging=false; hover=""
		align_shuttle()
	var next=move_toward(lift,1. if active else 0.,delta*5.5)
	if next!=lift:
		lift=next
		var travel=smoothstep(0.,1.,lift)
		handset.position=Parts.SET+Vector3(-.009,.016,.025)*travel
		handset.rotation=Vector3(.03,-.19,-.047)*travel
		hook.rotation.x=-.22*travel
		# Anchor the flex at its gland and transform the tail with the grip.
		var rest=Parts.SET+Parts.TAIL-Parts.POST
		var live=handset.transform*Parts.TAIL-Parts.POST
		cord.basis=Basis(Quaternion(rest.normalized(),live.normalized())).scaled(Vector3.ONE*live.length()/rest.length())
		if active: actions.evidence_focus.queue_redraw()
	dwell=maxf(0.,dwell-delta)
	if dwell==0.: pressed=""
	for id in caps:
		var z=.021 if pressed==id else .037 if hover==id else .033
		var cap=caps[id]
		cap.position.z=move_toward(cap.position.z,Parts.KEYS[id][0].z+z,delta*.32)
		if active and (id=="end" or is_instance_valid(tape)):
			tint(legends[id],AMBER if hover==id or pressed==id else BONE)
	if active and is_instance_valid(tape):
		tint(rail_hint,AMBER if dragging or hover=="scrub" else BONE)
		shuttle.position.z=Parts.RACK.z+(-.0025 if dragging else .0015 if hover=="scrub" else 0.)
	if not active and lift==0.:
		for id in caps: caps[id].position.z=Parts.KEYS[id][0].z+.033
		shuttle.position.z=Parts.RACK.z
		set_process(false)

func tick(at: Vector3,pitch: float,db: float):
	snap.position=at; snap.pitch_scale=pitch; snap.volume_db=db
	snap.play()

func strike(id: String):
	var cap=caps[id]
	pressed=id; dwell=.094
	cap.position.z=Parts.KEYS[id][0].z+.021
	tint(legends[id],AMBER)
	if id=="end":
		actions.finish()
		return
	tick(cap.position,.94 if id=="replay" else 1.15,-20.)
	if id=="replay":
		tape.restart()
	else:
		tape.rolling=false
		tape.seek(tape.frame+(1 if id=="next" else -1))
	align_shuttle()

func pick(pos: Vector3,ray: Vector3,hit: Vector3) -> String:
	if is_instance_valid(tape):
		if absf(hit.x-glass.position.x)<=WIDTH*.5 and absf(hit.y-glass.position.y)<=.318: return "scrub"
		if absf(hit.x-Parts.RACK.x)<=.589 and absf(hit.y-Parts.RACK.y)<=.042: return "scrub"
	for id in caps:
		if id!="end" and not is_instance_valid(tape): continue
		var center=Parts.KEYS[id][0]+Vector3.BACK*.05
		var v=pos+ray*((center.z-pos.z)/ray.z)-center
		if absf(v.x)<=Parts.KEYS[id][1]*.5+.009 and absf(v.y)<=.055: return id
	# Also accept the raised ear and mouth caps beyond the old central grip.
	if is_instance_valid(tape):
		var face=handset.transform*Vector3(0,0,.06)
		var local=handset.transform.affine_inverse()*(pos+ray*((face.z-pos.z)/ray.z))
		if Vector2(local.x,absf(local.y)-.168).length()<.105: return "receiver"
	return ""

func scrub(x: float):
	var frame=roundi(((x-Parts.RACK.x)/SPAN+.5)*Tape.LAST)
	if dragging and tape.frame==clampi(frame,0,Tape.LAST) and not tape.rolling: return
	if not dragging or (floori(float(frame)/Tape.RATE)!=floori(float(tape.frame)/Tape.RATE) and not snap.playing):
		tick(shuttle.position,1.43,-24.)
	dragging=true; tape.rolling=false
	tape.seek(clampi(frame,0,Tape.LAST))
	align_shuttle()

func input(event: InputEvent) -> bool:
	if not is_instance_valid(camera): return false
	if is_instance_valid(tape) and event is InputEventKey and event.pressed and not event.alt_pressed and not event.is_command_or_control_pressed():
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_R:
			if not event.echo: strike("replay")
			return true
		if key in [KEY_LEFT,KEY_RIGHT]:
			strike("next" if key==KEY_RIGHT else "back")
			return true
	if event is InputEventMouseButton:
		if event.button_index!=MOUSE_BUTTON_LEFT: return false
		if not event.pressed:
			if not dragging: return false
			dragging=false; hover=""
			return true
	elif not event is InputEventMouseMotion: return false
	var pos=to_local(camera.project_ray_origin(event.position))
	var ray=global_basis.inverse()*camera.project_ray_normal(event.position)
	if ray.z>=-.001: return false
	var hit=pos+ray*((glass.position.z-pos.z)/ray.z)
	if dragging:
		scrub(hit.x)
		return true
	hover=pick(pos,ray,hit)
	if event is InputEventMouseMotion or hover.is_empty(): return false
	match hover:
		"scrub": scrub(hit.x)
		"receiver":
			if can_report(): actions.evidence_focus.activate(0)
		_: strike(hover)
	return true
