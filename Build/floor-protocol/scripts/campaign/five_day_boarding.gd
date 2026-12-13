extends RefCounted
const Space=preload("res://scripts/campaign/campaign_space.gd")
const HOUSE_ROUTE_EVENTS=["D4-02","D4-04","D5-01","D5-02","D5-03","D5-04"]
## Each exterior pane is boarded at its own physical work point. Shower glass
## and interior routes are deliberately excluded from exterior protection.
const WINDOWS={
	"west_front":["Glass",Vector3(0,0,-1),Vector3(-16.6,3.85,-20.6),"西卧室北窗"],
	"south":["Glass_001",Vector3(0,0,1),Vector3(-9.85,3.85,-29.55),"南卧室外窗"],
	"west":["Glass_003",Vector3(1,0,0),Vector3(-17.65,3.85,-25.3),"西卧室西窗"],
	"east":["Glass_005",Vector3(-1,0,0),Vector3(-6.25,.57,-23.4),"客厅东侧落地窗"],
	"north":["Glass_006",Vector3(0,0,-1),Vector3(-9.55,.57,-17.85),"客厅北侧落地窗"],
	"entry_side":["Glass_007",Vector3(1,0,0),Vector3(-10.9,.57,-17.8),"玄关侧玻璃"],
	"north_room":["Glass_008",Vector3(0,0,-1),Vector3(-8.45,3.85,-17.85),"北卧室外窗"]
}
const TASKS=["west_front","south","west","east","north","entry_side","north_room","bath","latch","release"]
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null
	set(value): _world=weakref(value)
var c
var props: Node3D
var boards={}
var labels={}
var garage_bounds=AABB()

func setup(world):
	w=world; c=w.c; props=Node3D.new(); props.name="FourthDayBoarding"; w.root.add_child(props)
	var garage_floor=c.map.get_node("Buildings/A02/ConcreteBare") as MeshInstance3D
	garage_bounds=garage_floor.global_transform*garage_floor.mesh.get_aabb()
	garage_bounds.position.y-=.2; garage_bounds.size.y+=2.7
	for key in WINDOWS:
		var row=WINDOWS[key]; var pane=c.map.get_node("Buildings/A02/"+row[0])
		var bounds=c.map.global_transform.affine_inverse()*pane.global_transform*pane.mesh.get_aabb()
		var approach=Space.point(c,"A02",row[2])
		if key=="east" and Space.active(c): approach.z+=.35
		# On the west side the nearest island belongs to the bed. Stand
		# in the aisle where the camera can actually reach the pane.
		if key=="west" and c.map.get_meta("layout_revision","")=="huaiyin-v6": approach.x+=.92
		build(key,bounds,row[1],approach,row[3])
	var window=c.door_pivot("bath_window")
	var bounds=AABB()
	for mesh in window.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh: continue
		var box=c.map.global_transform.affine_inverse()*mesh.global_transform*mesh.mesh.get_aabb(); bounds=box if bounds.size==Vector3.ZERO else bounds.merge(box)
	build("bath",bounds,Vector3.LEFT,Space.point(c,"A02",Vector3(-6.3,3.85,-23.35)),"二楼卫生间外窗")
	# Original metre-scale lock hardware models are indexed in FiveDayAssets.
	w.anchor("five_board_latch","玻璃旁锁扣 · 防护加固",Space.point(c,"A02",Vector3(-9.25,1.4,-30.95)),Space.point(c,"A02",Vector3(-9.2,.57,-29.9)),"inner_door_latch")
	c.targets.five_board_latch.set_meta("door_proxy","garden_door_left")
	w.anchor("five_board_release","外部紧急释放锁罩 · 更换加固",Space.point(c,"A02",Vector3(-18.35,1.15,-18.93)),Space.point(c,"A02",Vector3(-18.2,.15,-17.9)),"garage_lock_cover")

func build(key: String,bounds: AABB,inward: Vector3,approach: Vector3,title: String):
	var group=Node3D.new(); props.add_child(group); boards[key]=group
	var at=bounds.get_center()+inward*.14
	at.y=approach.y+1.25
	w.anchor("five_board_"+key,title+" · 封板",at,approach)
	if key=="bath": c.targets["five_board_"+key].set_meta("door_proxy","bath_window")
	# Two strips of inspection tape adhere to the inside of the glass.
	# The actual work prompt belongs to the reticle, not every window.
	var tag=Node3D.new()
	tag.rotation.y=atan2(inward.x,inward.z)
	props.add_child(tag); labels[key]=tag
	tag.position=bounds.get_center()+inward*.014
	tag.hide()
	for side in [-1,1]:
		var tape=MeshInstance3D.new()
		var patch=BoxMesh.new()
		patch.size=Vector3(.31,.049,.003)
		var paper=StandardMaterial3D.new()
		paper.albedo_color=Color("e3a451") if side<0 else Color("ffcd77")
		paper.roughness=.92
		paper.emission_enabled=true; paper.emission=Color("ffb043"); paper.emission_energy_multiplier=.21
		patch.material=paper; tape.mesh=patch
		tag.add_child(tape)
		tape.position=Vector3(.008*side,.01*side,.003*side)
		tape.rotation.z=side*.79+.048
	var library=preload("res://scripts/asset_library.gd").new()
	var length=bounds.size.z if absf(inward.x)>.5 else bounds.size.x
	var columns=maxi(1,ceili(length/1.35)); var rows=ceili(bounds.size.y/.32)
	for column in columns:
		for row in rows:
			var holder=Node3D.new(); group.add_child(holder)
			var center=bounds.get_center()+inward*.09
			center.y=bounds.position.y+.15+row*.32
			if absf(inward.x)>.5: center.z=bounds.position.z+(column+.5)*length/columns; holder.rotation.y=PI/2
			else: center.x=bounds.position.x+(column+.5)*length/columns
			holder.position=center
			var plank=w.Assets.instantiate("window_board"); holder.add_child(plank); var b=library.bounds(plank)
			var size=Vector3(length/columns+.035,.285,.07)
			plank.scale=size/b.size; plank.position=-b.get_center()*plank.scale
			var body=StaticBody3D.new(); holder.add_child(body); body.collision_layer=0
			var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=size; body.add_child(shape)
	# Short boards join onto real timber battens fixed across the frame;
	# central seams must not float unsupported in the glass opening.
	for column in columns+1:
		var holder=Node3D.new(); group.add_child(holder)
		holder.position=bounds.get_center()+inward*.16
		if absf(inward.x)>.5: holder.position.z=bounds.position.z+column*length/columns; holder.rotation.y=PI/2
		else: holder.position.x=bounds.position.x+column*length/columns
		var plank=w.Assets.instantiate("window_board"); holder.add_child(plank); var b=library.bounds(plank)
		plank.scale=Vector3(bounds.size.y+.12,.11,.07)/b.size; plank.position=-b.get_center()*plank.scale; plank.rotation.z=PI/2
		var body=StaticBody3D.new(); holder.add_child(body); body.collision_layer=0
		var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(.11,bounds.size.y+.12,.07); body.add_child(shape)

func restore(): props=null; boards={}; labels={}

func grant():
	var s=c.model.data.five_day.world.preparation
	if not s.has("boarding"):
		s["boarding"]={}; s["board_kits"]=TASKS.size()
		c.model.record_activity("社区防护材料","随设备领取十组封窗木条与锁扣维修材料，每处一组。",0)

func guard(task: String) -> String:
	var s=c.model.data.five_day.world.preparation
	if task.begins_with("board_"):
		if int(s.get("board_kits",0))<=0: return "请先到驿站领取本次封窗与锁扣材料。"
		if task=="board_bath" and (c.model.flag("bath_window_open") or absf(c.door_pivot("bath_window").rotation.y)>.03): return "先按 E 合上卫生间外窗，再固定封板。"
		if task=="board_latch" and w.reinforcement.opening("back")>.025: return "先关闭后门，让玻璃旁锁扣与门框对齐。"
	if task in ["windows","cache","rest"]:
		for key in TASKS:
			if not s.get("boarding",{}).get(key,false): return "还有外窗或锁扣未加固，请按清单逐处施工。"
	return ""

func effect(task: String):
	if not task.begins_with("board_"): return
	var key=task.trim_prefix("board_"); var s=c.model.data.five_day.world.preparation
	if key not in TASKS or s.get("boarding",{}).get(key,false): return
	s.boarding[key]=true; s.board_kits-=1

func door_intercept(id: int,key: String) -> bool:
	if key=="bath_window" and c.model.data.five_day.world.get("preparation",{}).get("boarding",{}).get("bath",false): c.send_message(id,"外窗已封板固定；机器狗从已演练的车库通道出入。"); return true
	return false

func navigation_goal(key: String,start: Vector3,destination: Vector3) -> Vector3:
	if key=="garage_front" and c.public.five_day.event in HOUSE_ROUTE_EVENTS and (c.Layout.contains_home(c,start) or garage_bounds.has_point(start)): return w.approach("garage_shutter")
	if garage_to_home(start,destination) and not c.public.flags.get("hall_door_open",false): return hallway_entry()
	if home_to_garage(start,destination) and not c.public.flags.get("hall_door_open",false): return w.approach("garage_inner")
	if key!="five_board_bath" or c.public.five_day.event!="D4-02" or c.public.flags.get("interior_Door_005_open",false): return destination
	var home=c.map.get_node("Buildings/HouseA")
	if home.get_meta("upper_bathroom_bounds").has_point(home.to_local(start)): return destination
	var door=c.door_pivot("interior_Door_005")
	if not door.has_meta("passage_link"): return destination
	var link=preload("res://scripts/campaign/huaiyin_doors.gd").passage_link(door)
	if link==null: return destination
	return link.to_global(link.start_position)

func hallway_entry() -> Vector3:
	return w.approach("garage_inner")+Vector3(-1.9,-.42,0)

func garage_to_home(start: Vector3,destination: Vector3) -> bool:
	return c.public.five_day.event in HOUSE_ROUTE_EVENTS and garage_bounds.has_point(start) and c.Layout.contains_home(c,destination) and not garage_bounds.has_point(destination)

func home_to_garage(start: Vector3,destination: Vector3) -> bool:
	return c.public.five_day.event in HOUSE_ROUTE_EVENTS and c.Layout.contains_home(c,start) and not garage_bounds.has_point(start) and garage_bounds.has_point(destination)

func route_waypoints(key: String,start: Vector3) -> Array:
	if c.public.five_day.event not in HOUSE_ROUTE_EVENTS: return []
	var entry=w.approach("home_door")
	var outside=key in ["five_board_release","camera_yard","diner_service","shop","parcel_desk"]
	var target=c.targets.get(key)
	var goal=target.get_parent().to_global(target.get_meta("approach",target.position)) if is_instance_valid(target) else start
	if not outside and garage_to_home(start,goal):
		if not c.public.flags.get("hall_door_open",false): return [hallway_entry()]
		return ([hallway_entry()] if start.distance_to(hallway_entry())>.3 else [])+[w.approach("garage_inner")]
	if not outside and home_to_garage(start,goal):
		if not c.public.flags.get("hall_door_open",false): return [w.approach("garage_inner")]
		return ([w.approach("garage_inner")] if start.distance_to(w.approach("garage_inner"))>.3 else [])+[hallway_entry()]
	if not outside and key not in ["home_door","visitor"] and (c.Layout.contains_home(c,goal) or garage_bounds.has_point(goal)) and not c.Layout.contains_home(c,start) and not garage_bounds.has_point(start):
		if absf(start.y-entry.y)>1 or start.z<entry.z-.65: return []
		var inbound=[]
		if absf(start.x-entry.x)>.35: inbound.append(entry+Vector3(0,0,1.6))
		if start.z>entry.z+.3:
			# Approach the front opening on its centre line. A diagonal from
			# beside the north window can run into the open, outward-swinging leaf.
			inbound.append(entry)
		inbound.append(entry+Vector3(0,0,-1.3))
		return inbound
	# Include nearby doorway poses whose broad home bounds already overlap
	# the threshold, even though the player has not yet passed the open leaf.
	if not outside and c.Layout.contains_home(c,goal) and key not in ["home_door","visitor"] and absf(start.y-entry.y)<1 and start.z>=entry.z-.65:
		if start.z<entry.z+.3 and absf(start.x-entry.x)>.35:
			# Already beside the open leaf indoors: move around its free end
			# before crossing the hinge line, rather than heading through it.
			return [Vector3(start.x,entry.y,entry.z-1.3),entry+Vector3(0,0,-1.3)]
		var inbound=[]
		if absf(start.x-entry.x)>.35: inbound.append(entry+Vector3(0,0,1.6))
		if start.z>entry.z+.3:
			inbound.append(entry)
		return inbound+[entry+Vector3(0,0,-1.3)]
	if not outside: return []
	# The open front leaf remains solid. Cross its centre line before
	# turning west to the exterior garage release cover.
	if absf(start.y-entry.y)>1 or start.z>=entry.z+1.1: return []
	if not c.Layout.contains_home(c,start) and not garage_bounds.has_point(start) and start.distance_to(entry)>3: return []
	var stops=[]
	if start.z>=entry.z-.65 and start.z<entry.z+.3 and absf(start.x-entry.x)>.35:
		stops.append(Vector3(start.x,entry.y,entry.z-1.3))
	if absf(start.x-entry.x)>.35: stops.append(entry+Vector3(0,0,-1.3))
	if start.z<entry.z-.25 or not stops.is_empty(): stops.append(entry)
	stops.append(entry+Vector3(0,0,1.6))
	# Leave the raised porch before re-planning to an exterior work point;
	# otherwise the closest baked polygon can send the route back indoors.
	stops.append(entry+Vector3(0,-.42,3.0))
	return stops

func visuals():
	if not is_instance_valid(props): return
	var f=c.public.five_day; var s=f.world.get("preparation",{}); var progress=s.get("boarding",{})
	var target_layer=4 if f.event=="D4-02" and s.has("boarding") else 0
	for key in TASKS:
		var target=c.targets.get("five_board_"+key)
		var layer=0 if progress.get(key,false) else target_layer
		if is_instance_valid(target) and target.collision_layer!=layer: target.collision_layer=layer
	for key in boards:
		var complete=progress.get(key,false); var hold=float(f.holds.get("board_"+key,{}).get("progress",0))/w.Rules.boarding_seconds(f)
		var count=boards[key].get_child_count(); var visible_count=count if complete else floori(count*hold)
		var layer=1 if complete else 0
		for i in count:
			var plank=boards[key].get_child(i); plank.visible=i<visible_count
			for child in plank.get_children():
				if child is StaticBody3D and child.collision_layer!=layer: child.collision_layer=layer
		labels[key].visible=target_layer!=0 and not complete and hold<=0.
