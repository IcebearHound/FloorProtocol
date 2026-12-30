extends "res://scripts/campaign/field_hardware.gd"
## In the two impressions only the visitor in the glass turns around.
## The printed woman herself keeps looking at the nurse.
const SIDE=preload("res://assets/visiting_hours/glass.png")
const FRONT=preload("res://assets/visiting_hours/eye.png")
const PLACE=Vector3(-4.537,1.755,2.020)
const CENTRE=Vector3(.018,.051,.032)
var ink=StandardMaterial3D.new()
var watching=false
var armed=false

func hang(wing: Node3D):
	name="VisitorsRegister"
	global_transform=wing.global_transform*Transform3D(Basis.IDENTITY,PLACE)
	# An anodised rim, backing board and cream mount. The surface is the
	# glass itself (no second transparent plane, alpha sort or shadow map).
	plate(self,Vector3(0,0,.008),Vector3(.764,1.124,.016),INK)
	plate(self,Vector3(0,0,.017),Vector3(.748,1.108,.009),PAPER)
	for side in [-1.,1.]:
		plate(self,Vector3(.375*side,0,.022),Vector3(.015,1.127,.023),CAST)
		plate(self,Vector3(0,.556*side,.022),Vector3(.738,.015,.023),TRIM)
	var picture=MeshInstance3D.new()
	add_child(picture); picture.name="ObliqueReflection"
	var sheet=QuadMesh.new(); sheet.size=Vector2(.708,1.062)
	picture.mesh=sheet; picture.position.z=.022
	ink.albedo_texture=SIDE; ink.roughness=.42; ink.metallic_specular=.3
	ink.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	picture.material_override=ink
	picture.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func reveal():
	if watching: return
	armed=true
	# Never swap the print in front of an observer. On the telephone the
	# camera points down; a partner watching the poster must glance away.
	var eye=get_viewport().get_camera_3d()
	if is_instance_valid(eye):
		for x in [-.086,.086]:
			for y in [-.115,.115]:
				if eye.is_position_in_frustum(to_global(CENTRE+Vector3(x,y,0))): return
	watching=true
	ink.albedo_texture=FRONT

func refresh(resolved: bool):
	if not watching and (resolved or armed): reveal()
