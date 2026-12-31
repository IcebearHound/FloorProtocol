extends RefCounted
## Passenger identity owns a saved seat; presentation uses the original train
## cushions and the one Day3 card, without adding first-person generic arms.
const Handoff=preload("res://scripts/campaign/train_card_handoff.gd")
const Aisle=preload("res://scripts/campaign/train_aisle.gd")
const Departure=preload("res://scripts/campaign/five_day_train_departure.gd")
var aisle=Aisle.new()
var _evac: WeakRef
var e:
	get: return _evac.get_ref() if _evac else null
var seats=[]
var poses={}
var card: Node3D
var medical_card
var card_label: Label3D
var card_home={}
var medic_home={}
var offered=false
var handoff: Handoff
var seated_skin: Handoff.SeatedBody
var receiver: Node3D:
	get: return handoff.mount if is_instance_valid(handoff) and is_instance_valid(handoff.wrap.patient_arm) else null
var cradle:
	get: return handoff.wrap if is_instance_valid(handoff) else null
func setup(evac):
	_evac=weakref(evac); seats=[]; poses={}; offered=false
	for mesh in e.train_frame.find_children("*","MeshInstance3D",true,false):
		if not str(mesh.get_meta("source_node",mesh.name)).begins_with("seats"): continue
		var cushion=cushion_surface(mesh,e.entry.y,e.c.ORIGIN)
		if cushion.is_empty(): continue
		# The long bench has a vertical handrail at its exact centre.
		# Sit one place inwards on the same measured cushion. The short
		# two-seat benches have end rails only.
		var at: Vector3=cushion.point
		if (mesh.global_transform*mesh.get_aabb()).size.x>3.:
			at.x=move_toward(at.x,e.interior.get_center().x,.46)
		var toward=e.interior.get_center()-at; toward.y=0
		seats.append({"point":Vector3(at.x,e.entry.y,at.z),"yaw":atan2(-toward.x,-toward.z),"cushion":at,"source":str(mesh.get_meta("source_node",mesh.name))})
	seats.sort_custom(func(a,b): return a.source.naturalnocasecmp_to(b.source)<0)
	aisle=Aisle.new()
	aisle.fit(e)
	card=e.w.preparation.reserve.documents.get("medical_card")
	medical_card=e.w.clinic.medical_card
	card_label=medical_card.record_label
	if is_instance_valid(card): card_home={"parent":card.get_parent(),"transform":card.transform}
static func cushion_surface(mesh: MeshInstance3D,floor_y: float,origin: Vector3) -> Dictionary:
	# Measure real horizontal seat faces rather than inventing positions in
	# the carriage aisle. Mesh winding may reverse under imported negative scale.
	var planes={}
	for surface in mesh.mesh.get_surface_count():
		var arrays=mesh.mesh.surface_get_arrays(surface); var vertices=arrays[Mesh.ARRAY_VERTEX]; var indices=arrays[Mesh.ARRAY_INDEX]
		if vertices==null: continue
		var count=indices.size() if indices!=null and not indices.is_empty() else vertices.size()
		for i in range(0,count-2,3):
			var triangle=[]
			for corner in 3:
				var index=int(indices[i+corner]) if indices!=null and not indices.is_empty() else i+corner
				triangle.append(mesh.global_transform*vertices[index]-origin)
			var cross=(triangle[1]-triangle[0]).cross(triangle[2]-triangle[0]); var area=cross.length()*.5
			if area<.00001 or absf(cross.normalized().y)<.98: continue
			var center=(triangle[0]+triangle[1]+triangle[2])/3.0
			if center.y<floor_y+.25 or center.y>floor_y+.80: continue
			var plane=roundi(center.y*50)
			if not planes.has(plane): planes[plane]={"area":0.0,"weighted":Vector3.ZERO}
			planes[plane].area+=area; planes[plane].weighted+=center*area
	var selected={}
	for plane in planes:
		var row=planes[plane]
		if selected.is_empty() or row.area>selected.area+.005 or absf(row.area-selected.area)<=.005 and plane>selected.plane:
			selected={"area":row.area,"plane":plane,"point":row.weighted/row.area}
	return selected
static func allocate(saved: Dictionary,tokens: Array,capacity: int=8) -> Dictionary:
	var result=saved.duplicate(true)
	for token in tokens:
		if token.is_empty() or result.has(token): continue
		for slot in mini(8,capacity):
			if slot not in result.values(): result[token]=slot; break
	return result
static func nearest_donor(saved: Dictionary,patient_token: String,tokens: Array,measured: Array) -> String:
	var patient_slot=int(saved.get(patient_token,-1))
	if patient_slot<0 or patient_slot>=measured.size(): return "medic"
	var selected="medic"; var distance=INF
	for token in tokens:
		var index=int(saved.get(token,-1))
		if token==patient_token or index<0 or index>=measured.size(): continue
		var separation=measured[patient_slot].point.distance_squared_to(measured[index].point)
		if separation<distance: selected=str(token); distance=separation
	return selected
func prepare():
	var s=e.state()
	s["seats"]=allocate(s.get("seats",{}),s.manifest.keys(),seats.size())
	if not s.has("card_return"):
		var patient=str(e.c.model.data.five_day.injury.get("token",""))
		s["card_return"]={"token":patient,"from":nearest_donor(s.seats,patient,s.manifest.keys(),seats),"returned":float(s.get("ride_seconds",0))>=5.0}
func slot(view: Dictionary,id: int) -> int:
	var token=e.identity(view,id); var s=view.get("five_day",{}).get("world",{}).get("evacuation",{})
	return int(s.get("seats",{}).get(token,-1))
func point(index: int,seconds: float) -> Vector3:
	return e.c.ORIGIN+seats[index].point+Vector3(Departure.displacement(seconds),0,0)
func location(s: Dictionary,token: String,index: int) -> Vector3:
	var feet: Vector3=aisle.feet(s.get("walkers",{}).get(token,{}),seats[index].point,token)
	return e.c.ORIGIN+feet+Vector3(Departure.displacement(s.ride_seconds),0,0)
func can_sit(p,s: Dictionary) -> bool:
	if s.get("ride_seconds",0.)>=Departure.DURATION or not is_instance_valid(p): return false
	var token: String=e.identity(e.c.public,p.peer_id)
	var index: int=s.get("seats",{}).get(token,-1)
	return index>=0 and index<seats.size() and aisle.near_seat(s.get("walkers",{}).get(token,{}),seats[index].point)
func active(view: Dictionary) -> bool:
	var s=view.get("five_day",{}).get("world",{}).get("evacuation",{})
	return view.get("stage","")=="home" and view.get("five_day",{}).get("event","")=="E-02" and s.get("boarded",false) and not s.get("arrived",false)
func pose(p) -> bool:
	if e==null or not active(e.c.public): release(p); return false
	var index=slot(e.c.public,p.peer_id)
	if index<0 or index>=seats.size(): release(p); return false
	var s=e.c.public.five_day.world.evacuation
	var token: String=e.identity(e.c.public,p.peer_id)
	var row: Dictionary=s.get("walkers",{}).get(token,{})
	var rise:=smoothstep(0.,1.,row.get("rise",0.))
	var yaw:=float(seats[index].yaw)
	if not poses.has(p.peer_id):
		poses[p.peer_id]={"avatar":p.avatar.transform,"camera":p.camera.transform if p.local else Transform3D.IDENTITY,"mask":p.collision_mask if p.collision_mask>0 else 9}
		if p.local: p.yaw=row.get("yaw",yaw); p.pitch=-.12
		# The cut to the low eye is instantaneous. Do not blend a standing
		# torso through that eye or measure the dressing on the walking arm.
		if rise<.5 and is_instance_valid(p.equipment) and p.avatar.animation.has_animation("motion/seated"):
			p.avatar.animation.play("motion/seated",0.)
			p.avatar.animation.seek(0.,true)
	p.position=location(s,token,index); p.target_pos=p.position; p.last_safe=p.position
	p.velocity=Vector3.ZERO; p.grounded=true; p.crouching=false; p.traversing=true; p.collision_mask=0
	var facing: float=p.yaw if p.local else row.get("yaw",yaw)
	p.rotation.y=lerp_angle(yaw,facing,rise)
	p.avatar.moving=rise>=1. and row.get("pace",0.)>.12 and s.ride_seconds<Departure.DURATION and s.get("waiting",[]).is_empty()
	var upright:=rise>(.76 if row.get("down",false) else .24)
	p.avatar.locomotion="walk" if p.avatar.moving else "idle" if upright else "seated"
	if p.local:
		# Only the torso turns as the passenger stands. Keep the same gaze.
		# Rejoining straight into a seat skips the walking camera's mask
		# setup. Never put the local third-person arm across the aisle.
		if p.camera.get_cull_mask_value(3): p.camera.set_cull_mask_value(3,false)
		var turn:=wrapf(p.yaw-p.rotation.y,-PI,PI)
		# Lean over the knees on a steep downward look instead of rotating
		# the eye straight into the open collar. Neither wrist follows it.
		var lean:=.14*smoothstep(.43,1.36,-p.pitch)
		p.camera.position=Vector3.UP*lerpf(1.04,1.64,rise)+Basis(Vector3.UP,turn)*Vector3.FORWARD*lean
		p.camera.rotation=Vector3(p.pitch,turn,0)
		p.arm_motion.conceal(); p.lamp.visible=false
	return true
func release(p):
	if not poses.has(p.peer_id): return
	if is_instance_valid(handoff) and handoff.eq==p.equipment: end_handoff()
	var old=poses[p.peer_id]; p.avatar.transform=old.avatar; p.avatar.locomotion="idle"
	p.traversing=false; p.collision_mask=old.mask; p.velocity=Vector3.ZERO; p.rotation.y=p.yaw
	if p.local:
		if is_instance_valid(seated_skin):
			seated_skin.hide()
			seated_skin.queue_free()
			seated_skin=null
		p.study.unwind(p)
		p.study.reset()
		p.camera.transform=old.camera
	poses.erase(p.peer_id)
func patient(view: Dictionary):
	var token=view.get("five_day",{}).get("injury",{}).get("token","")
	for id in e.c.game.players:
		if e.identity(view,int(id))==token: return e.c.game.players[id]
	return null
func end_handoff() -> void:
	if is_instance_valid(handoff): handoff.detach()
	handoff=null

func receive(hurt,donor,seconds: float) -> void:
	var eq=hurt.equipment
	if is_instance_valid(handoff) and handoff.eq!=eq: end_handoff()
	if not is_instance_valid(handoff):
		# Rejoining can restore the journey before the character skin.
		var lap: Transform3D=hurt.global_transform.translated_local(Vector3(.08,.63,-.31))
		card.global_transform=(hurt.global_transform*Handoff.offer(seconds)).interpolate_with(lap,smoothstep(3.12,5.,seconds))
		if not is_instance_valid(eq) or not is_instance_valid(eq.rig) or not eq.palms.has("right"): return
		handoff=Handoff.new()
		handoff.bind(eq,e.train_frame,card,seated_skin if hurt.local else null)
	handoff.sync(seconds,donor)

func visuals():
	var view=e.c.public
	if not active(view):
		end_handoff()
		for p in e.c.game.players.values(): release(p)
		return
	for p in e.c.game.players.values():
		if not pose(p) or not p.local or not is_instance_valid(p.equipment): continue
		# Both sides of a multiplayer exchange see their own seated hands.
		if not is_instance_valid(seated_skin):
			seated_skin=Handoff.SeatedBody.new()
			p.add_child(seated_skin)
		seated_skin.follow(p.equipment)
	var s=view.five_day.world.evacuation; var hurt=patient(view); var ret=s.get("card_return",{})
	if not is_instance_valid(hurt) or not is_instance_valid(card) or ret.get("token","")!=view.five_day.injury.get("token",""):
		end_handoff()
		if is_instance_valid(card) and card.get_parent()==e.train_frame: card.hide()
		return
	if card.get_parent()!=e.train_frame: card.reparent(e.train_frame,true)
	if medical_card: medical_card.owner="train"; medical_card.update_record(s.get("medical",{}))
	var donor=null
	for id in e.c.game.players:
		if e.identity(view,int(id))==ret.get("from",""): donor=e.c.game.players[id]; break
	if s.get("walkers",{}).has(ret.get("from","")): donor=null
	if ret.get("from","")=="medic" and e.staff.size()>1:
		donor=e.staff[1]
		if medic_home.is_empty(): medic_home={"parent":donor.get_parent(),"transform":donor.transform}
		if donor.get_parent()!=e.train_frame: donor.reparent(e.train_frame,true)
		# Stay by the original cushion, even on a walking player's reload.
		var index:=slot(view,hurt.peer_id)
		if index<0 or index>=seats.size(): return
		var seat:=Transform3D(Basis(Vector3.UP,seats[index].yaw),point(index,s.ride_seconds))
		donor.global_position=seat*Vector3(.65,0,-.48)
		var toward: Vector3=seat*Handoff.CATCH-donor.global_position
		donor.global_rotation.y=atan2(toward.x,toward.z)
	if ret.get("stowed",false):
		end_handoff()
		card.hide()
		return
	var seconds=float(s.ride_seconds)
	if seconds>=1.5 and not offered and not ret.get("returned",false) and is_instance_valid(donor):
		offered=true
	receive(hurt,donor,seconds)
	card.show()
	if is_instance_valid(card_label): card_label.show()
func restore():
	end_handoff()
	if e and e.c:
		for p in e.c.game.players.values(): release(p)
	# The provider owns the printed face; restore never frees that shared page.
	if is_instance_valid(card_label): card_label.show()
	if is_instance_valid(card) and is_instance_valid(card_home.get("parent")):
		card.reparent(card_home.parent); card.transform=card_home.transform
	if e and e.staff.size()>1 and is_instance_valid(e.staff[1]) and is_instance_valid(medic_home.get("parent")):
		e.staff[1].reparent(medic_home.parent); e.staff[1].transform=medic_home.transform
	seats=[]; poses={}; card=null; medical_card=null; card_label=null; card_home={}; medic_home={}; offered=false
static func valid(s: Dictionary) -> bool:
	if s.has("seats"):
		if not s.seats is Dictionary or s.seats.size()>8: return false
		var seen=[]
		for token in s.seats:
			var index=s.seats[token]
			if not token is String or token.length()!=64 or not (index is int or index is float) or index!=floor(index) or index<0 or index>7 or index in seen: return false
			seen.append(index)
	if s.has("card_return"):
		var ret=s.card_return
		if not ret is Dictionary or not ret.get("token") is String or ret.token.length()!=64 or not ret.get("from") is String or ret.from!="medic" and ret.from.length()!=64 or not ret.get("returned") is bool: return false
		if ret.returned and float(s.get("ride_seconds",0))<5: return false
		if s.get("medical",{}).has("token") and ret.token!=s.medical.token: return false
		if ret.get("from","")==ret.token: return false
	return Aisle.valid(s)
