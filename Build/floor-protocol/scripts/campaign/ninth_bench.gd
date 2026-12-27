extends Node3D
## The joint shift uses the faces of the existing eleven service blocks.
## Leave the targets and their labels intact for a normal inspection round.
const Clock=preload("res://scripts/campaign/ninth_shift.gd")
const PATH="res://assets/cast_detail/night_ward/"
const INK=Color("1f2523")
const BLOOD=Color("9a3020")
var pages={}
var clocks={}
var glass=SphereMesh.new()
var die=[]
var digits: Font
var body: Font
var receipt=BoxMesh.new()

func mount(root: Node3D,mesh: Mesh,at:=Vector3.ZERO,reach:=16.) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.mesh=mesh
	part.position=at
	part.visibility_range_end=reach
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(part)
	return part

func type(root: Node3D,at: Vector3,line: String,height: float,ink: Color,font: Font) -> Label3D:
	var mark=Label3D.new()
	mark.font=font
	mark.text=line
	mark.position=at
	mark.modulate=ink
	mark.pixel_size=height/64.
	mark.font_size=64
	mark.outline_size=0
	mark.double_sided=false
	mark.visibility_range_end=8.
	mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mark)
	return mark

func build(g,switches: Dictionary):
	name="NinthShift"
	hide()
	digits=load("res://assets/fonts/Oswald-Variable.ttf")
	body=load("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	glass.radius=.044
	glass.height=.088
	glass.radial_segments=20
	glass.rings=8
	for swatch in ["858a69","ffb13b","ff5c32","83efd3"]:
		var tint=StandardMaterial3D.new()
		tint.albedo_color=Color(swatch)
		tint.roughness=.19
		tint.metallic=.13
		tint.emission_enabled=true
		tint.emission=tint.albedo_color
		tint.emission_energy_multiplier=.23 if die.is_empty() else 1.35
		die.append(tint)
	receipt.size=Vector3(.354,.148,.003)
	receipt.material=StandardMaterial3D.new()
	receipt.material.albedo_color=Color("f3e3bc")
	receipt.material.emission_enabled=true
	receipt.material.emission=Color("f3e3bc")
	receipt.material.emission_energy_multiplier=.42
	for i in Clock.NOTES.size():
		var key=Clock.NOTES[i]
		var board=mount(self,g.orders.stations.stock("record",i if i in [0,5] else 1))
		board.global_transform=g.orders.labels[key].global_transform
		var copy=QuadMesh.new()
		copy.size=Vector2(.398,.412)
		var page=load(PATH+"slip_%02d.res"%(i+1))
		pages[key]=page
		var paper=ShaderMaterial.new()
		paper.shader=preload("res://shaders/carbon_sheet.gdshader")
		paper.set_shader_parameter("page",page)
		copy.material=paper
		mount(board,copy,Vector3(0,0,.001),12.)
	for key in Clock.PRESS:
		install(key,switches[key].root.global_transform)

func install(key: String,pose: Transform3D):
	var face=mount(self,load(PATH+"ninth_case.res"))
	face.global_transform=pose
	var lever=mount(face,load(PATH+"ninth_press.res"),Vector3(.207,.125,.094),13.)
	var lights=[]
	for i in 9:
		var at=Vector3(-.193+(i%3)*.124,.144-(i/3)*.124,.082)
		var lamp=mount(face,glass,at,12.)
		lamp.scale.z=.38
		lamp.material_override=die[0]
		lights.append(lamp)
		type(face,at+Vector3.BACK*.018,str(i+1),.051,INK,digits)
	var card=Node3D.new()
	card.position=Vector3(0,-.235,.075)
	card.rotation.x=-.35
	face.add_child(card)
	card.hide()
	mount(card,receipt,Vector3(0,-.074,0),10.)
	var stamp=type(card,Vector3(0,-.044,.003),"09   /   替 班",.035,BLOOD,body)
	var signed_by=type(card,Vector3(0,-.101,.003),"",.032,INK,body)
	clocks[key]={"lever":lever,"bulbs":lights,"card":card,"stamp":stamp,"signature":signed_by,
		"step":0,"light":0,"pull":0.}

func sync(g,delta: float):
	var s=g.state
	var stub: Dictionary=s.get("spare_09",{})
	for key in clocks:
		var device=clocks[key]
		var held=0.
		for p in g.players.values():
			if p.hold_key==key: held=maxf(held,p.hold_progress)
		var count=Clock.stamps(held)
		var reserved=not stub.is_empty()
		var spent=stub.has("spent")
		var step=0 if reserved else count
		if step>device.step:
			g.sound.spatial("drawer_catch" if step==9 else "case_clasp",device.lever.global_position,-9. if step==9 else -17.)
		device.step=step
		var light=(10 if spent else 11) if reserved else step
		if light!=device.light:
			device.light=light
			for i in 9:
				var state=0
				if light<=9 and light>i: state=2 if i==8 else 1
				elif light==11 and i==8: state=3
				device.bulbs[i].material_override=die[state]
		var pull=move_toward(device.pull,1. if step else 0.,delta*3.9)
		if pull!=device.pull:
			device.pull=pull
			device.lever.position.y=.125-.225*smoothstep(0.,1.,pull)
		var printed=key==stub.get("station","")
		device.card.visible=printed
		if not printed: continue
		device.card.scale.y=clampf((s.elapsed-stub.at)*3.,.01,1.)
		device.stamp.text="09   /   签 退" if spent else "09   /   替 班"
		var name_tag=str(stub.get("taken",stub.signed)).strip_edges().replace("\n"," ").replace("\r"," ")
		device.signature.text=name_tag.left(9)
