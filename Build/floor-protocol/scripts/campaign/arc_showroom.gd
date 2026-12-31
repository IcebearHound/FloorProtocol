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

func activate(chapter):
	c=chapter
	# Menu preloading can finish before the room sends its list. Refit
	# only if necessary, reusing the panes already registered for rain.
	var offered=c.public.get("arc_stock",inventory)
	if offered!=inventory and not c.game.authority:
		inventory=Catalog.installed().filter(func(sku): return sku in offered)
		for key in c.targets.keys():
			if key.begins_with("arc_"): c.targets.erase(key)
		if c.map.has_meta("arc_gallery_bounds"): c.map.remove_meta("arc_gallery_bounds")
		for child in get_children(): child.free()
		furnish(get_meta("rain_finishes")[0])
	c.collect_targets(self)
	set_physics_process(true)

func _physics_process(delta):
	if not is_instance_valid(c) or not c.active or c.map!=get_parent().get_parent() or c.paused: return
	var nearest=Vector3.ZERO
	var d2=INF
	var within=false
	var at_side=false
	var next_walk=Interior.NORTH_WALK
	for p in c.game.players.values():
		if not is_instance_valid(p) or p.global_position.distance_squared_to(global_position)>40.*40.: continue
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

static func hint(chapter,key: String) -> String:
	if not chapter.rides.ready(): return "弧光 4S 店  ·  暂停营业"
	if key==Catalog.DESK: return "[ E ] 找"+Catalog.ADVISOR+"免费试驾或购车"
	var sku=key.get_slice("_",2)
	if not Catalog.PRICE.has(sku): return ""
	return "[ E ] 看车  ·  "+Catalog.caption(sku)+"    首付 "+Catalog.money(Catalog.down(Catalog.cost(sku),12))

static func interact(chapter,key: String):
	if not chapter.rides.ready():
		chapter.message("今天暂停交车。"); return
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
