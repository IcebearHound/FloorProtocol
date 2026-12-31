extends "res://scripts/campaign/field_hardware.gd"
## The props seen from the yellow line reappear at full size inside.
const Print=preload("res://scripts/campaign/night_print.gd")
const Masks=preload("res://scripts/campaign/night_masks.gd")
const Trial=preload("res://scripts/campaign/night_trial.gd")
const Line=preload("res://scripts/campaign/night_junction.gd")
const Forge=preload("res://scripts/campaign/night_forge.gd")
const SAND=preload("res://shaders/night_salt.gdshader")
const GLASS=preload("res://shaders/night_pane.gdshader")
const BEADS=preload("res://assets/fieldwork/carriage_condensation.png")
const RIGS={"ward":1,"hooks":2,"bride":3,"claim":4}
var store=Forge.new()
var dyes={}
var moving=[]
var signals=[]

func dress(finish: String,rig: int) -> ShaderMaterial:
	var key=finish+str(rig)
	if dyes.has(key): return dyes[key]
	var mat=ShaderMaterial.new()
	dyes[key]=mat
	var recipe=Forge.Stock.TABLE[finish]
	if finish=="Glass":
		mat.shader=GLASS
		mat.set_shader_parameter("mist",BEADS)
		return mat
	mat.shader=SAND
	if not recipe[0].is_empty(): mat.set_shader_parameter("transfer",store.fetch(recipe[0]))
	mat.set_shader_parameter("drops",BEADS)
	mat.set_shader_parameter("oxide",recipe[1])
	mat.set_shader_parameter("metal",recipe[2])
	mat.set_shader_parameter("light_output",recipe[3])
	mat.set_shader_parameter("relief_mm",recipe[4])
	mat.set_shader_parameter("warp",recipe[5])
	mat.set_shader_parameter("rig",rig)
	if rig or recipe[5] in [1,2,3]: moving.append(mat)
	if rig==1 or recipe[5] in [2,3,5]: signals.append(mat)
	return mat

func pose(t: float,cue:=0.):
	for mat in moving: mat.set_shader_parameter("motion",t)
	for mat in signals: mat.set_shader_parameter("cue",cue)

func piece(key: String,parent: Node3D,at:=Vector3.ZERO,factor:=1.) -> Node3D:
	var prototype: PackedScene=store.fetch(store.file(key))
	var piece_root=prototype.instantiate() as Node3D
	var rig=RIGS.get(key,0)
	for node in piece_root.find_children("*","MeshInstance3D",true,false):
		var finish=String(node.name).trim_prefix("LS_")
		node.material_override=dress(finish,rig)
		node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		if finish in ["Glass","Lamp","Beacon","Dial","Wick","Furnace","Track","Xray","Pearl","Dawn","Pilot","Manifest"]:
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		if rig or key=="flood": node.extra_cull_margin=2.7 if key=="flood" else .32
	piece_root.position=at
	piece_root.scale=Vector3.ONE*factor
	parent.add_child(piece_root)
	return piece_root

# Same passengers and destination in the siding, the crossing and the
# close-up. The two opposed trains meet at the same coupling height.
func fit_engine(car: Node3D,mirror:=false) -> Node3D:
	Print.board(car,Vector3(0,2.876,-.211),Vector2(1.518,.213),Print.Board.ARRIVAL,.81)
	var panes=piece("manifest",car)
	if mirror: panes.scale.x=-1.
	var jaw=piece("gantlet",car,Vector3(0,.917,0))
	gape(jaw,0.)
	return jaw

static func gape(jaw: Node3D,amount: float):
	jaw.scale=Vector3(.692+.319*amount,.517+.531*amount,.38+.62*amount)

# A bay, a chain or a whole ring of commuters is one draw per finish.
# Preserve imported pivots and keep the same material cache as close props.
func edition(key: String,parent: Node3D,poses: Array) -> Node3D:
	var group=mount(parent,Vector3.ZERO)
	var prototype: PackedScene=store.fetch(store.file(key))
	var original=prototype.instantiate() as Node3D
	for node in original.find_children("*","MeshInstance3D",true,false):
		var local=node.transform
		var branch=node.get_parent()
		while branch!=original:
			if branch is Node3D: local=branch.transform*local
			branch=branch.get_parent()
		var series=MultiMesh.new()
		series.transform_format=MultiMesh.TRANSFORM_3D
		series.mesh=node.mesh
		series.instance_count=poses.size()
		for i in poses.size():
			series.set_instance_transform(i,poses[i]*local)
		var part=MultiMeshInstance3D.new()
		part.multimesh=series
		part.material_override=dress(String(node.name).trim_prefix("LS_"),0)
		part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(part)
	original.free()
	group.name=key.to_pascal_case()+"Series"
	return group

func bays(key: String,parent: Node3D,count: int,z:=0.,pitch:=4.) -> Node3D:
	var poses=[]
	for i in count:
		poses.append(Transform3D(Basis.IDENTITY,Vector3(0,0,z-i*pitch)))
	return edition(key,parent,poses)

func water(parent: Node3D,at: Vector3,size: Vector2,pane: bool) -> MeshInstance3D:
	var tank=MeshInstance3D.new()
	tank.name="Waterline"
	parent.add_child(tank)
	var surface=PlaneMesh.new()
	surface.size=size
	surface.subdivide_width=48 if pane else 64; surface.subdivide_depth=1 if pane else 160
	surface.orientation=PlaneMesh.FACE_Z if pane else PlaneMesh.FACE_Y
	var skin=ShaderMaterial.new()
	skin.shader=preload("res://shaders/black_tide.gdshader")
	skin.set_shader_parameter("wall",pane)
	skin.set_shader_parameter("sediment",BEADS)
	tank.position=at; tank.mesh=surface; tank.material_override=skin
	tank.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return tank

func exit_sign(parent: Node3D,at: Vector3):
	plate(parent,at,Vector3(1.76,.415,.055),INK)
	Print.board(parent,at+Vector3(0,.019,.033),Vector2(1.694,.28),Print.Board.EXIT,.82)
	lit(plate(parent,at+Vector3(0,-.161,.031),Vector3(1.55,.018,.009),PAPER),Masks.COLD)

func warmth(parent: Node3D,at: Vector3,height:=1.) -> Node3D:
	var side=piece("lamp",parent,at,height)
	Print.seal(side,Vector3(0,0,.241),.186,Print.Seal.MARRIAGE,.84)
	return side

func contact(parent: Node3D):
	var patch=MeshInstance3D.new()
	parent.add_child(patch)
	patch.position=Vector3(.0,.012,.092)
	var plane=PlaneMesh.new()
	plane.size=Vector2(1.003,1.172)
	patch.mesh=plane
	var texture=GradientTexture2D.new()
	texture.gradient=Gradient.new()
	texture.gradient.colors=PackedColorArray([Color(.039,.045,.037,.83),Color(.078,.063,.05,0.)])
	texture.fill=GradientTexture2D.FILL_RADIAL
	texture.fill_from=Vector2(.5,.5); texture.fill_to=Vector2(.5,1.)
	var surface=StandardMaterial3D.new()
	surface.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.albedo_texture=texture
	patch.material_override=surface
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
