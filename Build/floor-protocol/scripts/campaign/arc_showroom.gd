extends Node3D
## Static fit-out travels with the prepared street (including weather,
## blackout and daylight). Both automatic entrances work independently.
const Catalog=preload("res://scripts/campaign/arc_catalog.gd")
const Pavilion=preload("res://scripts/campaign/arc_pavilion.gd")
const Interior=preload("res://scripts/campaign/arc_interior.gd")
const Displays=preload("res://scripts/campaign/arc_display.gd")
const Upper=preload("res://scripts/campaign/arc_upper.gd")
const Avatar=preload("res://scripts/staff_avatar.gd")
var c
var west: StaticBody3D
var east: StaticBody3D
var open_for=0.
var slide=0.
var side_open_for=0.
var side_slide=0.
var side_left: StaticBody3D
var side_right: StaticBody3D
var advisor
var approach=Interior.NORTH_WALK
var selected="elva"
var plan=12
var finishes={}
var inventory=Catalog.installed()

# Only the local retail models can reach the stands. Elva and Jade
# instantiate the same scene with different paint. The motorcycle kit
# is already pinned by the street loader for the patrol.
static func display_paths() -> Array:
	var paths={}
	for sku in Catalog.installed():
		if sku=="motorcycle": continue
		var path=Catalog.Cars.path_for(Catalog.model(sku))
		if not path.is_empty(): paths[path]=true
	return paths.keys()

static func install(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return null
	var buildings=map.get_node("Buildings")
	var hall=buildings.get_node_or_null("ArcMotors")
	if not hall:
		hall=new()
		hall.name="ArcMotors"
		hall.position=Catalog.PLAZA
		hall.rotation.y=PI
		buildings.add_child(hall)
		hall.furnish()
	return hall

func furnish(glass: ShaderMaterial=null):
	set_physics_process(false)
	if not glass:
		glass=ShaderMaterial.new()
		glass.shader=preload("res://shaders/building_window.gdshader")
		glass.set_shader_parameter("single_surface",true)
		glass.set_shader_parameter("glass_tint",Color("b8d5ff"))
		glass.set_shader_parameter("opacity",.108)
		glass.set_shader_parameter("weathering",.036)
		set_meta("rain_finishes",[glass])
	var highest=2 if not Catalog.stock(2,inventory).is_empty() else 1 if not Catalog.stock(1,inventory).is_empty() else 0
	var power=Pavilion.downlight(self,"Reception",Vector3(0,4.161,-2.673),4.1,6.8,57.,Color("fff0db"))
	power.set_meta("circuit","shop")
	var fill=Pavilion.downlight(self,"AdvisorFill",Vector3(0,2.86,-2.37),2.85,4.9,47.,Color("ffe9cf"))
	fill.rotation.x=-.67
	Pavilion.new().build(self,power,glass,highest>0)
	Pavilion.new().handover(self,power)
	Interior.new().fit(self,power,highest>0)
	Displays.new().fit(self,power)
	for level in range(1,highest+1):
		Upper.new().gallery(self,power,glass,level,level==highest)
	var tracks={}
	for lamp in find_children("*","Light3D",true,false):
		if lamp!=power: tracks[lamp]=lamp.light_energy
	power.visibility_changed.connect(emergency.bind(power,tracks))
	if highest==2:
		# Only the third floor and its flight rise above the street's
		# vertical motion bounds. Never raise the rest of the district.
		var upper=AABB(Catalog.PLAZA+Vector3(-10.695,8.99,-7.079),Vector3(21.39,Upper.RISE*2+3.-8.99,14.158))
		get_parent().get_parent().set_meta("arc_gallery_bounds",upper)
	west=get_node("WestDoor"); east=get_node("EastDoor")
	side_left=get_node("WestEntry/WestDoor"); side_right=get_node("WestEntry/EastDoor")
	open_for=0.; slide=0.; side_open_for=0.; side_slide=0.; approach=Interior.NORTH_WALK

func emergency(power: Light3D,tracks: Dictionary):
	for lamp in tracks:
		var factor=.84 if lamp is OmniLight3D else .74
		lamp.light_energy=tracks[lamp] if power.visible else tracks[lamp]*factor

# The car and card targets, collision, footprint, stock paint and the
# manufacturer's long-range mesh never leave the hall. Only the 0–32 m
# detail set can retire, upper floors first. A turn back toward the plaza
# brings it back one model at a time, well before the 32 m swap.
# From the middle of the new corner lot the furthest stand is less
# than 11 m away in plan. At the east gate (71.6 m) no plinth is in
# the 58 m display range. Only riders need the longer lead-in.
const RECALL=69.
const RETIRE=89.
const RIDE_RECALL=104.
const RIDE_RETIRE=125.
var displays=[]
var detailed=0
var retry_at=0
var reading=""
var away_time=0.
var last_draw=-1

func index_displays():
	if DisplayServer.get_name()=="headless": return
	for sku in inventory:
		if sku=="motorcycle": continue
		var stand=c.targets["arc_car_"+sku].get_parent()
		for child in stand.get_children():
			if child.has_node("Distant") and not child.scene_file_path.is_empty():
				displays.append([sku,child])
				break
	detailed=displays.size()

func release_request():
	if not reading.is_empty():
		ResourceLoader.load_threaded_get(reading)
		reading=""

func _exit_tree():
	release_request()

func stream_displays(distance2: float,view2: float,delta: float):
	if displays.is_empty() or c.game.quitting or c.game.campaign_loading.busy: return
	var player=c.game.local_player
	var riding=is_instance_valid(player) and c.rides.riders.has(player.peer_id)
	var recall=RIDE_RECALL if riding else RECALL
	var retire=RIDE_RETIRE if riding else RETIRE
	var near=distance2<recall*recall or view2<RECALL*RECALL
	var away=distance2>retire*retire and view2>RETIRE*RETIRE
	away_time=away_time+delta if away else 0.
	if last_draw==Engine.get_process_frames(): return
	if not reading.is_empty():
		if ResourceLoader.load_threaded_get_status(reading)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		var stock=ResourceLoader.load_threaded_get(reading)
		reading=""
		if away: return
		var item=displays[detailed]
		var old=item[1]
		if stock is PackedScene:
			var full=Displays.display_model(item[0],stock)
			var stand=old.get_parent()
			var slot=old.get_index()
			old.free()
			stand.add_child(full)
			stand.move_child(full,slot)
			item[1]=full
			detailed+=1
		else:
			push_error("Could not restore display "+str(item[0]))
			retry_at=Time.get_ticks_msec()+2000
			return
		last_draw=Engine.get_process_frames()
	if near and detailed<displays.size() and Time.get_ticks_msec()>=retry_at:
		var file=displays[detailed][1].scene_file_path
		if ResourceLoader.load_threaded_request(file,"PackedScene")==OK:
			reading=file
		else:
			push_error("Could not queue display "+file)
			retry_at=Time.get_ticks_msec()+2000
	elif away_time>2. and detailed>0:
		detailed-=1
		var car=displays[detailed][1]
		var far=car.get_node("Distant")
		far.visibility_range_begin_margin=0.
		far.visibility_range_begin=0.
		for part in car.get_children():
			if part!=far: part.free()
		last_draw=Engine.get_process_frames()

func activate(chapter):
	c=chapter
	# Menu preloading can finish before the room sends its list. Refit
	# only if necessary, reusing the panes already registered for rain.
	var offered=c.public.get("arc_stock",inventory)
	if offered!=inventory and not c.game.authority:
		release_request()
		displays.clear()
		inventory=Catalog.installed().filter(func(sku): return sku in offered)
		for key in c.targets.keys():
			if key.begins_with("arc_"): c.targets.erase(key)
		if c.map.has_meta("arc_gallery_bounds"): c.map.remove_meta("arc_gallery_bounds")
		for child in get_children(): child.free()
		furnish(get_meta("rain_finishes")[0])
	c.collect_targets(self)
	if displays.is_empty(): index_displays()
	set_physics_process(true)

func _physics_process(delta):
	if not is_instance_valid(c) or not c.active or c.map!=get_parent().get_parent() or c.paused: return
	var nearest=Vector3.ZERO
	var d2=INF
	var within=false
	var at_side=false
	var next_walk=Interior.NORTH_WALK
	var camera=get_viewport().get_camera_3d()
	var view2=camera.global_position.distance_squared_to(global_position) if camera else INF
	var distance2=INF
	for p in c.game.players.values():
		if not is_instance_valid(p): continue
		var to_hall=p.global_position.distance_squared_to(global_position)
		# Other peers still open doors and attract the advisor, but their
		# visits cannot allocate a showroom on this player's renderer.
		if p==c.game.local_player: distance2=to_hall
		if to_hall>40.*40.: continue
		var at=to_local(p.global_position)
		if p==c.game.local_player and at.y>-.33:
			if absf(at.x)<10.78 and absf(at.z)<Pavilion.FRONT:
				next_walk=Interior.DESK_WALK
			elif at.x>10.78 and at.distance_squared_to(Interior.WEST_WALK)<at.distance_squared_to(Interior.NORTH_WALK):
				next_walk=Interior.WEST_WALK
		if absf(at.y)>2.42: continue
		if absf(at.x)<2.16 and absf(at.z-Pavilion.FRONT)<2.64: within=true
		if absf(at.x-Pavilion.SIDE_DOOR.x)<2.52 and absf(at.z-Pavilion.SIDE_DOOR.z)<1.65: at_side=true
		var distance=at.distance_squared_to(Interior.HOST)
		if distance<d2:
			d2=distance
			nearest=at
	if distance2!=INF or view2!=INF: stream_displays(distance2,view2,delta)
	if approach!=next_walk:
		approach=next_walk
		get_node(Catalog.DESK).set_meta("approach",approach)
	if within: open_for=1.25
	elif open_for>0.: open_for-=delta
	var goal=Pavilion.SLIDE if open_for>0. else 0.
	if slide!=goal:
		slide=move_toward(slide,goal,delta*(4.81 if goal>0. else 1.9))
		west.position.x=Pavilion.SLIDE*.5+slide
		east.position.x=-west.position.x
	side_open_for=1.25 if at_side else maxf(0.,side_open_for-delta)
	var side_goal=Pavilion.SIDE_SLIDE if side_open_for>0. else 0.
	if side_slide!=side_goal:
		side_slide=move_toward(side_slide,side_goal,delta*(4.15 if side_goal>0. else 1.9))
		side_left.position.x=Pavilion.SIDE_SLIDE*.5+side_slide
		side_right.position.x=-side_left.position.x
	if not advisor and d2<31.*31. and DisplayServer.get_name()!="headless":
		advisor=Avatar.new()
		advisor.name="Advisor"; advisor.position=Interior.HOST
		add_child(advisor)
		advisor.build(false,3,Catalog.STAFF)
	if advisor:
		var offset=nearest-Interior.HOST
		var yaw=clampf(atan2(offset.x,offset.z),-.99,.99) if d2<33. and offset.z>0. else 0.
		if not is_equal_approx(yaw,advisor.rotation.y):
			advisor.rotation.y=move_toward(advisor.rotation.y,yaw,delta*2.8)

static func hint(_chapter,key: String) -> String:
	if key==Catalog.DESK: return "[ E ] 找"+Catalog.ADVISOR+"试驾或购车"
	var sku=key.get_slice("_",2)
	if not Catalog.PRICE.has(sku): return ""
	return "[ E ] 查看"+Catalog.title(sku)

static func interact(chapter,key: String):
	if not chapter.rides.ready():
		chapter.message("今天暂停营业。",2.5,"activity"); return
	var area=chapter.targets.get(key)
	if not is_instance_valid(area) or not chapter.Reach.accessible(chapter.game.local_player,area): return
	var hall=chapter.targets[Catalog.DESK].get_parent()
	var exhibit=""
	if key==Catalog.DESK:
		if chapter.handbook.tracked_place==Catalog.DESK: chapter.handbook.tracked_place=""
		if is_instance_valid(hall.advisor): hall.advisor.play_action("interact")
	else:
		exhibit=key.get_slice("_",2)
		if exhibit not in hall.inventory: return
	preload("res://scripts/campaign/arc_gallery.gd").new().counter(chapter,hall,exhibit)
