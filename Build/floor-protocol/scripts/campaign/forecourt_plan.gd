extends RefCounted
## B02 public apron, in metres on the v6 street sheet (XZ). The large
## cartography bounds include the road sign and forecourt, not just a roof.
## Use the 1.2 m wall survey for the two exteriors, never the stock inside.
const APRON=Rect2(-128.4,-4.,35.84,52.934)
const SHOP=Rect2(-121.1,1.2,12.64,14.49)
const ANNEX=Rect2(-98.28,8.21,4.5,7.70)
const CANOPY=Rect2(-124.112,25.387,21.675,16.727)
const Sheet=preload("res://scripts/campaign/forecourt_shift.gd")
const GATE=Vector2(Sheet.GATE.x,Sheet.GATE.z)
const BAY=Vector2(Sheet.BAY.x,Sheet.BAY.z)
const DOCK=Vector2(Sheet.DOCK.x,Sheet.DOCK.z)
const CALL=Vector2(Sheet.CALL.x,Sheet.CALL.z)
const CLOCK=Vector2(Sheet.CLOCK.x,Sheet.CLOCK.z)
const PATROL=Vector2(Sheet.PARK.x,Sheet.PARK.z)
const PARKING=Rect2(PATROL-Vector2(2.28,2.24),Vector2(4.56,4.48))
const INK=Color("3d3e45")
const OCHRE=Color("966442")
const CREAM=Color("fff5db")
const RED=Color("a73529")
const BLUE=Color("3b598c")
const AMBER=Color("bf8834")

static func surveyed(map: Node3D,delta:=Vector2.ZERO) -> bool:
	var lot=map.get_node_or_null("Buildings/B02")
	var origin=Vector3(-110.7776+delta.x,0,22.46695+delta.y)
	return lot is Node3D and map.to_local(lot.global_position).distance_squared_to(origin)<.001

static func local_leg(route: Dictionary,bounds: Rect2,delta:=Vector2.ZERO) -> bool:
	return route.get("status","")=="ready" and str(route.get("key","")).begins_with("five_fuel_") and APRON.encloses(Rect2(bounds.position-delta,bounds.size))

static func building(canvas: Control,roof: Rect2,ink: Color):
	canvas.draw_rect(Rect2(roof.position+Vector2(3,4),roof.size),Color(INK,.19))
	canvas.draw_rect(roof,ink.lerp(CREAM,.55))
	canvas.draw_rect(roof,ink,false,2.)
	canvas.draw_rect(roof.grow(-5),Color(CREAM,.6),false,1.)

static func island(canvas: Control,projection: Transform2D,x: float):
	# Sidewalk[_01], two Pillar feet and two Fuel_pump housings per island.
	var slab=projection*Rect2(x-1.,26.037,2.,15.427)
	var inset=slab.size.x*.34
	var a=slab.position
	var b=slab.end
	var rim=PackedVector2Array([
		Vector2(a.x+inset,a.y),Vector2(b.x-inset,a.y),Vector2(b.x,a.y+inset),Vector2(b.x,b.y-inset),
		Vector2(b.x-inset,b.y),Vector2(a.x+inset,b.y),Vector2(a.x,b.y-inset),Vector2(a.x,a.y+inset)])
	canvas.draw_colored_polygon(rim,Color("a99c83"))
	rim.append(rim[0])
	canvas.draw_polyline(rim,CREAM,2.,true)
	for z in [28.75,38.75]:
		canvas.draw_rect(projection*Rect2(x-.34,z-.54,.68,1.08),Color("716959"))
	for z in [31.085,36.513]:
		var pump=projection*Rect2(x-.627,z-.643,.83,1.286)
		canvas.draw_rect(pump,INK)
		canvas.draw_rect(pump,CREAM,false,1.5)

static func trolley(state: Dictionary) -> Vector2:
	if not state.has("cart"): return Vector2.INF
	return Vector2(state.cart[0],state.cart[2])

static func parked(view,projection: Transform2D,at: Vector3,paint: Color):
	# The windshield marks the nose. Only the taxi faces the entry.
	var centre=Vector2(at.x,at.z)
	var body=projection*Rect2(centre-Vector2(.81,2.13),Vector2(1.62,4.26))
	var face=1 if at==Sheet.CAB else -1
	var a=body.position
	var b=body.end
	var rim=body.size.x*.153
	var shape=PackedVector2Array([a+Vector2(rim,0),Vector2(b.x-rim,a.y),Vector2(b.x,a.y+rim),b-Vector2(0,rim),
		b-Vector2(rim,0),Vector2(a.x+rim,b.y),Vector2(a.x,b.y-rim),a+Vector2(0,rim)])
	view.draw_colored_polygon(shape,paint)
	shape.append(shape[0])
	view.draw_polyline(shape,INK,1.35,true)
	for side in [-1,1]:
		for end in [-1,1]:
			var hub=projection*(centre+Vector2(.823*side,1.34*end))
			if at==Sheet.CAB and end==1 and side==1:
				view.draw_circle(hub,rim*.58,CREAM,true,-1,true)
				view.draw_circle(hub,rim*.58,RED,false,1.65,true)
			else: view.draw_rect(Rect2(hub-Vector2(1.5,rim),Vector2(3,rim*2)),INK)
	var screen=projection*Rect2(centre+Vector2(-.64,.9*face-.225),Vector2(1.28,.45))
	view.draw_rect(screen,INK)
	if at==Sheet.MILK:
		view.draw_rect(projection*Rect2(centre+Vector2(-.72,-.01),Vector2(1.44,2.05)),CREAM)
	else:
		view.draw_rect(projection*Rect2(centre+Vector2(-.61,-.898*face-.15),Vector2(1.22,.3)),INK)
		if at==Sheet.CAB: view.draw_rect(projection*Rect2(centre-Vector2(.43,.15),Vector2(.86,.3)),CREAM)
		elif at==Sheet.FAMILY:
			view.draw_rect(projection*Rect2(centre-Vector2(.56,.42),Vector2(1.12,.84)),OCHRE)
			for dx in [-.34,.34]:
				view.draw_line(projection*(centre+Vector2(dx,-.49)),projection*(centre+Vector2(dx,.49)),Color("face61"),2.)

static func lane(view,projection: Transform2D,state: Dictionary):
	var gate=float(state.get("gate",0.))
	var closed=gate>=.99
	var bounds=Rect2(GATE.x-Sheet.RAIL,Sheet.REAR,2*Sheet.RAIL,GATE.y-Sheet.REAR)
	var a=projection*Vector2(bounds.position.x,GATE.y)
	var b=projection*bounds.end
	var rear=projection*bounds.position
	var exit=projection*Vector2(GATE.x+.15,Sheet.REAR)
	var finish=Color("964c37") if closed or state.get("obstructed",false) else AMBER
	view.draw_rect(projection*bounds,Color(finish,.18))
	for i in 6:
		var z=Sheet.REAR+.8+i*.77
		view.draw_line(projection*Vector2(bounds.position.x,z),projection*Vector2(bounds.end.x,z-.62),Color(finish,.46),1.,true)
	view.draw_polyline(PackedVector2Array([exit,rear,a]),INK,3.)
	view.draw_line(projection*Vector2(bounds.end.x,Sheet.REAR),b,INK,3.)
	# Leave the pedestrian exit open, even after the grid reaches bottom.
	for side in [-1,1]:
		var foot=projection*(GATE+Vector2(Sheet.RAIL*side,0))
		view.draw_rect(Rect2(foot-Vector2(3,3),Vector2(6,6)),INK)
	view.draw_line(a+Vector2(0,9),b+Vector2(0,9),AMBER,2.)
	if gate>0.:
		view.draw_line(a,b,INK,6.)
		view.draw_dashed_line(a,b,Color("f6c360") if closed else finish,4.,5.)
	var looking=view.live_route.get("key","")=="five_fuel_window"
	if looking:
		var start=projection*Vector2(Sheet.LOOKOUT.x,Sheet.LOOKOUT.z)
		var target=projection*BAY
		var dir=start.direction_to(target)
		view.draw_dashed_line(start+dir*15.,target-dir*14.,RED,2.,5.,true)
		view.draw_circle(target,12,CREAM)
		view.draw_arc(target,12,0,TAU,32,RED,2.,true)

static func circulation(view,projection: Transform2D,state: Dictionary):
	var parking=projection*PARKING
	view.draw_rect(parking,Color(BLUE,.11))
	view.draw_polyline(PackedVector2Array([parking.position,Vector2(parking.position.x,parking.end.y),parking.end,Vector2(parking.end.x,parking.position.y)]),BLUE,2.)
	for i in 7:
		var z=14.25+i*.66
		view.draw_line(projection*Vector2(-107,z),projection*Vector2(-105.46,z),Color(INK,.31),3.)
	for side in [-1,1]:
		var x=DOCK.x+.71*side
		view.draw_dashed_line(projection*Vector2(x,20.),projection*Vector2(x,Sheet.CART.z-.68),Color(INK,.39),1.4,7.)
	var cradle=projection*Rect2(DOCK-Vector2(.71,.65),Vector2(1.42,1.36))
	view.draw_rect(cradle,Color(RED,.29))
	view.draw_rect(cradle,Color.WHITE,false,2.)
	for point in [CLOCK,CALL]:
		var housing=projection*Rect2(point-Vector2(.71,.29),Vector2(1.42,.58))
		view.draw_rect(housing.grow(1.5),CREAM)
		view.draw_rect(housing,RED if point==CALL and state.has("receipt_at") else INK)
		for i in 2:
			var button=housing.get_center()+Vector2((1-2*i)*housing.size.x*.24,0)
			var pulled=point==CLOCK and state.get("checked",{}).has(Sheet.BADGES[i])
			view.draw_circle(button,2.3,Color("ffba3b") if pulled else CREAM)

static func print_apron(view,unit: float,state: Dictionary) -> bool:
	var projection=Transform2D(Vector2(unit,0),Vector2(0,unit),view.screen_point(view.station_offset))
	var paper=projection*APRON
	if not Rect2(Vector2.ZERO,view.size).intersects(paper): return false
	view.draw_rect(paper,Color("f8eed9cf"))
	building(view,projection*SHOP,RED)
	building(view,projection*ANNEX,INK)
	# Glass_002, Door_03 and the service window (Glass_003).
	for span in [Vector2(-119.356,-113.925),Vector2(-113.271,-112.33),Vector2(-111.912,-108.662)]:
		var start=projection*Vector2(span.x,15.59)
		var end=projection*Vector2(span.y,15.59)
		view.draw_line(start,end,CREAM,6.)
		view.draw_line(start,end,RED if span.x>-112. else Color("93949d"),3.)
	view.draw_rect(projection*Rect2(-121.031,15.791,1.967,.812),Color("847962"))
	for i in 11:
		var stripe=Sheet.LOUNGE.size.x/11.
		view.draw_rect(projection*Rect2(Sheet.LOUNGE.position+Vector2(i*stripe,0),Vector2(stripe,Sheet.LOUNGE.size.y)),RED if i%2==0 else CREAM)
	# A dashed canopy perimeter, distinct from solid kerbs and enclosed walls.
	var cover=projection*CANOPY
	view.draw_rect(cover,Color(RED,.075))
	for side in [0,1]:
		var x=cover.position.x+cover.size.x*side
		var y=cover.position.y+cover.size.y*side
		view.draw_dashed_line(Vector2(x,cover.position.y),Vector2(x,cover.end.y),Color(RED,.68),1.5,8.)
		view.draw_dashed_line(Vector2(cover.position.x,y),Vector2(cover.end.x,y),Color(RED,.68),1.5,8.)
	island(view,projection,Sheet.ISLAND_01)
	island(view,projection,Sheet.ISLAND_02)
	circulation(view,projection,state)
	parked(view,projection,Sheet.MILK,BLUE)
	parked(view,projection,Sheet.FAMILY,RED)
	parked(view,projection,Sheet.FILL,CREAM)
	view.draw_rect(projection*Sheet.OCCUPIED.front(),BLUE)
	view.draw_rect(projection*Rect2(Sheet.AIR.x-.43,Sheet.AIR.z-1.,.86,2.1),INK)
	lane(view,projection,state)
	parked(view,projection,Sheet.CAB,Color("f7b634"))
	var at=trolley(state)
	if at.is_finite():
		# State.cart is already in the active layout, unlike the street sheet.
		var crate=projection*Rect2(at-view.station_offset-Vector2(.35,.35),Vector2(.7,.7))
		view.draw_rect(crate,INK)
		view.draw_rect(crate,CREAM,false,1.5)
		view.draw_line(Vector2(crate.position.x,crate.end.y),crate.end,Color("e99a33"),3.)
	return true

static func lettering(view,font,point: Vector2,text: String,ink:=INK):
	var centre=view.screen_point(point+view.station_offset).round()
	var width=ceilf(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
	var origin=centre-Vector2(width*.5,0)
	var box=Rect2(origin-Vector2(3,11),Vector2(width+6,22))
	if not view.vacant(box): return
	view.occupied_labels.append(box)
	view.draw_string_outline(font,origin+Vector2(0,6),text,HORIZONTAL_ALIGNMENT_LEFT,-1,16,4,CREAM)
	view.draw_string(font,origin+Vector2(0,6),text,HORIZONTAL_ALIGNMENT_LEFT,-1,16,ink)

static func notes(view,font,stop: Vector2,state: Dictionary):
	# Reserve the actual short leg for labels only, after placing symbols.
	# Its end is the walkable approach, not the contact target on the glass.
	var previous=Vector2.INF
	if str(view.live_route.get("key","")).begins_with("five_fuel_"):
		for vertex in view.route_points:
			var pos=view.screen_point(Vector2(vertex.x,vertex.z))
			if previous.is_finite():
				# Small guards along the line, not a box across the whole diagonal.
				var cuts=clampi(ceili(previous.distance_to(pos)/18.),1,12)
				var a=previous
				for i in cuts:
					var b=previous.lerp(pos,float(i+1)/cuts)
					view.occupied_labels.append(Rect2(a,Vector2.ZERO).expand(b).grow(5))
					a=b
			previous=pos
	if not state.is_empty():
		var half=Vector2(1.81*view.factor()+2,5)
		view.occupied_labels.append(Rect2(view.screen_point(GATE+view.station_offset)-half,half*2))
	var cart=trolley(state)
	if cart.is_finite(): view.occupied_labels.append(Rect2(view.screen_point(cart)-Vector2(9,9),Vector2(18,18)))
	if stop.is_finite(): view.map_label(font,stop,"先到这里",view.DEST,11)

static func legends(view,font,state: Dictionary):
	var key=view.live_route.get("key","")
	lettering(view,font,GATE+Vector2(0,1.135),"03 · 补胎",RED)
	if key!="five_fuel_counter": lettering(view,font,Vector2(Sheet.REGISTER.x,14.447),"领取窗",RED)
	lettering(view,font,Sheet.LOUNGE.get_center()+Vector2(-.54,1.87),"等候处",RED)
	if state.get("obstructed",false) or int(state.get("inside",0))>0:
		lettering(view,font,BAY+Vector2(.316,-3.234),"出口 ↑",RED)
	if state.get("obstructed",false): lettering(view,font,GATE+Vector2(4.03,-.68),"车道有人",OCHRE)
	elif float(state.get("gate",0))>=.99: lettering(view,font,GATE+Vector2(3.64,-.68),"已封闭",OCHRE)
	elif view.live_route.get("key","")=="five_fuel_window": lettering(view,font,BAY+Vector2(3.75,0),"视线终点",RED)
	var count=state.get("checked",{}).size()
	lettering(view,font,CLOCK+Vector2(-3.12,1.1),"01 · 工卡" if count==0 else "01 · %d/2 人"%count,RED)
	lettering(view,font,CALL+Vector2(2.83,1.1),"02 · 已签退" if state.has("receipt_at") else "02 · 内线",RED)
	lettering(view,font,PATROL,"P 巡线",BLUE)
	lettering(view,font,DOCK+Vector2(-2.79,0),"回收",INK)
	lettering(view,font,CANOPY.get_center(),"加油雨棚")
