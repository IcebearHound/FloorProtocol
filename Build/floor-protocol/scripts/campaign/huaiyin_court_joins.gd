extends RefCounted
## Work inside the actual openings left by the garden, not a second
## pavement a few millimetres underneath the entire residential block.
const Plan=preload("res://scripts/campaign/garden_plan.gd")
const Paving=preload("res://scripts/campaign/huaiyin_paving.gd")
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const Clip=preload("res://scripts/campaign/security_booth_door.gd")
const LEVEL=Plan.LEVEL
const OFFICE=Rect2(-18.387,44.951,6.,5.504)
const SILL=.14
const ROUTES="Ground/SiteLandscape/AccessRoutes/"
const PORCH=ROUTES+"AbandonedPorchRamp"
const LANDING=ROUTES+"A09_EntranceCourt_LevelCourt"

static func corners(box: Rect2,y: float) -> Array:
	var a=box.position; var b=box.end
	return [Vector3(a.x,y,a.y),Vector3(b.x,y,a.y),Vector3(b.x,y,b.y),Vector3(a.x,y,b.y)]

static func apron(panel,opening: Rect2,flat: Rect2,height: float):
	var outer=corners(opening,LEVEL); var inside=corners(flat,height)
	for i in 4:
		var j=(i+1)%4
		panel.quad(outer[i],outer[j],inside[j],inside[i])

static func yard(parent: Node3D,tile: Material):
	# The first tread on the transformer is at .158. At the tower, keep
	# the ladder foot and all four concrete shoes on their original datum.
	var yard_floor=Paving.new()
	yard_floor.along_z(Plan.POWER.position.x,Plan.POWER.end.x,Plan.POWER.position.y,Plan.POWER.end.y,LEVEL,LEVEL)
	var feet=Rect2(-51.68,41.74,5.36,4.54)
	apron(yard_floor,Plan.TOWER,feet,0.)
	yard_floor.along_z(feet.position.x,feet.end.x,feet.position.y,feet.end.y,0.,0.)
	var yard_mesh=yard_floor.build(parent,"ServiceYard",tile)
	Paving.lap_support(parent,yard_mesh,[Plan.POWER,Plan.TOWER])

static func guard_room(map: Node3D,booth: Node3D):
	# A single floor to the inner edge of the new side opening replaces
	# the office box, two overlapping landings and the old front sill.
	booth.get_node("OfficeFloor").free()
	booth.get_node("DoorThreshold").free()
	var floor_panel=Paving.new()
	floor_panel.along_z(OFFICE.position.x,OFFICE.end.x,OFFICE.position.y,OFFICE.end.y,SILL,SILL)
	var office=floor_panel.build(booth,"OfficeFloor",map.get_node("Ground/Ground_CivicStone").material_override)
	office.transform=Frame.relative(map,booth).affine_inverse()
	Paving.lap_support(map,office)

static func fit(map: Node3D):
	map.get_node(ROUTES+"BoothDoorApproach").free()
	var threshold=Paving.new()
	apron(threshold,Plan.BOOTH,OFFICE,SILL)
	var landing=map.get_node(LANDING)
	threshold.refit(landing); Paving.lap_support(map,landing)
	trim(map,map.get_node(ROUTES+"A04_WorkingApron_LevelCourt"),Plan.OLD_HOUSE)
	for key in ["ApartmentSouthForecourt","A01_Foundation_LevelCourt"]:
		trim(map,map.get_node(ROUTES+key),Plan.APARTMENT)
	porch(map,map.get_node(PORCH))

static func trim(map: Node3D,panel: MeshInstance3D,opening: Rect2):
	# Preserve every existing cut inside the foundation. Only the small
	# boundary triangles need clipping; interior triangles keep their edges.
	var a=opening.position; var b=opening.end
	var planes=[[0,a.x,1.],[0,b.x,-1.],[2,a.y,1.],[2,b.y,-1.]]
	var faces=panel.mesh.get_faces(); var fitted=Paving.new()
	for i in range(0,faces.size(),3):
		var p=faces[i]; var q=faces[i+1]; var r=faces[i+2]
		var lo=p.min(q).min(r); var hi=p.max(q).max(r)
		if hi.x<=a.x or lo.x>=b.x or hi.z<=a.y or lo.z>=b.y: continue
		if lo.x>=a.x and hi.x<=b.x and lo.z>=a.y and hi.z<=b.y:
			fitted.triangle(p,q,r); continue
		var poly=[p,q,r]
		for plane in planes:
			poly=Clip.split(poly,plane[0],plane[1],plane[2])[0]
			if poly.size()<3: break
		for j in range(1,poly.size()-1):
			if (poly[j+1]-poly[0]).cross(poly[j]-poly[0]).y>.000001:
				fitted.triangle(poly[0],poly[j],poly[j+1])
	fitted.refit(panel); Paving.lap_support(map,panel)

static func porch(map: Node3D,panel: MeshInstance3D):
	# The porch has a 63 mm projecting stone nose. Start after it and
	# finish at the garden cut, rather than running through either slab.
	const WEST=22.544
	const EAST=25.044
	const FRONT=35.903
	const WING=.64
	var run=Paving.new(); var last=[]
	for station in [[FRONT,.51],[36.831,.245],[37.39,.15],[40.6,.15],[Plan.OLD_HOUSE.end.y,LEVEL]]:
		var z: float=station[0]
		var height=lerpf(.51,LEVEL,inverse_lerp(FRONT,Plan.OLD_HOUSE.end.y,z))
		var row=[Vector3(WEST,station[1],z),Vector3(WEST+WING,height,z),Vector3(EAST-WING,height,z),Vector3(EAST,station[1],z)]
		if not last.is_empty():
			for i in 3:
				run.ribbon(last[i],last[i+1],row[i+1],row[i],ceili((z-last[i].z)/.38))
			if z<=37.39:
				run.skirt(row[0],last[0]); run.skirt(last[3],row[3])
		last=row
	run.refit(panel); Paving.lap_support(map,panel)
