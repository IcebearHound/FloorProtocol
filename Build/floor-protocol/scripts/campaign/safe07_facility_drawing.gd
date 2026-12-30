extends RefCounted
## All three facility instruments use the same physical survey.
## Clip the radar's eight fields once per floor, not on every sweep.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const Details=preload("res://scripts/campaign/safe07_footprint.gd")
const CACHE=&"safe07_facility_drawing"
var lobby=PackedVector2Array()
var fittings=[]
var extent=Rect2()
var landmarks: Array[Rect2]=[]
var shell=PackedVector2Array()
var partitions=PackedVector2Array()
var fields={}

static func survey(world):
	var layout=world.layout
	var outline=layout.named("elevator").poly
	var sheet=layout.get_meta(CACHE) if layout.has_meta(CACHE) else null
	if sheet and sheet.lobby==outline and (not sheet.fittings.is_empty() or not world.has_node("Floor07/FacilityJoinery")): return sheet
	sheet=new()
	sheet.lobby=outline
	var millwork=world.find_child("FacilityJoinery",true,false)
	sheet.fittings=Details.scan(millwork)
	if millwork: sheet.fixed_equipment(millwork)
	sheet.extent=Rect2(outline[0],Vector2.ZERO)
	for run in layout.wall_segments:
		# The campaign car replaces one uninterrupted chord with its
		# U-shaped alcove. The independent shift has a flat rear wall.
		var i=outline.find(run.a)
		var j=outline.find(run.b)
		if i>=0 and j>=0 and i!=j:
			while i!=j:
				sheet.shell.append(outline[i])
				i=(i+1)%outline.size()
				sheet.shell.append(outline[i])
		else:
			sheet.shell.append(run.a)
			sheet.shell.append(run.b)
	sheet.stair_shell()
	for p in sheet.shell: sheet.extent=sheet.extent.expand(p)
	for row in sheet.fittings:
		if row[2] in ["vessel","machine","well","conveyor","switchroom"]:
			var footprint=Rect2(row[0],row[1])
			sheet.landmarks.append(footprint.grow(footprint.size.x*.41) if row[2]=="well" else footprint)
		if row[2]=="vessel":
			var center=row[0]+row[1]*.5
			var radius=row[1].x*.5
			for j in 24:
				sheet.partitions.append(center+Vector2.RIGHT.rotated(j*TAU/24.)*radius)
				sheet.partitions.append(center+Vector2.RIGHT.rotated((j+1)*TAU/24.)*radius)
			continue
		if row[2] in ["well","machine","switchroom"]:
			var corner=row[0]
			var edge=row[1]
			for side in [0,1]:
				var tip=corner+edge*side
				sheet.partitions.append(tip)
				sheet.partitions.append(Vector2(tip.x,corner.y+edge.y*(1-side)))
				sheet.partitions.append(tip)
				sheet.partitions.append(Vector2(corner.x+edge.x*(1-side),tip.y))
			continue
		if row[2]!="wall": continue
		var span=row[1]
		var along=Vector2(span.x,0.) if span.x>span.y else Vector2(0.,span.y)
		var start=row[0]+(span-along)*.5
		sheet.partitions.append(start)
		sheet.partitions.append(start+along)
	layout.set_meta(CACHE,sheet)
	return sheet

# Include editor-placed plant as well as later joinery. Do not trace
# moving door leaves as permanent walls, or copy ceiling bulkheads onto
# the floor. Draw large fittings first so the internal walls stay crisp.
func fixed_equipment(millwork: Node3D):
	var frame=millwork.global_transform.affine_inverse()
	var props=[]
	for area in millwork.get_node("../Areas").get_children():
		var group=area.get_node_or_null("Props")
		if not group: continue
		for piece in group.find_children("*","CollisionShape3D",true,false):
			if piece.disabled or not piece.get_parent() is StaticBody3D or not piece.shape is BoxShape3D: continue
			if str(group.get_path_to(piece).get_name(0)).begins_with("Door_"): continue
			var size=piece.shape.size
			var box=frame*piece.global_transform*AABB(-size*.5,size)
			var center=box.get_center()
			var base=L.height(center.x,center.z)
			if box.end.y<base+.17 or box.position.y>base+1.72: continue
			var rect=Rect2(box.position.x,box.position.z,box.size.x,box.size.z)
			if rect.get_area()<.43: continue
			var well=area.name==&"hub" and rect.has_point(Vector2(-1.,-6.)) and rect.size.x>2.
			props.append([rect.position,rect.size,"well" if well else "counter"])
	fittings=props+fittings

func stair_shell():
	# The public plan deliberately closes after four turns. Its broken
	# southern wall and inset core are the way back from the switchboard.
	var center=Vector2(L.EXCHANGE.x,L.EXCHANGE.z)
	var half=L.LOBBY.size.x*.5
	var x=L.EXTERIOR
	var sill=L.LOBBY.end.y-center.y
	var path=[Vector2(-half,sill),Vector2(-half,x),Vector2(-x,x),Vector2(-x,-x),Vector2(x,-x),Vector2(x,x),Vector2(half,x),Vector2(half,sill)]
	for k in range(1,path.size()):
		shell.append(center+path[k-1]); shell.append(center+path[k])
	fittings.append([center-Vector2.ONE*L.CORE,Vector2.ONE*L.CORE*2.,"switchroom"])
	# Neither the travelling-office screen nor the inspection shutter
	# appears as a doorway on the municipal plan.
	shell.append_array(PackedVector2Array([Vector2(-21.4,-61.55),Vector2(-21.4,-58.45),Vector2(-17.92,-64.4),Vector2(-4.18,-64.4)]))
	shell.append_array(PackedVector2Array([L.QUEUE.position,Vector2(L.QUEUE.position.x,L.QUEUE.end.y)]))
	for run in L.RETURNS:
		var a=Vector2(run.x,run.z-run.span)
		var b=a+Vector2.RIGHT*L.DEPTH*run.sign
		var c=b+Vector2.DOWN*2.*run.span
		var d=Vector2(run.x,run.z+run.span)
		var back=3.4 if run.tag==0 else 3.2 if run.tag==4 else 3.
		shell.append_array(PackedVector2Array([a,b,b,c,c,d,Vector2(run.x-back*run.sign,run.z),Vector2(run.x+L.RUN*run.sign,run.z)]))
	var deck=L.region(L.STRAIGHTS[0])
	for y in [deck.position.y,deck.end.y]:
		shell.append(Vector2(deck.position.x,y))
		shell.append(Vector2(deck.end.x,y))
	for car in L.CARS:
		for sign in [-1,1]:
			var side_x=car.x+1.27*sign
			shell.append_array(PackedVector2Array([Vector2(side_x,car.z-1.29),Vector2(side_x,car.z+1.29)]))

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
		clip(partitions,bounds,lines)
		fields[bounds]=lines
	var pose=Transform2D(0.,Vector2.ONE*factor,0.,origin)
	if not fields[bounds].is_empty(): canvas.draw_multiline(pose*fields[bounds],tint,1.,true)
