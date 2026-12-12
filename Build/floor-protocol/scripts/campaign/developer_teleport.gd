extends RefCounted
## Local debug travel resolves live scene anchors; never advances story state.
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
func destinations(c) -> Array:
	var rows=[]; var root=scene(c)
	if not is_instance_valid(root): return rows
	var spawn=root.get_node_or_null("Spawn") if c.active else null
	var home=c.Layout.spawn(c,c.game.local_player.peer_id) if c.active and c.Layout.active(c) else spawn.global_position if spawn else c.game.world.layout.SPAWN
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

func task_point(c) -> Vector3:
	if c.active:
		var key=c.handbook.destination()
		return target_point(c.targets[key]) if c.targets.has(key) else Vector3.INF
	var tasks=c.game.guidance.catalogue()
	var key=c.game.guidance.selected
	if key.is_empty() and not tasks.is_empty(): key=tasks[0].key
	return target_point(c.game.world.targets[key]) if c.game.world.targets.has(key) else Vector3.INF
func pin_point(c) -> Vector3:
	if not c.active or not c.Layout.active(c): return Vector3.INF
	var id=c.game.multiplayer.get_unique_id(); var pin=c.map_pins.get(str(id),c.map_pins.get(id,{}))
	return c.map.to_global(Vector3(pin.x,.15,pin.z)) if not pin.is_empty() else Vector3.INF
func can_return(c) -> bool:
	return is_instance_valid(scene(c)) and previous.get("scene",0)==scene(c).get_instance_id()
func busy(c) -> bool:
	var p=c.game.local_player
	if not is_instance_valid(p): return true
	if p.hidden or p.traversing or p.lift_riding or p.downed or p.captured or p.death_until>float(c.game.state.get("elapsed",0)): return true
	if c.active:
		if c.life_view.sleeping: return true
		var vault=c.public.get("vaults",{}).get(str(p.peer_id),{})
		if not vault.is_empty() and float(c.public.get("total_time",0))-float(vault.get("start",0))<1.25: return true
	return false
func landing(c,at: Vector3) -> Vector3:
	if not at.is_finite(): return Vector3.INF
	var p=c.game.local_player; var space=p.get_world_3d().direct_space_state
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
	if busy(c): status="请先结束躺床、攀爬、乘梯或躲藏，再传送。"; return false
	var at=Vector3.INF; var title=""; var yaw=c.game.local_player.yaw
	match key:
		"task": at=task_point(c); title="当前任务目标"
		"pin": at=pin_point(c); title="地图标点"
		"back":
			if can_return(c): at=previous.at; yaw=previous.yaw; title="上次位置"
		_:
			for row in destinations(c):
				if row.key==key: at=row.at; title=row.title; break
	if not at.is_finite(): status="目标尚未设置，或不在当前场景。"; return false
	var safe=landing(c,at)
	if not safe.is_finite(): status="目标附近没有可站立的空位，请换一个地点。"; return false
	var p=c.game.local_player
	previous={"scene":scene(c).get_instance_id(),"at":p.global_position,"yaw":p.yaw}
	c.close_panel(); c.actions.finish()
	p.global_position=safe; p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO
	p.yaw=yaw; p.target_yaw=yaw; p.position_revision+=1
	p.campaign_pose_history.clear(); p.motion_guard.air_since=-1; p.motion_guard.takeoff_y=p.position.y; p.motion_guard.peak_y=p.position.y
	p.grounded=true; p.step_supported=false; p.step_floor_normal=Vector3.UP
	p.task_target=""; p.task_hold=false; p.hold_key=""; p.hold_progress=0; p.bob=0; p.foot_clock=0
	p.reset_physics_interpolation()
	status="已传送至 "+title
	if c.active: c.message(status)
	else: c.game.hud.notify(status,3)
	return true
func reset():
	previous={}; selected="spawn"; status="选择地点后传送；自动寻找附近可站立的位置。"
