extends "res://scripts/campaign/legacy_phone_map.gd"
## Geometry is baked from the playable scene; no per-frame scene scans.
static var atlas: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/huaiyin-v6-cartography.json"))
const COLORS={"road":"ffffff","paving":"d2ccc3","paint":"a6ab91","fence":"939c9e","park":"c8beb0"}
const HEADER=36.
const PAPER=Color("f9f3e7")
const INK=Color("25383c")
const DEST=Color("b34523")
const Apartment=preload("res://scripts/campaign/huaiyin_apartment.gd")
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
	return {"layer":"地下通道" if lower else "地面层","title":title,"distance":distance,"note":" · ".join(notes),"symbol":"phone" if live_route.get("mobile",false) else Signs.symbol(str(live_route.get("key","")))}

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

func vacant(box: Rect2) -> bool:
	if box.position.y<HEADER+3 or not Rect2(Vector2.ZERO,size).grow(-3).encloses(box): return false
	for used in occupied_labels:
		if box.intersects(used): return false
	return true

func map_label(font,at: Vector2,value: String,color: Color=INK,radius: float=12):
	if not Rect2(Vector2.ZERO,size).has_point(at): return
	var w=ceilf(font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
	var reach=radius+3
	for offset in [Vector2(-w*.5,reach+9),Vector2(-w*.5,-reach-9),Vector2(reach+1,0),Vector2(-w-reach-1,0),Vector2(reach,reach),Vector2(-w-reach,reach),Vector2(reach,-reach),Vector2(-w-reach,-reach)]:
		var center=(at+offset).round()
		var box=Rect2(center-Vector2(3,11),Vector2(w+6,22))
		if not vacant(box): continue
		occupied_labels.append(box)
		draw_string_outline(font,center+Vector2(0,6),value,HORIZONTAL_ALIGNMENT_LEFT,-1,16,5,PAPER)
		draw_string(font,center+Vector2(0,6),value,HORIZONTAL_ALIGNMENT_LEFT,-1,16,color)
		return

# Reserve symbols first. A leader keeps a displaced sign connected to its
# real location; clicking still uses map coordinates, never the label box.
func badge(at: Vector2,kind: String,caption: String,show_name: bool=true,radius: float=12,force_color: Color=Color.TRANSPARENT,hollow: bool=false):
	if not Rect2(Vector2.ZERO,size).has_point(at) or at.y<HEADER: return
	var ink=Signs.ink(kind) if force_color==Color.TRANSPARENT else force_color
	var span=Vector2.ONE*(radius+2)
	var shifts=[Vector2.ZERO,Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2(-1,-1),Vector2(1,1),Vector2(-1,1),Vector2(1,-1)]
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

func landmarks(lower: bool):
	# The live gate assemblies include the shifted north and south passages.
	if not lower:
		for b in atlas.buildings:
			if not Signs.SITES.has(b.id): continue
			var at=Vector2(b.bounds_min[0]+b.bounds_size[0]*.5,b.bounds_min[2]+b.bounds_size[2]*.5)
			var detail=b.id in ["A07","A08"]
			badge(screen_point(at),Signs.SITES[b.id],b.title,not detail or zoom>=1.5,10 if detail else 13)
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
		var hot=point.distance_to(pointer)<=mark.radius+3
		if hot:
			hover_name=mark.title
			draw_circle(point,mark.radius+5,Color(mark.ink,.28),true,-1,true)
		draw_circle(point+Vector2(0,1.5),mark.radius+1.5,Color("1a23283d"),true,-1,true)
		draw_circle(point,mark.radius+1.5,PAPER,true,-1,true)
		draw_circle(point,mark.radius,mark.ink,not mark.hollow,1.8 if mark.hollow else -1,true)
		Signs.stamp(self,point,mark.kind,mark.radius*1.55,mark.ink if mark.hollow else PAPER)
		if mark.caption: map_label(font,point,mark.title,INK,mark.radius+2)

func draw_route(lower: bool):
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

func camera_marks(lower: bool):
	var views=chapter.Layout.camera_views(chapter)
	var cameras=chapter.public.get("cameras",{})
	var cluster=Vector2.ZERO
	var count=0
	var fitted=0
	for key in views:
		var view=views[key]
		var at=chapter.map.to_local(view[0])
		if (at.y<-.5)!=lower: continue
		var point=screen_point(Vector2(at.x,at.z))
		var installed=cameras.has(key)
		if zoom<2.4:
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

func draw_key(font,lower: bool):
	draw_rect(Rect2(0,0,size.x,HEADER),INK)
	Signs.stamp(self,Vector2(20,18),"north",20,PAPER)
	draw_string(font,Vector2(36,24),"北    /    槐荫里    "+("地下通道" if lower else "地面层"),HORIZONTAL_ALIGNMENT_LEFT,-1,16,PAPER)
	if not hover_name.is_empty():
		draw_string(font,Vector2(240,24),hover_name,HORIZONTAL_ALIGNMENT_LEFT,maxf(1,size.x-310),16,Color("ffd28d"))
	elif size.x>=640:
		var keys=[["heading","你"],["flag","目标"],["pin","标点"],["ladder","出入口"]]
		var x=246.
		for item in keys:
			if item[0]=="heading": heading(Vector2(x,18),Vector2.UP,Color("8feaff"))
			else: Signs.stamp(self,Vector2(x,18),item[0],18,Color("ffe1ae") if item[0]=="flag" else PAPER)
			draw_string(font,Vector2(x+15,24),item[1],HORIZONTAL_ALIGNMENT_LEFT,-1,15,PAPER)
			x+=47+item[1].length()*15
		if not lower and x+265<size.x:
			for state in [true,false]:
				draw_circle(Vector2(x,18),9,PAPER,state,-1 if state else 1.5,true)
				Signs.stamp(self,Vector2(x,18),"cctv",14,INK if state else PAPER)
				draw_string(font,Vector2(x+14,24),"已装监控" if state else "安装点",HORIZONTAL_ALIGNMENT_LEFT,-1,15,PAPER)
				x+=99
	draw_string(font,Vector2(size.x-60,24),"×%.1f"%zoom,HORIZONTAL_ALIGNMENT_LEFT,-1,16,PAPER)
	var length=20*factor()
	draw_line(Vector2(12,size.y-15),Vector2(12+length,size.y-15),INK,2)
	for x in [12,12+length]: draw_line(Vector2(x,size.y-20),Vector2(x,size.y-14),INK,2)
	draw_string(font,Vector2(12,size.y-23),"20 m",HORIZONTAL_ALIGNMENT_LEFT,-1,14,INK)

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
			var committed=chapter.request_map_pin(Vector2.ZERO,true)
			chapter.game.sound.ui(("cancel" if committed else "error") if committed is bool else "tab")
			accept_event()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed: dragging=true; travel=0
			else:
				if dragging and travel<6 and event.position.y>HEADER:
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
	pointer=get_local_mouse_position()
	draw_rect(Rect2(Vector2.ZERO,size),Color("d2dedb") if lower else Color("ece6da"))
	# A survey grid gives the underground passages some scale away from the roads.
	if lower:
		var step=20*factor()
		if step<=0: return
		var zero=screen_point(Vector2.ZERO)
		for x in range(ceili((size.x+step)/step)):
			var u=fposmod(zero.x,step)+step*x
			draw_line(Vector2(u,0),Vector2(u,size.y),Color("3655631c"))
		for y in range(ceili((size.y+step)/step)):
			var v=fposmod(zero.y,step)+step*y
			draw_line(Vector2(0,v),Vector2(size.x,v),Color("3655631c"))
		for row in underground: painted(row.points,Color("607a86"))
	else:
		for row in surfaces: painted(row.points,Color(COLORS[row.kind]))
		for b in atlas.buildings:
			var rect=Rect2(screen_point(Vector2(b.bounds_min[0],b.bounds_min[2])),Vector2(b.bounds_size[0],b.bounds_size[2])*factor())
			if not rect.has_area() or b.id=="residents": continue
			var color=Signs.ink(Signs.SITES[b.id]).lerp(PAPER,.74) if Signs.SITES.has(b.id) else Color("dad6cd")
			draw_rect(rect,color)
			draw_rect(rect,Color("655f5844"),false,1)
	draw_route(lower)
	var me=chapter.game.local_player
	var local=chapter.map.to_local(me.global_position)
	var here=screen_point(Vector2(local.x,local.z))
	occupied_labels.append(Rect2(here-Vector2(15,15),Vector2(30,30)))
	occupied_labels.append(Rect2(6,size.y-40,20*factor()+14,34))
	if not external_readback: occupied_labels.append(Rect2(0,size.y-68,size.x,40))
	var key=chapter.handbook.destination()
	var goal=Vector3.INF
	if chapter.handbook.map_route_mode!="pin" and is_instance_valid(chapter.targets.get(key)):
		goal=chapter.map.to_local(chapter.targets[key].global_position)
	var point=screen_point(Vector2(goal.x,goal.z)) if goal.is_finite() else Vector2.INF
	var close_goal=goal.is_finite() and (goal.y<-.5)==(local.y<-.5) and point.distance_to(here)<24
	if goal.is_finite() and not close_goal:
		# Flattening the floors can put the destination directly under the player.
		# Keep the real point, but give the floor callout its own space.
		var title="目标" if (goal.y<-.5)==lower else ("目标 · 地下" if goal.y<-.5 else "目标 · 地面")
		badge(point,"flag",title,true,14,DEST)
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
		var at=chapter.map.to_local(p.global_position)
		var label="你" if p==me else str(chapter.game.roster.get(id,{}).get("name","队友"))
		if (at.y<-.5)!=lower: label+=" · "+("地下" if at.y<-.5 else "地面")
		if p==me:
			if label!="你": map_label(font,here,label,INK,15)
		else: badge(screen_point(Vector2(at.x,at.z)),"person",label,true,11,Color("395c83"))
	for pet in chapter.public.get("companions",{}).values():
		if (pet.position[1]<-.5)==lower: badge(screen_point(Vector2(pet.position[0],pet.position[2])),"dog","犬",true,10,Color("764984"))
	draw_alarm_coverage(font)
	landmarks(lower)
	camera_marks(lower)
	draw_badges(font)
	var look=chapter.map.global_basis.inverse()*(-me.global_basis.z)
	var ahead=Vector2(look.x,look.z).normalized()
	draw_circle(here,15,DEST if close_goal else PAPER,true,-1,true)
	draw_circle(here,12,Color("132d3e"),true,-1,true)
	heading(here,ahead,Color("8feaff"))
	draw_key(font,lower)
	if not external_readback:
		draw_rect(Rect2(4,size.y-65,size.x-8,34),INK)
		draw_string(font,Vector2(12,size.y-42),route_text,HORIZONTAL_ALIGNMENT_LEFT,size.x-24,14,Color.WHITE)
