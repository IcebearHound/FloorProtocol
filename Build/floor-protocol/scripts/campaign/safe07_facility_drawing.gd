extends RefCounted
## A horizontal section of the actual building. Coordinates are relative to
## the campaign map for P and to Floor07 for the stacked basement sheets.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Pass=preload("res://scripts/campaign/safe07_walk.gd")
const Details=preload("res://scripts/campaign/safe07_footprint.gd")
const Stock=preload("res://scripts/campaign/night_stock.gd")
const MASS=["wall","glass","pocket","blank","divider"]
const EQUIPMENT=["desk","table","machine","counter","case","casework","double","check_seat","bench","locker","rack","bedhead","diner","pass"]
var number:=0
var extent:=Rect2()
var fittings=[]
var shell=PackedVector2Array()
var glass=PackedVector2Array()
var partitions=PackedVector2Array()
var fields={}
var rooms: Array[Dictionary]=[]
var inks: Dictionary={}

static func survey(world,deck:=1):
	assert(deck>=1 and deck<=3)
	var layout=world.layout
	if layout.drawings.has(deck): return layout.drawings[deck]
	var sheet=new()
	sheet.number=deck
	for area in layout.zones:
		if area.level!=deck or area.title=="07-乙": continue
		sheet.entry(area)
	sheet.scan(layout.floors[deck-1],Transform3D.IDENTITY)
	layout.drawings[deck]=sheet
	return sheet

static func reception(map: Node3D):
	var sheet=new()
	var floor_node=map.get_node("P")
	for m in floor_node.get_node("Index").get_children():
		var p=map.to_local(m.global_position)
		var d=m.get_meta("extent")
		var span=Vector2(d.x,d.z)
		var bounds=Rect2(Vector2(p.x,p.z)-span*.5,span)
		var index=int(m.get_meta("plan_id"))
		sheet.entry({"title":m.get_meta("caption"),"id":index,"category":m.get_meta("category"),
			"bounds":bounds,"legend":m.get_meta("legend"),"die":m.get_meta("die")})
	sheet.scan(floor_node,map.global_transform.affine_inverse())
	return sheet

func entry(area: Dictionary):
	extent=extent.merge(area.bounds) if extent.has_area() else area.bounds
	rooms.append(area)

# The atlas and the crop are the UV die of the 3D sign above this door.
# Hold one reference per page while this survey is in use.
func title(canvas: Control,area: Dictionary,rect: Rect2,modulate:=Color.WHITE):
	var key=area.legend
	if not inks.has(key): inks[key]=load(Stock.TABLE[key][0])
	canvas.draw_texture_rect_region(inks[key],rect,Rect2(area.die),modulate)

static func end_points(contact: CollisionShape3D,frame: Transform3D=Transform3D.IDENTITY) -> PackedVector2Array:
	var tr=frame*contact.global_transform
	var size=contact.shape.size
	var along=tr.basis.x*size.x*.5 if size.x>size.z else tr.basis.z*size.z*.5
	var center=Vector2(tr.origin.x,tr.origin.z)
	var axis=Vector2(along.x,along.z)
	return PackedVector2Array([center-axis,center+axis])

func scan(root: Node3D,frame: Transform3D):
	var blind=L.region(L.WELLS[5])
	for group in root.get_node("Bodies").get_children():
		var tag=String(group.get_meta("fabric"))
		if tag not in MASS and tag not in EQUIPMENT: continue
		for piece in group.get_children():
			if not piece is CollisionShape3D or not piece.shape is BoxShape3D: continue
			var tr=frame*piece.global_transform
			var xy=Vector2(tr.origin.x,tr.origin.z)
			if number==3 and blind.grow(.08).has_point(xy) and xy.y<blind.end.y-.01: continue
			if tag in MASS:
				var line=end_points(piece,frame)
				if tag=="glass": glass.append_array(line)
				elif tag=="divider": partitions.append_array(line)
				else: shell.append_array(line)
				continue
			var span=piece.shape.size
			var box=tr*AABB(-span*.5,span)
			var bottom=L.datum(number) if number>0 else 0.
			if box.position.y>bottom+1.74 or box.end.y<bottom+.24: continue
			var rect=Rect2(box.position.x,box.position.z,box.size.x,box.size.z)
			if rect.get_area()<.23: continue
			var kind="seat" if tag in ["check_seat","bench","diner"] else "counter"
			if tag=="machine" and rect.get_area()>1.86:
				kind="machine"
				var a=rect.position; var b=rect.end
				var c=Vector2(b.x,a.y); var d=Vector2(a.x,b.y)
				partitions.append_array(PackedVector2Array([a,c,c,b,b,d,d,a]))
			fittings.append([rect.position,rect.size,kind])
	if number==3:
		# The wall at the closed end of the west service main stays solid
		# on the archived print even when the survey shutter actually opens.
		shell.append_array(PackedVector2Array([Vector2(blind.position.x,blind.end.y),blind.end]))
		var center=Vector2(L.EXCHANGE.x,L.EXCHANGE.z)
		var radius=L.EXTERIOR
		var half=L.LOBBY.size.x*.5
		var path=[Vector2(-half,-radius),Vector2(-radius,-radius),Vector2(-radius,radius),Vector2(radius,radius),Vector2(radius,-radius),Vector2(half,-radius)]
		for k in range(1,path.size()):
			partitions.append(center+path[k-1]); partitions.append(center+path[k])

func walls(canvas: Control,origin: Vector2,factor: float,tint: Color,weight: float):
	var pose=Transform2D(0.,Vector2.ONE*factor,0.,origin)
	if not partitions.is_empty(): canvas.draw_multiline(pose*partitions,Color(tint,.58),maxf(.85,weight*.57),true)
	if not glass.is_empty(): canvas.draw_multiline(pose*glass,Color("84c5ef"),maxf(1.,weight*.7),true)
	if not shell.is_empty(): canvas.draw_multiline(pose*shell,tint,weight,true)

static func known(game,actor) -> bool:
	return Pass.lane(game.state,actor)<0 and not L.private_floor(actor.position)

# End and restart at each half landing. The same XY point belongs on
# both sheets; a line across the space between the sheets never does.
static func trace(guide) -> Array:
	var legs=[]
	if not guide.routed or guide.route_points.size()<=guide.turns.start: return legs
	var p=guide.game.local_player
	if not known(guide.game,p): return legs
	var previous: Vector3=p.position
	var leg={"deck":L.number(previous),"points":PackedVector2Array([Vector2(previous.x,previous.z)])}
	legs.append(leg)
	for i in range(guide.turns.start,guide.route_points.size()):
		var pt: Vector3=guide.route_points[i]
		if L.private_floor(pt): break
		var deck=L.number(pt)
		if deck!=leg.deck:
			var half=Vector2(pt.x+previous.x,pt.z+previous.z)*.5
			leg.points.append(half)
			leg={"deck":deck,"points":PackedVector2Array([half])}
			legs.append(leg)
		var xy=Vector2(pt.x,pt.z)
		if xy.distance_squared_to(leg.points[-1])>.0001: leg.points.append(xy)
		previous=pt
	return legs

func clip(lines: PackedVector2Array,rect: Rect2,out: PackedVector2Array):
	for i in range(0,lines.size(),2):
		var a=lines[i]
		var delta=lines[i+1]-a
		var enter=0.; var leave=1.
		for axis in 2:
			if absf(delta[axis])<.0001:
				if a[axis]<rect.position[axis] or a[axis]>rect.end[axis]: leave=-1.
				continue
			var lo=(rect.position[axis]-a[axis])/delta[axis]
			var hi=(rect.end[axis]-a[axis])/delta[axis]
			enter=maxf(enter,minf(lo,hi))
			leave=minf(leave,maxf(lo,hi))
		if enter>=leave: continue
		out.append(a+delta*enter)
		out.append(a+delta*leave)

func field(canvas: Control,bounds: Rect2,origin: Vector2,factor: float,tint: Color):
	if not fields.has(bounds):
		var lines=PackedVector2Array()
		clip(shell,bounds,lines)
		clip(glass,bounds,lines)
		clip(partitions,bounds,lines)
		fields[bounds]=lines
	var pose=Transform2D(0.,Vector2.ONE*factor,0.,origin)
	if not fields[bounds].is_empty(): canvas.draw_multiline(pose*fields[bounds],tint,1.,true)
