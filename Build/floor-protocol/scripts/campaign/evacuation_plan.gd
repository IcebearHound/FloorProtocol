extends Control
## An instrument, not a second floor layout. The doors, recovery targets,
## team and walking trace all come from the live world / local guide.
const Ink=preload("res://scripts/registry_skin.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Section=preload("res://scripts/campaign/safe07_terrace_key.gd")
const Levels=Section.L
const Sheet=preload("res://scripts/campaign/safe07_map_key.gd")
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
	"交收":Vector2(-25.64,-10.66),"转运廊":Vector2(15.,-22.7),
	"出库":Vector2(-7.,-51.88),"诊疗":Vector2(4.72,-31.92),"人事":Vector2(-17.,-34.62),
	"护理":Vector2(22.02,-38.93),"一室":Vector2(31.36,-42.),"二室":Vector2(31.36,-37.),
	"缓冲":Vector2(29.33,-31.24),"泵组":Vector2(7.,-56.8),"调卷":Vector2(-14.1,-44.97)
}
# Each leader terminates on the near edge of its own room. Ordered in
# survey north to south, never by objective order or player progress.
const WEST={
	"dense":Vector2(-23.6,-50.9),"office":Vector2(-19.8,-32.),"卷宗分拣":Vector2(-30.4,-20.1),
	"archive":Vector2(-22.4,-14.3),"hub":Vector2(-6.42,-8.1),"holding":Vector2(-33.9,-3.6),
	"reception":Vector2(-15.81,7.4),"elevator":Vector2(-3.,17.2)
}
const EAST={
	"pump":Vector2(15.88,-53.),"ward":Vector2(32.95,-41.9),"净水机房":Vector2(18.2,-37.45),
	"medical":Vector2(12.05,-27.12),"power":Vector2(25.93,-14.82),"货运厅":Vector2(17.72,-.58),
	"security":Vector2(13.93,2.34),"supply":Vector2(24.47,4.9),
	"supply_campaign":Vector2(21.,6.),"lounge":Vector2(16.98,17.02)
}
const CLERK=Color("564a3f")
const STACKS=Color("434453")
const CLINIC=Color("315a86")
const PLANT=Color("3a5278")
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
var labels={}
var banks={}
var room_hover=""
var focus=""
var home: Vector2
var last_target=""
var stroke=PackedVector2Array()
var controls=[]
signal chosen(key: String)
signal spotlight(key: String)

const FacilityDrawing=preload("res://scripts/campaign/safe07_facility_drawing.gd")
var drawing
var floors=Section.new()

func setup(g):
	guide=g.guidance
	drawing=FacilityDrawing.survey(g.world)
	home=drawing.extent.get_center()
	name="EvacuationPlan"
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents=true
	mouse_force_pass_scroll_events=false
	size_flags_horizontal=SIZE_EXPAND_FILL
	size_flags_vertical=SIZE_EXPAND_FILL
	custom_minimum_size=Vector2(560,560)
	accessibility_name="三层设施剖面图。选楼层定位，点图标追踪，点房名放大，滚轮缩放，按住左键平移。"
	mouse_exited.connect(hover.bind(""))
	guide.update_route()
	for area in g.world.layout.zones:
		if not ROOMS.has(area.id): continue
		var bounds=Rect2(area.poly[0],Vector2.ZERO)
		for point in area.poly: bounds=bounds.expand(point)
		labels[area.id]={"title":ROOMS[area.id],"poly":area.poly,"bounds":bounds,"frame":bounds}
	for area in g.world.layout.passage_names:
		if not Sheet.keys.has(area.title): continue
		var b=area.bounds
		# Print once on the main bay, but frame all its connected spans,
		# including the hoist and the passage to the north pump return.
		var coverage=b
		if labels.has(area.title):
			var first=labels[area.title]
			coverage=first.frame.merge(b)
			first.frame=coverage
			if first.bounds.get_area()>=b.get_area(): continue
		var shape=PackedVector2Array([b.position,Vector2(b.end.x,b.position.y),b.end,Vector2(b.position.x,b.end.y)])
		labels[area.title]={"title":area.title,"poly":shape,"bounds":b,"frame":coverage}
	for i in 4:
		var tool=Button.new()
		tool.name=["ReducePlan","FramePlan","EnlargePlan","FrameRoute"][i]
		tool.accessibility_name=["缩小地图","显示全图","放大地图","查看当前路线"][i]
		tool.tooltip_text=tool.accessibility_name
		Signs.decorate(tool,["minus","fit","plus","route"][i],21)
		tool.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		for state in ["normal","hover","pressed","disabled"]:
			var skin=StyleBoxFlat.new()
			skin.bg_color=Color("31548c") if state in ["hover","pressed"] else Color("142949")
			skin.border_color=Sheet.BORDER if i!=3 else HONEY
			skin.set_border_width_all(1)
			skin.set_corner_radius_all(10)
			tool.add_theme_stylebox_override(state,skin)
			tool.add_theme_color_override("icon_"+state+"_color",Color(DIM,.42) if state=="disabled" else HONEY if i==3 else PAPER)
		if i==3: tool.pressed.connect(frame_route)
		else: tool.pressed.connect(magnify.bind(i-1))
		tool.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		tool.mouse_entered.connect(hover.bind(""))
		add_child(tool)
		var left=-184.+i*43.
		tool.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
		tool.offset_top=-53; tool.offset_bottom=-14
		tool.offset_left=left; tool.offset_right=left+39.
		controls.append(tool)
	floors.build(self)
	last_target=guide.selected
	resized.connect(frame)
	frame()

func bank_width() -> float:
	return clampf((size.x-412.)*.34,64.,112.)

func base_scale() -> float:
	# Fit the real outline, including the car and the northern bypass.
	var available=size-Vector2(2.*(bank_width()+8.),102.)
	return minf(available.x/drawing.extent.size.x,available.y/drawing.extent.size.y)

func project(point: Vector3) -> Vector2:
	point=Levels.public_pin(point)
	return origin+Vector2(point.x,point.z)*plan_scale

func unproject(at: Vector2) -> Vector2:
	return (at-origin)/plan_scale

func frame():
	if size.x<100. or size.y<100.: return
	plan_scale=base_scale()*zoom
	var reach=(drawing.extent.size*plan_scale-size)*.5+Vector2(152,124)
	reach=reach.max(Vector2(85,85))
	pan=Vector2.ZERO if zoom<=1. else pan.clamp(-reach,reach)
	origin=size*.5-home*plan_scale+pan
	if controls.size()==4:
		controls[0].disabled=zoom<=1.
		controls[2].disabled=zoom>=MAX_ZOOM
		controls[1].tooltip_text="显示全图  ·  %.1f×"%zoom
	queue_redraw()

func magnify(step: float,anchor:=Vector2.INF):
	if size.x<100. or size.y<100. or down!=Vector2.INF: return
	if anchor==Vector2.INF:
		var job=guide.current()
		anchor=project(job.pos) if not job.is_empty() else size*.5
		if not Rect2(Vector2.ZERO,size).has_point(anchor): anchor=size*.5
	floors.select(0)
	var before=unproject(anchor)
	zoom=clampf(zoom*pow(1.32,step),1.,MAX_ZOOM) if step!=0 else 1.
	hover("")
	pan=anchor-size*.5-(before-home)*base_scale()*zoom
	frame()

func frame_region(bounds: Rect2):
	floors.select(0)
	var usable=size-Vector2(72,119)
	var fit=usable/bounds.size.max(Vector2.ONE)
	zoom=clampf(minf(fit.x,fit.y)/base_scale(),1.,MAX_ZOOM)
	pan=(home-bounds.get_center())*base_scale()*zoom
	hover("")
	frame()

func frame_route():
	var player=guide.game.local_player
	if not is_instance_valid(player): return
	var person=Levels.public_pin(player.global_position)
	var bounds=Rect2(Vector2(person.x,person.z),Vector2.ZERO)
	var job=guide.current()
	if not job.is_empty():
		bounds=bounds.expand(Vector2(job.pos.x,job.pos.z))
		if guide.routed:
			for i in range(guide.turns.start,guide.route_points.size()):
				bounds=bounds.expand(guide.route_points[i])
	frame_region(bounds)

func reveal_target():
	var key=guide.selected
	if key==last_target: return
	last_target=key
	floors.select(0)
	if zoom<=1. or guide.current().is_empty(): return
	var at=project(guide.current().pos)
	if not Rect2(Vector2(60,67),size-Vector2(154,159)).has_point(at):
		pan+=size*.5-at
		frame()

func pick(at: Vector2) -> String:
	if not Rect2(Vector2.ZERO,size).has_point(at): return ""
	if custody.has_area() and custody.has_point(at): return "supply_campaign"
	if room_at(at)!="": return ""
	var best=19.
	var key=""
	for id in pins:
		var dist=at.distance_to(pins[id])
		if dist<best:
			best=dist
			key=id
	return key

func room_at(at: Vector2) -> String:
	if zoom<=1.:
		for id in banks:
			if banks[id].has_point(at): return id
	return ""

func hover(key: String,id: String=""):
	mouse_default_cursor_shape=CURSOR_POINTING_HAND if key!="" or id!="" else CURSOR_DRAG if zoom>1. else CURSOR_ARROW
	if key==pointing and id==room_hover: return
	room_hover=id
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
		else: hover(pick(event.position),room_at(event.position))
	elif event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if event.pressed: magnify((1. if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1.)*maxf(.04,event.factor),event.position)
			accept_event()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				start_pan=pan; down=event.position; dragged=false
			elif down!=Vector2.INF:
				var pin=pick(event.position)
				var room_id=room_at(event.position)
				var confirm=not dragged and pin!="" and pin==pick(down)
				var enlarge=not dragged and room_id!="" and room_id==room_at(down)
				down=Vector2.INF; dragged=false
				if confirm: chosen.emit(pin)
				elif enlarge: frame_region(labels[room_id].frame)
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

func paint(id: String) -> Color:
	if floors.chosen and ROOMS.has(id) and Levels.department(id)!=floors.chosen: return Color("18263f")
	if id==room_hover: return Color("4778b4")
	if id==focus: return Color("735438")
	match id:
		"elevator","reception","lounge","hub": return CLERK
		"power","pump","supply","货运厅","净水机房": return PLANT
		"medical","ward": return CLINIC
		"archive","holding","dense","office","卷宗分拣": return STACKS
	return Sheet.FLOOR

func diagram(layout,transform: Transform2D):
	Sheet.grid(self,origin,plan_scale)
	var lines=transform*drawing.shell
	var weight=clampf(plan_scale*.21,1.6,4.)
	if not lines.is_empty(): draw_multiline(lines,Color("081329"),weight+5.,true)
	for corridor in layout.corridors:
		draw_colored_polygon(transform*corridor,Sheet.PASSAGE)
	for part in layout.passage_names:
		draw_rect(Rect2(origin+part.bounds.position*plan_scale,part.bounds.size*plan_scale),paint(part.title))
	for area in layout.zones:
		var poly: PackedVector2Array=transform*area.poly
		draw_colored_polygon(poly,paint(area.id))
	# Zone boundaries identify missions, not walls. Drawing their outlines
	# would put a solid bar across every new passage into the annexes.
	FacilityDrawing.Details.draw(self,drawing.fittings,origin,plan_scale)
	Section.stairs(self,origin,plan_scale)
	if not lines.is_empty(): draw_multiline(lines,Color("c7d2df"),weight,true)
	# Follow each sliding leaf, including the wider double entry doors.
	for gate in layout.portals:
		if not guide.game.world.doors.has(gate.key): continue
		var door=guide.game.world.doors[gate.key]
		var at=project(gate.pos)
		var tangent=gate.normal.orthogonal()*plan_scale*.5
		var side=tangent*door.opening_width
		draw_line(at-side,at+side,Sheet.PASSAGE,weight+1.,true)
		var ink=ALARM if door.locked else Sheet.OPEN if door.opened else Sheet.LEAF
		for leaf in door.leaves:
			var center=project(leaf.global_position)
			var half=tangent*leaf.get_aabb().size.z
			draw_line(center-half,center+half,ink,maxf(1.9,weight-.2),true)
		if door.locked and plan_scale>=11.:
			draw_circle(at,9.,BLUEPRINT,true,-1.,true)
			Signs.stamp(self,at,"lock",14.,ALARM)

# The carbon impression stops in the margin behind the west wall.
# It cannot be clicked or used for routing; no room or person is revealed.
func missing_flight():
	if floors.chosen not in [0,3] or not guide.west_signal(): return
	var run=Levels.STRAIGHTS[1]
	var end=origin+Vector2(run.x,run.z)*plan_scale
	var step=Vector2(run.sign*plan_scale,0.)
	var gap=Vector2.DOWN*maxf(4.,run.span*plan_scale*.77)
	var beat=fmod(Time.get_ticks_msec()*.001,3.6)
	var opened=guide.game.state.section_file.has("opened")
	var flash=exp(-4.*beat)+exp(-5.*absf(beat-1.34))
	var red=Color("ff865f").lerp(Color("ffe3b1"),.55*flash)
	var opacity=.9 if opened else .58+.39*flash
	for flight in (2 if opened else 1):
		var a=end+step*(run.first+flight*(Levels.RUN+run.mid))
		var b=a+step*Levels.RUN
		for side in [-1,1]:
			draw_line(a+gap*side,b+gap*side,Color("1a1132"),3.6,true)
			draw_line(a+gap*side,b+gap*side,Color(red,opacity),1.6,true)
		var count=12 if plan_scale>=13. else 6
		for i in count+1:
			var at=a.lerp(b,float(i)/count)
			draw_line(at-gap,at+gap,Color(red,opacity*(1.-.44*i/count)),1.2,true)
	draw_arc(end,3.5+9.*flash,0.,TAU,26,Color(red,.85-.50*flash),1.6,true)
	if opened: draw_dashed_line(end,end+step*(run.first+Levels.RUN*2+run.mid),red,1.5,4.,true,true)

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

func prepare_trace(start: Vector2,transform: Transform2D):
	stroke.clear()
	var job=guide.current()
	if job.is_empty(): return
	if guide.routed and guide.route_points.size()>guide.turns.start+1:
		stroke=transform*ink_path()
		stroke[0]=start

# Let short rows relax towards their rooms. Pack from both ends so that
# neither the lift nor B-07 can fall under a button on a short display.
func compose_bank(shore: Dictionary,right: bool):
	var width=bank_width()
	var entries=[]
	var end=size.y-64.
	for id in shore:
		var parcel=id=="supply_campaign"
		if parcel:
			if not guide.entries.any(func(job):return job.key=="supply_campaign"): continue
		elif not labels.has(id): continue
		var w=minf(width,76.) if parcel else width
		var h=w if parcel else maxf(19.,w*.25)
		var center=origin+shore[id]*plan_scale
		var box=Rect2(size.x-w-7. if right else 7.,center.y-h*.5,w,h)
		entries.append({"id":id,"box":box})
	for i in range(entries.size()-1,-1,-1):
		var box: Rect2=entries[i].box
		box.position.y=minf(box.position.y,end-box.size.y)
		end=box.position.y-7.
		entries[i].box=box
	var top=53. if right else 83.
	for entry in entries:
		var box: Rect2=entry.box
		box.position.y=roundf(maxf(top,box.position.y))
		top=box.end.y+7.
		if entry.id=="supply_campaign": custody=box
		else: banks[entry.id]=box

func leaders():
	for id in banks:
		var right=EAST.has(id)
		var box=banks[id]
		var tip=origin+(EAST[id] if right else WEST[id])*plan_scale
		var edge=Vector2(box.position.x-2. if right else box.end.x+2.,box.get_center().y)
		var elbow=edge.move_toward(Vector2(tip.x,edge.y),minf(absf(edge.x-tip.x)*.56,absf(edge.y-tip.y)+8.))
		var tint=TEAL if id==room_hover else HONEY if id==focus else DIM
		draw_polyline(PackedVector2Array([tip,Vector2(elbow.x,tip.y),edge]),Color(tint,.88 if id in [room_hover,focus] else .47),1.2,true)
		draw_circle(tip,2.5,tint,true,-1.,true)
		if id in [room_hover,focus]:
			draw_line(edge-Vector2(0,box.size.y*.45),edge+Vector2(0,box.size.y*.45),tint,3.,true)
		var pos=WEST.get(id,EAST.get(id,Vector2.ZERO))
		var number=Levels.terrace(pos.x,pos.y)
		Sheet.caption(self,box,labels[id].title,Section.tint(number))
		draw_line(box.position+Vector2(2,0),box.position+Vector2(box.size.x-2,0),Section.tint(number),2.)
	if not custody.has_area(): return
	var key="supply_campaign"
	var at=pins[key]
	var color=HONEY if guide.selected==key else TEAL
	var target=Vector2(custody.position.x-3.,custody.get_center().y)
	var link=Vector2(lerpf(at.x,target.x,.56),at.y)
	draw_polyline(PackedVector2Array([at,link,target]),Color(color,.8),1.65,true)
	Sheet.custody_tag(self,custody,Color.WHITE if key in [guide.selected,pointing,row_hover] else Color("d4dfef"))

func reserved_corners() -> Array:
	return [Rect2(0,0,89,80),Rect2(0,size.y-60,117,60),Rect2(size-Vector2(195,62),Vector2(195,62)),Rect2(size.x*.5-172.,0.,344.,50.)]+Section.stamps(origin,plan_scale)

func distribute(start: Vector2):
	# Resolve a busy desk from the target outwards. A short hairline
	# always leads back to the real spot, never into a name or a control.
	pins.clear()
	var occupied=[start]
	for player in guide.game.players.values():
		if not player.captured and not player.hidden: occupied.append(project(player.position))
	var page=Rect2(Vector2(17,17),size-Vector2(34,34))
	var reserved=reserved_corners()+banks.values()
	if custody.has_area(): reserved.append(custody)
	var entries=guide.entries.duplicate()
	entries.sort_custom(func(a,b):return a.key<b.key)
	for job in entries:
		if job.key==guide.selected: entries.erase(job); entries.push_front(job); break
	for job in entries:
		var at=project(job.pos)
		var slot=at
		if Rect2(Vector2.ZERO,size).has_point(at):
			var fallback=false
			for i in 37:
				var r=0. if i==0 else 33. if i<=12 else 50. if i<=24 else 69.
				var p=at+Vector2.UP.rotated((i-1)*TAU/12.)*r
				if not page.has_point(p): continue
				if reserved.any(func(box):return box.grow(16.).has_point(p)): continue
				if occupied.any(func(other):return p.distance_squared_to(other)<31.*31.): continue
				if not fallback:
					fallback=true
					slot=p
				if job.key!=guide.selected and crosses_ink(Rect2(p-Vector2(13,13),Vector2(26,26))): continue
				slot=p
				break
		if slot!=at:
			var tint=HONEY if job.key==guide.selected else Color("b2c7e0af")
			draw_circle(at,2.3,tint)
			draw_line(slot,at,tint,1.45,true)
		pins[job.key]=slot
		occupied.append(slot)

func crosses_ink(rect: Rect2) -> bool:
	for i in range(1,stroke.size()):
		if Rect2(stroke[i-1],Vector2.ZERO).expand(stroke[i]).intersects(rect,true): return true
	return false

func caption_clear(rect: Rect2,safe: Rect2,blocked: Array) -> bool:
	return safe.encloses(rect) and not blocked.any(func(r):return r.intersects(rect)) and not crosses_ink(rect.grow(4.))

func label_rooms(start: Vector2):
	# At room scale, place the generated name tabs inside the drawing,
	# giving the live trace, current position and every actionable pin priority.
	var paper=Rect2(Vector2(5,6),size-Vector2(10,12))
	var blocked=reserved_corners()
	for part in drawing.landmarks:
		blocked.append(Rect2(origin+part.position*plan_scale,part.size*plan_scale).grow(2.))
	for at in pins.values()+[start]: blocked.append(Rect2(at-Vector2(17,17),Vector2(34,34)))
	for player in guide.game.players.values():
		if player.captured or player.hidden: continue
		var at=project(player.position)
		if at.distance_to(start)>38.: blocked.append(Rect2(at-Vector2(73,34),Vector2(146,46)))
	var order=labels.keys()
	if labels.has(focus): order.erase(focus); order.push_front(focus)
	for id in order:
		var area=labels[id]
		if floors.chosen and ROOMS.has(id) and Levels.department(id)!=floors.chosen: continue
		var span=Vector2(clampf(plan_scale*6.2,80.,116.),0.)
		span.y=span.x*.25
		var center=origin+area.bounds.get_center()*plan_scale
		for offset in [Vector2.ZERO,Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2(-1,-1),Vector2(1,1),Vector2(1,-1),Vector2(-1,1),Vector2(0,2),Vector2(0,-2),Vector2(0,-2.65),Vector2(0,2.65)]:
			var mid=(center+offset*Vector2(span.x*.38,span.y+6.)).round()
			var zone=Rect2(mid-span*.5,span)
			if not caption_clear(zone,paper,blocked): continue
			if not Geometry2D.is_point_in_polygon(unproject(mid),area.poly): continue
			blocked.append(zone.grow(3.))
			Sheet.caption(self,zone,area.title)
			break
	if plan_scale<13.: return
	for title in DETAIL_CAPTIONS:
		var here=(origin+DETAIL_CAPTIONS[title]*plan_scale).round()
		var bounds=Rect2(here-Vector2(38,9.5),Vector2(76,19))
		if not caption_clear(bounds,paper,blocked): continue
		blocked.append(bounds.grow(3.))
		Sheet.caption(self,bounds,title,Color("c2d3ed"))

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
		if main: draw_arc(at,18.,0.,TAU,40,tint,1.5,true)
		draw_circle(at,14. if main or hot else 12.,tint if main else Color("0b171f"),true,-1.,true)
		draw_arc(at,14. if main or hot else 12.,0.,TAU,42,tint,2. if main or hot else 1.,true)
		Signs.stamp(self,at,symbol(entry.key),19 if main else 16,BLUEPRINT if main else tint)

func people(p,start: Vector2):
	for other in guide.game.players.values():
		if p==other or other.captured or other.hidden: continue
		var at=project(other.position)
		Sheet.ally(self,at,other,at.distance_to(start)>38.)
	Sheet.compass_pointer(self,start,Vector2(-sin(p.yaw),-cos(p.yaw)))

func _draw():
	var game=guide.game; var p=game.local_player
	if not is_instance_valid(p) or not guide.campaign_facility() or size.x<100.: return
	var layout=game.world.layout; var job=guide.current()
	focus=""
	if not job.is_empty():
		var department=layout.at(job.pos)
		focus=department.title if department.id=="corridor" else department.id
	var transform=Transform2D(0.,Vector2.ONE*plan_scale,0.,origin)
	var start=project(p.global_position)
	draw_rect(Rect2(Vector2.ZERO,size),BLUEPRINT)
	diagram(layout,transform)
	missing_flight()
	banks.clear(); custody=Rect2()
	if zoom<=1.:
		compose_bank(WEST,false)
		compose_bank(EAST,true)
	prepare_trace(start,transform)
	distribute(start)
	if zoom<=1.: leaders()
	if stroke.size()>1:
		Sheet.route(self,stroke)
		draw_dashed_line(stroke[-1],project(job.pos),HONEY,2.,4.,true,true)
	if zoom>1.: label_rooms(start)
	markers()
	people(p,start)
	Sheet.legend(self,false,plan_scale,5 if zoom<=1.6 else 2)
	floors.status(self,p)
