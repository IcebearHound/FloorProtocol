extends "res://scripts/campaign/legacy_phone_map.gd"
## Geometry is baked from the playable scene; no per-frame scene scans.
static var atlas: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/huaiyin-v6-cartography.json"))
const Print=preload("res://scripts/campaign/survey_sheet.gd")
const Survey=preload("res://scripts/campaign/well_survey.gd")
const Forecourt=preload("res://scripts/campaign/forecourt_plan.gd")
const HEADER=40.
const PAPER=Color("f9f3e7")
const INK=Color("1c304b")
const DEST=Color("bd4120")
const Apartment=preload("res://scripts/campaign/huaiyin_apartment.gd")
const Lodges=preload("res://scripts/campaign/park_lodges.gd")
const Motors=preload("res://scripts/campaign/arc_catalog.gd")
var district_blocks=[]
var street_blocks=[]
var station_survey=false
var station_offset=Vector2.ZERO
var badges=[]
var hover_name=""
var pointer=Vector2.INF

var zoom=1.0
var center=Vector2(10,-2.5)
var dragging=false
var travel=0.0
var redraw_clock=0.0
var surfaces=[]
var underground=[]
var layer=-1
var displayed_layer: Label
var origin_position=Vector3.INF
var origin_name=""
var occupied_labels=[]
var sheet_bounds=Rect2()
var fit_on_open=false
var errand: Print.Homeward
var stop_points={}
var stop_marks=[]
var route_points=PackedVector3Array()
var route_clock=1.0
var route_text="选择任务或点击地图标点"
var external_readback=false
var live_route={}
var last_readback={}
signal readback_changed(row: Dictionary)
signal zoom_changed(value: float)

func refresh_origin():
	var at=chart_position(chapter.game.local_player)
	if at==origin_position: return
	origin_position=at
	origin_name=location(at)

func update_route():
	route_points.clear()
	if not chapter.Layout.active(chapter): return
	refresh_origin()
	live_route=chapter.handbook.navigation_route()
	if live_route.status=="ready":
		for point in live_route.path: route_points.append(chapter.map.to_local(point))
	if fit_on_open and size.x>120 and size.y>150 and live_route.status!="waiting":
		frame_route()
	refresh_readback()

func stamping() -> bool:
	return not stop_points.is_empty() and chapter.public.five_day.event=="D1-05" and not chapter.public.five_day.done.has("map")

func target_floor(at: Vector3,lower: bool) -> String:
	if (at.y<-.5)!=lower: return "地下" if at.y<-.5 else "地面"
	# All above-ground storeys share one drawing. Use the destination's
	# walkable height, not the first bend or a sign mounted on the wall.
	if not lower and origin_position.is_finite() and origin_position.y>=-.5 and absf(at.y-origin_position.y)>2.5:
		return "楼上" if at.y>origin_position.y else "楼下"
	return ""

func route_readback() -> Dictionary:
	var lower=below()
	var status=str(live_route.get("status","empty"))
	var title=str(live_route.get("title",""))
	var distance="%s m"%roundi(live_route.distance) if status=="ready" else ""
	var notes: PackedStringArray=[]
	if Survey.active(chapter) and chapter.handbook.map_route_mode=="task": notes.append(Survey.note(chapter.public.five_day))
	if live_route.get("mobile",false): notes.append("在手机中操作")
	if live_route.get("staged",false) and status=="ready":
		# The drawn line may stop at a closed door or lift. Its length
		# is the next leg, never the distance to the named destination.
		notes.append("先走这一段  ·  "+distance)
		var here=chapter.game.local_player.global_position
		distance="直线 %d m"%roundi(here.distance_to(live_route.final_goal))
	if status=="waiting": notes.append("正在准备路线")
	elif status=="unreachable": notes.append("无可行步行路线")
	var goal: Vector3=live_route.get("final_goal",live_route.get("goal",Vector3.INF))
	if goal.is_finite():
		var floor_hint=target_floor(chapter.map.to_local(goal),lower)
		if not floor_hint.is_empty(): notes.append("目标在"+floor_hint)
	return {
		"stamping":stamping(),
		"layer":"地下通道" if lower else "地面层","origin":origin_name,"meters_from":origin_position.round(),
		"title":title,"shortcut":live_route.get("shortcut",""),
		"distance":distance,"note":" · ".join(notes),
		"symbol":"phone" if live_route.get("mobile",false) else Signs.symbol(str(live_route.get("key","")))
	}

func refresh_readback():
	if not chapter.Layout.active(chapter): return
	var row=route_readback()
	var parts: PackedStringArray=[row.title]
	if not row.distance.is_empty(): parts.append(row.distance)
	if not row.note.is_empty(): parts.append(row.note)
	route_text=" · ".join(parts)
	if is_instance_valid(errand):
		var story=chapter.public.five_day
		errand.visible=story.event=="D1-05"
		errand.stamp(story.world.get("map_places",[]))
	if row==last_readback: return
	last_readback=row
	displayed_layer.text=row.layer
	displayed_layer.add_theme_color_override("font_color",Color("98dfff") if below() else Color("ffcc89"))
	readback_changed.emit(row)

func vacant(box: Rect2) -> bool:
	if box.position.y<HEADER+3 or not Rect2(Vector2.ZERO,size).grow(-3).encloses(box): return false
	for used in occupied_labels:
		if box.intersects(used): return false
	return true

func map_label(font,at: Vector2,value: String,color: Color=INK,radius: float=12):
	if not Rect2(Vector2.ZERO,size).has_point(at): return Rect2()
	var w=ceilf(font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
	var reach=radius+3
	for offset in [Vector2(-w*.5,reach+9),Vector2(-w*.5,-reach-9),Vector2(reach+1,0),Vector2(-w-reach-1,0),Vector2(reach,reach),Vector2(-w-reach,reach),Vector2(reach,-reach),Vector2(-w-reach,-reach)]:
		var center=(at+offset).round()
		var box=Rect2(center-Vector2(3,11),Vector2(w+6,22))
		if not vacant(box): continue
		occupied_labels.append(box)
		var lower=below()
		draw_string_outline(font,center+Vector2(0,6),value,HORIZONTAL_ALIGNMENT_LEFT,-1,16,6,Color("0b3149") if lower else PAPER)
		draw_string(font,center+Vector2(0,6),value,HORIZONTAL_ALIGNMENT_LEFT,-1,16,PAPER if lower else color)
		return box
	return Rect2()

# Reserve symbols first. A leader keeps a displaced sign connected to its
# real location. Only the two stamped errands snap to their own captions.
func badge(at: Vector2,kind: String,caption: String,show_name: bool=true,radius: float=12,force_color: Color=Color.TRANSPARENT,hollow: bool=false,lead: Vector2=Vector2.ZERO):
	if not Rect2(Vector2.ZERO,size).has_point(at) or at.y<HEADER: return
	var ink=Print.site_color(kind) if force_color==Color.TRANSPARENT else force_color
	var span=Vector2.ONE*(radius+2)
	var shifts=[Vector2.ZERO,Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2(-1,-1),Vector2(1,1),Vector2(-1,1),Vector2(1,-1)]
	if lead!=Vector2.ZERO: shifts.push_front(lead)
	if kind=="cctv": shifts.append_array([2*Vector2.DOWN,2*Vector2.UP,2*Vector2.LEFT,2*Vector2.RIGHT])
	for shift in shifts:
		var pos=(at+shift*(radius+16)).round()
		var box=Rect2(pos-span,span*2)
		if not vacant(box): continue
		occupied_labels.append(box)
		if shift!=Vector2.ZERO:
			draw_line(at,pos,PAPER,4,true)
			draw_line(at,pos,ink,1.6,true)
			draw_circle(at,3,ink,true,-1,true)
		badges.append({"point":pos,"kind":kind,"title":caption,"ink":ink,"radius":radius,"caption":show_name,"hollow":hollow})
		return

func landmarks(lower: bool,apron: bool=false):
	# The live gate assemblies include the shifted north and south passages.
	if not lower:
		# Keep the single garden symbol at district scale. Split it into
		# a paw and tree once both can fit at their actual locations.
		for b in (street_blocks if factor()>=4. else district_blocks):
			if not Signs.SITES.has(b.id): continue
			if b.id=="A02" and stop_marks.any(func(mark):return mark.stop=="home"): continue
			if b.id=="B05" and stop_marks.any(func(mark):return mark.stop=="shop"): continue
			var at=Vector2(b.bounds_min[0]+b.bounds_size[0]*.5,b.bounds_min[2]+b.bounds_size[2]*.5)
			if apron and b.id=="B02": at=Forecourt.SHOP.get_center()+station_offset
			var detail=b.id in ["A07","A08","BoardingHouse","PottingHouse"]
			badge(screen_point(at),Signs.SITES[b.id],b.title,not detail or zoom>=1.5,10 if detail else 13,Forecourt.RED if b.id=="B02" else Color.TRANSPARENT)
		for key in Signs.GATES:
			var gate=chapter.compound_gates.gates.get("compound_"+key)
			if gate==null: continue
			var at=chapter.map.to_local(gate.node.to_global(Vector3(gate.middle,0,0)))
			badge(screen_point(Vector2(at.x,at.z)),"gate",Signs.GATES[key],true,10)
	else:
		badge(screen_point(Vector2(-55,6)),"tools","地下检修间")
		badge(screen_point(Vector2(44,-74)),"metro","槐荫里站 · 站台")
		badge(screen_point(Vector2(-22,-74)),"stairs","站厅楼梯",zoom>=1.5,10)
		for key in ["five_gate_metro_near","five_gate_municipal_near"]:
			if key=="five_gate_metro_near" and Survey.active(chapter): continue
			var gate=chapter.targets.get(key)
			if not is_instance_valid(gate) or zoom<2: continue
			var at=chapter.map.to_local(gate.global_position)
			badge(screen_point(Vector2(at.x,at.z)),"gate",chapter.handbook.marker_title(key),true,10)
	for entry in atlas.get("accesses",[]):
		if entry.id=="A03_Bathroom": continue
		var at=entry.tunnel if lower else entry.surface
		var station=entry.id=="M"
		badge(screen_point(Vector2(at[0],at[1])),"metro" if station else "ladder",entry.title,lower or station or zoom>=1.6,12 if station else 10)

func draw_badges(font):
	for mark in badges:
		var point=mark.point
		if mark.caption: mark.label_rect=map_label(font,point,mark.title,INK,mark.radius+2)
		var hot=point.distance_to(pointer)<=mark.radius+3 or mark.get("label_rect",Rect2()).has_point(pointer)
		if hot:
			hover_name=mark.title+("  ·  点击标记" if mark.has("stop") else "")
			draw_circle(point,mark.radius+5,Color(mark.ink,.28),true,-1,true)
		if mark.has("stop"):
			draw_circle(point,mark.radius+5,Print.ORANGE,false,2.2,true)
		draw_circle(point+Vector2(0,1.5),mark.radius+1.5,Color("1a23283d"),true,-1,true)
		draw_circle(point,mark.radius+1.5,PAPER,true,-1,true)
		draw_circle(point,mark.radius,mark.ink,not mark.hollow,1.8 if mark.hollow else -1,true)
		Signs.stamp(self,point,mark.kind,mark.radius*1.55,mark.ink if mark.hollow else PAPER)

func draw_route(lower: bool) -> Vector2:
	# A continuous stroke avoids a white seam at each navmesh vertex.
	var leg=PackedVector2Array()
	for p in route_points:
		if (p.y<-.5)!=lower:
			draw_leg(leg)
			leg.clear()
			continue
		var point=screen_point(Vector2(p.x,p.z))
		if leg.is_empty() or leg[-1].distance_squared_to(point)>.01: leg.append(point)
	draw_leg(leg)
	# Never draw a straight line through a locked door. Show the end of the
	# walkable section even if the eventual flag is on another floor.
	if live_route.get("staged",false) and not route_points.is_empty():
		var last=route_points[-1]
		if (last.y<-.5)==lower:
			var at=screen_point(Vector2(last.x,last.z))
			draw_circle(at,9,DEST,true,-1,true)
			draw_circle(at,5,PAPER,true,-1,true)
			return at
	return Vector2.INF

func draw_leg(leg: PackedVector2Array):
	if leg.size()<2: return
	draw_polyline(leg,PAPER,9,true)
	draw_polyline(leg,DEST,5.5,true)
	var until_arrow=43.
	for i in range(1,leg.size()):
		var a=leg[i-1]
		var b=leg[i]
		var length=a.distance_to(b)
		var forward=a.direction_to(b)
		while until_arrow<length:
			var pos=a+forward*until_arrow
			var across=forward.orthogonal()*4
			draw_polyline(PackedVector2Array([pos-forward*4-across,pos+forward*2,pos-forward*4+across]),PAPER,2.3,true)
			until_arrow+=68.
		until_arrow-=length

func camera_layer() -> bool:
	# The two ink stamps are the job on the first walk home. No diagram
	# of empty sockets before the installation assignment.
	if not stop_marks.is_empty(): return false
	return not chapter.five_day.enabled() or int(chapter.public.get("day",1))>=2 or not chapter.public.get("cameras",{}).is_empty()

func camera_marks(lower: bool):
	if not camera_layer(): return
	var views=chapter.Layout.camera_views(chapter)
	var cameras=chapter.public.get("cameras",{})
	var fitting=chapter.five_day.enabled() and chapter.five_day.preparation.surveillance.installing()
	var required=chapter.five_day.preparation.surveillance.required() if fitting else []
	var cluster=Vector2.ZERO
	var count=0
	var fitted=0
	for key in views:
		var street=key in preload("res://scripts/campaign/camera_watch_posts.gd").STREET
		if (street or fitting) and not cameras.has(key) and key not in required: continue
		var view=views[key]
		var at=chapter.map.to_local(view[0])
		if (at.y<-.5)!=lower: continue
		var point=screen_point(Vector2(at.x,at.z))
		var installed=cameras.has(key)
		if zoom<4. and not street:
			# At district scale all the mounts on the house share one symbol.
			cluster+=point
			count+=1
			if installed: fitted+=1
			continue
		if not Rect2(Vector2.ZERO,size).grow(24).has_point(point): continue
		var ink=Color("9a472d") if installed else Color("495c6d")
		var dir=chapter.map.global_basis.inverse()*(view[1]-view[0])
		var look=Vector2(dir.x,dir.z).normalized()
		var end=point+look*27
		draw_colored_polygon(PackedVector2Array([point,end+look.orthogonal()*11,end-look.orthogonal()*11]),Color(ink,.26))
		var name=chapter.Layout.camera_label(key)
		badge(point,"cctv",name,zoom>=4,10,ink,not installed)
	if count>0:
		badge(cluster/count,"cctv","住宅监控 · 已装 %d / %d · 放大查看机位"%[fitted,count],false,10,Color("9a472d") if fitted else Color("495c6d"),not fitted)

func heading(at: Vector2,ahead: Vector2,tint: Color):
	var wing=ahead.orthogonal()*7
	draw_colored_polygon(PackedVector2Array([at+ahead*11,at+wing-ahead*7,at-ahead*3,at-wing-ahead*7]),tint)

func draw_sight(here: Vector2,ahead: Vector2):
	var wing=ahead.orthogonal()*17.
	draw_colored_polygon([here,here+ahead*39+wing,here+ahead*46,here+ahead*39-wing],Color("1978ea55"))

func draw_key(font,lower: bool):
	draw_rect(Rect2(0,0,size.x,HEADER),Color("102641") if lower else INK)
	Signs.stamp(self,Vector2(20,20),"north",21,PAPER)
	draw_string(font,Vector2(36,26),"北   /   槐荫里",HORIZONTAL_ALIGNMENT_LEFT,-1,16,PAPER)
	var x=240.
	var limit=size.x-78.
	if not hover_name.is_empty():
		draw_string(font,Vector2(x,26),hover_name,HORIZONTAL_ALIGNMENT_LEFT,maxf(1,limit-x),16,Color("ffd28d"))
	else:
		for item in [["heading","你"],["flag","目标"],["pin","标点"],["ladder","出入口"]]:
			var width=font.get_string_size(item[1],HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
			if x+16+width>limit: break
			if item[0]=="heading": heading(Vector2(x,20),Vector2.UP,Color("8feaff"))
			else: Signs.stamp(self,Vector2(x,20),item[0],18,Color("ffbc91") if item[0]=="flag" else PAPER)
			draw_string(font,Vector2(x+16,26),item[1],HORIZONTAL_ALIGNMENT_LEFT,-1,15,PAPER)
			x+=48+width
		if not lower and x+185<limit and camera_layer():
			for state in [true,false]:
				draw_circle(Vector2(x,20),9,PAPER,state,-1 if state else 1.5,true)
				Signs.stamp(self,Vector2(x,20),"cctv",14,INK if state else PAPER)
				draw_string(font,Vector2(x+16,26),"已装监控" if state else "安装点",HORIZONTAL_ALIGNMENT_LEFT,-1,15,PAPER)
				x+=104
	draw_string(font,Vector2(size.x-64,26),"×%.1f"%zoom,HORIZONTAL_ALIGNMENT_RIGHT,49,16,PAPER)
	Print.ruler(self,font,factor(),lower)

func below() -> bool:
	return chapter.map.to_local(chapter.game.local_player.global_position).y<-.5 if layer<0 else layer==1
func toggle_layer():
	layer=0 if below() else 1; refresh_readback(); queue_redraw()
func _ready():
	clip_contents=true; mouse_filter=Control.MOUSE_FILTER_STOP; mouse_force_pass_scroll_events=false
	zoom=chapter.handbook.map_zoom; center=chapter.handbook.map_center
	if not chapter.Layout.active(chapter): return
	displayed_layer=Label.new()
	displayed_layer.name="MapDisplayedLayer"
	displayed_layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	displayed_layer.add_theme_font_size_override("font_size",16)
	displayed_layer.position=Vector2(143,0)
	displayed_layer.size=Vector2(80,HEADER)
	displayed_layer.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	add_child(displayed_layer)
	refresh_origin()
	fit_on_open=chapter.handbook.map_frame_request
	chapter.handbook.map_frame_request=false
	if below() and zoom<2 and not fit_on_open: locate()
	var shift=preload("res://scripts/campaign/campaign_space.gd").offset(chapter,"B02")
	station_offset=Vector2(shift.x,shift.z)
	station_survey=Forecourt.surveyed(chapter.map,station_offset)
	street_blocks=atlas.buildings
	district_blocks=atlas.buildings
	if chapter.map.has_node("Buildings/ParkLodges"):
		street_blocks=atlas.buildings.filter(func(b):return b.id!="A05")
		street_blocks.append_array(Lodges.SITES)
	if chapter.targets.has(Motors.DESK):
		street_blocks=street_blocks+[Motors.SITE]
		district_blocks=district_blocks+[Motors.SITE]
	sheet_bounds=Rect2(Vector2.ZERO,Vector2.ZERO)
	# Retain only cartographic land use / road shapes, never object silhouettes.
	for group in [[atlas.surfaces,surfaces],[atlas.get("underground",[]),underground]]:
		for row in group[0]:
			if row.get("kind","") in ["fence","paint"]: continue
			var points=PackedVector2Array()
			for at in row.points:
				var position_2d=Vector2(at[0],at[1])
				points.append(position_2d)
				sheet_bounds=sheet_bounds.expand(position_2d)
			group[1].append({"points":points,"kind":row.get("kind","wall")})
	for b in atlas.buildings:
		var bounds=Rect2(b.bounds_min[0],b.bounds_min[2],b.bounds_size[0],b.bounds_size[2])
		if bounds.has_area(): sheet_bounds=sheet_bounds.merge(bounds)
	if not Print.streets: Print.streets=Print.print_layer(surfaces)
	if not Print.tunnels: Print.tunnels=Print.print_layer(underground)
	if collect_stops(): fit_on_open=true
	if Survey.active(chapter) and chapter.handbook.map_route_mode=="task" and chapter.handbook.tracked_place.is_empty() and chapter.handbook.tracked_job.is_empty():
		fit_on_open=true
	# Looking up a companion frames its floor without replacing a tracked
	# errand, route or shared pin. Subsequent map opens follow the player.
	var focus: Vector3=chapter.handbook.map_focus_request
	if focus.is_finite():
		layer=1 if focus.y<-.5 else 0
		center=Vector2(focus.x,focus.z); zoom=6.
		persist()

func _process(delta):
	route_clock+=delta
	if route_clock>=.75: route_clock=0; update_route()
	redraw_clock+=delta
	if redraw_clock>=.1: redraw_clock=0; refresh_readback(); queue_redraw()
func chart_center() -> Vector2:
	return Vector2(size.x*.5,(size.y+HEADER)*.5)
func print_scale() -> float:
	return maxf(.01,minf((size.x-58)/sheet_bounds.size.x,(size.y-HEADER-44)/sheet_bounds.size.y))
func factor() -> float: return print_scale()*zoom
func screen_point(at: Vector2) -> Vector2: return chart_center()+(at-center)*factor()
func map_point(at: Vector2) -> Vector2: return center+(at-chart_center())/factor()
func persist():
	fit_on_open=false
	if not is_equal_approx(chapter.handbook.map_zoom,zoom): zoom_changed.emit(zoom)
	chapter.handbook.map_zoom=zoom; chapter.handbook.map_center=center; queue_redraw()
func zoom_at(amount: float,point: Vector2):
	var next=clampf(zoom*amount,1,8)
	if is_equal_approx(next,zoom): return
	# A layout may restore the zoom before the first container sort. In
	# that frame there is no cursor anchor: preserve the saved world point.
	var relative=point-chart_center() if size.x>120 and size.y>150 else Vector2.ZERO
	center+=relative/print_scale()*(1./zoom-1./next)
	zoom=next
	clamp_center()
	persist()
func clamp_center():
	center=center.clamp(Vector2(atlas.bounds[0],atlas.bounds[1]),Vector2(atlas.bounds[0]+atlas.bounds[2],atlas.bounds[1]+atlas.bounds[3]))
func reset_view():
	zoom=1; center=sheet_bounds.get_center(); persist()
func chart_position(p) -> Vector3:
	var at=p.global_position
	if chapter.five_day.enabled(): at=chapter.five_day.fuel.passage.street(at)
	return chapter.map.to_local(at)

func locate():
	layer=-1
	var at=chart_position(chapter.game.local_player)
	center=Vector2(at.x,at.z); zoom=maxf(zoom,3)
	persist(); refresh_readback()

func collect_stops() -> bool:
	if not chapter.five_day.enabled(): return false
	var f=chapter.public.five_day
	if f.event!="D1-05" or f.done.has("map"): return false
	var task=chapter.State.FiveDay.find_task(chapter.public,"map")
	if task.is_empty() or not chapter.State.FiveDay.available(chapter.public,task): return false
	if not chapter.targets.has("shop") or not chapter.targets.has("home_door"): return false
	var home=chapter.map.to_local(chapter.targets.home_door.global_position)
	var shop=chapter.map.to_local(chapter.targets.shop.global_position)
	# Pin the real counter and the inside of the front door, not the centre
	# of a city block. The server still checks floor, support and clearance.
	stop_points={"home":Vector2(home.x,home.z-2.),"shop":Vector2(shop.x,shop.z)}
	return true

func fuel_visit() -> bool:
	return station_survey and chapter.public.get("five_day",{}).get("event","")=="D2-03"

func frame_route():
	fit_on_open=false
	var origin=chart_position(chapter.game.local_player)
	var bounds=Rect2(Vector2(origin.x,origin.z),Vector2.ZERO)
	var target_key=str(live_route.get("key",""))
	var survey=Survey.active(chapter) and chapter.handbook.map_route_mode=="task" and chapter.handbook.tracked_place.is_empty() and chapter.handbook.tracked_job.is_empty()
	var dealer=target_key==Motors.DESK or target_key.begins_with(Motors.BAY)
	if not dealer and stamping():
		layer=0
		for point in stop_points.values(): bounds=bounds.expand(point)
	else:
		layer=-1
		var target=live_route.get("final_goal",live_route.get("goal",Vector3.INF))
		if target.is_finite():
			var at=chapter.map.to_local(target)
			bounds=bounds.expand(Vector2(at.x,at.z))
		elif not survey:
			reset_view(); return
		if survey:
			# Keep both sheets in register when the player switches floors.
			for lower in [false,true]:
				for mark in Survey.points(chapter,lower): bounds=bounds.expand(mark.at)
		for point in route_points: bounds=bounds.expand(Vector2(point.x,point.z))
	# Fit both ends, every computed bend and the badges, not a guessed
	# fraction of a route. Never override a subsequent manual pan or zoom.
	# The street-scale cap hides a three-metre approach under two symbols.
	# Only an on-site leg gets the full existing zoom; keep the homeward fit.
	var near_station=fuel_visit() and origin.y>=-.5 and Forecourt.local_leg(live_route,bounds,station_offset)
	if near_station:
		bounds=bounds.expand(Forecourt.BAY+station_offset).expand(Forecourt.CALL+station_offset)
		if live_route.key in [Forecourt.Sheet.CLAIM,Forecourt.Sheet.CLOCK_FACE,Forecourt.Sheet.DESK]:
			bounds=bounds.expand(Forecourt.CLOCK+station_offset)
			bounds=bounds.expand(Forecourt.Sheet.LOUNGE.get_center()+station_offset)
	bounds=bounds.grow(2.5 if survey else 8.)
	center=bounds.get_center()
	var room=Vector2(size.x-138,size.y-HEADER-124)
	zoom=clampf(minf(room.x/bounds.size.x,room.y/bounds.size.y)/print_scale(),1.,8. if near_station or survey else 3.25)
	clamp_center()
	persist(); refresh_readback()

func draw_stops():
	if not stamping() or below(): return
	var f=chapter.public.five_day
	for key in stop_points:
		var original=badges.size()
		var marked=key in f.world.get("map_places",[])
		var title="住所" if key=="home" else "六一二便利店"
		badge(screen_point(stop_points[key]),key,title,true,16,Print.ORANGE if marked else INK)
		if badges.size()==original: continue
		badges[-1].stop=key
		stop_marks.append(badges[-1])

func pin_location(cursor: Vector2) -> Vector2:
	if not below():
		for mark in stop_marks:
			if cursor.distance_to(mark.point)<=mark.radius+3 or mark.get("label_rect",Rect2()).has_point(cursor):
				return stop_points[mark.stop]
	return map_point(cursor)

func legend() -> Array:
	if not chapter.Layout.active(chapter): return PLACES
	var rows=[]
	for b in district_blocks:
		if b.id!="A03": rows.append([b.id,b.title])
	return rows
static func location(at: Vector3) -> String:
	if at.y>=-.5:
		if absf(at.x-Motors.PLAZA.x)<10.9 and absf(at.z-Motors.PLAZA.z)<7.2:
			return "弧光 4S 店 · %dF"%clampi(roundi(at.y/Motors.RISE)+1,1,3)
		for lodge in Lodges.SITES:
			var roof=Rect2(lodge.bounds_min[0],lodge.bounds_min[2],lodge.bounds_size[0],lodge.bounds_size[2])
			# Include the apron where the dogs wait, not the lane between houses.
			var apron=2.6 if lodge.id=="BoardingHouse" else .7
			if roof.grow_individual(.1,.1,apron,.1).has_point(Vector2(at.x,at.z)): return lodge.title
	for b in atlas.buildings:
		if b.id=="A03": continue
		var rect=Rect2(b.bounds_min[0],b.bounds_min[2],b.bounds_size[0],b.bounds_size[2])
		if at.y<-.5 or not rect.grow(2).has_point(Vector2(at.x,at.z)): continue
		var floor_number=1
		if b.id=="A01": floor_number=clampi(1+roundi((at.y-Apartment.ORIGIN.y)/Apartment.STOREY),1,Apartment.FLOORS)
		elif b.id=="B01": floor_number=clampi(1+roundi(at.y/3.2),1,3)
		elif b.id=="A02" and at.y>3: floor_number=2
		return b.title+(" · "+"一二三四五六七"[floor_number-1]+"层" if floor_number>1 else "")
	return "地下通道" if at.y<-.5 else "槐荫里街区"
func _gui_input(event):
	if not chapter.Layout.active(chapter): return
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if event.pressed: zoom_at(1.25 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .8,event.position); chapter.game.sound.ui("adjust")
			accept_event()
		elif event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
			dragging=false
			var committed=chapter.request_map_pin(Vector2.ZERO,true)
			update_route()
			if committed is bool:
				if committed: chapter.game.sound.ui("cancel")
			else: chapter.game.sound.ui("tab")
			accept_event()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed: dragging=event.position.y>HEADER; travel=0
			else:
				if dragging and travel<6 and not event.canceled and event.position.y>HEADER and Rect2(Vector2.ZERO,size).has_point(event.position):
					var committed=chapter.request_map_pin(pin_location(event.position),false,1 if below() else 0)
					update_route()
					if committed is bool:
						if committed: chapter.game.sound.ui("confirm")
					else: chapter.game.sound.ui("tab")
				dragging=false
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		travel+=event.relative.length(); center-=event.relative/factor(); clamp_center(); persist(); accept_event()
func alarm_coverage() -> Array:
	var rows=[]
	if not is_instance_valid(chapter) or not chapter.five_day.enabled() or below(): return rows
	var f=chapter.public.five_day
	if f.event not in ["D4-02","D4-04"]: return rows
	var prep=chapter.five_day.preparation; var state=f.world.get("preparation",{})
	var fixed=chapter.targets.get("five_fixed_alarm")
	if (state.get("stock_received",false) or f.items.get("fixed_alarm",false)) and is_instance_valid(fixed):
		var energy=float(state.get("alarm_energy",100))
		rows.append({"kind":"fixed","at":chapter.map.to_local(fixed.global_position),"radius":prep.ALARM_RADIUS,"active":state.get("alarm_on",false) and energy>0,"label":"固定警报 · %s%%"%ceili(energy),"color":Color("b46b1e")})
	var robot=chapter.public.get("spiderbot",{}); var body=chapter.spiderbot.actor
	if robot.get("owned",false) and robot.get("paired",false) and not robot.get("packed",true) and not robot.get("destroyed",false) and is_instance_valid(body):
		var energy=float(robot.get("battery",0))
		rows.append({"kind":"robot","at":chapter.map.to_local(body.global_position),"radius":prep.robot.ALARM_RADIUS,"active":state.get("bot_alarm",false) and energy>0,"label":"机器狗 · %s%%"%ceili(energy),"color":Color("7352ac")})
	return rows
func draw_alarm_coverage(font):
	for row in alarm_coverage():
		var point=screen_point(Vector2(row.at.x,row.at.z)); var radius=float(row.radius)*factor(); var ink: Color=row.color
		if row.active: draw_circle(point,radius,Color(ink,.12),true,-1,true)
		draw_arc(point,radius,0,TAU,96,Color(ink,1.0 if row.active else .5),2.5 if row.active else 1.5,true)
		draw_circle(point,4,ink,true,-1,true)
		# Keep device readouts outside the cluster of cameras at the house.
		if not Rect2(Vector2.ZERO,size).has_point(point): continue
		var label=str(row.label)
		var extent=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,18)
		var side=-1 if row.kind=="robot" else 1
		var width=extent.x+53
		var x=point.x+54 if side>0 else point.x-54-width
		x=clampf(x,6,maxf(6,size.x-width-6))
		for shift in [-side*52,side*52,-side*94,side*94]:
			var box=Rect2(Vector2(x,point.y+shift-16),Vector2(width,34))
			if box.position.y<HEADER+2 or box.end.y>size.y-40: continue
			if occupied_labels.any(func(other): return other.intersects(box)): continue
			occupied_labels.append(box.grow(3))
			draw_line(point,box.get_center(),ink,2.0,true)
			draw_rect(box,Color("28282e"))
			draw_rect(Rect2(box.position,Vector2(5,34)),ink.lightened(.25))
			Signs.stamp(self,box.position+Vector2(22,17),"robot" if row.kind=="robot" else "alarm",21,ink.lightened(.55))
			draw_string(font,box.position+Vector2(40,24),label,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)
			break
func _draw():
	if not is_instance_valid(chapter) or not chapter.Layout.active(chapter): super._draw(); return
	var font=chapter.game.hud.theme.default_font
	var lower=below()
	occupied_labels.clear()
	badges.clear()
	hover_name=""
	pointer=preload("res://scripts/pad_caps.gd").pointer_at(self)
	stop_marks.clear()
	Print.draw_ground(self,lower,factor(),screen_point(Vector2.ZERO),street_blocks)
	var me=chapter.game.local_player
	var local=chart_position(me)
	var here=screen_point(Vector2(local.x,local.z))
	var look=chapter.map.global_basis.inverse()*(-me.global_basis.z)
	var ahead=Vector2(look.x,look.z).normalized()
	var apron=false
	var state={}
	if not lower and local.y>=-.5 and factor()>=10. and fuel_visit() and Forecourt.APRON.has_point(Vector2(local.x,local.z)-station_offset):
		state=chapter.public.five_day.world.get("fuel",{})
		apron=Forecourt.print_apron(self,factor(),state)
	if apron: draw_sight(here,ahead)
	var stop=draw_route(lower)
	# The end of the walk is in front of the object, not inside it. Don't
	# label a complete route to a station as a partial stage.
	if apron and not stop.is_finite() and not route_points.is_empty() and str(live_route.get("key","")).begins_with("five_fuel_"):
		var last=route_points[-1]
		var feet=screen_point(Vector2(last.x,last.z))
		if last.y>=-.5 and feet.distance_to(here)>21.:
			draw_circle(feet,6,DEST,true,-1,true)
			draw_circle(feet,3,PAPER,true,-1,true)
	if apron and stop.is_finite(): occupied_labels.append(Rect2(stop-Vector2(10,10),Vector2(20,20)))
	occupied_labels.append(Rect2(here-Vector2(15,15),Vector2(30,30)))
	occupied_labels.append(Rect2(8,size.y-45,Print.scale_m(factor())*factor()+23,38))
	draw_stops()
	if not external_readback: occupied_labels.append(Rect2(0,size.y-68,size.x,40))
	Survey.draw(self,font,lower,here)
	var key=str(live_route.get("key",""))
	var goal=Vector3.INF
	if live_route.has("goal") and not live_route.get("pin",false) and is_instance_valid(chapter.targets.get(key)):
		goal=chapter.map.to_local(live_route.goal if live_route.has("recover") else chapter.targets[key].global_position)
		goal.y=chapter.map.to_local(live_route.get("final_goal",live_route.goal)).y
	var point=screen_point(Vector2(goal.x,goal.z)) if goal.is_finite() else Vector2.INF
	var floor_hint=target_floor(goal,lower) if goal.is_finite() else ""
	var close_goal=goal.is_finite() and floor_hint.is_empty() and (goal.y<-.5)==(local.y<-.5) and point.distance_to(here)<24
	var annotated=Survey.active(chapter) and (goal.y<-.5)==lower and key in ["five_bypass_indicator","five_well_call","five_well_door","five_well_control","home_door"]
	if goal.is_finite() and not close_goal and not annotated:
		# Flattening the floors can put the destination directly under the player.
		# Keep the real point, but give the floor callout its own space.
		var title="目标" if floor_hint.is_empty() else "目标 · "+floor_hint
		var lead=Vector2.ZERO
		if apron and key==live_route.get("key","") and key.begins_with("five_fuel_"):
			title="领取窗" if key=="five_fuel_counter" else live_route.title
			# Stand the flag clear of the handle or the two physical buttons.
			if key=="five_fuel_cart": lead=Vector2.LEFT
			if key in [Forecourt.Sheet.CLAIM,Forecourt.Sheet.CLOCK_FACE]: lead=Vector2.LEFT
			if key==Forecourt.Sheet.DESK: lead=Vector2.RIGHT
		badge(point,"flag",title,true,14,DEST,false,lead)
	for id in chapter.map_pins:
		var pin=chapter.map_pins[id]
		var world=chapter.handbook.map_pin_position(pin)
		if not world.is_finite(): continue
		var at=chapter.map.to_local(world)
		if (at.y<-.5)!=lower: continue
		var own=str(id)==str(chapter.game.multiplayer.get_unique_id())
		badge(screen_point(Vector2(at.x,at.z)),"pin","我的标点" if own else str(pin.get("name","队友"))+" 标点",true,12,Color("156a7b"))
	for id in chapter.game.players:
		var p=chapter.game.players[id]
		var at=chart_position(p)
		var label="你" if p==me else str(chapter.game.roster.get(id,{}).get("name","队友"))
		if (at.y<-.5)!=lower: label+=" · "+("地下" if at.y<-.5 else "地面")
		if p==me:
			if label!="你": map_label(font,here,label,INK,15)
		else: badge(screen_point(Vector2(at.x,at.z)),"person",label,true,11,Color("395c83"))
	var pets=chapter.public.get("companions",{})
	for pet_id in pets:
		var at=pets[pet_id].position
		if (at[1]<-.5)!=lower: continue
		var caption=chapter.State.Companions.label(pet_id,pets[pet_id],chapter.game.multiplayer.get_unique_id())
		badge(screen_point(Vector2(at[0],at[2])),"dog",caption,true,10,Color("764984"))
	draw_alarm_coverage(font)
	landmarks(lower,apron)
	camera_marks(lower)
	if apron: Forecourt.notes(self,font,stop,state)
	draw_badges(font)
	if apron: Forecourt.legends(self,font,state)
	else: draw_sight(here,ahead)
	draw_circle(here,15,DEST if close_goal else PAPER,true,-1,true)
	draw_circle(here,12,Color("132d3e"),true,-1,true)
	heading(here,ahead,Color("8feaff"))
	draw_key(font,lower)
	if not external_readback:
		draw_rect(Rect2(4,size.y-65,size.x-8,34),INK)
		draw_string(font,Vector2(12,size.y-42),route_text,HORIZONTAL_ALIGNMENT_LEFT,size.x-24,14,Color.WHITE)
