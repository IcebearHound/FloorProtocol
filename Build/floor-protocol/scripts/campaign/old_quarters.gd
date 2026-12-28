extends Node3D
## Everything in A03 is scenery. In particular the grille does not restore
## the retired door, its interaction volume or a second playable home.
const Eaves=preload("res://scripts/campaign/river_eaves.gd")
const GRILLE=preload("res://assets/threshold_lane/entry.res")
const GABLE=preload("res://assets/threshold_lane/glazing.res")
const MACHINE=preload("res://assets/threshold_lane/summer.res")
const FAN=preload("res://assets/threshold_lane/rotor.res")
const SHADE=preload("res://shaders/river_scrim.gdshader")
const WEST=Basis(Vector3.UP,-PI*.5)
const PANE=Vector3(-7.445,5.503,-1.138)
const SPINDLE=Vector3(-7.737,3.006,2.69)+WEST*Vector3(-.132,0,.518)
var silk: ShaderMaterial
var inner=ShaderMaterial.new()
var gearbox: MeshInstance3D
var lit=false
var curtain: MeshInstance3D
var driving=false

static func install(visual: Node3D):
	if visual.has_node("Shuttered"): return
	var house=new()
	house.name="Shuttered"
	visual.add_child(house)
	Eaves.new().preserve_cladding(visual,visual,true)
	house.dress()

func fit(key: String,model: Mesh,reach: float,place:=Transform3D.IDENTITY) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.name=key
	part.mesh=model
	part.transform=place
	part.visibility_range_end=reach
	part.visibility_range_end_margin=2.
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.set_meta("optical_only",true)
	add_child(part)
	return part

func dress():
	fit("Gate",GRILLE,57.)
	fit("Shutters",GABLE,74.)
	fit("Condenser",MACHINE,47.)
	gearbox=fit("Fan",FAN,34.,Transform3D(WEST,SPINDLE))
	# Recess the curtain behind the existing weathered panes; retain the
	# mullions, original library glass and the dark interior at the corners.
	inner.shader=SHADE
	inner.set_shader_parameter("veil",preload("res://assets/library/residential_surfaces/Fabric028_2K_Color.jpg"))
	inner.set_shader_parameter("colour",Color("d8c9a9"))
	silk=inner.duplicate()
	silk.set_shader_parameter("guest",preload("res://assets/threshold_lane/neighbour.png"))
	silk.set_shader_parameter("colour",Color("e6dbb8"))
	var folds=QuadMesh.new()
	folds.size=Vector2(1.371,1.903)
	folds.subdivide_width=78
	folds.subdivide_depth=4
	curtain=fit("WestCotton",folds,82.,Transform3D(WEST,PANE))
	curtain.material_override=silk
	fit("Downstairs",preload("res://assets/threshold_lane/dormer.res"),56.).material_override=inner
	set_process(false)

func set_evening(event: String,power: bool):
	var away=event=="D2-04"
	if lit!=away:
		lit=away
		answer(1. if lit else .0,0.,0.,0.)
	var churning=power and not away
	if churning!=driving:
		driving=churning
		set_process(driving)

func answer(warm: float,arrival: float,contact: float,lean: float):
	silk.set_shader_parameter("call",Vector4(warm,arrival,contact,lean))

func _process(dt: float):
	if gearbox.is_visible_in_tree():
		var camera=get_viewport().get_camera_3d()
		if camera and camera.global_position.distance_squared_to(gearbox.global_position)<1296.:
			gearbox.rotate_object_local(Vector3.BACK,-dt*3.82)
