extends Node3D
## Common enamel, metal, labels and light fittings for neighborhood equipment.
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const INK=Color("161e23")
const CAST=Color("374749")
const TRIM=Color("808989")
const TEAL=Color("195455")
const PAINT=Color("c9752d")
const GOLD=Color("ffbd41")
const PAPER=Color("f3e8cb")
const WIRE=Color("b9482d")
const GREEN=Color("86ffce")
const Castings=preload("res://scripts/campaign/casting_surface.gd")
const SKINS={INK:Castings.RUBBER,CAST:Castings.IRON,TRIM:Castings.ZINC,TEAL:Castings.JADE,PAINT:Castings.ORANGE}
var palette={}

# Both inspection ports share one optical layer. Add nearby stationary
# scenery, including slabs and lights assigned to neighbouring rooms, but
# never the operators standing between the target and its close-up lens.
const HARDWARE=1<<17

static func include_station_layers(machine: Node3D,target: Node3D,bounds: AABB):
	for root in [machine,target.find_parent("Areas")]:
		if not root: continue
		for part in root.find_children("*","VisualInstance3D",true,false):
			if not (part.layers & 1) or part.layers & HARDWARE: continue
			if root!=machine and not bounds.intersects(part.global_transform*part.get_aabb()): continue
			preload("res://scripts/render_layers.gd").set_mask(part,part.layers|HARDWARE)

func mount(parent: Node3D,at: Vector3,yaw: float=0.) -> Node3D:
	var node=Node3D.new()
	parent.add_child(node); node.position=at; node.rotation.y=yaw
	return node

func plate(root: Node3D,at: Vector3,extent: Vector3,color: Color) -> MeshInstance3D:
	if not palette.has(color):
		var mat=StandardMaterial3D.new()
		mat.albedo_color=color; mat.roughness=.76
		if SKINS.has(color):
			mat.set_meta("original_dye",color)
			Castings.coat(mat,SKINS[color])
		palette[color]=mat
	return panel_mesh(root,at,extent,palette[color])

static func panel_mesh(root: Node3D,at: Vector3,extent: Vector3,material: Material) -> MeshInstance3D:
	var obj=MeshInstance3D.new(); var box=BoxMesh.new()
	box.size=extent; obj.mesh=box; obj.material_override=material
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(obj); obj.position=at
	return obj

func lit(panel: MeshInstance3D,color: Color) -> StandardMaterial3D:
	var mat=panel.material_override.duplicate()
	# Only the housing is coated. A dark scan over a signal cell must
	# never bury its live colour or change the rest of the palette.
	if mat.has_meta("original_dye"):
		mat.albedo_color=mat.get_meta("original_dye")
		mat.albedo_texture=null; mat.uv1_triplanar=false
		mat.metallic=.0; mat.roughness=.76
	mat.emission_enabled=true; mat.emission=color; mat.emission_energy_multiplier=1.2
	panel.material_override=mat
	return mat

func print_on(root: Node3D,at: Vector3,words: String,height: float,color: Color=PAPER) -> Label3D:
	var ink=Label3D.new()
	ink.font=FONT; ink.font_size=56; ink.pixel_size=height/56.
	ink.text=words; ink.modulate=color; ink.outline_size=0; ink.double_sided=false
	root.add_child(ink); ink.position=at
	return ink

func light(root: Node3D,at: Vector3,color: Color,energy: float,radius: float) -> OmniLight3D:
	var bulb=OmniLight3D.new()
	root.add_child(bulb); bulb.position=at; bulb.light_color=color
	bulb.omni_range=radius; bulb.light_energy=energy; bulb.omni_attenuation=1.28
	return bulb
