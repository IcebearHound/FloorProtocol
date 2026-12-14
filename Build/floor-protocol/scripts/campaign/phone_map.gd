extends "res://scripts/campaign/legacy_phone_map.gd"
## Geometry is baked from the playable scene; no per-frame scene scans.
static var atlas: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/huaiyin-v6-cartography.json"))
const COLORS={"road":"ffffff","paving":"d2ccc3","paint":"a6ab91","fence":"939c9e","park":"c8beb0"}
var zoom=1.0
var center=Vector2(10,-2.5)
var dragging=false
var travel=0.0
var redraw_clock=0.0
var surfaces=[]
var underground=[]
var layer=-1
var occupied_labels=[]
var route_points=PackedVector3Array()
var route_clock=1.0
var route_text="选择任务或点击地图标点"
var external_readback=false
var live_route={}
var last_readback={}
signal readback_changed(row: Dictionary)

func update_route():
	route_points.clear()
	if not chapter.Layout.active(chapter): return
	live_route=chapter.handbook.navigation_route()
	if live_route.status=="ready":
		for point in live_route.path: route_points.append(chapter.map.to_local(point))
	refresh_readback()

func route_readback() -> Dictionary:
	var lower=below()
	var status=str(live_route.get("status","empty"))
	var title=str(live_route.get("title","选择任务或点击地图标点"))
	var distance="%s m"%roundi(live_route.distance) if status=="ready" else ""
	var notes: PackedStringArray=[]
	if live_route.get("staged",false) and status=="ready":
		# The drawn line may stop at a closed door or lift. Its length
		# is the next leg, never the distance to the named destination.
		notes.append("先到接近点  ·  "+distance)
		var here=chapter.game.local_player.global_position
		distance="直线 %d m"%roundi(here.distance_to(live_route.final_goal))
	if status=="waiting": notes.append("正在准备路线")
	elif status=="unreachable": notes.append("无可行步行路线")
	var goal: Vector3=live_route.get("final_goal",live_route.get("goal",Vector3.INF))
	if goal.is_finite():
		var target_lower=chapter.map.to_local(goal).y<-.5
		if target_lower!=lower: notes.append("目标在地下" if target_lower else "目标在地面")
	return {"layer":"地下通道" if lower else "地面层","title":title,"distance":distance,"note":" · ".join(notes)}

func refresh_readback():
	if not chapter.Layout.active(chapter): return
	var row=route_readback()
	var parts: PackedStringArray=[row.title]
	if not row.distance.is_empty(): parts.append(row.distance)
	if not row.note.is_empty(): parts.append(row.note)
	route_text=" · ".join(parts)
	if row==last_readback: return
	last_readback=row
	readback_changed.emit(row)
func map_label(font,at: Vector2,value: String,color: Color=Color("#29272c")):
	if not Rect2(Vector2.ZERO,size).has_point(at): return
	var extent=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,17)
	for offset in [Vector2(-extent.x*.5,-7),Vector2(-extent.x*.5,20),Vector2(12,5),Vector2(-extent.x-12,5),Vector2(-extent.x*.5,-30),Vector2(-extent.x*.5,43),Vector2(-extent.x*.5,-53),Vector2(24,28),Vector2(-extent.x-24,28)]:
		var baseline=at+offset
		var bounds=Rect2(baseline-Vector2(4,20),extent+Vector2(8,6))
		if bounds.position.y<26 or not Rect2(Vector2.ZERO,size).encloses(bounds): continue
		if occupied_labels.any(func(other): return other.intersects(bounds)): continue
		occupied_labels.append(bounds)
		draw_string_outline(font,baseline,value,HORIZONTAL_ALIGNMENT_LEFT,-1,17,4,Color("#f3ebe0"))
		draw_string(font,baseline,value,HORIZONTAL_ALIGNMENT_LEFT,-1,17,color)
		return
func below() -> bool:
	return chapter.map.to_local(chapter.game.local_player.global_position).y<-.5 if layer<0 else layer==1
func toggle_layer():
	layer=0 if below() else 1; refresh_readback(); queue_redraw()
func _ready():
	clip_contents=true; mouse_filter=Control.MOUSE_FILTER_STOP; mouse_force_pass_scroll_events=false
	zoom=chapter.handbook.map_zoom; center=chapter.handbook.map_center
	if chapter.Layout.active(chapter) and below() and zoom<2: locate()
	# Retain only cartographic land use / road shapes, never object silhouettes.
	for group in [[atlas.surfaces,surfaces],[atlas.get("underground",[]),underground]]:
		for row in group[0]:
			if row.get("kind","") in ["fence","paint"]: continue
			var points=PackedVector2Array()
			for at in row.points: points.append(Vector2(at[0],at[1]))
			group[1].append({"points":points,"kind":row.get("kind","wall")})
func _process(delta):
	route_clock+=delta
	if route_clock>=.75: route_clock=0; update_route()
	redraw_clock+=delta
	if redraw_clock>=.1: redraw_clock=0; refresh_readback(); queue_redraw()
func factor() -> float: return minf((size.x-28)/float(atlas.bounds[2]),(size.y-38)/float(atlas.bounds[3]))*zoom
func screen_point(at: Vector2) -> Vector2: return size*.5+(at-center)*factor()
func map_point(at: Vector2) -> Vector2: return center+(at-size*.5)/factor()
func persist():
	chapter.handbook.map_zoom=zoom; chapter.handbook.map_center=center; queue_redraw()
func zoom_at(amount: float,point: Vector2):
	var before=map_point(point); zoom=clampf(zoom*amount,1,8); center+=before-map_point(point); clamp_center(); persist()
func clamp_center(): center=center.clamp(Vector2(atlas.bounds[0],atlas.bounds[1]),Vector2(atlas.bounds[0]+atlas.bounds[2],atlas.bounds[1]+atlas.bounds[3]))
func reset_view(): zoom=1; center=Vector2(atlas.bounds[0]+atlas.bounds[2]*.5,atlas.bounds[1]+atlas.bounds[3]*.5); persist()
func locate():
	layer=-1
	var at=chapter.map.to_local(chapter.game.local_player.global_position); center=Vector2(at.x,at.z); zoom=maxf(zoom,3); persist(); refresh_readback()
func legend() -> Array:
	if not chapter.Layout.active(chapter): return PLACES
	var rows=[]
	for b in atlas.buildings:
		if b.id!="A03": rows.append([b.id,b.title])
	return rows
static func location(at: Vector3) -> String:
	for b in atlas.buildings:
		if b.id=="A03": continue
		var rect=Rect2(b.bounds_min[0],b.bounds_min[2],b.bounds_size[0],b.bounds_size[2])
		if at.y>=-.5 and rect.grow(2).has_point(Vector2(at.x,at.z)): return b.title+(" · 二层" if b.id in ["A01","A02","A03"] and at.y>3 else "")
	return "地下通道" if at.y<-.5 else "槐荫里街区"
func _gui_input(event):
	if not chapter.Layout.active(chapter): return
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if event.pressed: zoom_at(1.25 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .8,event.position); chapter.game.sound.ui("adjust")
			accept_event()
		elif event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
			var committed=chapter.request_map_pin(Vector2.ZERO,true)
			chapter.game.sound.ui(("cancel" if committed else "error") if committed is bool else "tab")
			accept_event()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed: dragging=true; travel=0
			else:
				if dragging and travel<6 and event.position.y>23:
					chapter.handbook.map_route_mode="pin"
					var committed=chapter.request_map_pin(map_point(event.position),false,1 if below() else 0)
					update_route()
					if committed is bool:
						if committed: chapter.game.sound.ui("confirm")
					else: chapter.game.sound.ui("tab")
				dragging=false
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		travel+=event.relative.length(); center-=event.relative/factor(); clamp_center(); persist(); accept_event()
func painted(points: PackedVector2Array,color: Color):
	var projected=PackedVector2Array()
	for p in points: projected.append(screen_point(p))
	draw_colored_polygon(projected,color)
func dot(at: Vector3,color: Color,label: String,font):
	var point=screen_point(Vector2(at.x,at.z)); draw_circle(point,4,color)
	if not label.is_empty(): map_label(font,point,label,color)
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
		var width=extent.x+28
		var x=point.x+54 if side>0 else point.x-54-width
		x=clampf(x,6,maxf(6,size.x-width-6))
		for shift in [-side*52,side*52,-side*94,side*94]:
			var box=Rect2(Vector2(x,point.y+shift-16),Vector2(width,34))
			if box.position.y<28 or box.end.y>size.y-40: continue
			if occupied_labels.any(func(other): return other.intersects(box)): continue
			occupied_labels.append(box.grow(3))
			draw_line(point,box.get_center(),ink,2.0,true)
			draw_rect(box,Color("28282e"))
			draw_rect(Rect2(box.position,Vector2(5,34)),ink.lightened(.25))
			draw_string(font,box.position+Vector2(15,24),label,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)
			break
func _draw():
	if not is_instance_valid(chapter) or not chapter.Layout.active(chapter): super._draw(); return
	var font=chapter.game.hud.theme.default_font
	occupied_labels.clear()
	draw_rect(Rect2(Vector2.ZERO,size),Color("e5dfd5"))
	var lower=below()
	var selected=chapter.handbook.destination()
	var goal=chapter.map.to_local(chapter.targets[selected].global_position) if chapter.targets.has(selected) else Vector3.INF
	var me=chapter.map.to_local(chapter.game.local_player.global_position)
	var me_point=screen_point(Vector2(me.x,me.z))
	var goal_point=screen_point(Vector2(goal.x,goal.z)) if goal.is_finite() else Vector2.INF
	var close_marks=goal.is_finite() and (goal.y<-.5)==(me.y<-.5) and goal_point.distance_to(me_point)<17
	# Reserve the actual marker footprints before laying out any text.
	occupied_labels.append(Rect2(me_point-Vector2(9,9),Vector2(18,18)))
	if goal.is_finite(): occupied_labels.append(Rect2(goal_point-Vector2(12,12),Vector2(24,24)))
	for row in [] if lower else surfaces:
		if row.kind=="fence":
			var points=row.points; var a=points[0].lerp(points[3],.5); var b=points[1].lerp(points[2],.5)
			draw_line(screen_point(a),screen_point(b),Color(COLORS.fence),1.5)
		else: painted(row.points,Color(COLORS[row.kind]))
	for i in 0 if lower else atlas.buildings.size():
		var b=atlas.buildings[i]
		var rect=Rect2(screen_point(Vector2(b.bounds_min[0],b.bounds_min[2])),Vector2(b.bounds_size[0],b.bounds_size[2])*factor())
		var color=Color("b4c0c7") if b.id=="A02" else Color("cdb9a6") if b.id=="A05" else Color("c9c5c1")
		if b.id!="park": draw_rect(rect,color)
		draw_rect(rect,Color("a39b92"),false,1)
	var views=chapter.Layout.camera_views(chapter)
	for view in views.values():
		var at=chapter.map.to_local(view[0])
		if (at.y<-.5)==lower:
			occupied_labels.append(Rect2(screen_point(Vector2(at.x,at.z))-Vector2(8,7),Vector2(16,14)))
	draw_alarm_coverage(font)
	# Names are placed after all shapes, so later buildings cannot cover labels.
	if not lower:
		for b in atlas.buildings:
			if b.id=="A03": continue
			if str(b.id).begins_with("T") or b.id in ["residents","bus_stop"] or float(b.bounds_size[0])<.1: continue
			if zoom<1.5 and b.id in ["A07","A08","A09"]: continue
			var at=Vector2(b.bounds_min[0]+b.bounds_size[0]*.5,b.bounds_min[2]+b.bounds_size[2]*.5)
			map_label(font,screen_point(at),str(b.title))
		for region in [[Vector2(-9,-41),"小区北门"],[Vector2(27,-1),"小区东门"],[Vector2(-45,-1),"小区西门"],[Vector2(-9,39),"小区南门"]]: map_label(font,screen_point(region[0]),region[1],Color("#655d57"))
	if lower:
		for row in underground: painted(row.points,Color("607a86"))
	for i in range(1,route_points.size()):
		if (route_points[i-1].y<-.5)!=lower or (route_points[i].y<-.5)!=lower: continue
		var a=screen_point(Vector2(route_points[i-1].x,route_points[i-1].z)); var b=screen_point(Vector2(route_points[i].x,route_points[i].z))
		draw_line(a,b,Color.WHITE,8,true); draw_line(a,b,Color("965137"),5,true)
	for key in views:
		var view=views[key]; var at=chapter.map.to_local(view[0])
		if (at.y<-.5)!=lower: continue
		var point=screen_point(Vector2(at.x,at.z)); var installed=chapter.public.get("cameras",{}).has(key)
		var color=Color("925039") if installed else Color("66778a")
		draw_rect(Rect2(point-Vector2(5,4),Vector2(10,8)),color,installed,-1 if installed else 2)
		var direction=(view[1]-view[0]); var look=Vector2(direction.x,direction.z).normalized()
		draw_line(point,point+look*15,color,2,true)
		if zoom>=4 or point.distance_to(get_local_mouse_position())<14: map_label(font,point,chapter.Layout.camera_label(key),color)
	for entry in atlas.get("accesses",[]):
		if entry.id=="A03_Bathroom": continue
		var at=entry.tunnel if lower else entry.surface; var point=screen_point(Vector2(at[0],at[1]))
		draw_rect(Rect2(point-Vector2(3,3),Vector2(6,6)),Color("f4d58d"),false,1.5)
		if zoom>=2: map_label(font,point,entry.title,Color("#594a3e"))
	if goal.is_finite():
		var ink=Color("#8f4b32")
		if close_marks: draw_arc(goal_point,15,0,TAU,24,ink,3,true)
		else:
			draw_circle(goal_point,12,Color("fff8e9"),true,-1,true)
			draw_circle(goal_point,10,ink,true,-1,true)
			draw_circle(goal_point,5,Color("ffd09b"),true,-1,true)
		if not close_marks: map_label(font,goal_point,"目标"+(" · 地下" if goal.y<-.5 else " · 地面") if (goal.y<-.5)!=lower else "目标",ink)
	for pet in chapter.public.get("companions",{}).values():
		var at=Vector3(pet.position[0],pet.position[1],pet.position[2])
		if (at.y<-.5)==lower: dot(at,Color("d6acec"),"犬",font)
	for id in chapter.game.players:
		var p=chapter.game.players[id]; var at=chapter.map.to_local(p.global_position)
		var label="你" if p==chapter.game.local_player else str(chapter.game.roster.get(id,{}).get("name","队友"))
		if (at.y<-.5)!=lower: label+=" · "+("地下" if at.y<-.5 else "地面")
		if p==chapter.game.local_player:
			var point=screen_point(Vector2(at.x,at.z))
			var look=chapter.map.global_basis.inverse()*(-p.global_basis.z)
			var ahead=Vector2(look.x,look.z).normalized()
			var across=ahead.orthogonal()
			draw_circle(point,11,Color("#1b2937"),true,-1,true)
			draw_colored_polygon(PackedVector2Array([point+ahead*14,point+across*7-ahead*6,point-ahead*3,point-across*7-ahead*6]),Color("#b0ebff"))
			if label!="你": map_label(font,point,label,Color("#34495a"))
		else: dot(at,Color("#556e8b"),label,font)
	for pin in chapter.map_pins.values():
		var point=chapter.handbook.map_pin_position(pin)
		if not point.is_finite(): continue
		var at=chapter.map.to_local(point)
		if (at.y<-.5)!=lower: continue
		var p=screen_point(Vector2(at.x,at.z)); draw_arc(p,7,0,TAU,16,Color("8bc9ff"),2); draw_line(p-Vector2(10,0),p+Vector2(10,0),Color("8bc9ff"),1)
	draw_rect(Rect2(0,0,size.x,23),Color("393537"))
	draw_string(font,Vector2(10,16),("北 ↑  槐荫里 / 地下通道" if lower else "北 ↑     ▲ 你    ■ 已装监控    □ 安装点    槐荫里 / 地面层")+"    ×%.1f"%zoom,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("f5ecde"))
	var length=20*factor(); draw_line(Vector2(12,size.y-15),Vector2(12+length,size.y-15),Color("#4a4644"),2)
	draw_string(font,Vector2(12,size.y-21),"20 m",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#403c39"))
	if not external_readback:
		draw_rect(Rect2(4,size.y-65,size.x-8,34),Color("#302c2d"))
		draw_string(font,Vector2(12,size.y-42),route_text,HORIZONTAL_ALIGNMENT_LEFT,size.x-24,14,Color.WHITE)
