extends Node3D
## Finish only the installed car. Its authored collision, moving leaves,
## target Areas, passengers and the corresponding source meshes are shared
## by offline baking and play; none are rebuilt or moved by the call panel.
const Face=preload("res://scripts/campaign/lift_face.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const ZINC=preload("res://assets/fieldwork/old_zinc.png")
const BRASS=preload("res://assets/fieldwork/old_brass.png")
const GREEN=preload("res://assets/fieldwork/till_formica.png")
const TILES=preload("res://assets/fieldwork/returning_swallow.png")
const CALL=Color("#ff9c49")
const STANDBY=Color("#7ac5b0")
var face
var screen: SubViewport
var plates=[]
var directory=[]
var light: OmniLight3D
var pilot: StandardMaterial3D

func install(car: Node3D,titles: Array):
	name="HuaiyinOne"
	car.add_child(self)
	var zinc=surface(ZINC,Color("b6a999"),.68,.45)
	var trim=surface(BRASS,Color("e7d3a2"),.57,.36)
	var green=surface(GREEN,Color("eef8ee"),.18,.63)
	var shell=car.get_node("ElevatorNewCabin")
	for source in shell.find_children("*","MeshInstance3D",true,false):
		var wood=null
		for n in source.mesh.get_surface_count():
			var current=source.get_active_material(n)
			if not current: continue
			match str(current.resource_name):
				"ElevatorWood","ElevatorWoodBottom":
					if not wood:
						wood=ShaderMaterial.new()
						wood.shader=preload("res://shaders/old_lift.gdshader")
						wood.set_shader_parameter("to_cabin",car.global_transform.affine_inverse()*source.global_transform)
						wood.set_shader_parameter("oak",preload("res://assets/library/services/Trailer_Park/WoodFine.jpg"))
						wood.set_shader_parameter("tarnish",ZINC)
					var panel=wood
					if current.resource_name=="ElevatorWoodBottom":
						panel=wood.duplicate()
						panel.set_shader_parameter("skirting",true)
					source.set_surface_override_material(n,panel)
				"License":
					pilot=surface(BRASS,Color("683323"),.26)
					pilot.emission_enabled=true
					pilot.emission=STANDBY
					source.set_surface_override_material(n,pilot)
				"ElevatorFloor": source.set_surface_override_material(n,green)
				"ElevatorMetal": source.set_surface_override_material(n,trim if source.name=="Handles" else zinc)
	light=car.get_node("CabinLight")
	light.light_color=Color("ffebc7")
	light.light_energy=.92
	for path in ["LeftLeaf/Model","RightLeaf/Model"]:
		var door=car.get_node_or_null(path)
		if door: door.material_override=zinc
	var controls=car.get_node("Controls")
	for old in controls.get_children():
		if old is VisualInstance3D or str(old.name)=="ControlPanel" or str(old.name).begins_with("FloorButton"): old.hide()
	panel(controls,titles,zinc)
	nameplate()
	# Configure before assigning to a MeshInstance: binding the default
	# primitive and then changing each dimension rebuilds each surface.
	# Only the metalwork is shared; each landing owns its lamp and digits.
	var pad=BoxMesh.new()
	pad.size=Vector3(.145,.303,.074)
	var bezel=TorusMesh.new()
	bezel.rings=32; bezel.ring_segments=6
	bezel.outer_radius=.050; bezel.inner_radius=.044
	var rig=car.get_parent()
	for i in titles.size():
		var landing=rig.get_node("Landing"+str(i))
		exterior(landing,zinc,pad,bezel)
		for path in ["LeftLeaf/Model","RightLeaf/Model"]:
			var door=landing.get_node_or_null(path)
			if door: door.material_override=zinc
		var frame=landing.get_node_or_null("ElevatorNewFrame/Doors")
		if frame:
			for k in frame.mesh.get_surface_count():
				var mat=frame.get_active_material(k)
				if mat and mat.resource_name=="DoorsMetal": frame.set_surface_override_material(k,zinc)

static func surface(tex: Texture2D,color: Color,metal: float=0.,rough: float=.62):
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=tex
	mat.albedo_color=color
	mat.roughness=rough
	mat.metallic=metal
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_triplanar=true
	mat.uv1_scale=Vector3.ONE*1.19
	return mat

static func plate(parent: Node3D,at: Vector3,size: Vector2,material: Material):
	var node=MeshInstance3D.new()
	var mesh=QuadMesh.new()
	mesh.size=size
	node.mesh=mesh
	node.position=at
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end=12
	parent.add_child(node)
	return node

func panel(base: Node3D,titles: Array,zinc: Material):
	# The native veneer supports the console; a depth-tested texture is
	# updated once per actual stop/queue change, never once per video frame.
	screen=SubViewport.new()
	screen.size=Vector2i(512,768)
	screen.transparent_bg=true
	screen.disable_3d=true
	screen.gui_disable_input=true
	screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(screen)
	face=Face.new()
	face.size=screen.size
	face.configure(titles)
	screen.add_child(face)
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=screen.get_texture()
	mat.emission_enabled=true
	mat.emission_texture=mat.albedo_texture
	mat.emission_energy_multiplier=.47
	mat.roughness=.49
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold=.50
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var backing=BoxMesh.new()
	backing.size=Vector3(.393,.637,.067)
	var back=MeshInstance3D.new()
	back.mesh=backing
	back.material_override=zinc
	back.position=Vector3(0,-.046,.024)
	base.add_child(back)
	plate(base,Vector3(0,-.046,.059),Vector2(.436,.654),mat).name="WornSwitches"
	# Reuse the actual perforations above the keys for the recessed
	# intercom grille; retain its original black gasket and signal bar.
	var grille=StandardMaterial3D.new()
	grille.albedo_texture=Face.PLATE
	grille.uv1_scale=Vector3(.233,.065,1.)
	grille.uv1_offset=Vector3(.383,.233,0.)
	grille.roughness=.43
	grille.metallic=.45
	plate(base,Vector3(0,.418,-.031),Vector2(.209,.096),grille).name="Intercom"

func nameplate():
	# The two ceramic insets change with the line. A black receiver takes
	# the place of one of the swallows when the circuit is open.
	for side in [-1.,1.]:
		var mat=StandardMaterial3D.new()
		mat.albedo_texture=TILES
		mat.uv1_scale=Vector3(.46,.46,1.)
		mat.uv1_offset=Vector3(.02 if side<0 else .52,.02,0.)
		mat.roughness=.37
		directory.append(mat)
		plate(self,Vector3(side*.375,1.884,-1.060),Vector2(.356,.375),mat)
	var green=surface(GREEN,Color.WHITE)
	plate(self,Vector3(0.,1.884,-1.059),Vector2(.398,.376),green)
	for row in [["槐 荫",1.96,.0018],["公   寓",1.852,.00117],["01           07",1.766,.00094]]:
		var label=Label3D.new()
		label.font=Ink.BODY if row[1]>1.77 else Ink.INDEX
		label.font_size=64
		label.text=row[0]
		label.pixel_size=row[2]
		label.outline_size=0
		label.modulate=Color("ffedbe")
		label.alpha_cut=Label3D.ALPHA_CUT_OPAQUE_PREPASS
		label.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		label.position=Vector3(0,row[1],-1.053)
		label.visibility_range_end=9.
		add_child(label)

static func floor_indicator(at: Vector3,pixel: float,reach: float) -> Label3D:
	var led=Label3D.new()
	led.double_sided=false
	led.font=Ink.INDEX
	led.font_size=60; led.pixel_size=pixel; led.outline_size=0
	led.alpha_cut=Label3D.ALPHA_CUT_OPAQUE_PREPASS
	led.position=at
	led.visibility_range_end=reach
	return led

func exterior(landing: Node3D,zinc: Material,pad: BoxMesh,bezel: TorusMesh):
	for path in ["CallPlate","CallButton","CallPanel"]:
		var original=landing.get_node_or_null(path)
		if original: original.hide()
	var trim=MeshInstance3D.new()
	trim.name="CallPad"
	trim.mesh=pad
	trim.position=Vector3(1.5,1.238,.352)
	trim.material_override=zinc
	landing.add_child(trim)
	var cap=StandardMaterial3D.new()
	cap.albedo_texture=Face.PLATE
	cap.uv1_offset=Vector3(.203,.294,0.)
	cap.uv1_scale=Vector3(.275,.187,1.)
	cap.roughness=.39
	plate(trim,Vector3(0,-.031,.039),Vector2(.143,.145),cap)
	var visor=surface(null,Color("121310"))
	plate(trim,Vector3(0,.092,.04),Vector2(.119,.051),visor)
	var led=floor_indicator(Vector3(0,.092,.044),.00063,10.)
	trim.add_child(led)
	var lamp=MeshInstance3D.new()
	lamp.mesh=bezel
	lamp.rotation.x=PI*.5
	lamp.position=Vector3(.001,-.031,.044)
	var ring=StandardMaterial3D.new()
	ring.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp.material_override=ring
	lamp.visibility_range_end=12.
	lamp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trim.add_child(lamp)
	# The tiny pad can be read beside the door. The second display
	# faces down the hall so the car is visible before one reaches it.
	var header=floor_indicator(Vector3(0,2.424,.306),.00124,16.)
	landing.add_child(header)
	plates.append([led,ring,header])

func update_state(s: Dictionary,current: int,lights: int):
	var call=s.has("intercom")
	var direction=signi(int(s.target)-int(s.floor))
	if not face.indicate(current,s.target,direction,s.phase,lights,call): return
	screen.render_target_update_mode=SubViewport.UPDATE_ONCE
	var label=str(current+1)+"F"+(" ↑" if direction>0 else " ↓" if direction<0 else "")
	for i in plates.size():
		var live=bool(lights&(1<<i))
		var landed=direction==0 and current==i
		plates[i][0].text=label
		plates[i][0].modulate=STANDBY if landed else CALL
		plates[i][2].text=label
		plates[i][2].modulate=plates[i][0].modulate
		plates[i][1].albedo_color=CALL if live else STANDBY if landed else Color("402f25")
	if pilot: pilot.emission_energy_multiplier=1.8 if call else 0.
	directory[1].uv1_offset.y=.52 if call else .02
