extends RefCounted
## Shared fittings and lining for the existing sewer. No surface or vault cuts.
const Library=preload("res://scripts/asset_library.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
var BANK:
	get: return -10.0 if Space.active(c) else -9.305532
var c
func navigation_path(parameters: NavigationPathQueryParameters3D) -> PackedVector3Array:
	var result=NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(parameters,result)
	return result.path

func setup(world):
	c=world.c
	line_gallery()

var unlined=[]
func line_gallery():
	var wall=ShaderMaterial.new()
	wall.shader=preload("res://shaders/service_lime.gdshader")
	wall.set_shader_parameter("courses",preload("res://assets/library/residential_surfaces/T_RedBrick_BaseColor.png"))
	wall.set_shader_parameter("relief",preload("res://assets/library/residential_surfaces/T_RedBrick_Normal.png"))
	wall.set_shader_parameter("pores",preload("res://assets/library/residential_surfaces/T_RedBrick_ORM.png"))
	wall.set_shader_parameter("lime",preload("res://assets/fieldwork/rain_limewash.png"))
	wall.set_shader_parameter("datum",c.ORIGIN+Vector3(0,BANK,0))
	for area in [c.map.get_node("Underground")]:
		for part in area.find_children("*","MeshInstance3D",true,false):
			if not part.mesh: continue
			for i in part.mesh.get_surface_count():
				var material=part.get_active_material(i)
				if not material is StandardMaterial3D or not material.albedo_texture: continue
				if material.albedo_texture.resource_path!="res://huaiyin_v6/assets/sewer/sewer_brick_modern_01.jpg": continue
				if part.material_override:
					unlined.append([part,-1,part.material_override])
					part.material_override=wall
					break
				unlined.append([part,i,part.get_surface_override_material(i)])
				part.set_surface_override_material(i,wall)

func body_shape(parent: Node3D,at: Vector3,size: Vector3):
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); shape.shape.size=size; shape.position=at; parent.add_child(shape)

func fitted(source: Node3D,parent: Node3D,size: Vector3,at: Vector3):
	return fit_instance(source.duplicate(),parent,source.global_transform,size,at)

func fit_instance(model: Node3D,parent: Node3D,frame: Transform3D,size: Vector3,at: Vector3) -> Node3D:
	parent.add_child(model); model.transform=frame
	for child in model.find_children("*","PhysicsBody3D",true,false): child.free()
	var box=Library.new().bounds(model)
	var stretch=size/box.size; model.transform=Transform3D(Basis.from_scale(stretch),at-box.position*stretch)*model.transform
	return model

func restore():
	for entry in unlined:
		if not is_instance_valid(entry[0]): continue
		if entry[1]<0: entry[0].material_override=entry[2]
		else: entry[0].set_surface_override_material(entry[1],entry[2])
	unlined.clear()
