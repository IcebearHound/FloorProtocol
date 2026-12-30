extends Node3D
## The joint shift uses the faces of the existing eleven service blocks.
## Leave the targets and their labels intact for a normal inspection round.
const Clock=preload("res://scripts/campaign/ninth_shift.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const PATH="res://assets/cast_detail/night_ward/"
const INK=Color("1f2523")
const PUNCH="records/punch"
const HEADERS=[0,198,398,597,794,988,1184]
const LENSES=[2,142,282,421,559,698,837,974,1112,1253]
const TICKETS=[Rect2i(8,244,610,255),Rect2i(637,244,610,255)]
const SHEET=Vector2(.398,.412)
const PROOF=Vector2(896,928)
var pages={}
var margins={}
var clocks={}
var glass=SphereMesh.new()
var die=[]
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

# Typeset the margins around the original carbon handwriting. Both the
# physical sheet and its magnified view use these same proof coordinates.
func page_prints(index: int) -> Array:
	return [
		["records/ledger",Press.strip(HEADERS,index,1105),Rect2(0,0,896,202)],
		[PUNCH,Rect2i(6,824,610,230),Rect2(620,676,268,104)],
		["records/ledger",Rect2i(3,1187,1099,234),Rect2(0,780,896,148)]
	]

func print_margin(board: Node3D,key: String,index: int):
	margins[key]=[]
	for part in page_prints(index):
		var dest: Rect2=part[2]
		var at=(dest.get_center()/PROOF-Vector2(.5,.5))*SHEET
		var ink=Press.face(board,Vector3(at.x,-at.y,.0018),dest.size/PROOF*SHEET,part[0],part[1],Basis.IDENTITY,.35)
		ink.visibility_range_end=12.
		var mat=ink.material_override as StandardMaterial3D
		margins[key].append({"atlas":mat.albedo_texture,"source":Rect2(part[1]),"dest":dest})

func read_page(canvas: CanvasItem,key: String,paper: Rect2):
	canvas.draw_texture_rect(pages[key],paper,false)
	for part in margins[key]:
		var dest: Rect2=part.dest
		var area=Rect2(paper.position+dest.position/PROOF*paper.size,dest.size/PROOF*paper.size)
		canvas.draw_texture_rect_region(part.atlas,area,part.source)

func build(g,switches: Dictionary):
	name="NinthShift"
	hide()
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
		var board=mount(self,g.orders.stations.stock("record"))
		board.global_transform=g.orders.labels[key].global_transform
		var copy=QuadMesh.new()
		copy.size=SHEET
		var page=load(PATH+"slip_%02d.res"%(i+1))
		pages[key]=page
		var paper=ShaderMaterial.new()
		paper.shader=preload("res://shaders/carbon_sheet.gdshader")
		paper.set_shader_parameter("page",page)
		copy.material=paper
		mount(board,copy,Vector3(0,0,.001),12.)
		print_margin(board,key,i)
	for key in Clock.PRESS:
		install(key,switches[key].root.global_transform)

func install(key: String,pose: Transform3D):
	var face=mount(self,load(PATH+"ninth_case.res"))
	# The punch has a 260 mm deep casting. Leave its rear plate 15 mm
	# inside the opposite face of the 180 mm wall.
	face.global_transform=pose.translated_local(Vector3(0,0,.05))
	Press.face(face,Vector3(0,.263,.054),Vector2(.467,.074),PUNCH,Rect2i(7,6,1240,221)).visibility_range_end=16.
	var lever=mount(face,load(PATH+"ninth_press.res"),Vector3(.207,.125,.094),13.)
	var lights=[]
	for i in 9:
		var at=Vector3(-.193+(i%3)*.124,.144-(i/3)*.124,.082)
		var lamp=mount(face,glass,at,12.)
		lamp.scale.z=.38
		lamp.material_override=die[0]
		lights.append(lamp)
		# The outer annulus is real glass. Leave it exposed to show
		# the spring count, including the ninth bulb's release cue.
		var numeral=Press.tile(LENSES,[512,676],i)
		Press.face(face,at+Vector3.BACK*.018,Vector2(.041,.048),PUNCH,numeral).visibility_range_end=8.
	var card=Node3D.new()
	card.position=Vector3(0,-.235,.075)
	card.rotation.x=-.35
	face.add_child(card)
	card.hide()
	mount(card,receipt,Vector3(0,-.074,0),10.)
	var ticket=Press.face(card,Vector3(0,-.074,.0025),Vector2(.354,.148),PUNCH,TICKETS[0],Basis.IDENTITY,.35)
	ticket.visibility_range_end=10.
	var stamp={"face":ticket,"text":"09   /   替 班"}
	var signed_by=type(card,Vector3(0,-.099,.0035),"",.032,INK,body)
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
		var heading="09   /   签 退" if spent else "09   /   替 班"
		if device.stamp.text!=heading:
			device.stamp.text=heading
			Press.change(device.stamp.face,PUNCH,TICKETS[int(spent)],.35)
		var name_tag=str(stub.get("taken",stub.signed)).strip_edges().replace("\n"," ").replace("\r"," ")
		device.signature.text=name_tag.left(9)
