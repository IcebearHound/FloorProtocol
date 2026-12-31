extends RefCounted
const Flow=preload("res://scripts/campaign/five_day_workflow.gd")
const Release=preload("res://scripts/campaign/blind_release.gd")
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
var ferry
var labels={}
var locks
var garage_bounds=AABB()

func setup(world):
	w=world; c=w.c; locks=w.reinforcement.inserts.locks
	props=Node3D.new(); props.name="FourthDayBoarding"; w.root.add_child(props)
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
	ferry=preload("res://scripts/campaign/tin_ferry.gd").new()
	ferry.install(self)
	var window=c.door_pivot("bath_window")
	var bounds=AABB()
	for mesh in window.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh: continue
		var box=c.map.global_transform.affine_inverse()*mesh.global_transform*mesh.mesh.get_aabb(); bounds=box if bounds.size==Vector3.ZERO else bounds.merge(box)
	build("bath",bounds,Vector3.LEFT,Space.point(c,"A02",Vector3(-6.3,3.85,-23.35)),"二楼卫生间外窗")
	# The inspection fittings carry the moving bolt and hood. No static duplicate.
	w.anchor("five_board_latch","后门锁片",Space.point(c,"A02",Vector3(-9.25,1.4,-30.95)),Space.point(c,"A02",Vector3(-9.2,.57,-29.9)))
	w.bind_leaf("five_board_latch","garden_door_left")
	w.anchor("five_board_release","车库外 · 紧急释放锁罩",Space.point(c,"A02",Vector3(-18.43,1.15,-18.87)),Space.point(c,"A02",Vector3(-18.2,.15,-17.9)))

func build(key: String,bounds: AABB,inward: Vector3,approach: Vector3,title: String):
	var group=preload("res://scripts/campaign/folding_screen.gd").new()
	group.name="Screen_"+key
	group.witness=key=="west_front"
	props.add_child(group)
	group.setup(bounds,inward,boards.size(),key=="north")
	# These slats fold inside the glass. They take the light of the
	# room, not the street sun that the closed screen is blocking.
	for part in group.find_children("*","MeshInstance3D",true,false):
		preload("res://scripts/render_layers.gd").set_mask(part,c.home_lighting.LAYER)
	boards[key]=group
	var at=bounds.get_center()+inward*.14
	at.y=approach.y+1.25
	w.anchor("five_board_"+key,title+" · 封板",at,approach)
	if key=="bath": w.bind_leaf("five_board_bath","bath_window")
	var tag=Release.new()
	props.add_child(tag)
	labels[key]=tag
	tag.fit(group,key,c.home_lighting.LAYER)
	tag.hide()

func restore(): props=null; boards={}; labels={}; ferry=null

func grant():
	var s=c.model.data.five_day.world.preparation
	if not s.has("boarding"):
		s["boarding"]={}; s["board_kits"]=TASKS.size()
		c.model.record_activity("社区防护材料","拉下西卧室北窗的木帘，再选客厅或卧室，一次拉下三扇木帘。还可以装后门锁片、换车库门锁罩。",0)

func guard(task: String) -> String:
	var s=c.model.data.five_day.world.preparation
	if task.begins_with("board_"):
		var left=int(s.get("board_kits",0))
		if left<=0: return "先去驿站领木帘和门锁配件。"
		if left<remaining(s,task).size(): return "这组木帘的安装材料不够。"
		if task=="board_bath" and (c.model.flag("bath_window_open") or absf(c.door_pivot("bath_window").rotation.y)>.03): return "先按 E 合上卫生间外窗，再固定封板。"
		if task=="board_latch" and not w.interaction.closed("garden_door_left"): return "先关闭后门，让玻璃旁锁扣与门框对齐。"
	if task in ["windows","cache","rest"]:
		var panes=s.get("boarding",{})
		if not panes.get("west_front",false): return "单独拉下西卧室北窗的木帘。"
		for bank in [Flow.FRONT,Flow.ROOMS]:
			if bank.all(func(id): return panes.get(id.trim_prefix("board_"),false)): return ""
		return "选客厅或卧室，拉下整组木帘。"
	return ""

# Older saves can already have one or two independent panes secured.
# Only the remaining catches participate. Neither the count nor a list
# of peers comes from the player who starts the stroke.
static func remaining(s: Dictionary,task: String) -> Array:
	var bank=Flow.circuit(task)
	var panes=s.get("boarding",{})
	var result=[]
	for id in ([task] if bank.is_empty() else bank):
		var key=id.trim_prefix("board_")
		if key in TASKS and not panes.get(key,false): result.append(key)
	return result

func effect(task: String):
	if not task.begins_with("board_"): return
	var key=task.trim_prefix("board_")
	var f=c.model.data.five_day
	var s=f.world.preparation
	if key not in TASKS or s.get("boarding",{}).get(key,false): return
	var peers=remaining(s,task)
	if int(s.get("board_kits",0))<peers.size(): return
	# One validated stroke trips a bank of spring catches. Commit all
	# the colliders, resources and mission flags in the same host tick.
	if key not in ["release","latch"]:
		if not s.has("first_screen"):
			s["first_screen"]=key if not s.boarding.keys().any(func(k): return k not in ["latch","release"]) else ""
		s["last_screen"]=key
	for peer in peers:
		var id="board_"+peer
		s.boarding[peer]=true
		f.done[id]=true
		f.holds.erase(id)
	s.board_kits-=peers.size()

func door_intercept(id: int,key: String) -> bool:
	if sealed_window(c.model.data,key): c.send_message(id,"外窗封好了。机器狗走车库。"); return true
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
	var outside=key in ["five_board_release","camera_yard","diner_service","shop","parcel_desk"] or key.trim_prefix("camera_") in preload("res://scripts/campaign/camera_watch_posts.gd").STREET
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
		if not is_instance_valid(target) or target.has_meta("door_proxy"): continue
		var layer=0 if progress.get(key,false) else target_layer
		if target.collision_layer!=layer: target.collision_layer=layer
	var closed=0
	for key in boards:
		if progress.get(key,false): closed+=1
	var seconds=w.Rules.boarding_seconds(f)
	if locks:
		for key in ["latch","release"]:
			var stroke=1. if progress.get(key,false) else float(f.holds.get("board_"+key,{}).get("progress",0))/seconds
			locks.follow(c,key,stroke)
	for key in boards:
		var complete=progress.get(key,false)
		var task="board_"+key
		var hold=float(f.holds.get(task,{}).get("progress",0))/seconds
		var bank=Flow.circuit(task)
		if not bank.is_empty() and not complete and not f.holds.is_empty():
			for peer in bank:
				if peer==task or not f.holds.has(peer): continue
				var pull=float(f.holds[peer].progress)/seconds
				# Slack takes up along the bank. Let go and every fold
				# stays where it is. Never spend kits or block a ray early.
				var slack=.074*absi(bank.find(peer)-bank.find(task))
				hold=maxf(hold,(pull-slack)/(1.-slack))
		var echo=key==s.get("first_screen","") or (closed==boards.size() and key==s.get("last_screen",""))
		boards[key].present(c,hold,complete,echo)
		var tag=labels[key]
		tag.visible=key!="bath" and target_layer!=0 and not complete and hold<.21
		if tag.visible: tag.follow(hold)
	ferry.present(c,boards.west_front)

static func sealed_window(data: Dictionary,key: String) -> bool:
	return key=="bath_window" and data.get("five_day",{}).get("world",{}).get("preparation",{}).get("boarding",{}).get("bath",false)

func warm_print(hit: Dictionary) -> bool:
	if hit.is_empty() or not hit.collider.has_meta("sealed_slat"): return false
	var screen=boards.get("west_front")
	if not is_instance_valid(screen) or not screen.secured or screen.prints.size()!=4 or not screen.is_ancestor_of(hit.collider): return false
	var at=screen.to_local(hit.position)
	return absf(at.x)<.78 and at.y>-.69 and at.y<.23 and at.z>0 and c.public.five_day.event=="D4-02" and c.phone_power.level()>0 and not c.phone_power.docked()

func blocks_assist(hit: Dictionary,origin: Vector3,end: Vector3) -> bool:
	# Only after trying a direct hit. The completed hardware must not
	# make the reticle reach backwards to a door or sideways to a switch.
	if not hit.is_empty() and hit.collider.has_meta("sealed_slat"): return true
	var fitted=c.public.five_day.world.get("preparation",{}).get("boarding",{})
	if fitted.is_empty(): return false
	for key in ["release","latch"]:
		if not fitted.get(key,false): continue
		var target=c.targets.get("five_board_"+key)
		if not is_instance_valid(target): continue
		var at=target.global_position+Vector3.UP*.034
		if Geometry3D.get_closest_point_to_segment(at,origin,end).distance_squared_to(at)<.0144: return true
	return false

func local_work(p) -> String:
	if w.hold_event!="D4-02" or not w.local_hold.begins_with("board_") or not w.hold_attempt.get("live",false): return ""
	var f=c.public.five_day
	var hold=f.holds.get(w.local_hold,{})
	if f.event!="D4-02" or f.failed or not p.local or int(hold.get("actor",0))!=p.peer_id or hold.get("released",false): return ""
	return w.local_hold

func draw_hand(p,arms):
	var task=local_work(p)
	if task.is_empty() or not is_instance_valid(p.equipment) or not p.equipment.palms.has("right"): return
	var t=float(c.public.five_day.holds[task].progress)/w.Rules.boarding_seconds(c.public.five_day)
	if t<.08: return
	var key=task.trim_prefix("board_")
	var grip: Vector3
	var blind=boards.has(key)
	if blind: grip=boards[key].handle.to_global(Vector3(0,0,.1))
	else: grip=locks.contact(key)
	if p.camera.is_position_behind(grip): return
	var uv=p.camera.unproject_position(grip)/p.camera.get_viewport().get_visible_rect().size
	uv.y=clampf(uv.y,.09,.91)
	var handle=arms.view_camera.project_position(uv*Vector2(arms.viewport.size),.55 if blind else .79)
	# Keep a closed grip until the bottom edge seats, then let go.
	var reach=.08*clampf((t-.08)/.17,0.,1.)+.12*clampf((t-.25)/.57,0.,1.)+.17*clampf((t-.82)/.18,0.,1.)
	arms.reach_hand(p.equipment,reach,handle,true)
