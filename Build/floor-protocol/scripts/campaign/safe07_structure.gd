extends Node3D
## Strips of the actual stepped slab, in hall metres. The notch between
## the sleeping wings is a service yard behind the cookhouse.
const SLABS=[
	Rect2(-15.6,-10,12.05,2),Rect2(4.,-10,11.6,2),
	Rect2(-15.6,-8,31.2,6),Rect2(-13.55,-2,27.1,5.4),
	Rect2(-17.55,3.4,33.15,4.42),Rect2(-11,7.82,18.27,4.18)
]
const BOUNDS=Rect2(-17.55,-10,33.15,22)
const BACK=-10.
const SKY=3.2
const TILE=preload("res://assets/library/haunted/surfaces/tile.jpg")
const PLASTER=preload("res://assets/library/haunted/surfaces/plaster.jpg")
const CEILING=preload("res://assets/library/haunted/surfaces/ceiling.jpg")
var finish=preload("res://scripts/ward_finish.gd").new()
var shell=StaticBody3D.new()

static func on_slab(at: Vector3) -> bool:
	var spot=Vector2(at.x,at.z)
	for rect in SLABS:
		if rect.has_point(spot): return true
	return false

func block(at: Vector3,span: Vector3,skin: Material,role: String):
	var cube=BoxMesh.new(); cube.size=span
	var panel=MeshInstance3D.new()
	panel.mesh=cube; panel.material_override=skin
	panel.name=role; panel.position=at
	add_child(panel,true)
	var solid=CollisionShape3D.new(); solid.shape=BoxShape3D.new()
	solid.shape.size=span; solid.position=at
	if is_equal_approx(span.y,SKY): solid.set_meta("safe07_plan","wall")
	shell.add_child(solid)

func wall(x: float,z: float,end_x: float,end_z: float,zone="reception",label="Partition"):
	var thickness=.18
	var extent=Vector3(maxf(thickness,absf(end_x-x)),SKY,maxf(thickness,absf(end_z-z)))
	block(Vector3((x+end_x)*.5,SKY*.5,(z+end_z)*.5),extent,finish.wall(zone,PLASTER,0,SKY),label)

func _ready():
	shell.name="Frame"
	shell.collision_mask=2
	add_child(shell)
	for rect in SLABS:
		var mid=rect.get_center()
		var floor_tile=finish.walking(TILE,0).duplicate()
		floor_tile.set_shader_parameter("concourse",true)
		floor_tile.set_shader_parameter("slab_center",mid)
		block(Vector3(mid.x,-.15,mid.y),Vector3(rect.size.x,.3,rect.size.y),floor_tile,"Paving")
		block(Vector3(mid.x,3.3,mid.y),Vector3(rect.size.x,.2,rect.size.y),finish.wall("corridor",CEILING,4,0.),"Ceiling")
	wall(-3.55,-8,4.,-8,"lounge")
	wall(-11,12,7.27,12)
	wall(-11,7.82,-11,12)
	wall(7.27,7.82,7.27,12,"elevator")
	for sign_x in [-1.,1.]:
		var end=15.6*sign_x
		var bay=-17.55 if sign_x<0 else 15.6
		var flank=13.55*sign_x
		var middle=-3.55 if sign_x<0 else 4.
		wall(end,BACK,middle,BACK,"ward","WestHead" if sign_x<0 else "EastHead")
		wall(end,BACK,end,-2,"medical")
		wall(middle,BACK,middle,-2,"ward")
		wall(end,-2,8.95*sign_x,-2,"ward")
		wall(middle,-2,7.05*sign_x,-2,"ward")
		block(Vector3(8*sign_x,2.84,-2),Vector3(1.9,.72,.18),finish.wall("ward",PLASTER,0,SKY),"Lintel")
		# The nurses' and registry corridors wrap around the glazed rooms.
		wall(flank,-2,flank,3.4,"corridor")
		wall(flank,3.4,bay,3.4,"lounge")
		wall(bay,3.4,bay,7.82,"lounge")
		wall(bay,7.82,-11. if sign_x<0 else 7.27,7.82)
		# Dry lockers on the near side, wet stalls and basins beyond.
		wall(10.89*sign_x,BACK,10.89*sign_x,-7.52,"medical")
		wall(10.89*sign_x,-5.84,10.89*sign_x,-2,"medical")
		wall(13.52*sign_x,-6.74,end,-6.74,"medical")
