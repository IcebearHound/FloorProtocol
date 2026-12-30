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
const Air=preload("res://scripts/campaign/safe07_airlock.gd")
# At a room scale the UV die goes back inside its own outline. At fit,
# leave the floor clear and index the commonly used rooms in the margins.
const INDEX=[
	[],
	[["b1_04","dense","archive","holding","seal","b1_13","records","reception","elevator"],
	 ["security","b1_37","office","personnel","lounge","hub","verification","b1_31"]],
	[["b2_07","b2_08","medical","b2_27","b2_19","b2_21","treatment","b2_36"],
	 ["b2_42","nursing","b2_50","ward","b2_52","b2_53","b2_57","exhaust"]],
	[["b3_08","b3_09","supply","b3_13","power","b3_11","b3_16","b3_17"],
	 ["b3_32","b3_22","b3_25","pump","backflow","b3_27","pressure","fallback"]]
]
const PALETTE={
	"visit":Color("50443b"),"guard":Color("374b68"),"lock":Color("754033"),"file":Color("4a4251"),
	"staff":Color("354d71"),"ward":Color("354b6a"),"clean":Color("285783"),"sick":Color("623643"),
	"dry":Color("654631"),"svc":Color("394459"),"wet":Color("26517a"),"blind":Color("1b2536"),"shade":Color("19243f")
}
const MARKS=["","−06.30 m","−10.50 m","−14.70 m"]
const MAX_ZOOM=6.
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
var paths=[]
var legs=[]
var insets={}
var plates={}
var origins={}
var floor_cards={}
var stems={}
var overview: Rect2
var compact: bool
var selected_floor=1
var controls=[]
signal chosen(key: String)
signal spotlight(key: String)

const FacilityDrawing=preload("res://scripts/campaign/safe07_facility_drawing.gd")
var drawing
var floors=Section.new()

func setup(g):
	guide=g.guidance
	# All three plates have the same northing, easting and scale. Only
	# "全图" lays them out as separate bands on one strip of paper.
	for i in range(1,4):
		var plate=FacilityDrawing.survey(g.world,i)
		plates[i]=plate
		for area in plate.rooms: labels[area.id]=area
		var step=0. if i==1 else overview.end.y+7.-plate.extent.position.y
		insets[i]=Vector2(0.,step)
		var box=Rect2(plate.extent.position+insets[i],plate.extent.size)
		overview=box if i==1 else overview.merge(box)
	name="EvacuationPlan"
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents=true
	mouse_force_pass_scroll_events=false
	size_flags_horizontal=SIZE_EXPAND_FILL
	size_flags_vertical=SIZE_EXPAND_FILL
	custom_minimum_size=Vector2(560,560)
	accessibility_name="分层通行图。选楼层定位，点图标追踪，点房名放大，滚轮缩放，按住左键平移。"
	mouse_exited.connect(hover.bind(""))
	guide.update_route()
	for i in 4:
		var tool=Button.new()
		tool.name=["ReducePlan","FramePlan","EnlargePlan","FrameRoute"][i]
		tool.accessibility_name=["缩小地图","本页居中","放大地图","查看当前路线"][i]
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
	var p=guide.game.local_player
	show_deck(Levels.number(p.position) if is_instance_valid(p) and known(p) else 0)

func known(actor) -> bool:
	return FacilityDrawing.known(guide.game,actor)

func show_deck(index: int,retain:=false):
	floors.select(index)
	compact=index==0
	if not compact: selected_floor=index
	drawing=plates[selected_floor]
	home=overview.get_center() if compact else drawing.extent.get_center()
	if not retain: zoom=1.
	pan=Vector2.ZERO
	pins.clear(); banks.clear(); custody=Rect2()
	hover("")
	frame()

func bank_width() -> float:
	return clampf(size.x*.146,81.,132.)

func base_scale() -> float:
	var available=size-Vector2(2.*(bank_width()+17.),120.)
	var area=overview if compact else drawing.extent
	return minf(available.x/area.size.x,available.y/area.size.y)

func origin_of(n: int) -> Vector2:
	return origin+insets[n]*plan_scale if compact else origin

func project(point: Vector3) -> Vector2:
	var deck=Levels.number(point)
	if deck>3: return Vector2.INF
	return origin_of(deck)+Vector2(point.x,point.z)*plan_scale

func printed(point: Vector3) -> bool:
	return not Levels.private_floor(point) and (compact or Levels.number(point)==selected_floor)

func unproject(at: Vector2) -> Vector2:
	return (at-origin)/plan_scale

func frame():
	if size.x<100. or size.y<100.: return
	plan_scale=base_scale()*zoom
	origins.clear()
	var reach=drawing.extent.size*plan_scale*.5
	reach=reach.max(Vector2(85,85))
	pan=Vector2.ZERO if zoom<=1. else pan.clamp(-reach,reach)
	origin=size*.5-home*plan_scale+pan
	if controls.size()==4:
		controls[0].disabled=compact or zoom<=1.
		controls[2].disabled=zoom>=MAX_ZOOM
		controls[1].disabled=compact
		controls[1].tooltip_text="本页居中  ·  %.1f×"%zoom
	for i in plates:
		if compact or i==selected_floor: origins[i]=origin_of(i)
	queue_redraw()

func deck_at(at: Vector2) -> int:
	if not compact: return selected_floor
	var best=selected_floor
	var gap=INF
	for i in origins:
		var y=origins[i].y+plates[i].extent.get_center().y*plan_scale
		if absf(at.y-y)<gap: best=i; gap=absf(at.y-y)
	return best

func magnify(step: float,anchor:=Vector2.INF):
	if size.x<100. or size.y<100. or down!=Vector2.INF: return
	if compact:
		if step>0: show_deck(selected_floor if anchor==Vector2.INF else deck_at(anchor))
		return
	if anchor==Vector2.INF:
		var job=guide.current()
		anchor=project(job.pos) if not job.is_empty() and printed(job.pos) else size*.5
		if not Rect2(Vector2.ZERO,size).has_point(anchor): anchor=size*.5
	var before=unproject(anchor)
	zoom=clampf(zoom*pow(1.32,step),1.,MAX_ZOOM) if step!=0 else 1.
	hover("")
	pan=anchor-size*.5-(before-home)*base_scale()*zoom
	frame()

func frame_region(bounds: Rect2):
	var usable=size-Vector2(72,119)
	var fit=usable/bounds.size.max(Vector2.ONE)
	zoom=clampf(minf(fit.x,fit.y)/base_scale(),1.,MAX_ZOOM)
	pan=(home-bounds.get_center())*base_scale()*zoom
	hover("")
	frame()

func frame_route():
	var player=guide.game.local_player
	if not is_instance_valid(player) or not known(player): return
	var person=player.position
	var job=guide.current()
	var deck=Levels.number(person)
	if not job.is_empty() and not Levels.private_floor(job.pos):
		if Levels.number(job.pos)!=deck or FacilityDrawing.trace(guide).any(func(leg):return leg.deck!=deck):
			show_deck(0)
			return
	show_deck(deck)
	var bounds=Rect2(Vector2(person.x,person.z),Vector2.ZERO)
	if not job.is_empty() and printed(job.pos):
		bounds=bounds.expand(Vector2(job.pos.x,job.pos.z))
		if guide.routed:
			for i in range(guide.turns.start,guide.route_points.size()):
				var point=guide.route_points[i]
				bounds=bounds.expand(Vector2(point.x,point.z))
	frame_region(bounds.grow(1.4))

func reveal_target():
	if guide.selected==last_target: return
	last_target=guide.selected
	var job=guide.current()
	if job.is_empty() or Levels.private_floor(job.pos): return
	if not compact and not printed(job.pos): show_deck(Levels.number(job.pos),true)
	if zoom<=1.: return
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
	for id in banks:
		if banks[id].has_point(at): return id
	for pin in pins.values():
		if pin.distance_squared_to(at)<19.*19.: return ""
	if compact: return ""
	var xy=unproject(at)
	for room in drawing.rooms:
		if room.bounds.has_point(xy): return room.id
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
				var was_dragged=dragged
				var confirm=not dragged and pin!="" and pin==pick(down)
				var enlarge=not dragged and room_id!="" and room_id==room_at(down)
				down=Vector2.INF; dragged=false
				if confirm: chosen.emit(pin)
				elif enlarge:
					var room=labels[room_id]
					if compact: show_deck(room.level)
					frame_region(room.bounds.grow(1.05))
				elif compact and not was_dragged:
					var deck=deck_at(event.position)
					show_deck(deck)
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

func paint(room: Dictionary) -> Color:
	if room.id==room_hover: return Color("537fbd")
	if room.id==focus: return Color("845531")
	return Sheet.PASSAGE if room.hall else PALETTE.get(room.category,Sheet.FLOOR)

func diagram(layout,deck: int):
	var plate=plates[deck]
	var base=origins[deck]
	var weight=clampf(plan_scale*.206,1.08,4.)
	var pose=Transform2D(0.,Vector2.ONE*plan_scale,0.,base)
	for room in plate.rooms:
		draw_rect(Rect2(base+room.bounds.position*plan_scale,room.bounds.size*plan_scale),paint(room))
	if not compact: FacilityDrawing.Details.draw(self,plate.fittings,base,plan_scale)
	Section.stairs(self,base,plan_scale,deck)
	plate.walls(self,base,plan_scale,Color("c7d2df"),weight)
	if compact: return
	# Project the actual panel contact boxes, including swing pivots and
	# both joints of a folding door. Motion never cuts a new hole in a wall.
	for gate in layout.portals:
		if gate.level!=deck or gate.key=="door_survey": continue
		var door=guide.game.world.doors[gate.key]
		var at=project(gate.pos)
		if not Rect2(Vector2.ZERO,size).grow(4.*plan_scale).has_point(at): continue
		var ink=ALARM if door.locked else Sheet.OPEN if door.opened else Sheet.LEAF
		for leaf in door.leaves:
			var contact=leaf.get_node("Contact")
			draw_multiline(pose*FacilityDrawing.end_points(contact),ink,maxf(1.7,weight-.2),true)
		if door.locked and plan_scale>=11.:
			draw_circle(at,9.,BLUEPRINT,true,-1.,true)
			Signs.stamp(self,at,"lock",14.,ALARM)
		elif gate.key in Air.ONEWAY:
			var v=gate.normal*Air.ONEWAY[gate.key]
			var tip=at+v*6.
			var arm=v.orthogonal()*4.75
			var points=PackedVector2Array([tip-v*6.-arm,tip,tip-v*6.+arm])
			draw_polyline(points,BLUEPRINT,4.,true)
			draw_polyline(points,Section.tint(deck),1.9,true)

# The carbon impression stops in the margin behind the west wall.
# It cannot be clicked or used for routing; no room or person is revealed.
func missing_flight():
	if not origins.has(3) or not guide.west_signal(): return
	var well=Levels.WELLS[5]
	var top=origins[3]+Vector2(well.x,well.z)*plan_scale
	var end=top+Vector2.DOWN*9.*plan_scale
	var gap=Vector2.RIGHT*maxf(1.7,plan_scale*1.04)
	var beat=fmod(Time.get_ticks_msec()*.001,3.6)
	var opened=guide.game.state.section_file.has("opened")
	var flash=exp(-4.*beat)+exp(-5.*absf(beat-1.34))
	var red=Color("ff865f").lerp(Color("ffe3b1"),.55*flash)
	var opacity=.9 if opened else .58+.39*flash
	for flight in (2 if opened else 1):
		var direction=1. if flight==0 else -1.
		var a=top+Vector2(direction*1.48,Levels.EDGE if flight==0 else Levels.MID)*plan_scale
		var b=a+Vector2.UP*Levels.RUN*plan_scale*direction
		for side in [-1,1]:
			draw_line(a+gap*side,b+gap*side,Color("1a1132"),3.6,true)
			draw_line(a+gap*side,b+gap*side,Color(red,opacity),1.6,true)
		var count=12 if plan_scale>=13. else 6
		for i in count+1:
			var at=a.lerp(b,float(i)/count)
			draw_line(at-gap,at+gap,Color(red,opacity*(1.-.44*i/count)),1.2,true)
	draw_arc(end,3.5+9.*flash,0.,TAU,26,Color(red,.85-.50*flash),1.6,true)
	if opened:
		var landing=top+Vector2.DOWN*Levels.MID*plan_scale
		draw_dashed_line(landing-gap*1.45,landing+gap*1.45,red,1.5,4.,true,true)

func prepare_trace():
	legs=FacilityDrawing.trace(guide)
	paths.clear()
	for leg in legs:
		if not origins.has(leg.deck) or leg.points.size()<2: continue
		var pose=Transform2D(0.,Vector2.ONE*plan_scale,0.,origins[leg.deck])
		paths.append(pose*leg.points)

func render_trace(job):
	for path in paths: Sheet.route(self,path)
	if paths.is_empty() or job.is_empty() or not printed(job.pos): return
	if legs[-1].deck!=Levels.number(job.pos) or legs[-1].points.size()<2: return
	var end=paths[-1][-1]
	var goal=project(job.pos)
	if end.distance_to(goal)>.5:
		draw_dashed_line(end,goal,HONEY,2.,4.,true,true)

func compose_bank(ids: Array,right: bool):
	var width=bank_width()
	var entries=[]
	var bottom=size.y-69.
	for id in ids:
		var area=labels[id]
		var anchor=area.bounds.get_center()
		anchor.x+=(.32 if right else -.32)*area.bounds.size.x
		var tip=origin+anchor*plan_scale
		var box=Rect2(0.,0.,width,maxf(19.,width*.227))
		entries.append({"id":id,"box":box,"tip":tip})
	if right and selected_floor==1 and guide.entries.any(func(job):return job.key=="supply_campaign"):
		var d=minf(width,65.)
		entries.append({"id":"supply_campaign","box":Rect2(0.,0.,d,d),"tip":project(guide.destination("supply_campaign").position)})
	entries.sort_custom(func(a,b):return a.tip.y<b.tip.y)
	for i in range(entries.size()-1,-1,-1):
		var box: Rect2=entries[i].box
		box.position.x=size.x-box.size.x-8. if right else 8.
		box.position.y=minf(entries[i].tip.y-box.size.y*.5,bottom-box.size.y)
		bottom=box.position.y-8.
		entries[i].box=box
	var top=62. if right else 86.
	for entry in entries:
		var box: Rect2=entry.box
		box.position.y=roundf(maxf(top,box.position.y))
		top=box.end.y+8.
		if entry.id=="supply_campaign": custody=box
		else:
			banks[entry.id]=box
			stems[entry.id]=entry.tip

func leaders():
	for id in banks:
		var box=banks[id]
		var tip=stems[id]
		var right=box.get_center().x>size.x*.5
		var edge=Vector2(box.position.x-2. if right else box.end.x+2.,box.get_center().y)
		var elbow=edge.move_toward(Vector2(tip.x,edge.y),minf(absf(edge.x-tip.x)*.47,absf(edge.y-tip.y)+8.))
		var tint=TEAL if id==room_hover else HONEY if id==focus else DIM
		var lit=id in [room_hover,focus]
		draw_polyline(PackedVector2Array([tip,Vector2(elbow.x,tip.y),edge]),Color(tint,.93 if lit else .47),1.24,true)
		draw_circle(tip,2.5,tint,true,-1.,true)
		if lit:
			draw_line(edge-Vector2(0,box.size.y*.45),edge+Vector2(0,box.size.y*.45),tint,3.,true)
		drawing.title(self,labels[id],box,Color.WHITE if lit else Color("e3ecff"))
	if not custody.has_area() or not pins.has("supply_campaign"): return
	var key="supply_campaign"
	var at=pins[key]
	var color=HONEY if guide.selected==key else TEAL
	var target=Vector2(custody.position.x-3.,custody.get_center().y)
	var link=Vector2(lerpf(at.x,target.x,.56),at.y)
	draw_polyline(PackedVector2Array([at,link,target]),Color(color,.8),1.65,true)
	Sheet.custody_tag(self,custody,Color.WHITE if key in [guide.selected,pointing,row_hover] else Color("d4dfef"))

func bands():
	floor_cards.clear()
	for n in origins:
		var center=origins[n]+plates[n].extent.get_center()*plan_scale
		var tw=clampf((size.x-plan_scale*84.)*.41,77.,121.)
		var card=Rect2((size.x-plan_scale*84.)*.25-tw*.5,center.y-tw*.25,tw,tw*.333)
		floor_cards[n]=card.grow(3.)
		draw_texture_rect_region(Sheet.ANNEX_ART,card,Rect2(Sheet.Signs.index_tile(n)))
		draw_string(Ink.BODY,card.position+Vector2(0.,card.size.y+20.),MARKS[n],HORIZONTAL_ALIGNMENT_CENTER,tw,15,Section.tint(n))
		var transition=""
		for i in range(legs.size()-1):
			if legs[i].deck!=n: continue
			var run=Levels.well_at(legs[i].points[-1])
			if run.is_empty(): continue
			var to=legs[i+1].deck
			transition="%s 梯  %s B%d"%[Levels.LETTERS[run.tag],"↓" if n<to else "↑",to]
			break
		if not transition.is_empty():
			var title_at=Vector2(size.x-card.end.x-9.,center.y+6.)
			draw_string(Ink.BODY,title_at,transition,HORIZONTAL_ALIGNMENT_CENTER,tw+18.,16,HONEY)
			floor_cards[-n]=Rect2(title_at-Vector2(0,21),Vector2(tw+18.,28.))

func reserved_corners() -> Array:
	var result=[Rect2(0,0,85,80),Rect2(0,size.y-60,117,60),Rect2(size-Vector2(195,62),Vector2(195,62)),Rect2(size.x*.5-172.,0.,344.,50.)]
	if compact: result.append_array(floor_cards.values())
	else: result.append_array(Section.stamps(origin,plan_scale,selected_floor))
	return result

func visible_actor(p) -> bool:
	return not p.captured and not p.hidden and known(p) and printed(p.position)

func distribute():
	pins.clear()
	var occupied=[]
	for player in guide.game.players.values():
		if visible_actor(player): occupied.append(project(player.position))
	var page=Rect2(Vector2(17,17),size-Vector2(34,34))
	var reserved=reserved_corners()+banks.values()
	if custody.has_area(): reserved.append(custody)
	var entries=guide.entries.duplicate()
	entries.sort_custom(func(a,b):return a.key<b.key)
	for job in entries:
		if job.key==guide.selected: entries.erase(job); entries.push_front(job); break
	for job in entries:
		if not printed(job.pos): continue
		var at=project(job.pos)
		var slot=at
		if Rect2(Vector2.ZERO,size).has_point(at):
			var fallback=false
			for i in 73:
				var r=0. if i==0 else 33.+19.*floorf((i-1)/12.)
				var p=at+Vector2.UP.rotated((i-1)*TAU/12.)*r
				if not page.has_point(p): continue
				if compact and deck_at(p)!=Levels.number(job.pos): continue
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
	for path in paths:
		for i in range(1,path.size()):
			if Rect2(path[i-1],Vector2.ZERO).expand(path[i]).intersects(rect,true): return true
	return false

func caption_clear(rect: Rect2,safe: Rect2,blocked: Array) -> bool:
	return safe.encloses(rect) and not blocked.any(func(r):return r.intersects(rect)) and not crosses_ink(rect.grow(4.))

func label_rooms():
	var paper=Rect2(Vector2(5,6),size-Vector2(10,12))
	var blocked=reserved_corners()
	for at in pins.values(): blocked.append(Rect2(at-Vector2(17,17),Vector2(34,34)))
	for player in guide.game.players.values():
		if not visible_actor(player): continue
		var at=project(player.position)
		var self_mark=player==guide.game.local_player
		blocked.append(Rect2(at-Vector2(18,18),Vector2(36,36)) if self_mark else Rect2(at-Vector2(73,34),Vector2(146,46)))
	var order=drawing.rooms.duplicate()
	for id in [focus,room_hover]:
		if labels.has(id) and labels[id].level==selected_floor:
			order.erase(labels[id])
			order.push_front(labels[id])
	for room in order:
		var center=origin+room.bounds.get_center()*plan_scale
		var tuned=room.id in [room_hover,focus]
		var w=clampf(plan_scale*6.,97.,151.)
		var span=Vector2(w,w*.208).round()
		if not tuned and (room.bounds.size*plan_scale).x<span.x*.73: continue
		for offset in [Vector2.ZERO,Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2(-1,-1),Vector2(1,1),Vector2(1,-1),Vector2(-1,1)]:
			var mid=(center+offset*Vector2(span.x*.38,span.y+6.)).round()
			var zone=Rect2(mid-span*.5,span)
			if not caption_clear(zone,paper,blocked) or not room.bounds.has_point(unproject(mid)): continue
			blocked.append(zone.grow(3.))
			banks[room.id]=zone
			if tuned: draw_rect(zone.grow(2.),HONEY if room.id==focus else TEAL,false,2.)
			drawing.title(self,room,zone)
			break

func symbol(key: String) -> String:
	if key in guide.game.facilities.VALVES: return "water"
	if key in preload("res://scripts/campaign/ninth_shift.gd").PRESS and guide.game.state.has("double_entry"): return "alarm"
	return Signs.symbol(key)

func markers():
	for entry in guide.entries:
		if not pins.has(entry.key): continue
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

func people(p):
	var show=known(p) and printed(p.position)
	var start=project(p.position) if show else Vector2.INF
	for other in guide.game.players.values():
		if other==p or not visible_actor(other): continue
		var at=project(other.position)
		Sheet.ally(self,at,other,not compact and at.distance_to(start)>38.)
	if show: Sheet.compass_pointer(self,start,Vector2(-sin(p.yaw),-cos(p.yaw)))

func _draw():
	var game=guide.game; var p=game.local_player
	if not is_instance_valid(p) or not guide.campaign_facility() or size.x<100. or origins.is_empty(): return
	var layout=game.world.layout; var job=guide.current()
	focus=layout.at(job.pos).id if not job.is_empty() and printed(job.pos) else ""
	draw_rect(Rect2(Vector2.ZERO,size),BLUEPRINT)
	Sheet.grid(self,origin,plan_scale)
	for n in origins: diagram(layout,n)
	missing_flight()
	banks.clear(); stems.clear(); custody=Rect2()
	prepare_trace()
	if compact: bands()
	elif zoom<=1.:
		compose_bank(INDEX[selected_floor][0],false)
		compose_bank(INDEX[selected_floor][1],true)
	distribute()
	if not compact:
		if zoom<=1.: leaders()
		else: label_rooms()
	render_trace(job)
	markers()
	people(p)
	Sheet.legend(self,false,plan_scale,10 if compact else 5 if zoom<=1.6 else 2)
	floors.status(self,p)
