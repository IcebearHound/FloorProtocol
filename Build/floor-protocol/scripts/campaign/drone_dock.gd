extends Node3D
## Open columns on the 101 forecourt. Keep clear of the two delivery boxes,
## the visitor path and both motorcycle bays under the garage awning.
const BASE=.15
const LOCK=.47
static var markings: Texture2D
static var bezel: CylinderMesh
static var face: QuadMesh
static var ring: CylinderMesh
var light: StandardMaterial3D
var state=""

static func touchdown(unit: Dictionary) -> Vector3:
	var n=int(unit.id)-1
	if unit.site=="garage":
		# Flank the overflow parking lanes, including the second motorcycle.
		return Vector3(-14.72 if n%2==0 else -20.02,LOCK,-15.65+floorf(n/2.)*.98)
	return Vector3(-11.1+n%6*.93,LOCK,-15.12+floorf(n/6.)*.98)

static func print_plate() -> Texture2D:
	if markings: return markings
	var svg="""<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-256 -256 512 512">
	<circle r="249" fill="#253340" stroke="#80949b" stroke-width="5"/>
	<circle r="216" fill="#15242e" stroke="#3f5660" stroke-width="4"/>
	<circle r="179" stroke="#9fb1b5" stroke-width="6" fill="none" stroke-dasharray="8,8"/>
	<circle r="158" fill="#273843" stroke="#f8faf2" stroke-width="6"/>
	<path d="M-66-91V91M66-91V91M-66 0H66" stroke="#f5f4e9" stroke-width="38"/>"""
	for i in 4:
		svg+='<g transform="rotate(%d)">'%(i*90)
		svg+='<path d="M-23-208H23L0-188Z" fill="#ffb854"/><circle cx="161" cy="-161" r="9" fill="#111c22"/>'
		svg+='<path d="M157-161H165M161-165V-157" stroke="#aab9bc" stroke-width="2"/>'
		svg+='<path d="M-93-211Q0-253 93-211" fill="none" stroke="#addbd6" stroke-width="7"/></g>'
	svg+='</svg>'
	var image=Image.new()
	image.load_svg_from_string(svg)
	image.generate_mipmaps()
	markings=ImageTexture.create_from_image(image)
	return markings

static func cylinder(bottom: float,top: float,height: float) -> CylinderMesh:
	var mesh=CylinderMesh.new()
	mesh.bottom_radius=bottom; mesh.top_radius=top; mesh.height=height
	mesh.radial_segments=48; mesh.rings=0
	return mesh

func part(mesh: Mesh,y: float) -> MeshInstance3D:
	var node=MeshInstance3D.new(); node.mesh=mesh; node.position.y=y
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end=84.
	add_child(node)
	return node

func mount(parent: Node3D):
	parent.add_child(self)
	if not bezel:
		bezel=cylinder(.438,.41,.065)
		var trim=StandardMaterial3D.new()
		trim.albedo_color=Color("203138"); trim.roughness=.48; trim.metallic=.4
		bezel.material=trim
		ring=cylinder(.418,.41,.019)
		face=QuadMesh.new(); face.size=Vector2(.82,.82)
		var paint=StandardMaterial3D.new()
		paint.albedo_texture=print_plate()
		paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		paint.roughness=.79; paint.emission_enabled=true
		paint.emission_texture=markings; paint.emission_energy_multiplier=.26
		face.material=paint
	part(bezel,.031)
	light=StandardMaterial3D.new()
	light.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	part(ring,.069).material_override=light
	part(face,.08).rotation.x=-PI*.5

func update_status(powered: bool,docked: bool,full: bool):
	var next="off" if not powered else "ready" if not docked else "full" if full else "charging"
	if state==next: return
	state=next
	light.albedo_color={"off":Color("c47731"),"ready":Color("5fc8e9"),"full":Color("72ffbf"),"charging":Color("47ffe0")}[state]

func pulse(time: float):
	if state=="charging":
		var pulse=.68+.32*sin(time*4.)
		light.albedo_color=Color(.25*pulse,pulse,.76*pulse)
