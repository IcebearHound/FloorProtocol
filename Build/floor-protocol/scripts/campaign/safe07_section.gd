extends RefCounted
## Lift the editable survey into its section only once. Keeping labelled
## areas intact also keeps native cabinet pivots, lamps, ledgers and trigger
## volumes in the same transform as the equipment they belong to.
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const Wash=preload("res://shaders/ward_wash.gdshader")
const LOWER_2=["Transfer","Clinic","Offices","Isolation","Infirmary","FilterHouse"]
const LOWER_3=["Pump","Waterworks","Stacks","FanWalk","DispatchDock"]
var skins={}

static func rectangles(a,rect: Rect2):
	a.plan.floor_poly(a.plan.poly([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]),a.world.architecture.surfaces.concrete,2.85)
	for pair in [a.plan.get_child(-2),a.plan.get_child(-1)]: pair.reparent(a.props)

static func lift_sheet(a,index: int) -> Rect2:
	# Rectangular pairs stamped by the editor in plan coordinates. The
	# vertices, not the mesh transform, contain their actual location.
	var source=a.map.get_node("Areas/hub/Props")
	var deck=source.get_node("MeshInstance3D_%03d"%index)
	var bounds=deck.get_aabb()
	deck.free()
	source.get_node("MeshInstance3D_%03d"%(index+1)).free()
	return Rect2(bounds.position.x,bounds.position.z,bounds.size.x,bounds.size.z)

# All numbered cuts precede removal of any row from wall_segments.
static func cut(a):
	# Show only the surveyed square, never the two hidden continuations.
	var center=Vector2(Levels.EXCHANGE.x,Levels.EXCHANGE.z)
	var d=Levels.EXTERIOR
	var public_hall=Rect2(center-Vector2.ONE*d,Vector2.ONE*d*2.)
	for piece in [public_hall,Levels.LOBBY]:
		a.plan.corridors.append(a.plan.poly([piece.position,Vector2(piece.end.x,piece.position.y),piece.end,Vector2(piece.position.x,piece.end.y)]))
	a.cut("corridor",214,Levels.LOBBY.position.x,Levels.LOBBY.end.x)
	# The west wall terminates at a sliding inspection panel. To the
	# north are three sealed windows, not walkable openings.
	a.cut("corridor",218,-61.55,-58.45)
	a.cut("corridor",219,-17.92,-4.18)
	for run in Levels.RETURNS:
		a.cut("corridor",run.jamb,run.z-run.span,run.z+run.span)
		a.cut("corridor",run.back,run.z,run.z)
		var rect=lift_sheet(a,run.sheet)
		rectangles(a,Rect2(rect.position,Vector2(rect.size.x,run.z-rect.position.y)))
		rectangles(a,Rect2(rect.position.x,run.z,rect.size.x,rect.end.y-run.z))
		var bay=Levels.region(run)
		a.plan.corridors.append(a.plan.poly([bay.position,Vector2(bay.end.x,bay.position.y),bay.end,Vector2(bay.position.x,bay.end.y)]))
		var title={0:"主梯 A",2:"西梯 C",3:"中梯 D",4:"东梯 E"}[run.tag]
		a.plan.name_passage(bay,title+"  ·  B%d / B%d"%[run.upper,run.upper+1])
		for p in [Vector2(.53,.52),Vector2(4.36,.52),Vector2(4.36,-.52),Vector2(.53,-.52)]:
			a.plan.routes.append(Levels.corner(run,p.x,0.,p.y*run.span))
	# Freight 1 follows the existing delivery landing, with a short
	# threshold in front of the old personnel door at the LOWER level.
	for index in [92,94,96]: lift_sheet(a,index)
	rectangles(a,Rect2(-20.4,-23.4,2.,4.4))
	rectangles(a,Rect2(-18.4,-22.11,.8,3.11))
	rectangles(a,Rect2(-17.6,-22.11,2.,1.51))
	rectangles(a,Rect2(-18.4,-25.,2.8,.33))
	rectangles(a,Rect2(17.4,-47.22,2.6,1.62))
	rectangles(a,Rect2(17.4,-51.4,2.6,1.62))
	# Set the straight run's soffit, rails and ramps as a single stair.
	a.plan.name_passage(Levels.region(Levels.STRAIGHTS[0]),"西梯 W  ·  B1 / B2")

func level_skin(part: Node3D,base: float):
	if not part is MeshInstance3D: return
	var old=part.material_override
	if not old is ShaderMaterial or old.shader!=Wash: return
	var key=[old,base]
	if not skins.has(key):
		var m=old.duplicate()
		m.set_shader_parameter("datum",base)
		skins[key]=m
	part.material_override=skins[key]

static func restore_targets(world):
	for key in world.targets:
		var target=world.targets[key]
		var delta=target.area.global_position-target.position
		target.position=target.area.global_position
		if target.has("inside"): target.inside+=delta
	for portal in world.layout.portals:
		portal.pos=world.doors[portal.key].root.global_position
	for index in world.layout.routes.size():
		world.layout.routes[index]=Levels.seated(world.layout.routes[index])
	for item in world.fixtures: item.pos=item.light.global_position+Vector3.UP*.27

func settle(map: Node3D,world):
	# The original surveyed slabs are all parented to hub/Props, even
	# the slabs of other departments. Only the area shells own their Y.
	for area in map.get_node("Areas").get_children():
		var number=Levels.department(str(area.name))
		area.position.y=Levels.datum(number)
		for row in area.get_children():
			for part in row.get_children():
				if not part is Node3D: continue
				var base=area.position.y
				if area.name=="corridor" or (area.name=="hub" and part is MeshInstance3D and part.mesh is ArrayMesh):
					var center=part.position
					if part is MeshInstance3D: center=part.transform*part.get_aabb().get_center()
					base=Levels.height(center.x,center.z)
					part.position.y+=base
				if base!=0.: level_skin(part,base)
	for zone in map.get_node("FacilityJoinery").get_children():
		if zone.name in LOWER_2: zone.position.y=Levels.datum(2)
		if zone.name in LOWER_3: zone.position.y=Levels.datum(3)
	for item in map.get_node("FacilityTasks").get_children():
		if item is Node3D: item.position=Levels.place(item.position)
	# Upgraded lockers can be attached to the common Supplies controller
	# instead of the bay. Their saved inside point is derived below.
	for item in world.dressing.get_children():
		if item is Node3D: item.position=Levels.place(item.position)
	restore_targets(world)
