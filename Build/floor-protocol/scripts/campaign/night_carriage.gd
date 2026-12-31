extends Node3D
## One visual instance for the passenger's private viewport. The physical
## car, its seated occupants, triggers and audio stay in the campaign.
var leaves=[]
var lamp: StandardMaterial3D
var glass: ShaderMaterial
var opening=-1.

func install(e):
	name="B10Carriage"
	# B10 boards on +Z. Put that same sill against the island on -Z,
	# without the train frame's 42 m journey or the campaign world offset.
	basis=Basis(Vector3.UP,PI)
	position=Vector3(0,.03,-e.ride.aisle.SILL)-basis*e.entry
	glass=e.windows.glass.duplicate()
	glass.set_shader_parameter("origin",transform*e.windows.loops.position)
	glass.set_shader_parameter("metres",0.)
	glass.set_shader_parameter("open_track",false)
	glass.set_shader_parameter("island",true)
	lamp=e.keepsake.lamp.duplicate()
	var boarding={}
	for leaf in e.train_doors:
		if leaf.boarding: boarding[leaf.node]=leaf
	for part in e.train_frame.get_children():
		if part==e.ride.card: continue
		if part is MultiMeshInstance3D:
			var loops=MultiMeshInstance3D.new()
			loops.multimesh=part.multimesh
			loops.material_override=part.material_override
			loops.name=part.name
			loops.transform=part.transform
			add_child(loops)
		elif part is MeshInstance3D:
			var skin=surface(part,part.transform,e)
			if boarding.has(part):
				var leaf=boarding[part]
				leaves.append({"node":skin,"closed":leaf.closed,"open":e.leaf_position(leaf,1.)})
			for child in part.get_children():
				if child is OmniLight3D: skin.add_child(child.duplicate(0))
	for part in e.pa_speaker.find_children("*","MeshInstance3D",true,false):
		surface(part,e.train_frame.global_transform.affine_inverse()*part.global_transform,e)
	var tread=surface(e.threshold,Transform3D.IDENTITY,e)
	# The deployed tread covers the floor cut but stops before the tactile strip.
	tread.position=e.entry+Vector3(0,-.096,-.26)
	slide(0.)

func surface(source: MeshInstance3D,pose: Transform3D,e) -> MeshInstance3D:
	var skin=MeshInstance3D.new()
	skin.name=source.name
	skin.mesh=source.mesh
	skin.transform=pose
	skin.cast_shadow=source.cast_shadow
	skin.material_override=source.material_override
	for i in source.mesh.get_surface_count():
		var mat=source.get_active_material(i)
		if mat==e.windows.glass: skin.set_surface_override_material(i,glass)
		elif mat==e.keepsake.lamp: skin.set_surface_override_material(i,lamp)
		elif source.get_surface_override_material(i): skin.set_surface_override_material(i,mat)
	add_child(skin)
	return skin

func slide(amount: float):
	if amount==opening: return
	opening=amount
	for leaf in leaves:
		leaf.node.position=leaf.closed.lerp(leaf.open,amount)
	lamp.emission_enabled=amount>.01
