@tool
extends Node3D
## Native, movable fittings. The dies have vertex AO and UVs but no embedded
## textures. Each sheet owns its light circuit and can be opened on its own.
const Stock=preload("res://scripts/campaign/night_stock.gd")
# Keep the standalone sheet free of shader IO on a PackedScene worker.
# The game compiler warms the same resources before the first bind.
static var Surface: Shader:
	get: return load("res://shaders/section_surface.gdshader")
static var Clear: Shader:
	get: return load("res://shaders/checkpoint_glass.gdshader")
static var Frost: Shader:
	get: return load("res://shaders/section_etch.gdshader")
const TILES={"Emulsion":Vector2.ZERO,"Linoleum":Vector2(.5,0),"Shuttered":Vector2(0,.5),"Fibre":Vector2(.5,.5)}
const NO_SHADOW=["Glass","AtrBreath","Etch","Lamp","Dial","Beacon","AtrPulse","AtrFeed","AtrGlow","AtrCall","AtrOptics","AtrSignal"]
var paints: Dictionary={}
# An atlas crop is a different print, not a new power circuit. Keep its
# material on the same rail, even when the crop changes after installation.
var frame_inks: Dictionary={}
var pending: Array[Node]=[]
var finished:=false

# Filaments are replaceable, the metalwork is not. Give only each
# independently switched strip its own material, within the normal budget.
var diffusers: Dictionary={}
var tube_positions: Dictionary={}

static func ceiling_key(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x*100.),roundi(at.z*100.))

func _ready():
	if Engine.is_editor_hint() or not get_parent().has_meta("section_stream"):
		finish_step()

func coating(key: String) -> ShaderMaterial:
	if paints.has(key): return paints[key]
	var recipe: Array=Stock.TABLE[key]
	var mat:=ShaderMaterial.new()
	paints[key]=mat
	match key:
		"Glass","AtrBreath":
			mat.shader=Clear
			mat.set_shader_parameter("wash",load(recipe[0]))
		"Etch":
			mat.shader=Frost
			mat.render_priority=1
			mat.set_shader_parameter("mask_print",load(recipe[0]))
		_:
			mat.shader=Surface
			if not recipe[0].is_empty(): mat.set_shader_parameter("stock",load(recipe[0]))
			mat.set_shader_parameter("grain",recipe[1])
			mat.set_shader_parameter("metal",recipe[2])
			mat.set_shader_parameter("light_output",recipe[3])
			mat.set_shader_parameter("relief_mm",recipe[4])
			if TILES.has(key): mat.set_shader_parameter("panel_origin",TILES[key])
	return mat

func coat(piece: Node3D):
	var reach:=float(piece.get_meta("reach",0))
	for part in piece.find_children("*","MeshInstance3D",true,false):
		var key:=String(part.name).trim_prefix("LS_")
		var paint:=coating(key)
		# Brass and sealed fittings use a printed lens, bare tubes use Lamp.
		# The B1 island has the same brass housing but stays on the work rail.
		if key in ["Lamp","AtrGlow"] and String(piece.name).begins_with("atrium_light_"):
			var slot:=ceiling_key(piece.position)
			if tube_positions.has(slot):
				paint=paint.duplicate() as ShaderMaterial
				diffusers[slot]=paint
		part.material_override=paint
		part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if key in NO_SHADOW else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		if reach>0:
			part.visibility_range_end=reach
			part.visibility_range_end_margin=1.4

# Hinges and clasps use the same finish library as the bench they sit on.
func piece(key: String,parent: Node3D,at:=Vector3.ZERO,factor:=1.) -> Node3D:
	var model=load("res://assets/last_service/"+key+".glb").instantiate()
	model.position=at
	if factor!=1.: model.scale=Vector3.ONE*factor
	parent.add_child(model)
	coat(model)
	return model

func finish_step(until_usec: int=0,sources: Dictionary={}) -> bool:
	if finished: return true
	if pending.is_empty():
		if name in [&"B1",&"B2",&"B3"]:
			for light in $Circuit.get_children():
				if light.get_meta("circuit")=="tube":
					tube_positions[ceiling_key(light.position)]=true
		pending.append_array($Details.get_children())
		for door in $Doors.get_children():
			for part in door.get_children():
				if part is StaticBody3D: pending.append(part.get_node("Panel"))
		pending.append_array($Fabric.get_children())
	while not pending.is_empty():
		var piece: Node=pending.pop_back()
		if piece is InstancePlaceholder:
			var path: String=piece.get_instance_path()
			if not sources.has(path): sources[path]=load(path)
			# Metadata belongs to the node, not its placeholder property
			# overrides. Keep the authored draw range on the replacement.
			var marker:=piece as InstancePlaceholder
			piece=marker.create_instance(true,sources[path])
			if marker.has_meta("reach"): piece.set_meta("reach",marker.get_meta("reach"))
		coat(piece as Node3D)
		if until_usec>0 and not pending.is_empty() and Time.get_ticks_usec()>=until_usec:
			return false
	tube_positions.clear()
	finished=true
	return true

func shift_frame(piece: Node3D,key: String,uv: Vector2):
	# One monitor or contact print can lie without changing all the others.
	var node:=piece.find_child("LS_"+key,true,false) as MeshInstance3D
	var mat:=coating(key)
	if uv!=Vector2.ZERO:
		var cuts=frame_inks.get_or_add(key,{})
		if not cuts.has(uv):
			var ink=mat.duplicate() as ShaderMaterial
			ink.set_shader_parameter("frame_offset",uv)
			cuts[uv]=ink
		mat=cuts[uv]
	node.material_override=mat

func emission(key: String,tint: Color):
	if paints.has(key):
		paints[key].set_shader_parameter("exposure",Vector3(tint.r,tint.g,tint.b))

# Both sides share a light pipe. Its lens seats on the real strike plate
# of the jamb, not on the moving steel or on the player's screen.
static func strike(door: Node3D) -> StandardMaterial3D:
	var material:=StandardMaterial3D.new()
	material.emission_enabled=true
	material.emission_energy_multiplier=2.25
	material.roughness=.3
	var glass:=BoxMesh.new()
	glass.size=Vector3(.092,.025,.006)
	glass.material=material
	for side in [-1.,1.]:
		var lens:=MeshInstance3D.new()
		lens.position=Vector3(side*(float(door.get_meta("clear_width"))*.5+.075),1.451,side*.24)
		lens.mesh=glass
		lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lens.visibility_range_end=14.
		door.add_child(lens)
	return material

static func signal_lens(lens: StandardMaterial3D,permitted: bool,open: bool,moving: bool):
	var color=Color("ffa546") if moving else Color("5dbb88") if open else Color("addcff") if permitted else Color("eb4732")
	if lens.albedo_color==color: return
	lens.albedo_color=color
	lens.emission=color
