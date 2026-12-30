extends Control
## North is -Z. The figure, the on-foot bearing and the boarding marker
## all use room metres, including the live door leaves and the lift sill.
const PASS=preload("res://scripts/campaign/shelter_pass.gd")
const BEDS=preload("res://assets/safe07/printing/reception/tokens.png")
const Tags=preload("res://scripts/campaign/safe07_route_tags.gd")
const Drawing=preload("res://scripts/campaign/safe07_facility_drawing.gd")
const Hall=preload("res://scripts/campaign/safe07_concourse.gd")
const Shell=preload("res://scripts/campaign/safe07_structure.gd")
const Sheet=preload("res://scripts/campaign/safe07_map_key.gd")
const INK=Sheet.PAPER
const NIGHT=Sheet.GROUND
const MINT=Sheet.DIM
const AMBER=Sheet.GOLD
var chapter
var pass_view=PASS.new()
var itinerary=preload("res://scripts/campaign/residential_navigation.gd").new()
var snapshot=[]
var drawing
var elapsed=0.
var origin: Vector2
var metres: float

func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	drawing=Drawing.reception(chapter.map)
	itinerary.build(chapter)
	update_pass()

func _process(delta: float):
	elapsed+=delta
	if elapsed>=.2 and is_instance_valid(chapter.map):
		elapsed=0
		update_pass()
		queue_redraw()

func update_pass():
	var c=chapter
	var row=c.safe07.live_row(c.game.multiplayer.get_unique_id())
	var state=[row,c.public.stage,c.public.get("evidence",{}).has("morning_list")]
	if state!=snapshot:
		snapshot=state.duplicate(true)
		pass_view.issue(c)
	var key=c.safe_guidance().key
	if is_instance_valid(c.game.local_player) and c.targets.has(key):
		itinerary.waypoint(c,key,c.map.to_local(c.game.local_player.global_position),target(key))
	else: itinerary.route.clear()

func target(key: String) -> Vector3:
	return chapter.map.to_local(chapter.targets[key].global_position)

func at(x: float,z: float) -> Vector2:
	return origin+Vector2(x,z)*metres

func project(p: Vector3) -> Vector2:
	return at(p.x,p.z)

func area(rect: Rect2,tint: Color):
	draw_rect(Rect2(origin+rect.position*metres,rect.size*metres),tint)

func legend(p: Vector2,index: int,tint: Color,height:=18):
	var span=Vector2(height*4.72,height).round()
	var bounds=Rect2((p-span*.5).round(),span)
	if tint==AMBER: draw_rect(bounds.grow(2.),AMBER,false,2.,true)
	drawing.title(self,drawing.rooms[index],bounds,Color.WHITE if tint!=MINT else Color("e0ebff"))

func bearing(me: Vector2,selected: String):
	if not chapter.targets.has(selected): return
	var path=PackedVector2Array([me])
	for stop in itinerary.route:
		var p=project(stop)
		if path[-1].distance_to(p)>3.: path.append(p)
	path.append(project(target(selected)))
	Sheet.route(self,path)

func floor_plan():
	for room in drawing.rooms:
		var mid=room.bounds.get_center()
		var c=Vector3(mid.x,0.,mid.y)
		var restricted=Hall.safe_return(c)!=c
		area(room.bounds,Sheet.STAFF if restricted else Sheet.PASSAGE if room.category in ["hall","visit"] else Sheet.FLOOR)
	Sheet.grid(self,origin,metres)
	Drawing.Details.draw(self,drawing.fittings,origin,metres)
	drawing.walls(self,origin,metres,Color("c7d2df"),clampf(.18*metres,1.38,3.3))
	var frame=chapter.map.global_transform.affine_inverse()
	var pose=Transform2D(0.,Vector2.ONE*metres,0.,origin)
	for door in chapter.map.get_node("P/Doors").get_children():
		var i=int(door.get_meta("schedule"))
		var tint=Sheet.STAFF
		if chapter.safe07.hall.gates.has(i):
			tint=Sheet.OPEN if chapter.safe07.hall.gates[i].amount>.74 else Sheet.LEAF
		else:
			for id in chapter.safe07.DOORS:
				var hinge=chapter.door_pivot(id)
				if not is_instance_valid(hinge) or not door.is_ancestor_of(hinge): continue
				tint=Sheet.OPEN if chapter.public.get("flags",{}).get(id+"_open",false) else Sheet.LEAF
		for leaf in door.get_children():
			if leaf is StaticBody3D:
				draw_multiline(pose*Drawing.end_points(leaf.get_node("Contact"),frame),tint,2.4,true)

func beds():
	for i in chapter.safe07.BED_POINTS.size():
		var bed=chapter.safe07.BED_POINTS[i]
		var p=project(bed)
		var mine=i==pass_view.bed
		var ink=AMBER if mine else Color("7b90b8")
		var rect=Rect2(p-Vector2(.59,.99)*metres,Vector2(1.18,1.98)*metres)
		draw_rect(rect,AMBER if mine else Color("395683"))
		draw_rect(rect,ink,false,1.5)
		draw_rect(Rect2(rect.position+Vector2(.11,.135)*metres,Vector2(.96,.36)*metres),NIGHT if mine else MINT)
		# Same number dies as on the headboards. Crop off 床 at small scales.
		var ink_area=Rect2(36+313*(i%4),51 if i<4 else 305,155,164)
		var h=clampi(roundi(1.02*metres),14,28)
		var badge=Rect2((p+Vector2(-.5*h,-.29*h)).round(),Vector2(h,h))
		draw_texture_rect_region(BEDS,badge,ink_area,AMBER if mine else Color("e0ebff"))
	for i in 2:
		var mine=pass_view.bed>=0 and chapter.safe07.room_for(pass_view.bed)==chapter.safe07.DOORS[i]
		var tint=AMBER if mine else INK
		var p=at(-26+16*i,-11.619)
		legend(p,0 if not i else 5,tint,clampi(roundi(metres*1.09),12,18))
		if metres>=11.:
			legend(at(-20+4*i,-18.),1+i*2,MINT,12)
			legend(at(-20+4*i,-12.),2+i*2,MINT,12)

func rooms(selected: String):
	var cabin=project(Hall.LIFT+Hall.CAR)
	var lift_ink=AMBER if selected=="transfer_lift" else INK
	draw_rect(Rect2(cabin-Vector2(1.51,1.77)*metres,Vector2(3.02,3.54)*metres),lift_ink,false,1.5)
	var small=clampi(roundi(metres*1.07),13,20)
	legend(at(3,-14.7),8,lift_ink,small)
	legend(at(0,8.91),19,MINT,small)
	legend(at(-24,2.82),15,MINT,small)
	legend(at(23,5.652),22,MINT,small)
	legend(at(24,-1.7),21,MINT,small)
	if metres>=11.:
		legend(at(-3,-13.3),7,AMBER if selected=="alarm" else MINT,small)
		legend(at(0,-3.736),18,MINT,small)
		legend(at(-12,5.376),17,MINT,small)
	for station in [["register",16,-12,-2.2],["medical",20,12.3,-4.42],["meal",11,25.5,-11.31]]:
		var tint=AMBER if selected==station[0] else MINT
		legend(at(station[2],station[3]),station[1],tint,small)
	if chapter.public.stage=="morning":
		for key in ["morning_log","alarm"]:
			var mark=project(target(key))
			var tint=AMBER if key==selected else INK
			draw_circle(mark,12,NIGHT)
			Tags.emblem(self,mark,"入口值守台" if key=="alarm" else "东侧医务门禁",18,tint)
			if key=="morning_log": legend(mark+Vector2(5,22),7,tint,small)
	else:
		var mat=project(target("safe_meal_table"))
		draw_circle(mat,12,NIGHT)
		Tags.emblem(self,mat,"餐桌",18,INK)
		legend(at(12.332,-18.45),9,AMBER if selected=="safe_meal_table" else INK,small)

func _draw():
	if not is_instance_valid(chapter.map) or not is_instance_valid(chapter.game.local_player): return
	metres=minf((size.x-38.)/Shell.BOUNDS.size.x,(size.y-75.)/Shell.BOUNDS.size.y)
	if metres<=0.: return
	origin=(size*.5-Shell.BOUNDS.get_center()*metres+Vector2(0,6)).round()
	draw_rect(Rect2(Vector2.ZERO,size),NIGHT)
	var selected=chapter.safe_guidance().key
	var player=chapter.game.local_player
	var me=project(chapter.map.to_local(player.global_position))
	floor_plan()
	bearing(me,selected)
	beds()
	rooms(selected)
	if chapter.targets.has(selected):
		var pos=project(target(selected))
		if selected in chapter.safe07.BED_KEYS:
			pos=project(chapter.safe07.BED_POINTS[chapter.safe07.BED_KEYS.find(selected)])
			draw_rect(Rect2(pos-Vector2(.78,1.16)*metres,Vector2(1.56,2.32)*metres),AMBER,false,2.4)
		else:
			draw_circle(pos,19,Color(AMBER,.18),true,-1,true)
			draw_circle(pos,14,AMBER,false,3,true)
			if selected not in ["safe_meal_table","morning_log","alarm","transfer_lift"]: draw_circle(pos,4,AMBER,true,-1,true)
	var forward=chapter.map.global_basis.inverse()*(-player.global_basis.z)
	var dir=Vector2(forward.x,forward.z).normalized()
	for other in chapter.game.players.values():
		if player==other or other.hidden or other.captured: continue
		var at_peer=project(chapter.map.to_local(other.global_position))
		Sheet.ally(self,at_peer,other,other.downed and at_peer.distance_to(me)>38.)
	Sheet.compass_pointer(self,me,dir)
	Sheet.legend(self,true,metres,5)

func page(apps):
	var c=apps.c
	name="ReceptionFloorPlan"; chapter=c
	custom_minimum_size.y=clampf(c.panel.size.y-154,358,719)
	var layout=apps.row(c.panel_body)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_child(self)
	var key=VBoxContainer.new(); key.custom_minimum_size.x=332
	key.add_theme_constant_override("separation",14); layout.add_child(key)
	key.add_child(pass_view)
	key.add_child(HSeparator.new())
	var destination=apps.row(key)
	var set_caption=Tags.destination(destination)
	var place=apps.text(key,"",19,INK)
	var legend_row=apps.row(key)
	Sheet.key_badge(legend_row,true)
	Sheet.key_badge(legend_row,false)
	# A team-mate can check the other record while this map remains open.
	var refresh=func():
		var now=c.safe_guidance()
		set_caption.call(now.place)
		place.text=now.text
	refresh.call(); draw.connect(refresh)
