extends Control
## The ink on the fixed lobby map is registered to the same floor survey
## as the handheld map, not to a screenshot of the building before fitting.
const Section=preload("res://scripts/campaign/safe07_terrace_key.gd")
const Sheet=preload("res://scripts/campaign/safe07_map_key.gd")
const Drawing=preload("res://scripts/campaign/safe07_facility_drawing.gd")
const Rooms=preload("res://scripts/campaign/evacuation_plan.gd")
const PAPER=preload("res://assets/safe07/printing/survey_stock.png")
const FIELD=Rect2(91,373,833,902)
const CREAM=Color("f6dfba")
const INK=Color("142f56")
const RUST=Color("ad2316")
# Bias the nameplates into the wide part of each irregular zone.
const OFFSET={"reception":Vector2(-1.6,-1.2),"supply":Vector2(-1.,0.),"office":Vector2(-1.,-.8)}
var building
var pin: Vector2

static func issue(board: Node3D,world,place: Vector3) -> Texture2D:
	var press=SubViewport.new()
	press.name="Print"
	press.disable_3d=true
	press.gui_disable_input=true
	press.size=Vector2i(PAPER.get_size())
	press.render_target_update_mode=SubViewport.UPDATE_ONCE
	board.add_child(press)
	var page=new()
	page.name="Map"
	page.building=world
	page.pin=Vector2(place.x,place.z)
	page.mouse_filter=Control.MOUSE_FILTER_IGNORE
	page.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	page.size=PAPER.get_size()
	press.add_child(page)
	return press.get_texture()

# Only a change to the actual lift recess warrants another impression.
func reissue():
	queue_redraw()
	var press=get_viewport() as SubViewport
	press.render_target_update_mode=SubViewport.UPDATE_ONCE

func bounds(points: PackedVector2Array) -> Rect2:
	var rect=Rect2(points[0],Vector2.ZERO)
	for p in points: rect=rect.expand(p)
	return rect

func nameplate(title: String,p: Vector2,span: Vector2,occupied: Array):
	var margin=FIELD.grow(12.)
	var origin=(p-span*.5).clamp(margin.position,margin.end-span).round()
	var rect=Rect2(origin,span)
	# Narrow passages can fall between two existing captions. Try the
	# adjacent printed rows, then either side, without overrunning the paper.
	for offset in [Vector2.ZERO,Vector2(0,-32),Vector2(0,32),Vector2(0,-64),Vector2(0,64),
			Vector2(-80,0),Vector2(80,0),Vector2(-80,-32),Vector2(80,32)]:
		var slot=Rect2(origin+offset,span)
		if not margin.encloses(slot): continue
		if occupied.any(func(other):return slot.intersects(other)): continue
		rect=slot
		break
	if rect.get_center().distance_to(p)>3.:
		draw_line(p,rect.get_center(),INK,2.,true)
		draw_circle(p,3.,INK)
	Sheet.caption(self,rect,title)
	occupied.append(rect.grow(3.))

func _draw():
	draw_texture(PAPER,Vector2.ZERO)
	var layout=building.layout
	var frame=bounds(layout.zones[0].poly)
	for zone in layout.zones: frame=frame.merge(bounds(zone.poly))
	for path in layout.corridors: frame=frame.merge(bounds(path))
	var ratio=minf(FIELD.size.x/frame.size.x,FIELD.size.y/frame.size.y)
	var start=FIELD.get_center()-frame.get_center()*ratio
	var plan=Transform2D(Vector2.RIGHT*ratio,Vector2.DOWN*ratio,start)
	for path in layout.corridors:
		draw_colored_polygon(plan*path,Color("c1b18a"))
	for zone in layout.zones:
		var tint=[Color("c9a27f"),Color("809bc0"),Color("a07168")][Section.L.department(zone.id)-1]
		draw_colored_polygon(plan*zone.poly,tint)
	var building_lines=Drawing.survey(building)
	draw_multiline(plan*building_lines.shell,INK,3.2,true)
	if not building_lines.partitions.is_empty():
		draw_multiline(plan*building_lines.partitions,Color("34568c"),1.5,true)
	for door in layout.portals:
		var p=plan*Vector2(door.pos.x,door.pos.z)
		var side=door.normal.orthogonal()*ratio*(1.85 if door.key=="door_entry" else 1.05)
		draw_line(p-side,p+side,CREAM,5.5,true)
		draw_line(p-side,p+side,INK,1.5,true)
	Section.stairs(self,start,ratio,true)
	var here=plan*pin
	var occupied=[Rect2(here-Vector2(17,17),Vector2(34,34))]+Section.stamps(start,ratio)
	for zone in layout.zones:
		var center=bounds(zone.poly).get_center()+OFFSET.get(zone.id,Vector2.ZERO)
		var title=Rooms.ROOMS[zone.id]
		var width=clampf(24.*title.length()+15.,70.,111.)
		nameplate(title,plan*center,Vector2(width,27),occupied)
	# Several connected segments can carry the same department name.
	# Use the broadest section once; keep each actual outline above.
	var passages=layout.get("passage_names")
	if passages:
		var chosen={}
		for part in passages:
			if not Sheet.keys.has(part.title): continue
			if not chosen.has(part.title) or part.bounds.get_area()>chosen[part.title].get_area():
				chosen[part.title]=part.bounds
		for title in chosen:
			nameplate(title,plan*chosen[title].get_center(),Vector2(94,23),occupied)
	draw_circle(here,13.,CREAM,true,-1.,true)
	draw_circle(here,10.,RUST,true,-1.,true)
