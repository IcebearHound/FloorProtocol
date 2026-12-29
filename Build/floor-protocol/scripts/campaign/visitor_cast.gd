extends RefCounted
## All live copies share the imported surfaces. None of the artwork scenes
## (including their materials or root transforms) need to enter the world.
const RESIDENTS=preload("res://assets/plus_one/remnants.glb")
const SKIN=preload("res://shaders/resident_dermis.gdshader")
const MOUTH=Vector3(0.,-.079,.08)
static var moulds={}
static var patina: ShaderMaterial

static func surfaces(source: PackedScene) -> Dictionary:
	var root=source.instantiate()
	var parts={}
	for child in root.find_children("*","MeshInstance3D",true,false):
		parts[str(child.name)]=child.mesh
	root.free()
	return parts

static func shape(key: String) -> Mesh:
	if moulds.is_empty(): moulds=surfaces(RESIDENTS)
	return moulds[key]

static func reflections() -> Dictionary:
	return surfaces(load("res://assets/plus_one/reflections.glb"))

static func part(parent: Node3D,key: String,at:=Vector3.ZERO,stock: Dictionary={}) -> MeshInstance3D:
	if not patina:
		patina=ShaderMaterial.new()
		patina.shader=SKIN
	var figure=MeshInstance3D.new()
	figure.name=key
	figure.mesh=shape(key) if stock.is_empty() else stock[key]
	figure.material_override=patina
	figure.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	figure.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	figure.extra_cull_margin=.28
	figure.set_meta("optical_only",true)
	figure.position=at
	parent.add_child(figure)
	return figure

static func pose(figure: MeshInstance3D,open: float,reverse:=0.,light:=0.,wet:=0.):
	figure.set_instance_shader_parameter("gesture",Vector4(open,reverse,light,wet))

static func borrowed(parent: Node3D) -> MeshInstance3D:
	var mask=part(parent,"Votive")
	part(mask,"Marble",MOUTH)
	return mask
