extends RefCounted
## Host-owned seating and reclining, fitted to the retained furniture meshes.
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Rest=preload("res://scripts/campaign/rest_motion.gd")
var c
var map_id=0
var furniture={}
var saved={}

func reset(keep_layout: bool=false):
	for id in saved:
		var p=c.game.players.get(id) if c!=null else null
		if is_instance_valid(p): restore(p)
		else: saved[id].motion.return_chair()
	# A warmed Continue keeps the measured seats, never the old peer IDs.
	saved.clear()
	if not keep_layout:
		furniture.clear(); map_id=0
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
	var sofa=preload("res://scripts/campaign/drawing_room.gd")
	var home=c.map.get_node("Buildings/HouseA")
	var ground_y=home.to_global(Vector3.UP*sofa.FLOOR).y
	if building=="A02" and str(mesh.name)==sofa.CASE: return # Archive, not a chair.
	if building=="A02" and sofa.SEATS.has(str(mesh.name)):
		var places=sofa.SEATS[str(mesh.name)]
		for i in places.size():
			var row=places[i]
			var here=home.to_global(row[0])
			var hit=Vector3(row[1].x-.01,.69,row[1].z-.01)
			var cell=AABB(here-hit*.5+Vector3.UP*.107,hit)
			var front=Basis(Vector3.UP,row[2])*Vector3.FORWARD
			var place=here+front*(.064 if i!=3 else .19)
			# The seated motion puts the sole 18 cm below the root.
			# Both couches share the rug; the thicker foam compresses.
			place.y=ground_y+.181
			put(group,key+("_"+str(i+1) if i else ""),"沙发 · 坐下",cell,place,row[2],false,ground_y)
		return
	var at=bounds.get_center(); at.y=bounds.position.y+(.92 if bed else .18)
	var facing=seat_facing(mesh,bounds)
	# Player cameras and the avatar's standing front use local -Z.
	var yaw=atan2(facing.x,facing.z) if bed else atan2(-facing.x,-facing.z)
	var title="床 · 躺下休息" if bed else "沙发 · 坐下" if "sofa" in name_tag else "椅子 · 坐下"
	# Garden chair legs can start below the landscaped ground. Upstairs,
	# use the actual feet of the bed/chair rather than the ground floor.
	put(group,key,title,bounds,at,yaw,bed,maxf(ground_y,bounds.position.y))
	if bed:
		var room=int(name_tag.trim_prefix("bed_"))-1
		var house="HouseA" if building=="A02" else "HouseB"
		var alias=c.Layout.scoped(house,"bed" if room==0 else "bed_room_"+str(room))
		furniture[alias]=furniture[key]

func put(group: Node3D,key: String,title: String,bounds: AABB,at: Vector3,yaw: float,bed: bool,floor_y: float):
	var area=Area3D.new(); area.name=key; area.collision_layer=4; area.collision_mask=0; group.add_child(area)
	area.global_position=bounds.get_center(); area.set_meta("campaign_target",key); area.set_meta("title",title)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=bounds.size; area.add_child(shape)
	c.targets[key]=area
	furniture[key]={"point":at,"yaw":yaw,"bed":bed,"bounds":bounds,"key":key,"floor_y":floor_y}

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

func occupied(key: String,data: Dictionary) -> bool:
	# A mattress can also be addressed by its room alias. Compare the
	# registered place, not the name the ray happened to hit.
	for row in data.get("furniture_sessions",{}).values():
		if row.key==furniture[key].key: return true
	return false

func available(key: String,data: Dictionary) -> bool:
	if not furniture.has(key) or occupied(key,data): return false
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
		return code in [KEY_E,KEY_C,KEY_F,KEY_R,KEY_T,KEY_V,KEY_J]
	if code not in [KEY_E,KEY_Q]: return false
	var key=c.aim()
	if available(key,c.public) and code==(KEY_Q if furniture[key].bed else KEY_E): c.request("furniture","rest",key); return true
	return false

func transact(id: int,value: String,key: String):
	if not c.game.authority: return
	var p=c.game.players.get(id)
	if not is_instance_valid(p): return
	if value=="leave":
		release(id); return
	if value!="rest" or not furniture.has(key) or p.downed or p.hidden or p.traversing or p.lift_riding or p.carrying_cargo() or c.life_view.sleeping: return
	if not c.Reach.accessible(p,c.targets[key],2.2): return
	if not session(id).is_empty(): return
	if not available(key,c.model.data):
		# Two inputs might have crossed before either peer saw the owner.
		if occupied(key,c.model.data): c.send_message(id,"这里已有同伴，请换一个位置。")
		return
	var item=furniture[key]
	var at=item.point
	key=item.key
	if not c.model.data.has("furniture_sessions"): c.model.data.furniture_sessions={}
	c.model.data.furniture_sessions[str(id)]={"key":key,"point":[at.x,at.y,at.z],"exit":[p.position.x,p.position.y,p.position.z],"started":float(c.model.data.total_time),"yaw":item.yaw,"bed":item.bed}
	p.velocity=Vector3.ZERO; publish()

func saved_position(p,fallback: Vector3) -> Vector3:
	var row=c.model.data.get("furniture_sessions",{}).get(str(p.peer_id),{})
	return fallback if row.is_empty() else exit_position(p,row)

func exit_position(p,row: Dictionary) -> Vector3:
	# The animation starts at the exact press, sometimes in midair or already
	# on the cushion. Probe the walking floor, never the top of the upholstery.
	var start=Vector3(row.exit[0],row.exit[1],row.exit[2])
	var item=furniture[row.key]
	var origin=Vector3(start.x,item.floor_y,start.z)
	var outward=atan2(start.z-item.point.z,start.x-item.point.x)
	var space=p.get_world_3d().direct_space_state
	var body=p.motion_guard.motion_query(origin,null,true)
	body.collision_mask=11; body.exclude=[p.get_rid()]
	for radius in [0.,.2,.4,.65,.95,1.25,1.55]:
		for i in (1 if radius==0. else 16):
			var angle=outward+i*TAU/16
			# Allow one step down off the patio, but start below the sunken
			# garden table and never accept its adjacent chair as the ground.
			var at=Ground.floor_at(c,origin+Vector3(cos(angle),0,sin(angle))*radius,.16,p.motion_guard.STEP_HEIGHT)
			if not at.is_finite() or item.bounds.has_point(at) or not c.residential_space.contains(c,at): continue
			if radius>0. and not c.game.clear_line(origin+Vector3.UP*1.5,at+Vector3.UP*1.5): continue
			# The standing capsule ends 2 cm above its root. Keep the original
			# floor contact if possible and test the exact pose we will restore.
			if radius==0. and absf(start.y-at.y)<.03: at.y=maxf(start.y,at.y-.018)
			body.transform.origin=at+Vector3.UP*.88; body.motion=Vector3.ZERO
			if not space.intersect_shape(body,1).is_empty(): continue
			# An empty capsule alone can still be boxed in by chair legs.
			for direction in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
				body.motion=direction*.32
				var sweep=space.cast_motion(body)
				if sweep.size()!=2 or sweep[0]<.999 or not c.residential_space.supported(c,at+body.motion): continue
				return at
	return c.arrival_position(p.peer_id)

func release(id: int,notify: bool=true):
	if not c.game.authority: return
	var row=c.model.data.get("furniture_sessions",{}).get(str(id),{})
	if row.is_empty(): return
	var p=c.game.players.get(id)
	if is_instance_valid(p):
		var at=exit_position(p,row)
		p.position=at; p.target_pos=at; p.last_safe=at; p.velocity=Vector3.ZERO; restore(p)
	elif saved.has(id): saved[id].motion.return_chair()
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
		saved[p.peer_id].motion.release(p)
		p.avatar.transform=saved[p.peer_id].avatar; saved.erase(p.peer_id)
	p.avatar.set_meta("sleep_pose",false); p.avatar.locomotion="idle"; p.collision_mask=9
	p.step_supported=false; p.grounded=true; p.jump_buffer=0.
	p.motion_guard.air_since=-1; p.campaign_pose_history.clear()
	if p.local:
		p.camera.position=Vector3(0,1.64,0)
		p.camera.rotation=Vector3(p.pitch,angle_difference(p.rotation.y,p.yaw),0)

func pose(p,delta: float=0.0) -> bool:
	var row=session(p.peer_id)
	if row.is_empty() or p.downed or c.life_view.sleeping:
		if saved.has(p.peer_id): restore(p)
		return false
	var axis=float(row.yaw)
	var at=Vector3(row.point[0],row.point[1],row.point[2]); var start=Vector3(row.exit[0],row.exit[1],row.exit[2])
	if not saved.has(p.peer_id):
		var motion=Rest.new(start,p.avatar.global_basis.z,furniture[row.key])
		motion.pull_chair(c.map,row.key)
		saved[p.peer_id]={"avatar":p.avatar.transform,"motion":motion,"view":p.camera.global_transform if p.local else Transform3D.IDENTITY}
		p.yaw=axis
		if p.local: p.pitch=0.
	var age=float(c.public.total_time)-float(row.started)
	var state=saved[p.peer_id]
	# The authoritative capsule keeps its original trajectory. Only the
	# visible rig goes around the edge of the mattress or onto the pad.
	p.position=start.lerp(at,smoothstep(0,.85,age)); p.target_pos=p.position; p.velocity=Vector3.ZERO; p.collision_mask=0
	# Mouse deltas accumulate in an unwrapped yaw. Normalising a fast
	# sweep first would turn the head back across the signed yaw seam.
	var limit=.95 if row.bed else 1.66
	var head=clampf(p.yaw-axis,-limit,limit) if p.local else 0.
	p.face_yaw(axis)
	p.yaw=axis+head; p.target_yaw=axis
	state.motion.pose(p,age)
	if p.local:
		if row.bed: p.pitch=clampf(p.pitch,-.85,.24)
		p.camera.global_transform=state.motion.view(state.view,age,head,p.pitch)
		p.camera.cull_mask=1048571
		p.arm_motion.conceal(); p.lamp.visible=false; p.update_stamina(delta,false)
	return true
