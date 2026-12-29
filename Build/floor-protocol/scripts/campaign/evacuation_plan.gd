extends Control
## An instrument, not a second floor layout. The doors, recovery targets,
## team and walking trace all come from the live world / local guide.
const Ink=preload("res://scripts/registry_skin.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Sheet=preload("res://scripts/campaign/safe07_map_key.gd")
const Number=Ink.INDEX
const PAPER=Sheet.PAPER
const HONEY=Sheet.GOLD
const TEAL=Sheet.AQUA
const BLUEPRINT=Sheet.GROUND
const DIM=Sheet.DIM
const ALARM=Sheet.ALERT
const ROOMS={"pump":"循环泵房","dense":"密集库","medical":"医务","power":"配电","office":"办公区","ward":"隔离病区","archive":"档案室","supply":"设备","reception":"接待处","lounge":"休息室","security":"安保","hub":"观察厅","elevator":"电梯","holding":"核验"}
const DETAIL_CAPTIONS={
	"留观":Vector2(-6,14.7),"回执":Vector2(-13.67,4.44),"监控":Vector2(8.99,3.04),
	"更衣":Vector2(11.,10.),"清点":Vector2(22.4,-.17),"茶水":Vector2(8.89,17.96),
	"机组":Vector2(15.09,-15.),"开关柜":Vector2(22.31,-15.2),"封存":Vector2(-17.,-8.58),
	"交收":Vector2(-25.64,-10.66),"装卸廊":Vector2(-11.67,-22.),"转运廊":Vector2(15.,-22.7),
	"出库":Vector2(-7.,-51.88),"诊疗":Vector2(4.72,-31.92),"人事":Vector2(-17.,-34.62),
	"护理":Vector2(22.02,-38.93),"一室":Vector2(31.36,-42.),"二室":Vector2(31.36,-37.),
	"缓冲":Vector2(29.33,-31.24),"泵组":Vector2(7.,-56.8),"调卷":Vector2(-14.1,-44.97)
}
const HOME=Vector2(0.,-19.5)
const MAX_ZOOM=3.5
var guide
var pointing=""
var row_hover=""
var custody=Rect2()
var pins: Dictionary={}
var plan_scale=1.
var origin=Vector2.ZERO
var zoom=1.
var pan=Vector2.ZERO
var start_pan=Vector2.ZERO
var down=Vector2.INF
var dragged=false
var redraw_at=0
var labels=[]
var last_target=""
var stroke=PackedVector2Array()
var controls=[]
signal chosen(key: String)
signal spotlight(key: String)

const FacilityDrawing=preload("res://scripts/campaign/safe07_facility_drawing.gd")
var drawing

func setup(g):
	guide=g.guidance
	drawing=FacilityDrawing.survey(g.world)
	name="EvacuationPlan"
	clip_contents=true
	mouse_force_pass_scroll_events=false
	size_flags_horizontal=SIZE_EXPAND_FILL
	size_flags_vertical=SIZE_EXPAND_FILL
	custom_minimum_size=Vector2(560,560)
	accessibility_name="设施层平面图，点图标追踪。滚轮缩放，按住左键平移。"
	mouse_exited.connect(hover.bind(""))
	guide.update_route()
	for area in g.world.layout.zones:
		if not ROOMS.has(area.id): continue
		var bounds=Rect2(area.poly[0],Vector2.ZERO)
		for point in area.poly: bounds=bounds.expand(point)
		labels.append({"id":area.id,"poly":area.poly,"center":bounds.get_center()})
	for i in 3:
		var tool=Button.new()
		tool.text=["−","全图","+"][i]
		tool.name=["ReducePlan","FramePlan","EnlargePlan"][i]
		tool.accessibility_name=["缩小地图","显示全图","放大地图"][i]
		tool.add_theme_font_size_override("font_size",16 if i==1 else 25)
		tool.pressed.connect(magnify.bind(i-1))
		tool.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		tool.mouse_entered.connect(hover.bind(""))
		add_child(tool)
		var left=[-190.,-138.,-62.][i]
		tool.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
		tool.offset_top=-59; tool.offset_bottom=-16
		tool.offset_left=left; tool.offset_right=left+(68 if i==1 else 44)
		controls.append(tool)
	last_target=guide.selected
	resized.connect(frame)
	frame()

func factor() -> float:
	return minf((size.x-102.)/74.,(size.y-59.)/84.)*zoom

func project(point: Vector3) -> Vector2:
	return origin+Vector2(point.x,point.z)*plan_scale

func unproject(at: Vector2) -> Vector2:
	return (at-origin)/plan_scale

func frame():
	if size.x<100. or size.y<100.: return
	plan_scale=factor()
	var reach=(Vector2(74,84)*plan_scale-size)*.5+Vector2(94,97)
	reach=reach.max(Vector2.ZERO)
	pan=Vector2.ZERO if zoom<=1. else pan.clamp(-reach,reach)
	origin=size*.5-HOME*plan_scale+pan
	if controls.size()==3:
		controls[0].disabled=zoom<=1.
		controls[2].disabled=zoom>=MAX_ZOOM
	queue_redraw()

func magnify(step: float,anchor:=Vector2.INF):
	if size.x<100. or size.y<100. or down!=Vector2.INF: return
	if anchor==Vector2.INF:
		var job=guide.current()
		anchor=project(job.pos) if not job.is_empty() else size*.5
		if not Rect2(Vector2.ZERO,size).has_point(anchor): anchor=size*.5
	var before=unproject(anchor)
	zoom=clampf(zoom*pow(1.32,step),1.,MAX_ZOOM) if step!=0 else 1.
	hover("")
	pan=anchor-size*.5-(before-HOME)*factor()
	frame()

func reveal_target():
	var key=guide.selected
	if key==last_target: return
	last_target=key
	if zoom<=1. or guide.current().is_empty(): return
	var at=project(guide.current().pos)
	if not Rect2(Vector2(60,67),size-Vector2(154,159)).has_point(at):
		pan+=size*.5-at
		frame()

func pick(at: Vector2) -> String:
	if not Rect2(Vector2.ZERO,size).has_point(at): return ""
	if custody.has_area() and custody.has_point(at): return "supply_campaign"
	var best=19.
	var key=""
	for id in pins:
		var dist=at.distance_to(pins[id])
		if dist<best:
			best=dist
			key=id
	return key

func hover(key: String):
	mouse_default_cursor_shape=CURSOR_POINTING_HAND if not key.is_empty() else CURSOR_DRAG if zoom>1. else CURSOR_ARROW
	if key==pointing: return
	pointing=key
	spotlight.emit(key)
	queue_redraw()

func _gui_input(event: InputEvent):
	if event is InputEventMouseMotion:
		if down!=Vector2.INF and (dragged or event.position.distance_squared_to(down)>25.):
			dragged=true
			hover("")
			pan=start_pan+event.position-down
			frame()
			accept_event()
		else: hover(pick(event.position))
	elif event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if event.pressed: magnify((1. if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1.)*maxf(.04,event.factor),event.position)
			accept_event()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				start_pan=pan; down=event.position; dragged=false
			elif down!=Vector2.INF:
				var pin=pick(event.position)
				var confirm=not dragged and pin!="" and pin==pick(down)
				down=Vector2.INF; dragged=false
				if confirm: chosen.emit(pin)
			accept_event()
	elif event is InputEventMagnifyGesture:
		magnify(log(maxf(.01,event.factor))/log(1.32),event.position)
		accept_event()

func _process(_delta):
	if not is_visible_in_tree(): return
	if Time.get_ticks_msec()>=redraw_at:
		redraw_at=Time.get_ticks_msec()+40
		reveal_target()
		queue_redraw()

func diagram(layout,zone_id: String,transform: Transform2D):
	for corridor in layout.corridors:
		draw_colored_polygon(transform*corridor,Sheet.PASSAGE)
	for area in layout.zones:
		var poly: PackedVector2Array=transform*area.poly
		var here=zone_id==area.id
		draw_colored_polygon(poly,Color("684b31") if here else Sheet.FLOOR)
	Sheet.grid(self,origin,plan_scale)
	# Zone boundaries identify missions, not walls. Drawing their outlines
	# would put a solid bar across every new passage into the annexes.
	if not drawing.shell.is_empty(): draw_multiline(transform*drawing.shell,FacilityDrawing.Details.INK.wall,maxf(1.35,plan_scale*.18),true)
	FacilityDrawing.Details.draw(self,drawing.fittings,origin,plan_scale)
	# Leave a gap in each real portal. Brass strokes are the actual
	# unopened leaves; open leaves withdraw to the hinge.
	for gate in layout.portals:
		var at=project(gate.pos)
		var side=gate.normal.orthogonal()*clampf(plan_scale*.85,5.,19.)
		draw_line(at-side,at+side,Sheet.PASSAGE,4.,true)
		if not guide.game.world.doors.has(gate.key): continue
		var leaf=guide.game.world.doors[gate.key]
		var ink=ALARM if leaf.locked else Sheet.LEAF
		if not leaf.opened: draw_line(at-side,at+side,ink,1.6,true)
		else: draw_line(at-side,at-side+gate.normal*side.length(),Sheet.OPEN,1.4,true)

func ink_path() -> PackedVector2Array:
	# The route solver samples every half metre. Anti-alias stair steps
	# inside a room, keeping both sides of every actual doorway exact.
	var begin=guide.turns.start
	var samples=guide.route_points.slice(begin)
	var ink=samples.duplicate()
	for i in range(1,samples.size()-1):
		if samples[i-1].direction_to(samples[i]).dot(samples[i].direction_to(samples[i+1]))<.6: continue
		ink[i]=samples[i].lerp((samples[i-1]+samples[i+1])*.5,.5)
	for gate in guide.turns.gates:
		for j in [gate.index-begin-1,gate.index-begin]:
			if j>=0 and j<ink.size(): ink[j]=samples[j]
	return ink

func trace(start: Vector2,transform: Transform2D):
	stroke.clear()
	var job=guide.current()
	if job.is_empty(): return
	if guide.routed and guide.route_points.size()>guide.turns.start+1:
		var path: PackedVector2Array=transform*ink_path()
		path[0]=start
		stroke=path
		Sheet.route(self,path)
		draw_dashed_line(path[-1],project(job.pos),HONEY,2.,4.,true,true)

func distribute(start: Vector2):
	# Never merge targets in a crowded room. Small displacements get a
	# hairline back to their recorded position; the selected pin is fixed.
	pins.clear()
	var occupied=[start]
	var entries=guide.entries.duplicate()
	entries.sort_custom(func(a,b):return a.key<b.key)
	for job in entries:
		if job.key==guide.selected: entries.erase(job); entries.push_front(job); break
	for job in entries:
		var at=project(job.pos)
		var slot=at
		for i in 25:
			if not occupied.any(func(other): return slot.distance_squared_to(other)<29.*29.): break
			slot=at+Vector2.UP.rotated(i*TAU/12.)*(31. if i<12 else 47.)
		if slot!=at:
			draw_circle(at,2.3,DIM)
			draw_line(slot,at,Color("a5c8c6af"),1.45,true)
		pins[job.key]=slot
		occupied.append(slot)

func crosses_ink(rect: Rect2) -> bool:
	for i in range(1,stroke.size()):
		if Rect2(stroke[i-1],Vector2.ZERO).expand(stroke[i]).intersects(rect,true): return true
	return false

func label_rooms(start: Vector2):
	var occupied=pins.values()
	occupied.append(start)
	# When panning a detail sheet, don't leave half a place name on a
	# cut edge or print it under the compass, scale or zoom controls.
	var paper=Rect2(Vector2(5,6),size-Vector2(10,12))
	var captions=[Rect2(0,0,84,77),Rect2(0,size.y-60,119,60),Rect2(size-Vector2(249,67),Vector2(249,67))]
	for area in labels:
		var caption=ROOMS[area.id]
		var box=Vector2(caption.length()*16+6,21)
		var center=origin+area.center*plan_scale
		for offset in [Vector2.ZERO,Vector2(0,-23),Vector2(0,23),Vector2(-26,0),Vector2(26,0),Vector2(-21,-18),Vector2(21,18),Vector2(21,-18),Vector2(-21,18),Vector2(0,35),Vector2(0,-35)]:
			var mid=(center+offset).round()
			var zone=Rect2(mid-box*.5,box)
			if not paper.encloses(zone): continue
			if not Geometry2D.is_point_in_polygon(unproject(mid),area.poly): continue
			if occupied.any(func(point):return zone.grow(13.).has_point(point)): continue
			if crosses_ink(zone.grow(4.)) or captions.any(func(r): return r.intersects(zone)): continue
			captions.append(zone.grow(3.))
			draw_rect(zone,Color(BLUEPRINT,.62))
			draw_string_outline(Ink.BODY,zone.position+Vector2(0,17),caption,HORIZONTAL_ALIGNMENT_CENTER,box.x,16,4,BLUEPRINT)
			draw_string(Ink.BODY,zone.position+Vector2(0,17),caption,HORIZONTAL_ALIGNMENT_CENTER,box.x,16,Color("d0e0da"))
			break
	if plan_scale<13.: return
	for title in DETAIL_CAPTIONS:
		var here=(origin+DETAIL_CAPTIONS[title]*plan_scale).round()
		var bounds=Rect2(here-Vector2(title.length()*7,9),Vector2(title.length()*14,19))
		if not paper.encloses(bounds): continue
		if captions.any(func(r):return r.intersects(bounds)): continue
		if occupied.any(func(point):return bounds.grow(14.).has_point(point)) or crosses_ink(bounds.grow(4.)): continue
		captions.append(bounds.grow(2.))
		draw_string_outline(Ink.BODY,bounds.position+Vector2(0,14),title,HORIZONTAL_ALIGNMENT_CENTER,bounds.size.x,14,4,BLUEPRINT)
		draw_string(Ink.BODY,bounds.position+Vector2(0,14),title,HORIZONTAL_ALIGNMENT_CENTER,bounds.size.x,14,DIM)

func symbol(key: String) -> String:
	if key in guide.game.facilities.VALVES: return "water"
	if key in preload("res://scripts/campaign/ninth_shift.gd").PRESS and guide.game.state.has("double_entry"): return "alarm"
	return Signs.symbol(key)

func markers():
	for entry in guide.entries:
		var at=pins[entry.key]
		var main=entry.key==guide.selected
		var hot=entry.key in [pointing,row_hover]
		var tint=ALARM if entry.key=="rescue" else HONEY if main else TEAL if hot else PAPER if not entry.optional else DIM
		if main or hot:
			draw_circle(at,22.+sin(Time.get_ticks_msec()*.005),Color(tint,.25),true,-1.,true)
		draw_circle(at,14. if main or hot else 12.,tint if main else Color("0b171f"),true,-1.,true)
		draw_arc(at,14. if main or hot else 12.,0.,TAU,42,tint,2. if main or hot else 1.,true)
		Signs.stamp(self,at,symbol(entry.key),19 if main else 16,BLUEPRINT if main else tint)
	custody=Rect2()
	if pins.has("supply_campaign") and zoom<=1.:
		custody=Rect2(size.x-111,38,93,67)
		var key="supply_campaign"
		var color=HONEY if guide.selected==key else TEAL
		var at=pins[key]
		var link=Vector2(custody.get_center().x,at.y)
		draw_polyline(PackedVector2Array([at+Vector2.RIGHT*14,link,Vector2(link.x,custody.end.y)]),Color(color,.72),1.5,true)
		draw_rect(custody,Color("223c3b") if pointing==key else Color("13272b"))
		draw_rect(custody,color,false,1.5)
		Signs.stamp(self,custody.position+Vector2(21,21),"parcel",20,color)
		draw_string(Number,custody.position+Vector2(32,29),"B-07",HORIZONTAL_ALIGNMENT_CENTER,55,21,color)
		draw_string(Ink.BODY,custody.position+Vector2(0,54),"寄存箱",HORIZONTAL_ALIGNMENT_CENTER,93,16,PAPER)

func people(p,start: Vector2):
	for other in guide.game.players.values():
		if p==other or other.captured or other.hidden: continue
		var at=project(other.position)
		Sheet.ally(self,at,other,at.distance_to(start)>38.)
	Sheet.compass_pointer(self,start,Vector2(-sin(p.yaw),-cos(p.yaw)))

func legend():
	draw_rect(Rect2(size-Vector2(249,67),Vector2(249,67)),Color(BLUEPRINT,.91))
	Sheet.legend(self,false,plan_scale,5 if zoom<=1.6 else 2)
	draw_string(Number,size-Vector2(241,30),"%.1f×"%zoom,HORIZONTAL_ALIGNMENT_CENTER,47,18,DIM)

func _draw():
	var game=guide.game; var p=game.local_player
	if not is_instance_valid(p) or not guide.campaign_facility() or size.x<100.: return
	var layout=game.world.layout; var job=guide.current()
	var zone_id="" if job.is_empty() else str(layout.at(job.pos).id)
	var transform=Transform2D(0.,Vector2.ONE*plan_scale,0.,origin)
	var start=project(p.global_position)
	draw_rect(Rect2(Vector2.ZERO,size),BLUEPRINT)
	diagram(layout,zone_id,transform)
	trace(start,transform)
	distribute(start)
	label_rooms(start)
	markers()
	people(p,start)
	legend()
