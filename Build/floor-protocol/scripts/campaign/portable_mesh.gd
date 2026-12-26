extends "res://scripts/campaign/residential_mesh.gd"
## The two service instruments share finishes. Tooling drawings are in mm;
## project the shop scans in that space, once per static material.
const Casting=preload("res://scripts/campaign/casting_surface.gd")
const OXIDE=Casting.ZINC
const VULCANITE=Casting.RUBBER
const BLUE=Casting.JADE
const BRONZE=Casting.COPPER

func surface(finish: int) -> StandardMaterial3D:
	if not Casting.COATS.has(finish):
		var base=super.surface(finish)
		if finish==GLAZE: base.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		return base
	var m=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	Casting.coat(m,finish)
	m.uv1_scale*=.0032
	return m

func fastener(at: Vector3,axis: Basis,angle: float):
	turn(at,[Vector2(2.28,0),Vector2(2.18,.37),Vector2(1.78,.69),Vector2(0,.69)],Color("c9c6b0"),METAL,12,axis)
	box(at+axis.y*.69,Vector3(2.95,.08,.64),INK,PAINT,axis*Basis(Vector3.UP,angle))

# Thin glazed covers share the existing grazing-angle finish; no screen
# copy, self-illumination, camera lens effect or extra lighting pass.
func glazing() -> ArrayMesh:
	var cover=bake()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/vessel_glass.gdshader")
	cover.surface_set_material(0,mat)
	return cover

static func part(holder: Node3D,id: String,shape: ArrayMesh) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	node.name=id
	node.mesh=shape
	node.scale=Vector3.ONE*.001
	holder.add_child(node)
	return node
