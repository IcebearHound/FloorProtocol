extends Control
## North is -Z. The figure, the on-foot bearing and the boarding marker
## all use room metres, including the live door leaves and the lift sill.
const PASS=preload("res://scripts/campaign/shelter_pass.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const FACE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const Details=preload("res://scripts/campaign/safe07_footprint.gd")
const Hall=preload("res://scripts/campaign/safe07_concourse.gd")
const Shell=preload("res://scripts/campaign/safe07_structure.gd")
const Sheet=preload("res://scripts/campaign/safe07_map_key.gd")
const INK=Sheet.PAPER
const NIGHT=Sheet.GROUND
const MINT=Sheet.DIM
const AMBER=Sheet.GOLD
const PLAYER_INK=Sheet.AQUA
var chapter
var pass_view=PASS.new()
var itinerary=preload("res://scripts/campaign/residential_navigation.gd").new()
var snapshot=[]
var details=[]
var elapsed=0.
var origin: Vector2
var metres: float

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	details=Details.scan(chapter.map)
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

func legend(p: Vector2,caption: String,tint: Color,height=18):
	var width=FACE.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x
	var pos=Vector2(roundf(p.x-width*.5),roundf(p.y+height*.366))
	draw_string_outline(FACE,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,height,4,NIGHT)
	draw_string(FACE,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,height,tint)

func bearing(me: Vector2,selected: String):
	if not chapter.targets.has(selected): return
	var path=PackedVector2Array([me])
	for stop in itinerary.route:
		var p=project(stop)
		if path[-1].distance_to(p)>3.: path.append(p)
	path.append(project(target(selected)))
	Sheet.route(self,path)

func floor_plan():
	for slab in Shell.SLABS: area(slab,Sheet.FLOOR)
	# Dim staff rooms so the way round both islands reads at a glance.
	for bay in [Rect2(-10.89,.33,7.34,3.034),Rect2(3.55,.33,7.34,3.034),Rect2(-3.55,-8,7.55,3.066),Rect2(-17.55,3.4,2.17,4.42),Rect2(-1.57,7.52,3.16,4.48),Rect2(1.59,7.82,5.68,4.18)]:
		area(bay,Sheet.STAFF)
	Sheet.grid(self,origin,metres)
	Details.draw(self,details,origin,metres)
	for door in chapter.safe07.DOORS:
		var hinge=chapter.door_pivot(door)
		if not is_instance_valid(hinge): continue
		var tint=Sheet.OPEN if chapter.public.get("flags",{}).get(door+"_open",false) else Sheet.LEAF
		draw_line(project(hinge.position),project(hinge.transform*Vector3(1.8,0,0)),tint,2.6,true)

func beds():
	for i in chapter.safe07.BED_POINTS.size():
		var bed=chapter.safe07.BED_POINTS[i]
		var p=project(bed)
		var mine=i==pass_view.bed
		var ink=AMBER if mine else Color("769b91")
		var rect=Rect2(p-Vector2(.59,.99)*metres,Vector2(1.18,1.98)*metres)
		draw_rect(rect,AMBER if mine else Color("385b56"))
		draw_rect(rect,ink,false,1.5)
		draw_rect(Rect2(rect.position+Vector2(.11,.135)*metres,Vector2(.96,.36)*metres),NIGHT if mine else MINT)
		var h=clampi(roundi(.68*metres),12,21)
		draw_string(PASS.DIGITS,p+Vector2(-20,h*.704),"%02d"%(i+1),HORIZONTAL_ALIGNMENT_CENTER,40,h,NIGHT if mine else INK)
	for i in 2:
		var mine=pass_view.bed>=0 and chapter.safe07.room_for(pass_view.bed)==chapter.safe07.DOORS[i]
		var tint=AMBER if mine else INK
		var p=at(-7.18 if i==0 else 7.38,-10.84)
		Signs.stamp(self,p-Vector2(36,0),"bed",21,tint)
		legend(p+Vector2(9,0),"西寝室" if not i else "东寝室",tint,20)
		legend(at(-12.23 if not i else 12.23,-7.43),"盥洗",MINT,18)
		legend(at(-12.27 if not i else 12.27,-4.083),"更衣",MINT,18)

func rooms(selected: String):
	var cabin=project(Hall.LIFT+Vector3.BACK*1.77)
	var lift_ink=AMBER if selected=="transfer_lift" else INK
	draw_rect(Rect2(cabin-Vector2(1.51,1.77)*metres,Vector2(3.02,3.54)*metres),lift_ink,false,1.5)
	Signs.stamp(self,cabin,"lift",23,lift_ink)
	legend(at(Hall.LIFT.x,10.565),"七号梯",lift_ink)
	legend(at(-4.312,9.846),"候车",MINT)
	legend(at(-14.403,4.303),"行李",MINT)
	legend(at(13.328,5.366),"休息",MINT)
	legend(at(0,9.894),"值守",AMBER if selected=="alarm" else MINT)
	for station in [["register","接待登记"],["medical","医务检查"],["meal","配餐间"]]:
		var key=station[0]
		var p=project(target(key))-Vector2(0,metres*(2.445 if key=="meal" else 2.146))
		var tint=AMBER if selected==key else MINT
		if metres>=19.:
			draw_circle(p-Vector2(0,11),16,NIGHT)
			Signs.stamp(self,p-Vector2(0,11),Signs.symbol(key),25,tint)
			p.y+=15
		legend(p,station[1],tint,19 if metres>=19. else 16)
	if chapter.public.stage=="morning":
		for key in ["morning_log","alarm"]:
			var mark=project(target(key))
			var tint=AMBER if key==selected else INK
			draw_circle(mark,12,NIGHT)
			Signs.stamp(self,mark,Signs.symbol(key),18,tint)
			if key=="morning_log": legend(mark+Vector2(0,24),"门禁",tint,16)
	else:
		var mat=project(target("safe_meal_table"))
		draw_circle(mat,12,NIGHT)
		Signs.stamp(self,mat,"meal",18,INK)
		legend(at(2.862,-3.223),"餐桌",AMBER if selected=="safe_meal_table" else INK,16)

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
	var symbol=Signs.image(destination,"register",27,AMBER)
	var caption=apps.text(destination,"",24,AMBER)
	var place=apps.text(key,"",19,INK)
	var legend_row=apps.row(key)
	apps.text(legend_row,"▲  你的位置",17,PLAYER_INK)
	apps.text(legend_row,"◎  目的地",17,AMBER)
	# A team-mate can check the other record while this map remains open.
	var refresh=func():
		var now=c.safe_guidance()
		caption.text=now.place; place.text=now.text
		var icon="lift" if now.key=="transfer_lift" else "bed" if now.key.is_empty() else Signs.symbol(now.key)
		symbol.texture=Signs.icon(icon)
	refresh.call(); draw.connect(refresh)
