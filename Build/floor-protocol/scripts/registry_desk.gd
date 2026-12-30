extends RefCounted
## Everything on the desk is anchored to the same models as the actions.
## Position models before collision setup, then dress the moving props.
const NOTICE=preload("res://assets/ui/registry/rain/notice.png")
const Office=preload("res://scripts/menu_office.gd")
const FORM=preload("res://assets/menu_registry/ArchivePaper/Shift_Log.png")
const FITTINGS=preload("res://assets/ui/registry/desk_fittings.tscn")
const Patina=preload("res://scripts/registry_patina.gd")
const LETTERS=preload("res://scripts/registry_skin.gd").DISPLAY
const GLOW=preload("res://shaders/registry_glow.gdshader")
var glow: ShaderMaterial
var receiver: ShaderMaterial
var steam: ShaderMaterial
var tea: ShaderMaterial
var last_knock=-1.
var autograph: Label3D
var case_ledger: Node3D
var supplement: Node3D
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
		"office_pen":Vector3(-.085,.416,.312),
	}
	for key in positions:
		var pose=positions[key]
		var node=scene.get_node(key)
		node.position=top(pose.x,pose.y)
		node.rotation.y=pose.z
	# The leather, paper and cap stand 8, 1.8 and 1.2 mm above the wood.
	scene.get_node("office_pen").position.y+=.011

# Mount after the original colliders and the independent reel and key pivots
# exist. Each item's added hardware travels in the frame it was modelled in.
func fit_hardware(scene: Node3D,props,office):
	var items=props.items
	var chair=items.chair.node.get_node("TRAPPED_chair_0")
	var television=scene.get_node("TRAPPEDDressing/TRAPPED_CRT")
	var drawer=items.cabinet.node.get_node("IndexedModel/FirstDrawerFront")
	var pivots={"chair":chair,"tv":television,"cabinet":drawer}
	var kit=FITTINGS.instantiate()
	for part in kit.get_children():
		part.owner=null # The temporary Joinery scene won't own the live prop.
		var key=String(part.name)
		if key=="tag709":
			part.reparent(office.tab,false)
			continue
		var item=items[key]
		part.reparent(pivots.get(key,item.node),false)
		if key=="cabinet":
			part.transform=drawer.global_transform.affine_inverse()*item.node.global_transform
		item.fittings=part
	kit.free()
	tea=items.mug.fittings.get_active_material(0).duplicate()
	items.mug.fittings.material_override=tea
	# New silhouettes in previously open space get local, moving hit boxes.
	props.add_pick_box("desk",items.desk.node,AABB(Vector3(-1.36,.61,.47),Vector3(2.72,.16,.14)))
	props.add_pick_box("pen",items.pen.node,AABB(Vector3(-.09,-.001,-.011),Vector3(.202,.021,.022)))
	props.add_pick_box("chair",chair,AABB(Vector3(-.282,.786,-.259),Vector3(.564,.14,.036)))
	props.add_pick_box("notice",items.notice.node,AABB(Vector3(-.272,-.36,-.028),Vector3(.544,.72,.029)))
	props.add_pick_box("settings",items.settings.node,AABB(Vector3(.093,.019,.054),Vector3(.045,.132,.023)))
	props.add_pick_box("tv",television,AABB(Vector3(-.124,.46,.008),Vector3(.248,.065,.053)))

func dress(scene: Node3D,props):
	var items=props.items
	Patina.apply(props)
	var board=items.notice.node
	var sheet=_paper("Rules",board,Vector3.ZERO,Vector2(.49,.65),"b7ad9a",NOTICE)
	items.notice.meshes.append(sheet)
	for side in [-1,1]:
		var tape=_paper("Tape",board,Vector3(.18*side,.297,.003),Vector2(.162,.046),"ac945e")
		tape.rotation.z=-side*.72
	var ledger=items.new.node
	case_ledger=ledger
	var tag=_paper("ClothLabel",ledger,Vector3(-.023,.069,-.025),Vector2(.249,.143),"ab9573")
	tag.rotation.x=-PI*.5
	_write(tag,"值 班 簿",.060,"301c15").scale.y=1.68
	_paper("Ribbon",ledger,Vector3(.132,.0645,.0),Vector2(.018,.322),"871712").rotation.x=-PI*.5
	_paper("RibbonEnd",ledger,Vector3(.132,.032,.163),Vector2(.018,.064),"881f1a")
	var note=_paper("Log",scene,top(-.111,.373)+Vector3.UP*.0098,Vector2(.261,.356),"a19984",FORM)
	note.rotation=Vector3(-PI*.5,-.143,0)
	autograph=_write(note,"",.045,"80160c")
	autograph.scale.y=1.38
	autograph.position.y=-.045
	var lamp=items.lamp.node
	glow=_glow(lamp,Vector3(-.053,.451,0),Vector2(.827,.655),0)
	receiver=_glow(items.network.node,Vector3(.152,.147,-.168),Vector2.ONE*.154,1)
	steam=_glow(items.mug.node,Vector3(-.025,.25,0),Vector2(.176,.287),2)
	_records(scene)
	recorder.install(scene,props,top(-.345,-.205))
	var shade=_shadow_material()
	# Pools of darkness fasten the furniture to the same damp floor.
	for contact in [[Office.DESK_AT,Vector2(3.52,1.9)],[Office.DRAWERS,Vector2(1.24,.97)],[items.chair.node.position,Vector2(1.075,.9)],[Vector3(2.94,0,.12),Vector2(1.55,3.26)],[Vector3(-2.38,0,-1.49),Vector2(3.86,1.87)]]:
		var floor_shadow=_quad(scene,contact[0]+Vector3.UP*.004,contact[1],shade)
		floor_shadow.rotation=Vector3(-PI*.5,Office.DESK_ANGLE,0)
	for pair in [["new",.65,.5],["continue",.75,.52],["lamp",.36,.31],["network",.59,.64],["mug",.195,.175],["tape",.38,.22],["pen",.27,.038]]:
		var prop=items[pair[0]].node
		var height=-.0007 if pair[0]=="pen" else .001
		var contact=_quad(scene,prop.position+Vector3.UP*height,Vector2(pair[1],pair[2]),shade)
		contact.rotation=Vector3(-PI*.5,prop.rotation.y,0)

func _records(scene: Node3D):
	# The last shift's papers have slipped out from under the folder.
	for i in 2:
		var form=_paper("Copy",scene,top(.362+i*.03,.036)+Vector3.UP*(.001+i*.0006),Vector2(.314,.372),"ac9273",FORM)
		form.rotation=Vector3(-PI*.5,.22-i*.56,0.)

func knock(at: float):
	last_knock=at

func sign_log(display_name: String):
	autograph.text=display_name.left(16)
	autograph.pixel_size=.046/64.*minf(1.,4.6/maxi(1,autograph.text.length()))

func update(at: float,brightness: float,ring: bool):
	if last_knock>=0.:
		var age=clampf((at-last_knock)/.64,0.,1.)
		tea.set_shader_parameter("knock_age",age)
		if age>=1.: last_knock=-1.
	recorder.wind(at)
	glow.set_shader_parameter("power",brightness)
	var beat=pow(maxf(0.,cos(at*2.4)),12.)
	receiver.set_shader_parameter("power",.65+.35*sin(at*11.) if ring else .075+beat*.84)
	steam.set_shader_parameter("seconds",at)
	steam.set_shader_parameter("power",.26+.58*brightness)

# This is a shallow book, not a new hotspot over the old menu. Its boards,
# three signatures, red roll and clip move with the original clickable ledger.
func recheck(unlocked: bool):
	if not is_instance_valid(case_ledger): return
	if is_instance_valid(supplement):
		supplement.visible=unlocked
		return
	if not unlocked: return
	supplement=Node3D.new()
	supplement.name="BlueInvestigation"
	case_ledger.add_child(supplement)
	supplement.position=Vector3(.003,.070,-.004)
	supplement.rotation.y=-.093
	for i in 5:
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color(["182550","d9b57a","b69361","f2d890","183265"][i])
		mat.roughness=.86
		var part=MeshInstance3D.new()
		var paper=BoxMesh.new()
		paper.size=Vector3(.203 if i==0 or i==4 else .2,.0025,.273 if i==0 or i==4 else .268)
		paper.material=mat
		part.mesh=paper
		supplement.add_child(part)
		part.position=Vector3(-.004,.0013+i*.0026,.0006*(i%2))
	var spine=CylinderMesh.new()
	spine.top_radius=.0068; spine.bottom_radius=.0068; spine.height=.268
	var ribbon=StandardMaterial3D.new()
	ribbon.albedo_color=Color("b12812"); ribbon.roughness=.78
	spine.material=ribbon
	var binding=MeshInstance3D.new()
	binding.mesh=spine; binding.rotation.x=PI*.5
	binding.position=Vector3(-.102,.0065,0)
	supplement.add_child(binding)
	var cloth=StandardMaterial3D.new()
	cloth.albedo_texture=load("res://assets/shift_folio/jacket.png")
	cloth.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	cloth.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	cloth.roughness=.79
	var face=_quad(supplement,Vector3(0,.0139,0),Vector2(.222,.291),cloth)
	face.rotation.x=-PI*.5
	var caption=_write(face,"调查卷复查",.025,"2b1d18")
	caption.position+=Vector3(.018,.073,0)
	var brass=StandardMaterial3D.new()
	brass.albedo_color=Color("d6a060"); brass.metallic=.82; brass.roughness=.37
	for side in [-1,1]:
		var clip=MeshInstance3D.new()
		var pin=CylinderMesh.new()
		pin.top_radius=.00087; pin.bottom_radius=.00087; pin.height=.026
		pin.material=brass; clip.mesh=pin
		clip.rotation.x=PI*.5; clip.position=Vector3(.022+side*.0048,.0146,.13)
		supplement.add_child(clip)

func _paper(label: String,parent: Node3D,pos: Vector3,dimensions: Vector2,tint: String,texture: Texture2D=null) -> MeshInstance3D:
	var kind=Patina.Print.CARD
	if texture==NOTICE: kind=Patina.Print.NOTICE
	if texture==FORM: kind=Patina.Print.FORM
	var mat=Patina.stock(kind,dimensions,tint,texture)
	var part=_quad(parent,pos,dimensions,mat)
	if kind!=Patina.Print.CARD:
		part.mesh.subdivide_width=24 if kind==Patina.Print.NOTICE else 8
		part.mesh.subdivide_depth=16 if kind==Patina.Print.NOTICE else 8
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
