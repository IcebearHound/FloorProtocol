extends Node3D
## Tape and receiver share one camera. The deck controls only transport;
## the evidence picker remains the authority for a confirmed report.
const Tape=preload("res://scripts/campaign/safe07_echo_tape.gd")
const Corridor=preload("res://scripts/campaign/safe07_corridor.gd")
const Parts=preload("res://scripts/campaign/safe07_watchset.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Vfd=preload("res://scripts/campaign/safe07_display.gd")
const Print=preload("res://scripts/campaign/safe07_reception_print.gd")
const CLICK=preload("res://assets/five-day/authored/forecourt-contact.wav")
const CENTER=Vector3(-.244,.155,.277)
const WIDTH=1.06
const SPAN=WIDTH*.92
const BONE=Color("f2e2c0")
const AMBER=Color("ffb055")
const MINT=Color("a2d5ff")
var handset: MeshInstance3D
var hook: MeshInstance3D
var cord: MeshInstance3D
var saw_closeup=false
var glass: MeshInstance3D
var tape
var skip_hold
var corridor: Corridor
var back_glass: Material
var preview_end=0.
var selector: MeshInstance3D
var track: Label3D
var foot: AudioStreamPlayer3D
var camera: Camera3D
var actions
var idle: Vfd
var line: Vfd
var lamp: OmniLight3D
var jewel: StandardMaterial3D
var snap: AudioStreamPlayer3D
var dragging=false
var alerted=false
var started=false
var dispatched=false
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

func install(f,c):
	name="CallBox07"
	transform=c.map.marker("alarm")
	var body=Parts.new()
	body.cabinet(CENTER); body.ticks(SPAN,Tape.LAST,Tape.RATE)
	body.attach(self,"EnamelHousing")
	Press.face(self,Vector3(-.779,.674,.116),Vector2(.117,.107),Print.TOKENS,Print.NUMBER,Basis.IDENTITY,.5)
	Press.face(self,Vector3(-.415,.674,.071),Vector2(.462,.118),Print.PLATES,Print.CALL,Basis.IDENTITY,.52)
	preload("res://scripts/campaign/clearance_relief.gd").fit(self,Vector3(-.064,.674,.071),.15)
	# Copper A/B switch above the receiver; not part of the report picker.
	var switch=Parts.new()
	switch.casting(Vector3(.309,.674,.078),Vector3(.498,.17,.022),.049,Parts.ZINC)
	switch.casting(Vector3(.305,.674,.091),Vector3(.474,.15,.015),.042,Parts.RUBBER)
	switch.turn(Vector3(.454,.674,.098),[Vector2(.071,0),Vector2(.069,.015),Vector2(.055,.017)],Parts.OLD,Parts.COPPER,32,Parts.FACE)
	switch.attach(self,"SelectorSeat")
	switch=Parts.new()
	switch.turn(Vector3.ZERO,[Vector2(.055,0),Vector2(.055,.045),Vector2(.046,.05),Vector2(0,.05)],BONE,Parts.IRON,28,Parts.FACE)
	switch.box(Vector3(0,.023,.052),Vector3(.009,.044,.005),Color("a84724"))
	selector=switch.attach(self,"ChannelDial")
	selector.position=Vector3(.454,.674,.116); selector.rotation.z=.75
	track=f.ink(self,Vector3(.227,.674,.102),"Q  走廊",.063,"ffde9b")
	foot=AudioStreamPlayer3D.new(); add_child(foot)
	foot.bus="SFX"; foot.position=CENTER; foot.stream=preload("res://assets/audio/step.wav")
	foot.max_distance=5.; foot.unit_size=1.5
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
	line=Vfd.fit(self,Vector3(.684,.443,.18),Vector2(.15,.066),"内线",BONE)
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
	idle=Vfd.fit(self,glass.position+Vector3.BACK*.002,Vector2(WIDTH,.636),"",MINT)
	# Update after the 8 Hz viewport advances; never drift a second clock.
	process_priority=2; set_process(false)
	sync(c)

func sync(c):
	var facts=c.public.evidence
	var running=c.public.has("safe07_dispatch")
	var can_play=not running and c.public.stage=="morning" and facts.has("morning_list") and facts.has("morning_log")
	if on_corridor():
		var viewer=c.game.multiplayer.get_unique_id()
		var gone=not is_instance_valid(c.game.local_player)
		var away=gone or global_position.distance_squared_to(c.game.local_player.global_position)>19.
		var switched=corridor.personal!=Corridor.Eye.personal(c.public,viewer) or corridor.serial!=c.public.get("replacement",{}).get("serial","")
		if switched or gone or running!=dispatched or can_play!=ready_for_review or (not is_instance_valid(camera) and (away or c.public.total_time>=preview_end)):
			restore_channel()
		elif not is_instance_valid(camera): align_shuttle()
	if started and ready_for_review==can_play and dispatched==running: return
	if started and can_play and not alerted:
		c.game.sound.spatial("bell",global_position,-17)
		alerted=true
	started=true; ready_for_review=can_play; dispatched=running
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
	line.modulate=MINT if active else AMBER if ready_for_review else BONE
	var enamel=MINT if active else AMBER if ready_for_review else Color("443934")
	jewel.albedo_color=enamel
	jewel.emission=enamel if active or ready_for_review else Color.BLACK
	for id in legends:
		tint(legends[id],BONE if active and (id=="end" or is_instance_valid(deck())) else Color("b7ad97"))
	tint(rail_hint,BONE if is_instance_valid(deck()) else Color("b7ad97"))

func on_corridor() -> bool:
	return is_instance_valid(corridor)

func deck():
	return corridor if on_corridor() else tape

func switch_corridor(c):
	tick(selector.position,.76 if on_corridor() else 1.1,-16.)
	if on_corridor():
		restore_channel()
		return
	# Freeze the primary negative at its own detent. A guest cannot use
	# the hallway reel or its end stop to unlock the marked-item report.
	dragging=false; hover=""; pressed=""
	back_glass=glass.material_override
	if is_instance_valid(tape): tape.set_process(false)
	corridor=Corridor.new()
	add_child(corridor)
	corridor.prepare(c.public,c.game.multiplayer.get_unique_id(),foot)
	if is_instance_valid(tape) and tape.frame<Tape.LAST:
		corridor.rolling=tape.rolling
		corridor.seek(tape.frame)
	project(corridor,c.game.horror_fx)
	preview_end=float(c.public.total_time)+8.
	track.text="Q  原片" if is_instance_valid(tape) else "Q  返回"
	selector.rotation.z=-.75
	indicate()

func restore_channel():
	if not on_corridor(): return
	if is_instance_valid(skip_hold): skip_hold.reset()
	dragging=false; hover=""; pressed=""
	foot.stop()
	glass.material_override=back_glass; back_glass=null
	corridor.set_process(false); corridor.queue_free(); corridor=null
	if is_instance_valid(tape): tape.set_process(true)
	else: idle.show()
	track.text="Q  走廊"; selector.rotation.z=.75
	align_shuttle(); indicate()

func open(c,eye: Camera3D):
	restore_channel()
	actions=c.actions
	skip_hold=preload("res://scripts/media_skip.gd").mount(actions.evidence_focus,c.game,skip_tape)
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
	project(tape,c.game.horror_fx)

func project(source: SubViewport,effects: bool):
	if is_instance_valid(skip_hold):
		skip_hold.reset()
		skip_hold.call_deferred("hint")
	var material=ShaderMaterial.new(); var fx=Shader.new()
	fx.code="""shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D recording : source_color, filter_linear;
uniform bool optics;
void fragment(){
	vec2 p=UV-.5;
	vec2 at=optics ? p*(1.+dot(p,p)*.047)+.5 : UV;
	vec3 cam=texture(recording,at).rgb;
	float y=dot(cam,vec3(.299,.587,.114));
	float scan=optics ? .95+.05*cos(at.y*1324.) : 1.;
	vec2 bezel=abs(p)-vec2(.463,.452);
	float dome=length(max(bezel*vec2(1.66,1.),vec2(0.)));
	float edge=1.-smoothstep(.031,.048,dome);
	vec3 phosphor=vec3(.55,.73,1.)*(y*.48+.013)+cam*.83;
	float pane=.054*pow(max(0.,1.-UV.y*2.7),4.)+.024*smoothstep(.33,.49,p.x-p.y*.21);
	ALBEDO=mix(vec3(.006,.012,.024),phosphor,edge*scan*(1.-dot(p,p)*.49))+pane*vec3(.87,.91,1.);
}"""
	material.shader=fx; material.set_shader_parameter("recording",source.get_texture())
	material.set_shader_parameter("optics",effects)
	glass.material_override=material; idle.hide()
	align_shuttle()

func can_report() -> bool:
	if on_corridor(): return false
	# Reconnecting the call should not demand another full playback. A player
	# can also scrub directly to the first frame where the item faces the lens.
	if not saw_closeup and is_instance_valid(tape) and tape.frame>=Tape.REVEAL:
		saw_closeup=true
	return saw_closeup and is_instance_valid(tape)

func close():
	if is_instance_valid(skip_hold):
		skip_hold.hide()
		skip_hold.queue_free()
		skip_hold=null
	restore_channel()
	camera=null; actions=null; dragging=false; hover=""; pressed=""; dwell=0.
	if is_instance_valid(tape):
		glass.material_override=null
		tape.queue_free(); tape=null
	idle.show(); align_shuttle(); indicate()
	tick(Parts.SET,.78,-17.)
	# Keep processing just long enough to seat the set on its fork.

func align_shuttle():
	var source=deck()
	var frame=source.frame if is_instance_valid(source) else 0
	if shown==frame: return
	shown=frame
	if frame>=Tape.LAST and is_instance_valid(skip_hold): skip_hold.reset()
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
		if active and (id=="end" or is_instance_valid(deck())):
			tint(legends[id],AMBER if hover==id or pressed==id else BONE)
	if active and is_instance_valid(deck()):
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
	skip_hold.reset()
	var cap=caps[id]
	pressed=id; dwell=.094
	cap.position.z=Parts.KEYS[id][0].z+.021
	tint(legends[id],AMBER)
	if id=="end":
		actions.finish()
		return
	tick(cap.position,.94 if id=="replay" else 1.15,-20.)
	var source=deck()
	if id=="replay":
		source.restart()
	else:
		source.rolling=false
		source.seek(source.frame+(1 if id=="next" else -1))
	align_shuttle()

func pick(pos: Vector3,ray: Vector3,hit: Vector3) -> String:
	var point=pos+ray*((selector.position.z+.05-pos.z)/ray.z)
	if absf(point.y-.674)<.086 and absf(point.x-.309)<.243: return "channel"
	if is_instance_valid(deck()):
		if absf(hit.x-glass.position.x)<=WIDTH*.5 and absf(hit.y-glass.position.y)<=.318: return "scrub"
		if absf(hit.x-Parts.RACK.x)<=.589 and absf(hit.y-Parts.RACK.y)<=.042: return "scrub"
	for id in caps:
		if id!="end" and not is_instance_valid(deck()): continue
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
	if not dragging: skip_hold.reset()
	var frame=roundi(((x-Parts.RACK.x)/SPAN+.5)*Tape.LAST)
	var source=deck()
	if dragging and source.frame==clampi(frame,0,Tape.LAST) and not source.rolling: return
	if not dragging or (floori(float(frame)/Tape.RATE)!=floori(float(source.frame)/Tape.RATE) and not snap.playing):
		tick(shuttle.position,1.43,-24.)
	dragging=true; source.rolling=false
	source.seek(clampi(frame,0,Tape.LAST))
	align_shuttle()

func skip_tape():
	# Stop on the close-up just like a manual seek. Reporting still needs
	# a separate action on the primary channel.
	var source=deck()
	if not is_instance_valid(source) or dragging: return
	source.seek(Tape.LAST)
	align_shuttle()

func input(event: InputEvent) -> bool:
	if not is_instance_valid(camera): return false
	var source=deck()
	if is_instance_valid(source) and source.frame<Tape.LAST and not dragging and skip_hold.handle(event): return true
	if event is InputEventKey and event.pressed and not event.alt_pressed and not event.is_command_or_control_pressed():
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_Q:
			if not event.echo: switch_corridor(actions.c)
			return true
		if not is_instance_valid(deck()): return false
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
		"channel": switch_corridor(actions.c)
		"scrub": scrub(hit.x)
		"receiver":
			if can_report(): actions.evidence_focus.activate(0)
		_: strike(hover)
	return true
