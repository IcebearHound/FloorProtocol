extends RefCounted
## Fit to the authored ground-plan centres BEFORE the section is dropped.
## Keep the inspected collision shells, usable targets and their stable paths.
const Press=preload("res://scripts/campaign/safe07_print.gd")

static func retire(map: Node3D,zone: String,keys: Array):
	for old in map.get_node("Areas/"+zone+"/Props").get_children():
		if old is Node3D and old.get_meta("asset_key","") in keys: old.hide()

static func light(parent: Node3D,at: Vector3,tint: Color,radius: float,power: float) -> OmniLight3D:
	var lamp=OmniLight3D.new()
	lamp.light_color=tint
	lamp.light_energy=power
	lamp.omni_range=radius
	lamp.light_specular=.28
	lamp.shadow_enabled=false
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=11.
	lamp.distance_fade_length=4.
	lamp.position=at
	parent.add_child(lamp)
	return lamp

static func plate(parent: Node3D,at: Vector3,width: float,index: int,axes:=Basis.IDENTITY):
	var cut=Press.tile([0,887,1774],[0,223,444,665,887],index)
	return Press.face(parent,at,Vector2(width,width*.245),"unit",cut,axes,.27)

static func inset(parent: Node3D,at: Vector3,size: Vector2,axes: Basis,shader: Shader) -> ShaderMaterial:
	var center=MeshInstance3D.new()
	var mat=ShaderMaterial.new()
	mat.shader=shader
	var rect=QuadMesh.new()
	rect.size=size
	center.mesh=rect
	center.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	center.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	center.transform=Transform3D(axes,at)
	center.visibility_range_end=15.
	center.material_override=mat
	parent.add_child(center)
	return mat
