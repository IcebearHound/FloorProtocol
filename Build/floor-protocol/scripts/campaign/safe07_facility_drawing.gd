extends RefCounted
## All three facility instruments use the same physical survey.
## Clip the radar's eight fields once per floor, not on every sweep.
const Details=preload("res://scripts/campaign/safe07_footprint.gd")
const CACHE=&"safe07_facility_drawing"
var lobby=PackedVector2Array()
var fittings=[]
var shell=PackedVector2Array()
var partitions=PackedVector2Array()
var fields={}

static func survey(world):
	var layout=world.layout
	var outline=layout.named("elevator").poly
	var sheet=layout.get_meta(CACHE) if layout.has_meta(CACHE) else null
	if sheet and sheet.lobby==outline: return sheet
	sheet=new()
	sheet.lobby=outline
	sheet.fittings=Details.scan(world.find_child("FacilityJoinery",true,false))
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
	for row in sheet.fittings:
		if row[2]!="wall": continue
		var extent=row[1]
		var along=Vector2(extent.x,0.) if extent.x>extent.y else Vector2(0.,extent.y)
		var start=row[0]+(extent-along)*.5
		sheet.partitions.append(start)
		sheet.partitions.append(start+along)
	layout.set_meta(CACHE,sheet)
	return sheet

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
