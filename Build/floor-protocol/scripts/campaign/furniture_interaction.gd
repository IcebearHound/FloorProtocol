extends RefCounted
## Host-owned seating and reclining, fitted to the retained furniture meshes.
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Rest=preload("res://scripts/campaign/rest_motion.gd")
const Sleep=preload("res://scripts/campaign/five_day_sleep.gd")
const SETTLED=2.02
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
	if c!=null and c.model!=null:
		c.model.data.erase("furniture_sessions")
		Sleep.clear_pending(c.model.data)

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


func night_goal(data: Dictionary) -> String:
	var event=data.get("five_day",{}).get("event","")
	if event not in Sleep.NIGHTS: return ""
	var rules=c.State.FiveDay
	if not rules.active(data) or not rules.available(data,rules.find_task(data,"rest")): return ""
	return event

func assigned(id: int) -> String:
	var slot=c.Layout.assignment(c,id)
	return c.Layout.scoped(slot.house,"bed" if int(slot.room)==0 else "bed_room_"+str(int(slot.room)))

func lane(p,item: Dictionary) -> float:
	# Three beds for up to eight people. Fill the two pillow sides first,
	# then the middle. New arrivals never move someone already lying down.
	var across=Basis(Vector3.UP,item.yaw).x
	var side=across.dot(p.global_position-item.point)
	# Divide the actual width into thirds, staying on the pillow on
	# the wide bed and leaving a sleeve's clearance between elbows.
	var spacing=minf(.61,item.bounds.size.dot(across.abs())/3.)
	var outside=(-1. if side<0. else 1.)*spacing
	var taken=[]
	for row in c.model.data.get("furniture_sessions",{}).values():
		if row.key==item.key: taken.append(float(row.get("lane",0.)))
	for slot in [outside,-outside,0.]:
		if slot not in taken: return slot
	return INF

func enter(p,item: Dictionary,night: String="") -> bool:
	var shared=item.bed and item.key!="ward" and c.game.players.size()>1
	var offset=lane(p,item) if shared else 0.
	if not is_finite(offset): return false
	var at=item.point+Basis(Vector3.UP,item.yaw).x*offset
	var data=c.model.data
	var row={"key":item.key,"point":[at.x,at.y,at.z],"exit":[p.position.x,p.position.y,p.position.z],"started":float(data.total_time),"yaw":item.yaw,"bed":item.bed}
	if shared: row["lane"]=offset
	if not night.is_empty():
		row["night"]=night
		row["waiting"]=c.game.players.size()>1
	if not data.has("furniture_sessions"): data.furniture_sessions={}
	data.furniture_sessions[str(p.peer_id)]=row
	p.velocity=Vector3.ZERO
	return true

func in_bed(id: int,night: String) -> bool:
	var data=c.model.data
	var row=data.get("furniture_sessions",{}).get(str(id),{})
	var p=c.game.players.get(id)
	if row.get("night","")!=night or not row.get("bed",false) or not is_instance_valid(p): return false
	if p.downed or p.hidden or p.captured or p.traversing or p.lift_riding or p.revive_target!=0 or p.health<=0: return false
	if night!="ward" and furniture.get(assigned(id),{}).get("key","")!=row.key: return false
	# Solo hands off on the press, so the sleep shot plays the full entry.
	if not row.waiting and c.game.players.size()==1: return true
	var at=Vector3(row.point[0],row.point[1],row.point[2])
	return float(data.total_time)-float(row.started)>=SETTLED and p.position.distance_to(at)<.16

func hand_over(night: String) -> Dictionary:
	# Move ownership to the shared camera in one state packet. The scene
	# retains pillow lanes, never a new stand/sit animation or saved consent.
	var settled={}
	for id in c.game.players:
		var row=c.model.data.get("furniture_sessions",{}).get(str(id),{})
		if row.get("night","")!=night: continue
		if row.waiting: settled[str(id)]=float(row.get("lane",0.))
		if row.waiting or saved.has(id): release(id,false)
		else: c.model.data.furniture_sessions.erase(str(id))
	return settled

func waiting_count(view: Dictionary,night: String) -> int:
	var count=0
	var seats=view.get("furniture_sessions",{})
	for id in c.game.players:
		var row=seats.get(str(id),{})
		if row.get("bed",false) and row.get("night","")==night: count+=1
	return count

func sleep_status(id: int) -> String:
	var night=session(id).get("night","")
	if night.is_empty() or c.game.players.size()<2: return ""
	var absent=[]
	for peer in c.game.players:
		if session(peer).get("night","")!=night: absent.append(peer)
	if absent.is_empty(): return "全员已上床"
	if absent.size()>1: return "还差 %d 人上床"%absent.size()
	var who=str(c.game.roster.get(absent[0],{}).get("name","同伴")).strip_edges()
	if who.is_empty() or who.length()>8: return "还差 1 人上床"
	return "等"+who+"上床"

func reserve_hint() -> String:
	var rules=c.State.FiveDay
	if not rules.active(c.public): return ""
	var f=c.public.five_day
	if f.event not in ["D4-02","D4-04"] or rules.hall_night(f): return ""
	if not rules.available(c.public,rules.find_task(c.public,"cache")): return ""
	var gap=c.five_day.preparation.reserve.first_gap(c.public,c.game.multiplayer.get_unique_id())
	return "过夜前先核对一楼储备箱" if gap.is_empty() else "一楼储备箱 · "+gap

func bed_hint(key: String) -> String:
	if not furniture.has(key) or not furniture[key].bed: return ""
	var night=night_goal(c.public)
	if night.is_empty():
		var stock=reserve_hint()
		if not stock.is_empty() and available(key,c.public): return "[ E ] 小睡  ·  "+stock
		return stock
	var player=c.game.local_player
	var own=assigned(player.peer_id)
	if furniture.get(own,{}).get("key","")!=furniture[key].key: return "同伴的床 · 请回自己的卧室"
	if player.carrying_cargo(): return Sleep.HANDS_FULL
	var reason=""
	if night in ["D4-02","D4-04"]: reason=c.five_day.preparation.bedtime_blocker(c.public,player.peer_id)
	elif night=="D3-05":
		var latch=c.State.FiveDay.Work.waiting_latch(c.public.five_day)
		if not latch.is_empty(): reason="先"+c.State.FiveDay.Work.CLOSE[latch]+"，等锁扣弹回去。"
	# In co-op the first arrival can still lie down while others secure the house.
	if c.game.players.size()>1:
		var invite="[ E ] 上床  ·  %d/%d 已就位"%[waiting_count(c.public,night),c.game.players.size()]
		return invite if reason.is_empty() else invite+"  ·  "+reason
	if reason.is_empty(): return "[ E ] 上床休息"
	return "[ E ] 再试一次" if c.notice_time>0. and reason in c.notice.text else reason

func waiting(row: Dictionary) -> float:
	if not row.bed or c.game.players.size()<=1: return 0.
	# Lower already-raised phones as the last person lies back. A late
	# arrival needn't take out a phone just to immediately put it away.
	var last=0.
	for id in c.game.players:
		var place=session(id)
		if not place.get("bed",false) or place.get("night","")!=row.get("night",""): return 1.
		last=maxf(last,float(place.started))
	if last-float(row.started)<.8: return 0.
	return 1.-smoothstep(1.,SETTLED,float(c.public.total_time)-last)

func occupied(key: String,data: Dictionary) -> bool:
	# A mattress can also be addressed by its room alias. Compare the
	# registered place, not the name the ray happened to hit.
	var used=0
	for row in data.get("furniture_sessions",{}).values():
		if row.key==furniture[key].key: used+=1
	return used>=(3 if furniture[key].bed and c.game.players.size()>1 else 1)

func available(key: String,data: Dictionary) -> bool:
	if not furniture.has(key) or occupied(key,data): return false
	if not furniture[key].bed: return true
	# Waking to a sound and group sleep own the mattress. A free rest is a
	# reversible nap, never an alternative way of passing the night.
	var event=data.get("five_day",{}).get("event","")
	if c.State.FiveDay.hall_night(data.get("five_day",{})): return false
	if event in ["D3-06","D4-03","D4-04"]: return false
	if event in ["D1-05","D2-04","D3-05","D4-02"] and c.State.FiveDay.active(data):
		return not c.State.FiveDay.available(data,c.State.FiveDay.find_task(data,"rest"))
	return true

func hint(key: String) -> String:
	var row=session(c.game.multiplayer.get_unique_id())
	if not row.is_empty():
		var text="[ Esc / 空格 ] 起身"
		if not row.bed: return text
		var night=row.get("night","")
		if night.is_empty():
			text+="  ·  小睡不会过夜"
		elif c.game.players.size()>1:
			var count=waiting_count(c.public,night)
			var total=c.game.players.size()
			if count>=total: return text+"  ·  等大家躺好"
			text+="  ·  %d/%d 已上床"%[count,total]
		var phone=handset()
		if is_instance_valid(phone): text+="   [ F ] "+("再来一局" if phone.missed else "叠一层")+"   [ Tab ] 手机"
		return text
	var invitation=bed_hint(key)
	if not invitation.is_empty(): return invitation
	if available(key,c.public): return "[ E ] 小睡  ·  不会过夜" if furniture[key].bed else "[ E ] 坐下"
	return ""

func handset():
	var local=c.game.local_player
	if not is_instance_valid(local) or not saved.has(local.peer_id): return null
	return saved[local.peer_id].motion.phone

func input(event: InputEvent) -> bool:
	if not (event is InputEventKey or event is InputEventMouseButton) or not event.pressed or c.game.ui_block or not c.game.pointer.gameplay(): return false
	if event is InputEventMouseButton:
		if event.button_index!=MOUSE_BUTTON_LEFT or not is_instance_valid(handset()): return false
		handset().tap()
		return true
	if event.echo: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	var row=session(c.game.local_player.peer_id)
	if not row.is_empty():
		if code==KEY_F and is_instance_valid(handset()): handset().tap(); return true
		if code in [KEY_ESCAPE,KEY_SPACE] or code==KEY_E and row.get("night","")=="ward": c.request("furniture","leave",""); return true
		return code in [KEY_E,KEY_C,KEY_F,KEY_R,KEY_T,KEY_V,KEY_J]
	if code!=KEY_E: return false
	var key=c.aim()
	if furniture.has(key) and furniture[key].bed and not night_goal(c.public).is_empty():
		c.request("furniture","rest",key); return true
	if available(key,c.public): c.request("furniture","rest",key); return true
	return false

func transact(id: int,value: String,key: String):
	if not c.game.authority: return
	var p=c.game.players.get(id)
	if not is_instance_valid(p): return
	if value=="leave":
		release(id); return
	if value!="rest" or not furniture.has(key) or p.downed or p.hidden or p.captured or p.traversing or p.lift_riding or p.health<=0 or c.life_view.sleeping: return
	if p.revive_target!=0 or p.carrying_cargo():
		if furniture[key].bed: c.send_message(id,"先完成救助，再上床。" if p.revive_target!=0 else Sleep.HANDS_FULL)
		return
	if not c.Reach.accessible(p,c.targets[key],2.2):
		if furniture[key].bed: c.send_message(id,"走近床边，避开遮挡再试。")
		return
	if not c.model.data.get("furniture_sessions",{}).get(str(id),{}).is_empty(): return
	var night=night_goal(c.model.data) if furniture[key].bed else ""
	if not night.is_empty():
		var own=assigned(id)
		if furniture.get(own,{}).get("key","")!=furniture[key].key:
			c.send_message(id,"这是同伴的床，请回自己分配的卧室。"); return
		c.five_day.transact(id,"five_act",night+"/rest","bed")
		return
	if not available(key,c.model.data):
		# Two inputs might have crossed before either peer saw the owner.
		if occupied(key,c.model.data): c.send_message(id,"这里已有同伴，请换一个位置。")
		return
	enter(p,furniture[key]); publish()

func saved_position(p,fallback: Vector3) -> Vector3:
	var row=c.model.data.get("furniture_sessions",{}).get(str(p.peer_id),{})
	return fallback if row.is_empty() else exit_position(p,row)

func exit_position(p,row: Dictionary) -> Vector3:
	# The animation starts at the exact press, sometimes in midair or already
	# on the cushion. Probe the walking floor, never the top of the upholstery.
	var start=Vector3(row.exit[0],row.exit[1],row.exit[2])
	if row.get("night","")=="ward": return start
	var item=furniture[row.key]
	var origin=Vector3(start.x,item.floor_y,start.z)
	var outward=atan2(start.z-item.point.z,start.x-item.point.x)
	var body=c.residential_space.standing_probe(p)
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
			if c.residential_space.can_walk_away(c,body,at): return at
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
	if row.get("night","")=="ward": c.safe07.ready.erase(id)
	c.model.data.furniture_sessions.erase(str(id)); saved.erase(id)
	c.model.data.revision+=1; c.public=c.model.public_view()
	if notify: c.sync_state()

func tick():
	if not c.game.authority: return
	for key in c.model.data.get("furniture_sessions",{}).keys():
		var p=c.game.players.get(int(key))
		var row=c.model.data.furniture_sessions[key]
		var night=row.get("night","")
		var cancelled=not is_instance_valid(p) or p.downed or p.health<=0 or p.captured or p.hidden or p.traversing or p.lift_riding or p.revive_target!=0 or c.life_view.sleeping
		if not cancelled and not night.is_empty() and night!="ward":
			cancelled=night!=night_goal(c.model.data) or furniture.get(assigned(int(key)),{}).get("key","")!=row.key
		if not cancelled and night.is_empty() and row.bed and not night_goal(c.model.data).is_empty():
			# A daytime nap must not be counted as consent to end the day.
			cancelled=true
		if cancelled: release(int(key))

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
		p.camera.cull_mask=1048571
		p.camera.position=Vector3(0,1.64,0)
		p.camera.rotation=Vector3(p.pitch,angle_difference(p.rotation.y,p.yaw),0)

func pose(p,delta: float=0.0) -> bool:
	var row=session(p.peer_id)
	if row.is_empty() or p.downed or c.life_view.sleeping:
		if saved.has(p.peer_id): restore(p)
		return false
	var axis=float(row.yaw)
	var facing=axis+PI if row.bed else axis
	var at=Vector3(row.point[0],row.point[1],row.point[2]); var start=Vector3(row.exit[0],row.exit[1],row.exit[2])
	if not saved.has(p.peer_id):
		var item={"key":"ward","point":at,"bed":true,"yaw":0.} if row.get("night","")=="ward" else furniture[row.key]
		var motion=Rest.new(start,p.avatar.global_basis.z,item,float(row.get("lane",INF)))
		motion.pull_chair(c.map,row.key)
		saved[p.peer_id]={"avatar":p.avatar.transform,"motion":motion,"view":p.camera.global_transform if p.local else Transform3D.IDENTITY}
		p.yaw=facing
		if p.local: p.pitch=0.
	var age=float(c.public.total_time)-float(row.started)
	var state=saved[p.peer_id]
	# The authoritative capsule keeps its original trajectory. Only the
	# visible rig goes around the edge of the mattress or onto the pad.
	p.position=start.lerp(at,smoothstep(0,.85,age)); p.target_pos=p.position; p.velocity=Vector3.ZERO; p.collision_mask=0
	# Mouse deltas accumulate in an unwrapped yaw. Normalising a fast
	# sweep first would turn the head back across the signed yaw seam.
	var limit=.95 if row.bed else 1.66
	var head=clampf(p.yaw-facing,-limit,limit) if p.local else 0.
	p.face_yaw(facing)
	p.yaw=facing+head; p.target_yaw=facing
	var hold=waiting(row)
	# If somebody changes their mind during the last second, lift the
	# phone back into view instead of snapping both arms to the face.
	if hold>state.get("hold",hold):
		hold=minf(hold,state.hold+maxf(0.,age-state.motion.age)*1.5)
	state["hold"]=hold
	state.motion.pose(p,age,hold)
	if p.local:
		if row.bed: p.pitch=clampf(p.pitch,-.85,.24)
		p.camera.global_transform=state.motion.view(state.view,age,head,p.pitch,state.motion.reading)
		p.camera.cull_mask=1048575 if state.motion.reading>.65 else 1048571
		p.arm_motion.conceal(); p.lamp.visible=false; p.update_stamina(delta,false)
	return true
