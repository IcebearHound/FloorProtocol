extends RefCounted
## Host-owned seating and reclining, fitted to the retained furniture meshes.
var c
var map_id=0
var furniture={}
var saved={}

func reset():
	for id in saved:
		var p=c.game.players.get(id) if c!=null else null
		if is_instance_valid(p): restore(p)
	saved.clear(); furniture.clear(); map_id=0
	if c!=null and c.model!=null: c.model.data.erase("furniture_sessions")

func begin_setup() -> Node3D:
	if not is_instance_valid(c.map) or c.map_kind!="home" or map_id==c.map.get_instance_id(): return null
	reset(); map_id=c.map.get_instance_id()
	var group=Node3D.new(); group.name="FurnitureInteractions"; c.map.add_child(group)
	return group

func setup():
	var group=begin_setup()
	if not group: return
	for row in setup_meshes(): add_furniture(row[0],row[1],group)

func setup_async(loading,ticket: int) -> bool:
	var group=begin_setup()
	if not group: return ticket==loading.generation
	var clock=Time.get_ticks_usec()
	for row in setup_meshes():
		add_furniture(row[0],row[1],group)
		if Time.get_ticks_usec()-clock>=loading.FRAME_BUDGET_US:
			await loading.get_tree().process_frame
			if ticket!=loading.generation or not is_instance_valid(group): return false
			clock=Time.get_ticks_usec()
	return ticket==loading.generation

func setup_meshes() -> Array:
	var meshes=[]
	for building in ["A02"]:
		var home=c.map.get_node_or_null("Buildings/"+building)
		if not home: continue
		for mesh in home.find_children("*","MeshInstance3D",true,false):
			var name_tag=str(mesh.name).to_lower()
			# On return visits the furniture pass runs after the lighting
			# fittings. The visible seat and the authored collision share
			# one survey mesh; keep that anchor in either setup order.
			if not mesh.mesh or not mesh.is_visible_in_tree() and not (mesh.has_meta("fitted_seat") and mesh.get_parent().is_visible_in_tree()): continue
			var bed=name_tag.begins_with("bed_0")
			if not bed and not ["sofa","armchair","chair"].any(func(part): return name_tag.begins_with(part)): continue
			meshes.append([mesh,building])
	return meshes

func add_furniture(mesh: MeshInstance3D,building: String,group: Node3D):
	var name_tag=str(mesh.name).to_lower(); var bed=name_tag.begins_with("bed_0")
	var bounds=mesh.global_transform*mesh.mesh.get_aabb()
	if bounds.size.y<.25 or bounds.size.x<.30 or bounds.size.z<.30: return
	var key="furniture_"+building.to_lower()+"_"+str(mesh.name)
	var area=Area3D.new(); area.name=key; area.collision_layer=4; area.collision_mask=0; group.add_child(area)
	area.global_position=bounds.get_center(); area.set_meta("campaign_target",key)
	area.set_meta("title","床 · 躺下休息" if bed else "沙发 · 坐下" if "sofa" in name_tag else "椅子 · 坐下")
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=bounds.size; area.add_child(shape)
	c.targets[key]=area
	var at=bounds.get_center(); at.y=bounds.position.y+(.92 if bed else .18)
	var facing=seat_facing(mesh,bounds)
	# Player cameras and the avatar's standing front use local -Z.
	var yaw=atan2(facing.x,facing.z) if bed else atan2(-facing.x,-facing.z)
	furniture[key]={"point":at,"yaw":yaw,"bed":bed,"bounds":bounds,"key":key}
	if bed:
		var room=int(name_tag.trim_prefix("bed_"))-1
		var house="HouseA" if building=="A02" else "HouseB"
		var alias=c.Layout.scoped(house,"bed" if room==0 else "bed_room_"+str(room))
		furniture[alias]=furniture[key]

func seat_facing(mesh: MeshInstance3D,bounds: AABB) -> Vector3:
	# Imported assets use different forward axes. The high backrest/headboard
	# identifies the back, so knees and feet extend into the free side.
	var back=Vector3.ZERO; var count=0
	for surface in mesh.mesh.get_surface_count():
		var vertices=mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			var at=mesh.to_global(vertex)
			if at.y>bounds.position.y+bounds.size.y*.82: back+=at; count+=1
	var facing=bounds.get_center()-back/maxi(1,count); facing.y=0
	if count>0 and facing.length()>.06: return facing.normalized()
	return Vector3(mesh.global_basis.z.x,0,mesh.global_basis.z.z).normalized()

func session(id: int) -> Dictionary:
	return c.public.get("furniture_sessions",{}).get(str(id),{})

func available(key: String,data: Dictionary) -> bool:
	if not furniture.has(key): return false
	if not furniture[key].bed: return true
	# Waking to a sound and group sleep own the mattress. Q is a
	# reversible nap, never an alternative way of passing the night.
	var event=data.get("five_day",{}).get("event","")
	if event in ["D3-06","D4-03","D4-04"]: return false
	if event in ["D1-05","D2-04","D3-05","D4-02"] and c.State.FiveDay.active(data):
		return not c.State.FiveDay.available(data,c.State.FiveDay.find_task(data,"rest"))
	return true

func hint(key: String) -> String:
	if not session(c.game.multiplayer.get_unique_id()).is_empty(): return "[ Q / 空格 ] 起身"
	if available(key,c.public): return "[ Q ] 躺下休息" if furniture[key].bed else "[ E ] 坐下"
	return ""

func input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo or not c.game.pointer.gameplay() or c.game.ui_block: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if not session(c.game.local_player.peer_id).is_empty():
		if code in [KEY_Q,KEY_SPACE]: c.request("furniture","leave",""); return true
		return code in [KEY_E,KEY_C]
	if code not in [KEY_E,KEY_Q]: return false
	var key=c.aim()
	if available(key,c.public) and code==(KEY_Q if furniture[key].bed else KEY_E): c.request("furniture","rest",key); return true
	return false

func transact(id: int,value: String,key: String):
	if not c.game.authority: return
	var p=c.game.players.get(id)
	if not is_instance_valid(p): return
	if value=="leave":
		var row=session(id)
		if row.is_empty(): return
		var at=Vector3(row.exit[0],row.exit[1],row.exit[2])
		if not c.residential_space.clear_position(c,at): c.send_message(id,"起身位置被挡住了，请同伴让开。"); return
		release(id); return
	if value!="rest" or not available(key,c.model.data) or p.downed or p.hidden or p.traversing or p.lift_riding or p.carrying_cargo() or c.life_view.sleeping: return
	if not c.Reach.accessible(p,c.targets[key],2.2): return
	if not session(id).is_empty(): return
	var item=furniture[key]
	for row in c.model.data.get("furniture_sessions",{}).values():
		if row.key==item.key: c.send_message(id,"这里已有同伴，请换一个位置。"); return
	var at=item.point
	key=item.key
	if not c.model.data.has("furniture_sessions"): c.model.data.furniture_sessions={}
	c.model.data.furniture_sessions[str(id)]={"key":key,"point":[at.x,at.y,at.z],"exit":[p.position.x,p.position.y,p.position.z],"started":float(c.model.data.total_time),"yaw":item.yaw,"bed":item.bed}
	p.velocity=Vector3.ZERO; publish()

func release(id: int,notify: bool=true):
	if not c.game.authority: return
	var row=c.model.data.get("furniture_sessions",{}).get(str(id),{})
	if row.is_empty(): return
	var p=c.game.players.get(id)
	if is_instance_valid(p):
		var at=Vector3(row.exit[0],row.exit[1],row.exit[2])
		at=c.residential_space.restore_position(c,at,c.Layout.spawn(c,id))
		p.position=at; p.target_pos=at; p.last_safe=at; p.velocity=Vector3.ZERO; restore(p)
	c.model.data.furniture_sessions.erase(str(id)); saved.erase(id)
	c.model.data.revision+=1; c.public=c.model.public_view()
	if notify: c.sync_state()

func tick():
	if not c.game.authority: return
	for key in c.model.data.get("furniture_sessions",{}).keys():
		var p=c.game.players.get(int(key))
		if not is_instance_valid(p) or p.downed or p.captured or c.life_view.sleeping: release(int(key))

func receive(p,previous: Dictionary,at: Vector3):
	var current=session(p.peer_id)
	if previous.is_empty()==current.is_empty(): return
	# The local client must also return to the host's floor position on exit.
	p.position=at; p.target_pos=at; p.last_safe=at; p.velocity=Vector3.ZERO
	if current.is_empty(): restore(p)

func publish():
	c.model.data.revision+=1; c.public=c.model.public_view(); c.sync_state()

func restore(p):
	if saved.has(p.peer_id):
		p.avatar.transform=saved[p.peer_id].avatar; saved.erase(p.peer_id)
	p.avatar.set_meta("sleep_pose",false); p.avatar.locomotion="idle"; p.collision_mask=9
	p.motion_guard.air_since=-1; p.campaign_pose_history.clear()
	if p.local: p.camera.position=Vector3(0,1.64,0); p.camera.rotation.z=0

func pose(p,delta: float=0.0) -> bool:
	var row=session(p.peer_id)
	if row.is_empty() or p.downed or c.life_view.sleeping:
		if saved.has(p.peer_id): restore(p)
		return false
	if not saved.has(p.peer_id): saved[p.peer_id]={"avatar":p.avatar.transform}
	var t=smoothstep(0,.85,float(c.public.total_time)-float(row.started))
	var at=Vector3(row.point[0],row.point[1],row.point[2]); var start=Vector3(row.exit[0],row.exit[1],row.exit[2])
	p.position=start.lerp(at,t); p.target_pos=p.position; p.velocity=Vector3.ZERO; p.collision_mask=0
	p.rotation.y=float(row.yaw); p.yaw=p.rotation.y; p.target_yaw=p.yaw
	p.avatar.moving=false; p.avatar.locomotion="sleep" if row.bed and t>.8 else "seated"
	p.avatar.set_meta("sleep_pose",bool(row.bed)); p.avatar.transform=saved[p.peer_id].avatar
	if row.bed:
		p.avatar.position+=Vector3(0,0,.80)*t; p.avatar.basis=Basis(Vector3.RIGHT,-PI*.5*t)*p.avatar.basis
	if p.local:
		p.camera.position=Vector3(0,lerpf(1.64,.22 if row.bed else 1.04,t),0)
		p.camera.rotation=Vector3(p.pitch-(.9*t if row.bed else 0),0,0); p.camera.cull_mask=1048571
		p.arm_motion.conceal(); p.lamp.visible=false; p.update_stamina(delta,false)
	return true
