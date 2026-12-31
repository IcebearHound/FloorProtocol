extends RefCounted
## Uses the authored Unit101 opening and the same host-owned aunt body.
## Observation, crossing and retreat are world facts, not dialogue buttons.
const Tea=preload("res://scripts/campaign/upturned_cup.gd")
const Reach=preload("res://scripts/interaction_reach.gd")
const UNIT="Buildings/NPCResidence/Floor1/Unit101"
const DOOR="npc_302"
const CUP="five_aunt_empty_cup"
const TASKS=["threshold","enter","retreat"]
const APPROACH_SECONDS=6.0
const FREE_SECONDS=1.1
const OBSERVE_SECONDS=.8
const RETREAT_AT=1.4
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
var c
var unit: Node3D
var entry=Vector3.ZERO
var tray: Node3D
var turn_cup=false
var cup: Node3D
var table: Node3D
var lamp: OmniLight3D
var observation={}
var delivery_selection: WeakRef
var delivery_selection_layer=0
var contact=preload("res://scripts/campaign/invitation_contact.gd").new()

var welcome
var greeted=false

static func arriving(f: Dictionary) -> bool:
	return f.get("event","")=="D1-02" and f.done.has("parcel") and not f.branches.has("invitation")

func roadside(f: Dictionary,visitor) -> bool:
	if not arriving(f) or not is_instance_valid(visitor): return false
	var line=f.world.get("actors",{}).get("aunt",{})
	return line.get("phase","")=="inviting" and not line.get("chasing",false)

func sees(visitor,other,radius: float) -> bool:
	if not is_instance_valid(other) or other.hidden or other.downed or other.traversing: return false
	var eye=visitor.global_position+Vector3.UP*1.45
	var shoulder=other.global_position+Vector3.UP*(.97 if other.crouching else 1.34)
	return eye.distance_squared_to(shoulder)<radius*radius and c.game.clear_line(eye,shoulder)

func face_parcel(body,delta: float):
	var f=c.model.data.five_day
	if not roadside(f,body): return
	var person=c.game.players.get(int(f.world.cargo.get("holder",0)))
	if not sees(body,person,13.): return
	var offset=person.global_position-body.global_position
	body.rotation.y=rotate_toward(body.rotation.y,atan2(offset.x,offset.z),delta*2.65)

func doorstep(body):
	var f=c.public.five_day
	var p=c.game.local_player
	var visible=roadside(f,body)
	var returning=f.event!="D1-02"
	if body.get_meta("returning_visitor",not returning)!=returning:
		var clothes=preload("res://scripts/campaign/visiting_clothes.gd")
		clothes.dress(body.avatar,clothes.RETURN if returning else clothes.FIRST)
		body.set_meta("returning_visitor",returning)
	if not arriving(f): greeted=false
	elif visible and not greeted and not c.game.ui_block and sees(body,p,6.):
		var look=body.global_position+Vector3.UP*1.49-p.camera.global_position
		greeted=(-p.camera.global_basis.z).dot(look.normalized())>.74
	# A checkpoint after refusing the tea must not remove her wrist knot.
	if not is_instance_valid(welcome) and (visible or f.event=="D1-03") and is_instance_valid(body.avatar.skeleton):
		welcome=preload("res://scripts/campaign/welcome_at_101.gd").new()
		welcome.attach(body.avatar)
	if not is_instance_valid(welcome): return
	var close=is_instance_valid(p) and p.global_position.distance_squared_to(body.global_position)<17.*17.
	var reach=0.
	var listener=Vector3.INF
	var parcel=Vector3.INF
	if visible and close:
		var carrier=c.game.players.get(int(f.world.cargo.get("holder",0)))
		if sees(body,carrier,10.):
			var gap=carrier.global_position.distance_to(body.global_position)
			reach=1.-smoothstep(3.1,9.8,gap)
			# The offer follows the visible carrier, never a spectator camera.
			listener=carrier.global_position+Vector3.UP*(1.03 if carrier.crouching else 1.61)
			if carrier.local and is_instance_valid(carrier.camera): listener=carrier.camera.global_position
			if is_instance_valid(w.parcel) and w.parcel.is_visible_in_tree(): parcel=w.parcel.global_position
	var phase=str(f.world.get("invitation",{}).get("contact_phase",""))
	welcome.cue(reach,not visible,close,phase,listener,parcel)

func first_question(f: Dictionary) -> String:
	if not arriving(f) or int(f.world.get("cargo",{}).get("holder",0))==0 or f.done.has("pressure") or f.done.has("question"): return ""
	if greeted:
		return "她不是说不回来吗？" if f.done.has("private_call") else "路口那个人，是张阿姨吗？"
	return ""

func setup(world):
	_world=weakref(world); c=w.c; observation.clear()
	unit=c.map.get_node_or_null(UNIT)
	if not is_instance_valid(unit) or int(unit.get_meta("room_number",0))!=101 or not is_instance_valid(c.door_pivot(DOOR)):
		push_error("D1 invitation requires the authored Unit101 and its real npc_302 door."); return
	entry=unit.to_global(preload("res://scripts/campaign/huaiyin_apartment.gd").entry(0,0))
	# Preserve the original handoff target outside the committed entry stage.
	var delivery=c.targets.get("door_302") as Area3D
	if is_instance_valid(delivery) and delivery==c.map.get_node_or_null("Buildings/NPCResidence/Interact_door_302"):
		delivery_selection=weakref(delivery); delivery_selection_layer=delivery.collision_layer
	var lib=preload("res://scripts/asset_library.gd").new()
	table=lib.instantiate("residential/Prop_Living_Room_Coffee_Table"); table.name="InvitationTeaTable"; w.root.add_child(table)
	var b=lib.bounds(table); table.scale*=.85/maxf(.01,b.size.x); b=lib.bounds(table)
	var at=unit.to_global(Vector3(-4.0,.02,.12))-c.ORIGIN
	table.position=at-Vector3(b.get_center().x,b.position.y,b.get_center().z)
	b=lib.bounds(table)
	var table_body=StaticBody3D.new(); table_body.name="InvitationTeaTableCollision"; w.root.add_child(table_body); table_body.position=b.get_center()
	var table_shape=CollisionShape3D.new(); table_shape.shape=BoxShape3D.new(); table_shape.shape.size=b.size; table_body.add_child(table_shape)
	# Reuse the indexed ceramic mug; no liquid mesh is added.
	cup=lib.instantiate("office/mug"); cup.name="EmptyInvitationCup"; w.root.add_child(cup)
	Tea.invert(cup)
	var cb=lib.bounds(cup); cup.scale*=.12/maxf(.01,cb.size.y); cb=lib.bounds(cup)
	var top=Vector3(at.x,b.end.y,at.z)
	tray=Tea.service(w.root,top)
	top+=Tea.POSITION
	cup.position=top-Vector3.UP*cb.position.y
	cup.set_meta("asset_source","res://assets/library/office/mug.glb"); cup.set_meta("liquid",false)
	w.anchor(CUP,"茶杯",top+Vector3.UP*.06,entry-c.ORIGIN+Vector3(.8,.04,0))
	# The moving actor casts its own shadow onto the actual room/corridor.
	lamp=OmniLight3D.new(); lamp.name="InvitationRoomLight"; w.root.add_child(lamp)
	lamp.position=unit.to_global(Vector3(-5.0,2.5,-1.3))-c.ORIGIN
	lamp.light_color=Color("efd9ac"); lamp.light_energy=.7; lamp.omni_range=6.0; lamp.shadow_enabled=true
	contact.setup(self); initialize(); visuals()

func initialize():
	if c==null or not c.game.authority: return
	var world=c.model.data.five_day.world
	if not world.has("invitation"): world.invitation={"observer":0,"token":"","grabbed":0,"grab_token":"","effort":0.0,"position":[0,0,0],"walking":false}

	var s=world.invitation
	if not s.has("contact_phase"):
		s.contact_phase="holding" if int(s.get("grabbed",0))>0 else "released" if c.model.data.five_day.branches.get("invitation","")=="enter" else "idle"
		s.pending=0; s.pending_token=""; s.contact_seconds=0.0
func state() -> Dictionary:
	return c.model.data.five_day.world.get("invitation",{})
func owns(event: String,task: String) -> bool: return event=="D1-02" and task in TASKS
func local_at(p) -> Vector3:
	return unit.global_basis.inverse()*(p.global_position-entry)
func offered(f: Dictionary) -> bool:
	return f.get("event","")=="D1-02" and f.done.has("question") and not f.branches.has("invitation")

func at_threshold(p) -> bool:
	if not is_instance_valid(unit) or not is_instance_valid(p): return false
	var at=local_at(p)
	# Leave room for an actual step back after spotting the cup. Seeing
	# the clue from the corridor must never choose retreat on the next tick.
	return absf(at.z)<=1.0 and absf(at.y)<=.6 and at.x<=RETREAT_AT-.2 and at.x>= -2.0

func witness_present(s: Dictionary) -> bool:
	var id=int(s.observer)
	var p=c.game.players.get(id)
	if not contact.presentation_identity_matches(id,s.token) or p.downed or p.hidden or p.traversing: return false
	var at=local_at(p)
	# Include the exit step, not a reconnect spawn or the floor above 101.
	return absf(at.y)<=.6 and absf(at.z)<=1.7 and at.x>=-2.0 and at.x<=RETREAT_AT+1.

func viewing_tea(p) -> bool:
	# An open frame still has a full-width interaction volume. Give the
	# smaller, visible tea service a quiet focus inside it, not a door key.
	if not at_threshold(p) or not door_open() or not is_instance_valid(cup): return false
	var eye=p.camera.global_position
	return -p.camera.global_basis.z.dot(eye.direction_to(cup.global_position))>.982 and cup_unobstructed(p)

func can_operate_door(key: String,id: int) -> bool:
	# The one original invitation door remains operable after actual entry,
	# including reopening it after home isolation to retrieve the dropped box.
	# This grants no neighbour key, task success, health or physical passage.
	if key!=DOOR or id<=0 or c==null or not c.game.authority or not c.active or not is_instance_valid(unit): return false
	if not is_instance_valid(c.map) or unit!=c.map.get_node_or_null(UNIT): return false
	var f=c.model.data.get("five_day",{})
	if str(f.get("event",""))=="D1-02" and f.get("done",{}).has("question") and not f.get("branches",{}).has("invitation"):
		var operator=c.game.players.get(id)
		return str(c.member_tokens.get(id,"")).length()==64 and c.game.roster.has(id) and is_instance_valid(operator) and int(operator.peer_id)==id
	if str(f.get("event",""))!="D1-02" or str(f.get("branches",{}).get("invitation",""))!="enter" or not f.get("done",{}).has("enter"): return false
	var s=f.get("world",{}).get("invitation",{}); var token=str(s.get("token",""))
	# The observer witnesses actual entry, not exclusive ownership of this
	# shared door. Keep real saved identity evidence after peer disconnect.
	var observer=int(s.get("observer",0))
	if observer<=0 or token.length()!=64: return false
	var entered_member=c.model.data.get("members",{}).get(token,{})
	var entry_known=not entered_member.get("identity",{}).is_empty()
	if not entry_known:
		# A newly joined observer may enter before their first member snapshot.
		# Preserve the original live identity proof without creating a record.
		var entered_player=c.game.players.get(observer)
		entry_known=token==str(c.member_tokens.get(observer,"!")) and c.game.roster.has(observer) and is_instance_valid(entered_player) and int(entered_player.peer_id)==observer
	if not entry_known: return false
	var player=c.game.players.get(id); var operator_token=str(c.member_tokens.get(id,""))
	return operator_token.length()==64 and c.game.roster.has(id) and is_instance_valid(player) and int(player.peer_id)==id
func door_open() -> bool:
	var pivot=c.door_pivot(DOOR)
	return is_instance_valid(pivot) and (c.model.flag(DOOR+"_open") if c.game.authority else bool(c.public.get("flags",{}).get(DOOR+"_open",false))) and absf(pivot.rotation.y-float(pivot.get_meta("closed_angle",0)))>.7
func guard(task: String,id: int) -> String:
	if task not in TASKS: return ""
	var p=c.game.players.get(id)
	if not is_instance_valid(unit) or not contact.presentation_identity_matches(id,c.member_tokens.get(id,"")) or p.downed: return "先到101实际门口。"
	var at=local_at(p)
	if task=="threshold":
		if not door_open() or not at_threshold(p): return "从101开着的真实门口看向茶杯。"
		if not is_instance_valid(cup) or not w.interaction.looking(p,c.targets.get(CUP),false,null,Reach.LOOK_RANGE): return "看清屋内的茶杯，再决定是否进去。"
		if not invitation_ready() or not cup_unobstructed(p): return "留意门后的脚步，再看清屋内的茶杯。"
	elif task=="retreat":
		if state().observer!=id or at.x<RETREAT_AT or not witness_present(state()): return "直接向门外后退即可离开。"
	elif task=="enter":
		# Entry is a physical choice even when the optional cup observation was
		# missed. Include the room interior so an already-inside save can recover.
		if not door_open() or at.x> -.8 or at.x< -8.31 or at.z< -4.31 or at.z>3.65 or absf(at.y)>.6: return "继续走过101门槛才会进入。"
	return ""

func inside_wait_point() -> Vector3:
	return entry-unit.global_basis.x*1.3-unit.global_basis.z*.50+Vector3.UP*.04
func cup_unobstructed(p) -> bool:
	var target=c.targets.get(CUP)
	if not is_instance_valid(target): return false
	var eye=p.camera.global_position if is_instance_valid(p.camera) else p.global_position+Vector3.UP*1.5
	var query=PhysicsRayQueryParameters3D.create(eye,target.global_position,11)
	query.exclude=[p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
func invitation_ready() -> bool:
	# Actual original walk completion and support, with the original room
	# light casting the actor's shadow. Cup sight/.8s still belong to guard/tick.
	var body=w.actors.get("aunt")
	var row=c.model.data.five_day.world.actors.get("aunt",{})
	if not is_instance_valid(body) or row.get("phase","") not in ["invitation_wait","invitation_approach"]: return false
	if not body.near(inside_wait_point(),.08) or not body.step_guard.supported(body,body.global_position): return false
	return is_instance_valid(lamp) and lamp.shadow_enabled and lamp.light_energy>0.0
func effect(task: String,who: Dictionary):
	initialize(); var s=state(); var id=int(who.id); var aunt=c.model.data.five_day.world.actors.get("aunt",{})
	if task=="question" and is_instance_valid(unit):
		s.walking=true; aunt.phase="invitation_walk"; aunt["invitation_leg"]=0
		w.set_door(DOOR,true,id)
	elif task=="threshold":
		s.observer=id; s.token=c.member_tokens.get(id,"")
		# Observation never cancels the original physical invitation walk.
		if aunt.get("phase","")=="invitation_wait": aunt.phase="invitation_approach"
	elif task in ["excuse","retreat"]:
		s.walking=false; s.observer=0; s.token=""; aunt.phase="inviting"
	elif task=="enter":
		s.observer=id; s.token=c.member_tokens.get(id,"")
		# The original task commits the dangerous branch and owner at crossing.
		# Only actual world contact can latch grabbed, drop cargo and show notice.
		s.pending=id; s.pending_token=c.member_tokens.get(id,""); s.contact_phase="approach"; s.contact_seconds=0.0
		s.effort=0.0; aunt.until=float(c.model.data.total_time)+APPROACH_SECONDS
		aunt.chasing=false; aunt.phase="invitation_contact"
func move(key: String,body,state_row: Dictionary,delta: float) -> bool:
	if key!="aunt" or state_row.get("chasing",false) or not str(state_row.phase).begins_with("invitation_") or not is_instance_valid(unit): return false
	body.can_jump=false; body.travel_speed=1.1
	if state_row.phase=="invitation_walk":
		var leg=int(state_row.get("invitation_leg",0))
		var stops=[entry+unit.global_basis.x*.85-unit.global_basis.z*.40+Vector3.UP*.04,entry-unit.global_basis.x*.40-unit.global_basis.z*.40+Vector3.UP*.04,inside_wait_point()]
		var goal=stops[clampi(leg,0,2)]
		if leg==0: body.travel(c,goal,delta)
		elif door_open() and contact.clear_segment(body,body.global_position,goal): body.move_direct(goal,delta)
		else: body.moving=false
		if body.near(goal,.08):
			if leg<2: state_row.invitation_leg=leg+1
			else: state_row.phase="invitation_wait"
	elif state_row.phase in ["invitation_contact","invitation_grab"]:
		var s=state(); var id=int(s.get("grabbed",0)) if int(s.get("grabbed",0))>0 else int(s.get("pending",0))
		# Actor motion runs before tick can release a departed resident.
		var token=str(s.grab_token) if int(s.grabbed)>0 else str(s.get("pending_token",""))
		var p=c.game.players.get(id)
		if not contact.presentation_identity_matches(id,token) or p.downed: body.moving=false; return true
		var lane=contact.approach_lane(body,p)
		if not lane.is_empty():
			body.travel_speed=1.1; body.move_direct(lane[0],delta)
			if str(s.get("contact_phase",""))=="holding" or body.near(lane[0],.08):
				var toward=p.global_position-body.global_position; toward.y=0
				if toward.length_squared()>.001: body.rotation.y=atan2(toward.x,toward.z)
		else: body.moving=false
	elif state_row.phase=="invitation_approach":
		# Keep the original room-side stop. The player chooses whether to cross;
		# this waiting phase does not walk outward or chase through their body.
		var goal=inside_wait_point()
		if door_open() and contact.clear_segment(body,body.global_position,goal): body.move_direct(goal,delta)
		else: body.moving=false
		var s=state(); var p=c.game.players.get(int(s.observer))
		if witness_present(s) and body.near(goal,.08):
			var toward=p.global_position-body.global_position; toward.y=0
			if toward.length_squared()>.001: body.rotation.y=atan2(toward.x,toward.z)
	else: body.moving=false
	return true

func tick(delta: float):
	if not is_instance_valid(unit) or c.model.data.five_day.event!="D1-02": return
	initialize(); var s=state(); var f=c.model.data.five_day
	if int(s.get("pending",0))>0 and str(s.get("contact_phase",""))=="approach":
		var p=c.game.players.get(int(s.pending)); var aunt=f.world.actors.aunt
		if not contact.presentation_identity_matches(int(s.pending),s.pending_token) or p.downed:
			end_contact(s,aunt); w.commit(); return
		if local_at(p).x>1.4:
			# Commitment remains enter: an actual return across the opening starts
			# the original pursuit, without replaying retreat or dropping cargo.
			end_contact(s,aunt); w.commit(); return
		var body=w.actors.get("aunt")
		if not is_instance_valid(body) or float(c.model.data.total_time)>=float(aunt.until):
			# The original enter immunity window is the complete approach budget.
			end_contact(s,aunt); w.commit(); return
		if not contact.last_error.is_empty() or (is_instance_valid(contact.arm_mesh) and not contact.arm_mesh.error.is_empty()):
			end_contact(s,aunt); w.commit(); return
		# A transient blocked lane waits for legal re-planning within the same
		# original until window. No contact, cargo or timer is fabricated.
		var approach_contact=contact.approach_contact_verdict(body,p)
		if approach_contact>0: s.contact_seconds=float(s.contact_seconds)+clampf(delta,0,.25)
		elif approach_contact==0: s.contact_seconds=0.0
		if float(s.contact_seconds)>=.10:
			if not contact.bind_grip(body,p): s.contact_seconds=0.0; return
			var at=p.global_position-c.ORIGIN
			s.grabbed=int(s.pending); s.grab_token=str(s.pending_token); s.position=[at.x,at.y,at.z]
			s.pending=0; s.pending_token=""; s.contact_phase="holding"; aunt.phase="invitation_grab"
			w.drop_cargo(int(s.grabbed))
			# This latch is not a damage roll. The paired skin contact, never
			# entering the room or restoring a save, triggers a single close-up.
			c.survival.emit_feedback(p,"grip",{"kind":"wrist","skin":aunt.skin})
			var line="她扣住了你的手臂。"
			f.last_line=line; f.last_line_kind="activity"; c.model.record_activity("现场记录",line,int(s.grabbed),"door_302")
			# The real wrist and release dial now own the notice. Retain the activity record.
			w.commit()
		return
	if int(s.grabbed)>0:
		var p=c.game.players.get(int(s.grabbed)); var aunt=f.world.actors.aunt
		if not contact.presentation_identity_matches(int(s.grabbed),s.grab_token) or p.downed:
			end_contact(s,aunt); w.commit(); return
		var body=w.actors.get("aunt")
		if not is_instance_valid(body): end_contact(s,aunt); w.commit(); return
		if not contact.last_error.is_empty() or (is_instance_valid(contact.arm_mesh) and not contact.arm_mesh.error.is_empty()):
			end_contact(s,aunt); w.commit(); return
		var actual_contact=contact.holding_contact_verdict(body,p)
		if actual_contact==0:
			end_contact(s,aunt); w.commit(); return
		if actual_contact<0: return # Await actual paired skinning; no effort accrual.
		# Actual outward movement, validated by the normal Player motion path.
		if p.velocity.dot(unit.global_basis.x)>.12: s.effort=minf(FREE_SECONDS,float(s.effort)+clampf(delta,0,.25))
		if s.effort>=FREE_SECONDS:
			end_contact(s,aunt); aunt.until=float(c.model.data.total_time)+.7
			c.send_message(p.peer_id,"手臂挣开了。门还开着，沿来路离开。","activity"); w.commit()
		return
	if f.branches.has("invitation") or not f.done.has("question"): return
	if f.done.has("threshold") and int(s.observer)>0 and not witness_present(s):
		s.observer=0; s.token=""
		w.commit()
	var watching={}
	for id in c.game.players:
		var p=c.game.players[id]; var task=""
		if p.downed or p.hidden or p.traversing: continue
		if guard("enter",id).is_empty():
			task="enter"
		elif not f.done.has("threshold") or int(s.observer)==0:
			var token=str(c.member_tokens.get(id,""))
			if token.is_empty() or not guard("threshold",id).is_empty(): continue
			var witness=token+":"+str(p.get_instance_id())
			watching[witness]=float(observation.get(witness,0))+clampf(delta,0,.25)
			if float(watching[witness])<OBSERVE_SECONDS: continue
			observation.clear()
			if f.done.has("threshold"):
				# Another resident can take over without granting the clue twice.
				s.observer=id; s.token=token
				w.commit(); return
			task="threshold"
		elif s.observer==id and s.token==c.member_tokens.get(id,""):
			if guard("retreat",id).is_empty(): task="retreat"
		if not task.is_empty():
			w.finish_task("D1-02",task,{"id":id,"online":c.game.players.keys(),"station":"aunt_threshold","token":c.member_tokens.get(id,"")}); return
	observation=watching

func end_contact(s: Dictionary,aunt: Dictionary):
	# Existing until/hit_at/effort clocks remain unchanged on contact loss.
	s.grabbed=0; s.grab_token=""; s.pending=0; s.pending_token=""; s.contact_phase="released"; s.contact_seconds=0.0
	aunt.chasing=true; aunt.phase="inviting"
	aunt.until=float(c.model.data.total_time)+.7
func speed(id: int) -> float:
	if not c or c.public.get("five_day",{}).get("event","")!="D1-02": return INF
	var s=contact.presentation_state()
	if int(s.get("grabbed",0))!=id or s.get("contact_phase","holding")!="holding": return INF
	return .65 if contact.presentation_identity_matches(id,str(s.get("grab_token",""))) else INF
func visuals():
	update_delivery_selection()
	contact.update_visuals()
	if not is_instance_valid(cup): return
	var visible=c.public.get("five_day",{}).get("event","")=="D1-02"
	cup.visible=visible; table.visible=visible; lamp.visible=visible; tray.visible=visible
	# One audible pour, from the teapot and not the player. Latch only on
	# observing a fresh change; a save at the threshold must not play it again.
	if visible:
		var f=c.public.five_day
		var witnessed=f.done.has("threshold")
		if turn_cup and witnessed and not f.branches.has("invitation"):
			c.game.sound.spatial("dry_cup",tray.global_position+Vector3(-.14,.16,0),-9.)
		turn_cup=not witnessed and not f.branches.has("invitation")
	else: turn_cup=false
	if c.targets.has(CUP): c.targets[CUP].collision_layer=4 if visible else 0
func update_delivery_selection():
	var delivery=delivery_selection.get_ref() if delivery_selection else null
	if not is_instance_valid(delivery): return
	# Only authority snapshots of actual entry suppress the overlapping old
	# dialogue area. Original leaf/frame Reach and door permissions still own E.
	var f=c.public.get("five_day",{}); var s=f.get("world",{}).get("invitation",{})
	var original=is_instance_valid(c.map) and is_instance_valid(unit) and unit==c.map.get_node_or_null(UNIT) and delivery==c.map.get_node_or_null("Buildings/NPCResidence/Interact_door_302")
	var entered=original and str(f.get("event",""))=="D1-02" and str(f.get("branches",{}).get("invitation",""))=="enter" and f.get("done",{}).has("enter") and int(s.get("observer",0))>0 and str(s.get("token","")).length()==64
	var inviting=original and offered(f)
	delivery.collision_layer=0 if entered or inviting else delivery_selection_layer
func restore():
	if is_instance_valid(welcome): welcome.queue_free()
	welcome=null; greeted=false
	var delivery=delivery_selection.get_ref() if delivery_selection else null
	if is_instance_valid(delivery): delivery.collision_layer=delivery_selection_layer
	delivery_selection=null; delivery_selection_layer=0
	contact.clear(); observation.clear(); unit=null; tray=null; turn_cup=false; cup=null; table=null; lamp=null

static func valid(value: Variant) -> bool:
	if not value is Dictionary: return false
	for key in ["observer","grabbed","effort"]:
		var n=value.get(key)
		if not (n is int or n is float) or not is_finite(float(n)) or n<0: return false
	if value.observer!=floor(value.observer) or value.grabbed!=floor(value.grabbed) or value.effort>FREE_SECONDS: return false
	for key in ["token","grab_token"]:
		if not value.get(key) is String or value[key].length() not in [0,64]: return false
	if not value.get("walking") is bool or not value.get("position") is Array or value.position.size()!=3: return false
	for n in value.position:
		if not (n is int or n is float) or not is_finite(float(n)): return false
	if value.has("contact_phase"):
		if not value.contact_phase is String or value.contact_phase not in ["idle","approach","holding","released"]: return false
		var pending=value.get("pending",0); var seconds=value.get("contact_seconds",0.0); var token=value.get("pending_token","")
		if not (pending is int or pending is float) or not is_finite(float(pending)) or pending<0 or pending!=floor(pending): return false
		if not (seconds is int or seconds is float) or not is_finite(float(seconds)) or seconds<0 or seconds>.35: return false
		if not token is String or token.length() not in [0,64]: return false
		if value.contact_phase=="approach" and (pending<=0 or token.is_empty() or int(value.grabbed)!=0): return false
		if value.contact_phase=="holding" and int(value.grabbed)<=0: return false
	return true
