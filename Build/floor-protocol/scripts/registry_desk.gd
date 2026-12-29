extends RefCounted
## Everything on the desk is anchored to the same models as the actions.
## Position models before collision setup, then dress the moving props.
const NOTICE=preload("res://assets/ui/registry/rain/notice.png")
const Office=preload("res://scripts/menu_office.gd")
const FORM=preload("res://assets/menu_registry/ArchivePaper/Shift_Log.png")
const LETTERS=preload("res://scripts/registry_skin.gd").DISPLAY
const GLOW=preload("res://shaders/registry_glow.gdshader")
var glow: ShaderMaterial
var receiver: ShaderMaterial
var steam: ShaderMaterial
var autograph: Label3D
var recorder=preload("res://scripts/listening_deck.gd").new()

func top(x: float,z: float) -> Vector3:
	return Office.DESK_AT+Vector3(x,.81,z).rotated(Vector3.UP,Office.DESK_ANGLE)

func place(scene: Node3D):
	var clock=scene.get_node("office_wall_clock")
	clock.position=Vector3(-.01,2.39,-1.635)
	clock.scale=Vector3.ONE*.84
	var board=scene.get_node("NoticeBoard")
	board.position=Vector3(.395,1.74,-1.696)
	board.rotation.z=-.041
	board.get_node("IndexedModel").scale=Vector3(.68,1.16,.33)
	for i in range(3,7): scene.get_node("Baked_Label3D_"+str(i)).hide()
	var cabinet=scene.get_node("office_file_cabinet_large")
	var delta=Office.DRAWERS-cabinet.position
	for item in ["IdentityFrame","TimetableBacking","office_file_cabinet_large","exploration_Voice_Recorder","DrawerReadingLight"]:
		scene.get_node(item).position+=delta
	var table=scene.get_node("office_desk1_weathered")
	table.position=Office.DESK_AT
	table.rotation.y=Office.DESK_ANGLE
	var chair=scene.get_node("office_office_chair_black_alt")
	chair.position=Vector3(1.604,0,-.177)
	chair.rotation.y=-.81
	var lamp=scene.get_node("residential_circular_desklamp")
	lamp.position=top(-.865,-.218)
	lamp.rotation.y=1.86
	var light=scene.get_node("DeskLamp")
	light.position=lamp.position+Vector3(0,.423,.09)
	light.look_at(scene.to_global(top(-.309,.255)))
	var positions={
		"office_mug":Vector3(-1.045,.26,-.33),
		"residential_desk_phone_with_cable":Vector3(.974,-.182,-.45),
		"residential_paper_stack":Vector3(-.621,.244,.087),
		"Baked_Node3D_7":Vector3(.249,-.138,-.294),
		"office_pen":Vector3(-.02,.396,.312),
	}
	for key in positions:
		var pose=positions[key]
		var node=scene.get_node(key)
		node.position=top(pose.x,pose.y)
		node.rotation.y=pose.z

func dress(scene: Node3D,props):
	var items=props.items
	var board=items.notice.node
	var sheet=_paper("Rules",board,Vector3.ZERO,Vector2(.49,.65),"b7ad9a",NOTICE)
	items.notice.meshes.append(sheet)
	for side in [-1,1]:
		var tape=_paper("Tape",board,Vector3(.18*side,.297,.003),Vector2(.162,.046),"ac945e")
		tape.rotation.z=-side*.72
	var ledger=items.new.node
	var tag=_paper("ClothLabel",ledger,Vector3(-.023,.065,-.025),Vector2(.249,.143),"ab9573")
	tag.rotation.x=-PI*.5
	_write(tag,"值 班 簿",.060,"301c15").scale.y=1.68
	_paper("Ribbon",ledger,Vector3(.132,.0645,.0),Vector2(.018,.322),"871712").rotation.x=-PI*.5
	_paper("RibbonEnd",ledger,Vector3(.132,.032,.163),Vector2(.018,.064),"881f1a")
	var note=_paper("Log",scene,top(-.111,.373)+Vector3.UP*.002,Vector2(.261,.356),"baafa1",FORM)
	note.rotation=Vector3(-PI*.5,-.143,0)
	autograph=_write(note,"",.045,"80160c")
	autograph.scale.y=1.38
	autograph.position.y=-.045
	var lamp=items.lamp.node
	glow=_glow(lamp,Vector3(-.053,.451,0),Vector2(.827,.655),0)
	receiver=_glow(items.network.node,Vector3(.148,.14,-.142),Vector2.ONE*.154,1)
	steam=_glow(items.mug.node,Vector3(-.025,.25,0),Vector2(.176,.287),2)
	_records(scene)
	recorder.install(scene,props,top(-.352,-.212))
	var shade=_shadow_material()
	# Pools of darkness fasten the furniture to the same damp floor.
	for contact in [[Office.DESK_AT,Vector2(3.52,1.9)],[Office.DRAWERS,Vector2(1.24,.97)],[items.chair.node.position,Vector2(1.075,.9)],[Vector3(2.94,0,.12),Vector2(1.55,3.26)],[Vector3(-2.38,0,-1.49),Vector2(3.86,1.87)]]:
		var floor_shadow=_quad(scene,contact[0]+Vector3.UP*.004,contact[1],shade)
		floor_shadow.rotation=Vector3(-PI*.5,Office.DESK_ANGLE,0)
	for pair in [["new",.65,.5],["continue",.75,.52],["lamp",.36,.31],["network",.59,.64],["mug",.195,.175],["tape",.58,.35]]:
		var prop=items[pair[0]].node
		var contact=_quad(scene,prop.position+Vector3.UP*.001,Vector2(pair[1],pair[2]),shade)
		contact.rotation=Vector3(-PI*.5,prop.rotation.y,0)

func _records(scene: Node3D):
	# The last shift's papers have slipped out from under the folder.
	for i in 2:
		var form=_paper("Copy",scene,top(.362+i*.03,.036)+Vector3.UP*(.001+i*.0006),Vector2(.314,.372),"ac9273",FORM)
		form.rotation=Vector3(-PI*.5,.22-i*.56,0.)
	var pad=Office.box(scene,top(.675,.125)+Vector3.UP*.014,Vector3(.164,.026,.117),Office.finish("382326",.14))
	pad.rotation.y=-.21
	Office.box(pad,Vector3(0,.014,0),Vector3(.152,.005,.106),Office.finish("7e100c"))
	var seal=Office.finish("541610",.09)
	var stamp=Office.box(scene,top(.764,.063)+Vector3.UP*.013,Vector3(.073,.025,.068),seal)
	stamp.rotation.y=.34
	Office.pipe(stamp,Vector3.UP*.012,Vector3.UP*.069,.012,seal)
	Office.pipe(stamp,Vector3.UP*.066,Vector3.UP*.088,.028,seal)
	var ring=TorusMesh.new()
	ring.inner_radius=.056; ring.outer_radius=.061
	var stain=Office.surface(scene,ring,top(-.91,.266),Office.finish("583a27"))
	stain.scale.y=.21

func sign_log(display_name: String):
	autograph.text=display_name.left(16)
	autograph.pixel_size=.046/64.*minf(1.,4.6/maxi(1,autograph.text.length()))

func update(at: float,brightness: float,ring: bool):
	recorder.wind(at)
	glow.set_shader_parameter("power",brightness)
	var beat=pow(maxf(0.,cos(at*2.4)),12.)
	receiver.set_shader_parameter("power",.65+.35*sin(at*11.) if ring else .075+beat*.84)
	steam.set_shader_parameter("seconds",at)
	steam.set_shader_parameter("power",.26+.58*brightness)

func _paper(label: String,parent: Node3D,pos: Vector3,dimensions: Vector2,tint: String,texture: Texture2D=null) -> MeshInstance3D:
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(tint)
	mat.albedo_texture=texture
	mat.roughness=1.
	mat.emission_enabled=true
	mat.emission_texture=texture
	mat.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission=Color(tint)
	mat.emission_energy_multiplier=.31 if texture==NOTICE else .064
	var part=_quad(parent,pos,dimensions,mat)
	part.name=label
	return part

func _write(parent: Node3D,words: String,height: float,tint: String) -> Label3D:
	var label=Label3D.new()
	label.text=words; label.pixel_size=height/64.; label.font_size=64
	label.font=LETTERS; label.outline_size=0; label.modulate=Color(tint)
	label.position.z=.001; label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)
	return label

func _glow(parent: Node3D,pos: Vector3,dimensions: Vector2,kind: int) -> ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=GLOW; mat.set_shader_parameter("kind",kind)
	_quad(parent,pos,dimensions,mat)
	return mat

func _quad(parent: Node3D,pos: Vector3,dimensions: Vector2,material: Material) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	var mesh=QuadMesh.new()
	mesh.size=dimensions; mesh.material=material
	part.mesh=mesh; part.position=pos
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _shadow_material() -> StandardMaterial3D:
	var falloff=Gradient.new()
	falloff.colors=PackedColorArray([Color("050808ed"),Color("050808a0"),Color("05080800")])
	falloff.offsets=PackedFloat32Array([0,.54,1.])
	var tex=GradientTexture2D.new()
	tex.gradient=falloff; tex.fill=GradientTexture2D.FILL_RADIAL
	tex.fill_from=Vector2(.5,.5); tex.fill_to=Vector2(1.,.5)
	tex.width=64; tex.height=64
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=tex; mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat
