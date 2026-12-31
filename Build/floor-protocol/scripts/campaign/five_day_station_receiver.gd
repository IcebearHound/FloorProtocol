extends RefCounted
## Natural reception at the original yellow line; no input completes a check.
const Library=preload("res://scripts/asset_library.gd")
const Motion=preload("res://scripts/actor_motion.gd")
const Feedback=preload("res://scripts/campaign/five_day_story_feedback.gd")
const LINES={"stop":"先别过线。你们几个人？","credential":"槐荫站接应组。这是证件，编号在下面。","verify":"好，你对。后面的人也都站到灯下来。"}
const ORDER=["stop","credential","verify"]
const CUES={"stop":"receiver_stop","credential":"receiver_id","verify":"receiver_wait"}
var _evac: WeakRef
var e:
	get: return _evac.get_ref() if _evac else null
var actor
var card: Node3D
var credential: Label3D
var lamp: Node3D
var light: SpotLight3D
var card_light: OmniLight3D
var hand=-1
var chest=-1
func state() -> Dictionary: return e.state().get("receiver",{})
func setup(owner):
	_evac=weakref(owner); actor=e.staff[0] if not e.staff.is_empty() else null
	if not is_instance_valid(actor): return
	actor.name="StationReceiver"
	card=prop("scifi/Prop_KeyCard",.18,"ReceptionCredential")
	attach_pass()
	card.set_meta("physical_document",true)
	lamp=prop("survival/Flashlight",.115,"ChestLamp")
	lamp.get_child(0).rotation.y=PI
	light=SpotLight3D.new(); lamp.add_child(light); light.name="ReceptionChestBeam"; light.rotation.y=PI; light.rotation.x=.12
	light.light_color=Color("fff0ce"); light.light_energy=.77; light.spot_range=6; light.spot_angle=60; light.shadow_enabled=true
	card_light=OmniLight3D.new(); lamp.add_child(card_light); card_light.light_color=light.light_color; card_light.light_energy=.092; card_light.omni_range=1.25
	if is_instance_valid(actor.skeleton):
		for index in actor.skeleton.get_bone_count():
			var tag=Motion.tag(actor.skeleton.get_bone_name(index))
			if tag=="right_hand": hand=index
			if tag in ["chest","spine"]: chest=index
		actor.skeleton.skeleton_updated.connect(sync_attachments)
	sync_attachments(); card.hide(); light.hide(); card_light.hide()
func prop(key: String,length: float,title: String) -> Node3D:
	var holder=Node3D.new(); holder.name=title; actor.add_child(holder)
	var source=Library.new().instantiate(key); holder.add_child(source)
	var box=Library.new().bounds(source); var factor=length/maxf(.001,maxf(box.size.x,maxf(box.size.y,box.size.z)))
	source.position-=box.get_center()
	var fit=Node3D.new(); holder.add_child(fit); source.reparent(fit,false); fit.scale=Vector3.ONE*factor
	holder.set_meta("asset_source",key); return holder
func attach_pass():
	# Keep the old access key behind the paper, held by its strap, not buried
	# in the performer's closed fingers. The moving hinge stays on the wrist.
	var fit=card.get_child(0)
	var sleeve=preload("res://scripts/campaign/field_hardware.gd").new()
	card.add_child(sleeve)
	sleeve.name="GatePass"
	sleeve.position=Vector3(.055,-.116,.091)
	fit.reparent(sleeve,false)
	fit.position=Vector3(.0,.016,-.016)
	sleeve.plate(sleeve,Vector3.ZERO,Vector3(.157,.163,.010),sleeve.INK)
	var paper=StandardMaterial3D.new()
	paper.albedo_texture=preload("res://assets/fieldwork/shelter_tag.png")
	paper.roughness=.4
	paper.emission_enabled=true
	paper.emission_texture=paper.albedo_texture
	paper.emission=Color.WHITE
	paper.emission_energy_multiplier=.21
	sleeve.panel_mesh(sleeve,Vector3(0,0,.005),Vector3(.148,.153,.002),paper)
	sleeve.plate(sleeve,Vector3(0,.082,.003),Vector3(.049,.014,.014),sleeve.TRIM)
	for side in [-1,1]:
		var from=Vector3(side*.018,.086,0.)
		var to=Vector3(-.057+side*.012,.125,-.09)
		var ribbon=sleeve.plate(sleeve,(from+to)*.5,Vector3(.013,.005,from.distance_to(to)),sleeve.WIRE)
		ribbon.look_at(sleeve.to_global(to))
	sleeve.print_on(sleeve,Vector3(0,.056,.007),"槐 荫 站",.019)
	sleeve.print_on(sleeve,Vector3(.023,.004,.007),"接 应",.024,sleeve.INK)
	credential=sleeve.print_on(sleeve,Vector3(.0,-.051,.007),"",.033,sleeve.INK)
	credential.name="PrintedCredential"

func initialize():
	if e.state().is_empty() or e.state().has("receiver"): return
	var complete=e.c.model.data.five_day.done.has("batch") or e.state().get("boarded",false)
	e.state()["receiver"]={"phase":3 if complete else 0,"elapsed":9.0 if complete else 0.0,"announced":ORDER.duplicate() if complete else []}
func nearby(id: int,behind_line: bool) -> bool:
	var p=e.c.game.players.get(id); var target=e.c.targets.get("five_evac_receiver")
	if not is_instance_valid(p) or not is_instance_valid(target) or not is_instance_valid(actor) or p.downed or p.hidden or p.traversing: return false
	if str(e.c.member_tokens.get(id,"")).is_empty(): return false
	var offset=e.counter.to_local(p.global_position)-e.counter.to_local(target.global_position-Vector3.UP*1.1)
	if absf(offset.y)>1 or absf(offset.x)>3.0 or offset.z>6 or offset.z<(-1.5 if not behind_line else 2.4): return false
	return e.c.game.clear_line(p.global_position+Vector3.UP*1.5,actor.global_position+Vector3.UP*1.4)
func announce(key: String,id: int):
	var s=state()
	if key in s.announced: return
	s.announced.append(key)
	Feedback.record(e.c.model,"E-02",CUES[key],"",{"id":0},"evac_staff")
	e.w.commit()
func tick(delta: float):
	if not e.c.game.authority or e.c.model.data.five_day.event!="E-02" or e.state().get("boarded",false): return
	initialize(); var s=state()
	if s.is_empty() or s.phase>=3: return
	# Don't call the party back to the stripe over the ringing phone.
	if e.c.model.data.five_day.done.has("route"): return
	var id=0
	for peer in e.c.game.players:
		if nearby(int(peer),int(s.phase)==0): id=int(peer); break
	if id<=0: return
	if int(s.phase)==0: s.phase=1; announce("stop",id); return
	s.elapsed=minf(9,float(s.elapsed)+clampf(delta,0,.25))
	if s.phase==1 and float(s.elapsed)>=4.5: s.phase=2; announce("credential",id)
	elif s.phase==2 and float(s.elapsed)>=9: s.phase=3; announce("verify",id)
func sync_attachments():
	if not is_instance_valid(actor) or not is_instance_valid(card) or not is_instance_valid(lamp): return
	var basis=actor.global_basis.orthonormalized()
	var hand_at=actor.to_global(Vector3(.22,1.2,.35)); var chest_at=actor.to_global(Vector3(.08,1.35,.17))
	if hand>=0: hand_at=(actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(hand)).origin+basis*Vector3(0,.015,.035)
	if chest>=0: chest_at=(actor.skeleton.global_transform*actor.skeleton.get_bone_global_pose(chest)).origin+basis*Vector3(.10,.08,.17)
	card.global_transform=Transform3D(basis,hand_at); lamp.global_transform=Transform3D(basis,chest_at)
func visuals():
	if not is_instance_valid(actor) or not is_instance_valid(card): return
	var f=e.c.public.five_day; var s=f.world.get("evacuation",{}); var reception=s.get("receiver",{})
	var active=f.event=="E-02" and not f.done.has("route") and not s.get("boarded",false)
	var phase=int(reception.get("phase",0))
	actor.locomotion="offer" if active and phase>0 else "idle"
	card.visible=active and phase>=2; lamp.visible=active
	light.visible=active and phase>=2; card_light.visible=light.visible
	credential.text=str(s.get("sources",{}).get("staff",{}).get("credential",""))
	if active and phase>0:
		for id in e.c.game.players:
			var p=e.c.game.players[id]
			if p.downed or p.hidden or p.traversing or p.global_position.distance_to(actor.global_position)>8: continue
			var direction=p.global_position-actor.global_position; direction.y=0
			if direction.length_squared()>.01: actor.global_rotation.y=atan2(direction.x,direction.z)
			break
	sync_attachments()
func restore():
	if is_instance_valid(actor) and is_instance_valid(actor.skeleton) and actor.skeleton.skeleton_updated.is_connected(sync_attachments): actor.skeleton.skeleton_updated.disconnect(sync_attachments)
	if is_instance_valid(actor): actor.locomotion="idle"
	for node in [card,lamp]:
		if is_instance_valid(node): node.queue_free()
	actor=null; card=null; lamp=null; light=null; card_light=null; credential=null; hand=-1; chest=-1
static func valid(s: Variant) -> bool:
	if not s is Dictionary: return false
	var phase=s.get("phase"); var elapsed=s.get("elapsed")
	if not (phase is int or phase is float) or phase!=floor(phase) or phase<0 or phase>3: return false
	if not (elapsed is int or elapsed is float) or not is_finite(float(elapsed)) or elapsed<0 or elapsed>9: return false
	return s.get("announced") is Array and s.announced==ORDER.slice(0,int(phase))
