extends Control
## The same floor polygons and door openings drive the world, the walking
## compass and this plan. No enemy locations, unseen contents or puzzle codes.
const Ink=preload("res://scripts/registry_skin.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const PAPER=Color("eee6d8")
const HONEY=Color("ffc483")
const TEAL=Color("85e6df")
const BLUEPRINT=Color("151e25")
const ROOMS={"pump":"泵房","dense":"密集库","medical":"医务","power":"配电","office":"办公","ward":"病区","archive":"档案","supply":"设备","reception":"接待"}
const SYMBOLS={"pump":"water","dense":"archive","medical":"medical","power":"power","office":"register","ward":"bed","archive":"archive","supply":"tools","reception":"register"}
var guide
var pointing=""
var custody=Rect2()
var pins: Dictionary={}
var plan_scale=1.
var origin=Vector2.ZERO

func setup(g):
	guide=g.guidance
	name="EvacuationPlan"
	size_flags_horizontal=SIZE_EXPAND_FILL
	custom_minimum_size.y=286
	accessibility_name="设施平面图 · 点选标记追踪"
	mouse_exited.connect(func(): pointing=""; tooltip_text="")
	guide.update_route()

func project(point: Vector3) -> Vector2:
	return origin+Vector2(point.x,point.z)*plan_scale

func pick(at: Vector2) -> String:
	if custody.has_point(at): return "supply_campaign"
	var best=15.
	var selected=""
	for key in pins:
		var dist=at.distance_to(pins[key])
		if dist<best:
			best=dist; selected=key
	return selected

func _gui_input(event: InputEvent):
	if event is InputEventMouseMotion:
		pointing=pick(event.position)
		tooltip_text=""
		for job in guide.entries:
			if job.key==pointing: tooltip_text=job.label; break
		mouse_default_cursor_shape=CURSOR_ARROW if pointing.is_empty() else CURSOR_POINTING_HAND
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var choice=pick(event.position)
		if not choice.is_empty():
			guide.track(choice)
			accept_event()
			guide.game.sound.ui("click")

func _process(_delta):
	if is_visible_in_tree(): queue_redraw()

func _draw():
	var game=guide.game; var p=game.local_player
	if not is_instance_valid(p) or not guide.campaign_facility(): return
	var layout=game.world.layout; var job=guide.current()
	plan_scale=minf((size.x-28.)/74.,(size.y-22.)/84.)
	origin=size*.5+Vector2(0,19.5*plan_scale)
	draw_rect(Rect2(Vector2.ZERO,size),BLUEPRINT)
	for i in range(0,ceili(size.x),22): draw_line(Vector2(i,0),Vector2(i,size.y),Color("94bfc60d"))
	for i in range(0,ceili(size.y),22): draw_line(Vector2(0,i),Vector2(size.x,i),Color("94bfc60d"))
	var zone_id="" if job.is_empty() else str(layout.at(job.pos).id)
	var transform=Transform2D(0.,Vector2.ONE*plan_scale,0.,origin)
	for corridor in layout.corridors: draw_colored_polygon(transform*corridor,Color("34414b"))
	var captions=[]
	for area in layout.zones:
		var poly: PackedVector2Array=transform*area.poly
		var active=zone_id==area.id
		draw_colored_polygon(poly,Color("684e39") if active else Color("2a3e49"))
		poly.append(poly[0])
		draw_polyline(poly,HONEY if active else Color("718893"),1.4 if active else 1.,true)
		if ROOMS.has(area.id):
			var bounds=Rect2(poly[0],Vector2.ZERO)
			for point in poly: bounds=bounds.expand(point)
			captions.append([bounds.get_center(),area.id])
	for gate in layout.portals:
		var at=project(gate.pos)
		var side=gate.normal.orthogonal()*3.
		draw_line(at-side,at+side,Color("435863"),3.)
	pins.clear()
	for entry in guide.entries: pins[entry.key]=project(entry.pos)
	var start=project(p.global_position)
	for caption in captions:
		var center: Vector2=caption[0]
		if start.distance_to(center)<21 or pins.values().any(func(pos): return pos.distance_to(center)<19): continue
		var tint=Color("b1c6cd")
		var kind=caption[1]
		if plan_scale>=4.5:
			Signs.stamp(self,center-Vector2(0,8),SYMBOLS[kind],16,tint)
			center.y+=9
		draw_string(Ink.BODY,center+Vector2(-26,5),ROOMS[kind],HORIZONTAL_ALIGNMENT_CENTER,52,13,tint)
	if guide.routed and guide.route_points.size()>1:
		var trace: PackedVector2Array=transform*guide.route_points.slice(guide.turns.start)
		trace[0]=start
		draw_polyline(trace,Color("151e25b0"),5.,true)
		draw_polyline(trace,HONEY,2.,true)
	# Paint the selected job last; a nearby optional stop can never hide it.
	var highlights=[]
	for entry in guide.entries:
		var at=pins[entry.key]
		var main=entry.key==guide.selected
		var color=HONEY if main else PAPER if not entry.optional else Color("91a5b0")
		if entry.key=="rescue": color=Color("ff7063")
		if main or entry.key==pointing:
			if main: highlights.append([at,entry.key,color])
			else: highlights.push_front([at,entry.key,color])
			continue
		var crowded=pins.keys().any(func(k): return k!=entry.key and at.distance_to(pins[k])<19)
		if crowded or at.distance_to(start)<18:
			draw_circle(at,4,BLUEPRINT)
			draw_circle(at,2.5,color,not entry.optional,1.4 if entry.optional else -1.,true)
		else:
			draw_circle(at,9,BLUEPRINT,true,-1,true)
			Signs.stamp(self,at,Signs.symbol(entry.key),15,color)
	for mark in highlights:
		draw_circle(mark[0],16.+sin(Time.get_ticks_msec()*.004),Color(mark[2],.21),true,-1,true)
		draw_circle(mark[0],11,BLUEPRINT,true,-1,true)
		draw_circle(mark[0],11,mark[2],false,1.7,true)
		Signs.stamp(self,mark[0],Signs.symbol(mark[1]),16,mark[2])
	# B-07 and the first fuse share a room, barely nine pixels apart.
	# Give the locker its own full hit area outside the floor polygons.
	custody=Rect2()
	if pins.has("supply_campaign"):
		custody=Rect2(size.x-88,38,81,58)
		var hot=guide.selected=="supply_campaign" or pointing=="supply_campaign"
		var tint=HONEY if hot else TEAL
		var at=pins.supply_campaign
		var link=Vector2(custody.get_center().x,at.y)
		draw_polyline(PackedVector2Array([at,link,Vector2(link.x,custody.end.y)]),Color(tint,.7),1.5,true)
		draw_rect(custody,Color("344441") if hot else Color("18292d"))
		draw_rect(custody,tint,false,1.5)
		Signs.stamp(self,custody.position+Vector2(16,17),"parcel",17,tint)
		draw_string(Ink.BODY,custody.position+Vector2(20,23),"B-07",HORIZONTAL_ALIGNMENT_CENTER,58,19,tint)
		draw_string(Ink.BODY,custody.position+Vector2(0,45),"寄存箱",HORIZONTAL_ALIGNMENT_CENTER,81,15,PAPER)
	var facing=Vector2(-sin(p.yaw),-cos(p.yaw))
	draw_colored_polygon(PackedVector2Array([start+facing*12,start+facing.rotated(2.45)*8,start-facing*3,start+facing.rotated(-2.45)*8]),TEAL)
	Signs.stamp(self,Vector2(19,17),"north",18,PAPER)
	draw_string(Ink.BODY,Vector2(34,22),"设施层",HORIZONTAL_ALIGNMENT_LEFT,-1,14,PAPER)
	draw_circle(Vector2(18,size.y-20),4,TEAL)
	draw_string(Ink.BODY,Vector2(29,size.y-15),"你",HORIZONTAL_ALIGNMENT_LEFT,-1,15,TEAL)
	if not job.is_empty():
		var dist=roundi(Vector2(p.position.x-job.pos.x,p.position.z-job.pos.z).length())
		draw_string(Ink.BODY,Vector2(size.x-76,size.y-15),"%d m"%dist,HORIZONTAL_ALIGNMENT_RIGHT,62,16,HONEY)
