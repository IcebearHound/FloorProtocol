extends RefCounted
## B02 public apron, in metres on the v6 street sheet (XZ). The large
## cartography bounds include the road sign and forecourt, not just a roof.
## Use the 1.2 m wall survey for the two exteriors, never the stock inside.
const APRON=Rect2(-128.4,-4.,35.84,52.934)
const SHOP=Rect2(-121.1,1.2,12.64,14.49)
const ANNEX=Rect2(-98.28,8.21,4.5,7.70)
const CANOPY=Rect2(-124.112,25.387,21.675,16.727)
const GATE=Vector2(-102,22)
const INK=Color("405454")
const OCHRE=Color("966442")
const CREAM=Color("fff5db")

static func surveyed(map: Node3D) -> bool:
	var lot=map.get_node_or_null("Buildings/B02")
	return lot is Node3D and map.to_local(lot.global_position).distance_squared_to(Vector3(-110.7776,0,22.46695))<.001

static func local_leg(route: Dictionary,bounds: Rect2) -> bool:
	return route.get("status","")=="ready" and str(route.get("key","")).begins_with("five_fuel_") and APRON.encloses(bounds)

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
	if not state.get("registered",false) or state.get("collected",false): return Vector2.INF
	return Vector2(state.cart[0],state.cart[2])

static func print_apron(view,unit: float,state: Dictionary) -> bool:
	var projection=Transform2D(Vector2(unit,0),Vector2(0,unit),view.screen_point(Vector2.ZERO))
	var paper=projection*APRON
	if not Rect2(Vector2.ZERO,view.size).intersects(paper): return false
	view.draw_rect(paper,Color("f8eed9cf"))
	building(view,projection*SHOP,OCHRE)
	building(view,projection*ANNEX,INK)
	# Glass_002, Door_03 and the service window (Glass_003).
	for span in [Vector2(-119.356,-113.925),Vector2(-113.271,-112.33),Vector2(-111.912,-108.662)]:
		var start=projection*Vector2(span.x,15.59)
		var end=projection*Vector2(span.y,15.59)
		view.draw_line(start,end,CREAM,6.)
		view.draw_line(start,end,INK if span.x>-112. else Color("849d9b"),3.)
	view.draw_rect(projection*Rect2(-121.031,15.791,1.967,.812),Color("847962"))
	# A dashed canopy perimeter, distinct from solid kerbs and enclosed walls.
	var cover=projection*CANOPY
	view.draw_rect(cover,Color("69878124"))
	for side in [0,1]:
		var x=cover.position.x+cover.size.x*side
		var y=cover.position.y+cover.size.y*side
		view.draw_dashed_line(Vector2(x,cover.position.y),Vector2(x,cover.end.y),Color(INK,.58),1.5,8.)
		view.draw_dashed_line(Vector2(cover.position.x,y),Vector2(cover.end.x,y),Color(INK,.58),1.5,8.)
	island(view,projection,-119.959)
	island(view,projection,-105.941)
	if state.is_empty(): return true
	# BayThree's painted boundaries and the real posts. Never draw the
	# moving grid as a closed barrier while only its posts are in the way.
	for side in [-1,1]:
		var line=GATE+Vector2(-1.67,-2.6+side*1.23)
		view.draw_line(projection*line,projection*(line+Vector2(3.2,0)),Color("ba8c39"),2.5)
		view.draw_rect(projection*Rect2(GATE+Vector2(1.71*side-.102,-.135),Vector2(.204,.27)),INK)
	if float(state.get("gate",0))>=.99:
		var a=projection*(GATE-Vector2(1.65,0))
		var b=projection*(GATE+Vector2(1.65,0))
		view.draw_line(a,b,INK,6.)
		view.draw_dashed_line(a,b,Color("f6c360"),4.,5.)
	var at=trolley(state)
	if at.is_finite():
		var crate=projection*Rect2(at-Vector2(.35,.35),Vector2(.7,.7))
		view.draw_rect(crate,INK)
		view.draw_rect(crate,CREAM,false,1.5)
		view.draw_line(Vector2(crate.position.x,crate.end.y),crate.end,Color("e99a33"),3.)
	return true

static func lettering(view,font,point: Vector2,text: String):
	var centre=view.screen_point(point).round()
	var width=ceilf(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
	var origin=centre-Vector2(width*.5,0)
	var box=Rect2(origin-Vector2(3,11),Vector2(width+6,22))
	if not view.vacant(box): return
	view.occupied_labels.append(box)
	view.draw_string(font,origin+Vector2(0,6),text,HORIZONTAL_ALIGNMENT_LEFT,-1,16,INK)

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
		view.occupied_labels.append(Rect2(view.screen_point(GATE)-half,half*2))
	var cart=trolley(state)
	if cart.is_finite(): view.occupied_labels.append(Rect2(view.screen_point(cart)-Vector2(9,9),Vector2(18,18)))
	if stop.is_finite(): view.map_label(font,stop,"先到这里",view.DEST,11)

static func legends(view,font,state: Dictionary):
	if not state.is_empty(): lettering(view,font,GATE+Vector2(0,-2.6),"03")
	lettering(view,font,CANOPY.get_center(),"加油岛")
