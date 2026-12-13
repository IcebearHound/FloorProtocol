extends RefCounted
## Passenger identity owns a saved seat; presentation uses the original train
## cushions and the one Day3 card, without adding first-person generic arms.
const Motion=preload("res://scripts/actor_motion.gd")
const Departure=preload("res://scripts/campaign/five_day_train_departure.gd")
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
func setup(evac):
	_evac=weakref(evac); seats=[]; poses={}; offered=false
	for mesh in e.train_frame.find_children("*","MeshInstance3D",true,false):
		if not str(mesh.get_meta("source_node",mesh.name)).begins_with("seats"): continue
		var cushion=cushion_surface(mesh,e.entry.y,e.c.ORIGIN)
		if cushion.is_empty(): continue
		var at: Vector3=cushion.point; var toward=e.interior.get_center()-at; toward.y=0
		seats.append({"point":Vector3(at.x,e.entry.y,at.z),"yaw":atan2(-toward.x,-toward.z),"cushion":at,"source":str(mesh.get_meta("source_node",mesh.name))})
	seats.sort_custom(func(a,b): return a.source.naturalnocasecmp_to(b.source)<0)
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
func active(view: Dictionary) -> bool:
	var s=view.get("five_day",{}).get("world",{}).get("evacuation",{})
	return view.get("stage","")=="home" and view.get("five_day",{}).get("event","")=="E-02" and s.get("boarded",false) and not s.get("arrived",false)
func pose(p) -> bool:
	if e==null or not active(e.c.public): release(p); return false
	var index=slot(e.c.public,p.peer_id)
	if index<0 or index>=seats.size(): release(p); return false
	if not poses.has(p.peer_id):
		poses[p.peer_id]={"avatar":p.avatar.transform,"camera":p.camera.transform if p.local else Transform3D.IDENTITY,"mask":p.collision_mask if p.collision_mask>0 else 9}
		if p.local: p.yaw=float(seats[index].yaw); p.pitch=-.12
	var s=e.c.public.five_day.world.evacuation; var yaw=float(seats[index].yaw)
	p.position=point(index,float(s.ride_seconds)); p.target_pos=p.position; p.last_safe=p.position
	p.velocity=Vector3.ZERO; p.grounded=true; p.crouching=false; p.traversing=true; p.collision_mask=0
	p.rotation.y=yaw; p.avatar.locomotion="seated"; p.avatar.moving=false
	if p.local:
		# Head movement remains free while hips and feet stay in the same seat.
		# Rejoining straight into a seat skips the walking camera's mask
		# setup. Never put the local third-person arm across the aisle.
		if p.camera.get_cull_mask_value(3): p.camera.set_cull_mask_value(3,false)
		p.camera.position=Vector3(0,1.04,0); p.camera.rotation=Vector3(p.pitch,wrapf(p.yaw-yaw,-PI,PI),0); p.arm_motion.conceal(); p.lamp.visible=false
	return true
func release(p):
	if not poses.has(p.peer_id): return
	var old=poses[p.peer_id]; p.avatar.transform=old.avatar; p.avatar.locomotion="idle"
	p.traversing=false; p.collision_mask=old.mask; p.velocity=Vector3.ZERO; p.rotation.y=p.yaw
	if p.local: p.camera.transform=old.camera
	poses.erase(p.peer_id)
func patient(view: Dictionary):
	var token=view.get("five_day",{}).get("injury",{}).get("token","")
	for id in e.c.game.players:
		if e.identity(view,int(id))==token: return e.c.game.players[id]
	return null
func hand(p) -> Vector3:
	var avatar=p.avatar if p is CharacterBody3D else p
	var rig=avatar.skeleton
	if is_instance_valid(rig):
		for i in rig.get_bone_count():
			if Motion.tag(rig.get_bone_name(i))=="right_hand": return (rig.global_transform*rig.get_bone_global_pose(i)).origin
	return p.global_position+Vector3.UP*.9
func visuals():
	var view=e.c.public
	if not active(view):
		for p in e.c.game.players.values(): release(p)
		return
	for p in e.c.game.players.values(): pose(p)
	var s=view.five_day.world.evacuation; var hurt=patient(view); var ret=s.get("card_return",{})
	if not is_instance_valid(hurt) or not is_instance_valid(card) or ret.get("token","")!=view.five_day.injury.get("token",""): return
	if card.get_parent()!=e.train_frame: card.reparent(e.train_frame,true)
	if medical_card: medical_card.owner="train"; medical_card.update_record(s.get("medical",{}))
	var donor=null
	for id in e.c.game.players:
		if e.identity(view,int(id))==ret.get("from",""): donor=e.c.game.players[id]; break
	if ret.get("from","")=="medic" and e.staff.size()>1:
		donor=e.staff[1]
		if medic_home.is_empty(): medic_home={"parent":donor.get_parent(),"transform":donor.transform}
		if donor.get_parent()!=e.train_frame: donor.reparent(e.train_frame,true)
		donor.global_position=hurt.global_position+Basis(Vector3.UP,hurt.rotation.y)*Vector3(.85,0,-.35)
		donor.global_rotation.y=atan2(hurt.global_position.x-donor.global_position.x,hurt.global_position.z-donor.global_position.z)
	var seconds=float(s.ride_seconds)
	if seconds>=1.5 and not offered and not ret.get("returned",false) and is_instance_valid(donor):
		offered=true; (donor.avatar if donor is CharacterBody3D else donor).play_action("offer",3.5)
	var lap=hurt.global_position+Basis(Vector3.UP,hurt.rotation.y)*Vector3(.13,.77,-.37)
	var from=hand(donor) if is_instance_valid(donor) else lap
	var progress=clampf((seconds-2.0)/3.0,0,1); var placed=ret.get("returned",false) or progress>=1
	card.show(); card.global_position=lap if placed else from.lerp(lap,smoothstep(0,1,progress))+Vector3.UP*sin(progress*PI)*.08
	card.global_rotation=Vector3(0,hurt.rotation.y,0)
	if is_instance_valid(card_label): card_label.show()
func restore():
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
	return true
