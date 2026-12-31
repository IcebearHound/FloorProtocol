extends RefCounted
## Surveyed level slab only. Keep a soft underbody and four tyre contacts
## on a single face, after the translucent runoff and under the glazing.
const Street=preload("res://scripts/campaign/street_visibility.gd")
const FILM=.0045

static func press(mesh: ArrayMesh,feet: Vector3,extent: Vector2,radius: float,tyre: Vector2):
	var coat=ShaderMaterial.new()
	coat.shader=preload("res://shaders/forecourt_contact.gdshader")
	coat.render_priority=1
	coat.set_shader_parameter("feet",feet)
	coat.set_shader_parameter("footprint",extent)
	coat.set_shader_parameter("penumbra",radius)
	coat.set_shader_parameter("tread",tyre)
	var half_size=extent+Vector2.ONE*radius
	var vertices=PackedVector3Array()
	for sign_pair in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		var at=sign_pair*half_size
		vertices.append(Vector3(at.x,FILM,at.y))
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(mesh.get_surface_count()-1,coat)

static func car(mesh: ArrayMesh,feet: Vector3) -> ArrayMesh:
	press(mesh,feet,Vector2(.812,2.001),.504,Vector2(.103,.14))
	return mesh

static func cart(parent: Node3D,battery: bool) -> MeshInstance3D:
	var patch=MeshInstance3D.new()
	patch.name="CasterShade"
	patch.mesh=ArrayMesh.new()
	if battery:
		press(patch.mesh,Vector3(.277,-.226,.244),Vector2(.332,.301),.126,Vector2(.022,.035))
	else:
		press(patch.mesh,Vector3(.254,-.328,.327),Vector2(.35,.49),.165,Vector2(.035,.048))
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	patch.set_meta(&"optical_only",true)
	Street.detail(patch,12.)
	parent.add_child(patch)
	return patch
