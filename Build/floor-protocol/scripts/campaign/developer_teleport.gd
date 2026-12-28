extends RefCounted
## The client supplies a selection, never a world coordinate. Resolve the
## destination, previous position and capsule clearance for that player.
var previous={}
var selected="spawn"
var status="选择地点后传送；自动寻找附近可站立的位置。"
const BUILDINGS={"HouseA":"共用住所","SecurityBooth":"保安亭 · 侧门外","ParcelStation":"快递站","SixTwelve":"便利店","Hospital":"医院","NPCResidence":"居民公寓","UtilityRoom":"设备房","Diner":"餐厅","Laundry":"洗衣店","GasStation":"加油站","AbandonedHouse":"旧屋"}
const TARGETS={"records":"保安亭 · 门卫身前","parcel_desk":"快递站 · 收件台","shop":"便利店 · 收银台","hospital_reception":"医院 · 接诊处","hospital_pharmacy":"医院 · 药房","gas_service":"加油站 · 值班台","pet_keeper":"宠物寄养点","transport":"公交集合点","civic_park":"公园 · 园艺管理员"}

func scene(c) -> Node3D: return c.map if c.active else c.game.world
func target_point(target) -> Vector3:
	if target is Dictionary:
		var area=target.get("area")
		return area.global_position-Vector3.UP if is_instance_valid(area) else target.get("position",Vector3.INF)-Vector3.UP
	return target.get_parent().to_global(target.get_meta("approach")) if target.has_meta("approach") else target.global_position-Vector3.UP
func destinations(c,id: int=0) -> Array:
	var rows=[]; var root=scene(c)
	if not is_instance_valid(root): return rows
	var spawn=root.get_node_or_null("Spawn") if c.active else null
	if not id: id=c.game.local_player.peer_id
	var home=c.Layout.spawn(c,id) if c.active and c.Layout.active(c) else spawn.global_position if spawn else c.game.world.layout.SPAWN
	rows.append({"key":"spawn","title":"回到住所" if c.active and c.Layout.active(c) else "当前场景出生点","at":home})
	if c.active and c.Layout.active(c):
		for key in BUILDINGS:
			var entry=root.get_node_or_null("Buildings/"+key+"/EntryOutside")
			if entry: rows.append({"key":"building:"+key,"title":BUILDINGS[key],"at":entry.global_position})
		for key in TARGETS:
			if c.targets.has(key): rows.append({"key":"target:"+key,"title":TARGETS[key],"at":target_point(c.targets[key])})
		var entrances=root.get_node_or_null("Entrances")
		if entrances:
			for entry in entrances.get_children():
				for level in ["surface_position","tunnel_position"]:
					if entry.has_meta(level): rows.append({"key":str(entry.name)+":"+level,"title":"地下通道 "+str(entry.name)+(" · 地面入口" if level=="surface_position" else " · 地下落点"),"at":root.to_global(entry.get_meta(level))})
	else:
		var targets=c.targets if c.active else c.game.world.targets
		var keys=targets.keys(); keys.sort()
		for key in keys:
			var target=targets[key]
			if target is Dictionary or is_instance_valid(target): rows.append({"key":"target:"+str(key),"title":str(target.get("title",key) if target is Dictionary else target.get_meta("title",key)),"at":target_point(target)})
	return rows

func task_key(c) -> String:
	if c.active: return c.handbook.destination()
	var tasks=c.game.guidance.catalogue()
	var key=c.game.guidance.selected
	if key.is_empty() and not tasks.is_empty(): key=tasks[0].key
	return key
func task_point(c) -> Vector3:
	var key=task_key(c)
	var targets=c.targets if c.active else c.game.world.targets
	return target_point(targets[key]) if targets.has(key) else Vector3.INF
func pin_point(c,id: int=0) -> Vector3:
	if not c.active or not c.Layout.active(c): return Vector3.INF
	if not id: id=c.game.local_player.peer_id
	var pin=c.map_pins.get(str(id),c.map_pins.get(id,{}))
	return c.map.to_global(Vector3(pin.x,.15,pin.z)) if not pin.is_empty() else Vector3.INF
func remember(c,p):
	var point={"scene":scene(c).get_instance_id(),"at":p.global_position,"yaw":p.yaw}
	if p.local: previous=point
	else: p.set_meta("debug_return",point)
func can_return(c) -> bool:
	return is_instance_valid(scene(c)) and previous.get("scene",0)==scene(c).get_instance_id()
func busy(c,p) -> bool:
	if not is_instance_valid(p): return true
	if p.hidden or p.traversing or p.lift_riding or p.downed or p.captured or p.death_until>float(c.game.state.get("elapsed",0)): return true
	if c.active and (c.life_view.sleeping or c.rides.riders.has(p.peer_id) or c.fence_vault.sessions.has(p.peer_id) or not c.furniture.session(p.peer_id).is_empty()): return true
	return false
func landing(c,at: Vector3,p=null) -> Vector3:
	if not at.is_finite(): return Vector3.INF
	if p==null: p=c.game.local_player
	var space=p.get_world_3d().direct_space_state
	for radius in [0.0,.45,.9,1.4,2.0]:
		for i in (1 if radius==0 else 12):
			var candidate=at+Vector3(cos(i*TAU/12),0,sin(i*TAU/12))*radius
			var ray=PhysicsRayQueryParameters3D.create(candidate+Vector3.UP*.8,candidate-Vector3.UP*2.0,9)
			var floor=space.intersect_ray(ray)
			if floor.is_empty() or floor.normal.y<.65: continue
			candidate=floor.position+Vector3.UP*.025
			if c.active and not c.residential_space.contains(c,candidate): continue
			var query=c.residential_space.query(candidate); query.collision_mask=11; query.exclude=[p.get_rid()]
			if space.intersect_shape(query,1).is_empty(): return candidate
	return Vector3.INF
func travel(c,key: String) -> bool:
	if not c.developer_tools.available(): return false
	return c.developer_tools.submit("travel",key,0,task_key(c) if key=="task" else "")
func resolve(c,p,key: String,task: String) -> Dictionary:
	if busy(c,p): return {"error":"请先结束当前动作再传送。"}
	var at=Vector3.INF; var title=""; var yaw=p.yaw
	match key:
		"task":
			var targets=c.targets if c.active else c.game.world.targets
			if targets.has(task): at=target_point(targets[task]); title="当前任务目标"
		"pin": at=pin_point(c,p.peer_id); title="地图标点"
		"back":
			var point=previous if p.local else p.get_meta("debug_return",{})
			if point.get("scene",0)==scene(c).get_instance_id(): at=point.at; yaw=point.yaw; title="上次位置"
		_:
			for row in destinations(c,p.peer_id):
				if row.key==key: at=row.at; title=row.title; break
	if not at.is_finite(): return {"error":"目标尚未设置，或不在当前场景。"}
	var safe=landing(c,at,p)
	if not safe.is_finite(): return {"error":"目标附近没有可站立的空位，请换一个地点。"}
	return {"at":safe,"title":title,"yaw":yaw}
func place(p,safe: Vector3,yaw: float):
	p.global_position=safe; p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
	p.yaw=yaw; p.target_yaw=yaw; p.trail_accepted_at=-1.; p.trail_rejected_at=-1.
	p.campaign_pose_history.clear(); p.motion_guard.air_since=-1; p.motion_guard.takeoff_y=p.position.y; p.motion_guard.peak_y=p.position.y
	p.grounded=true; p.step_supported=false; p.step_floor_normal=Vector3.UP
	p.task_target=""; p.task_hold=false; p.hold_key=""; p.hold_progress=0; p.bob=0; p.foot_clock=0
	p.reset_physics_interpolation()
func reset():
	previous={}; selected="spawn"; status="选择地点后传送；自动寻找附近可站立的位置。"
